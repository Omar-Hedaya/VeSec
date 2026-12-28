import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/pages/receive_page.dart';
import 'package:localsend_app/provider/receive_history_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:localsend_app/util/native/open_file.dart';
import 'package:localsend_app/util/native/open_folder.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/animations/staggered_entry.dart';
import 'package:localsend_app/widget/dialogs/checksum_verify_dialog.dart';
import 'package:localsend_app/widget/dialogs/file_info_dialog.dart';
import 'package:localsend_app/widget/dialogs/history_clear_dialog.dart';
import 'package:localsend_app/widget/dialogs/immersive_image_viewer.dart';
import 'package:localsend_app/widget/dialogs/text_code_viewer_dialog.dart';
import 'package:localsend_app/widget/dialogs/zip_preview_dialog.dart';
import 'package:localsend_app/widget/file_thumbnail.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_app/widget/tv_focus_ring.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as path;
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

enum _EntryOption {
  open,
  showInFolder,
  info,
  delete
  ;

  String get label {
    return switch (this) {
      _EntryOption.open => t.receiveHistoryPage.entryActions.open,
      _EntryOption.showInFolder => t.receiveHistoryPage.entryActions.showInFolder,
      _EntryOption.info => t.receiveHistoryPage.entryActions.info,
      _EntryOption.delete => t.receiveHistoryPage.entryActions.deleteFromHistory,
    };
  }
}

enum _HistoryFilter {
  all,
  images,
  documents,
  apks,
  videos,
  others
  ;

  String get label => switch (this) {
    _HistoryFilter.all => ModStrings.filterAll,
    _HistoryFilter.images => ModStrings.filterImages,
    _HistoryFilter.documents => ModStrings.filterDocuments,
    _HistoryFilter.apks => ModStrings.filterApks,
    _HistoryFilter.videos => ModStrings.filterVideos,
    _HistoryFilter.others => ModStrings.filterOthers,
  };

  bool matches(ReceiveHistoryEntry entry) {
    if (this == _HistoryFilter.all) return true;
    final category = getFileSortSubfolder(entry.fileName);
    return switch (this) {
      _HistoryFilter.all => true,
      _HistoryFilter.images => category == 'Images',
      _HistoryFilter.documents => category == 'Documents',
      _HistoryFilter.apks => category == 'APKs',
      _HistoryFilter.videos => category == 'Videos',
      _HistoryFilter.others => category == 'Others' || category == 'Archives',
    };
  }
}

const _optionsAll = _EntryOption.values;
final _optionsWithoutOpen = [_EntryOption.info, _EntryOption.delete];

class ReceiveHistoryPage extends StatefulWidget {
  const ReceiveHistoryPage({super.key});

  @override
  State<ReceiveHistoryPage> createState() => _ReceiveHistoryPageState();
}

class _ReceiveHistoryPageState extends State<ReceiveHistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  _HistoryFilter _selectedFilter = _HistoryFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFile(
    BuildContext context,
    ReceiveHistoryEntry entry,
    Dispatcher<ReceiveHistoryService, List<ReceiveHistoryEntry>> dispatcher,
  ) async {
    if (entry.path != null) {
      await openFile(
        context,
        entry.fileType,
        entry.path!,
        onDeleteTap: () => dispatcher.dispatchAsync(RemoveHistoryEntryAction(entry.id)),
      );
    }
  }

  Future<void> _copyFilePath(BuildContext context, String filePath) async {
    await Clipboard.setData(ClipboardData(text: filePath));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.pathCopied)),
      );
    }
  }

  Future<void> _showSha256Dialog(BuildContext context, ReceiveHistoryEntry entry) async {
    final filePath = entry.path;
    if (filePath == null) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(ModStrings.sha256Checksum),
          content: FutureBuilder<String>(
            future: () async {
              final file = File(filePath);
              if (!await file.exists()) {
                return ModStrings.fileNotFound;
              }
              final digest = await sha256.bind(file.openRead()).first;
              return digest.toString();
            }(),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 64,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final hash = snapshot.data ?? ModStrings.checksumError;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.fileName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  SelectableText(hash, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final file = File(filePath);
                if (await file.exists()) {
                  final digest = await sha256.bind(file.openRead()).first;
                  await Clipboard.setData(ClipboardData(text: digest.toString()));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ModStrings.sha256Copied)),
                    );
                  }
                }
              },
              child: Text(ModStrings.copy),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(t.general.close),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteFileFromStorage(
    BuildContext context,
    ReceiveHistoryEntry entry,
    Dispatcher<ReceiveHistoryService, List<ReceiveHistoryEntry>> dispatcher,
  ) async {
    final filePath = entry.path;
    if (filePath == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ModStrings.deleteFromStorageTitle),
        content: Text(ModStrings.deleteFromStorageBody(entry.fileName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.general.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.general.delete),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      await dispatcher.dispatchAsync(RemoveHistoryEntryAction(entry.id));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.fileDeleted)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.deleteFailed(e))),
        );
      }
    }
  }

  Future<void> _exportHistoryCsv(BuildContext context, List<ReceiveHistoryEntry> entries) async {
    final buffer = StringBuffer('File Name,Size (Bytes),Sender,Type,Timestamp,Path\n');
    for (final e in entries) {
      final safeName = e.fileName.replaceAll('"', '""');
      final safeSender = e.senderAlias.replaceAll('"', '""');
      final safePath = (e.path ?? '').replaceAll('"', '""');
      buffer.writeln('"$safeName",${e.fileSize},"$safeSender",${e.fileType.name},${e.timestamp.toIso8601String()},"$safePath"');
    }
    try {
      final saved = await FilePicker.saveFile(
        dialogTitle: ModStrings.exportCsv,
        fileName: 'localsend_mod_history.csv',
        bytes: utf8.encode(buffer.toString()),
      );
      if (context.mounted && saved != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.csvExported)));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final entries = context.watch(receiveHistoryProvider);
    final totalBytes = entries.fold<int>(0, (sum, e) => sum + e.fileSize);
    final largestBytes = entries.isEmpty ? 0 : entries.map((e) => e.fileSize).reduce((a, b) => a > b ? a : b);
    final query = _searchController.text.trim().toLowerCase();
    final filteredEntries = entries.where((entry) {
      if (!_selectedFilter.matches(entry)) return false;
      if (query.isEmpty) return true;
      return entry.fileName.toLowerCase().contains(query) || entry.senderAlias.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(t.receiveHistoryPage.title),
      ),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const SizedBox(width: 15),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.secondaryContainerIfDark,
                    foregroundColor: Theme.of(context).colorScheme.onSecondaryContainerIfDark,
                  ),
                  onPressed: checkPlatform([TargetPlatform.iOS])
                      ? null
                      : () async {
                          // ignore: use_build_context_synchronously
                          final destination = context.read(settingsProvider).destination ?? await getDefaultDestinationDirectory();
                          await openFolder(folderPath: destination);
                        },
                  icon: const Icon(Icons.folder),
                  label: Text(t.receiveHistoryPage.openFolder),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.secondaryContainerIfDark,
                    foregroundColor: Theme.of(context).colorScheme.onSecondaryContainerIfDark,
                  ),
                  onPressed: entries.isEmpty ? null : () async => _exportHistoryCsv(context, entries),
                  icon: const Icon(Icons.download),
                  label: Text(ModStrings.exportCsv),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.secondaryContainerIfDark,
                    foregroundColor: Theme.of(context).colorScheme.onSecondaryContainerIfDark,
                  ),
                  onPressed: entries.isEmpty
                      ? null
                      : () async {
                          final result = await showDialog(
                            context: context,
                            builder: (_) => const HistoryClearDialog(),
                          );

                          if (context.mounted && result == true) {
                            await context.redux(receiveHistoryProvider).dispatchAsync(RemoveAllHistoryEntriesAction());
                          }
                        },
                  icon: const Icon(Icons.delete),
                  label: Text(t.receiveHistoryPage.deleteHistory),
                ),
                const SizedBox(width: 15),
              ],
            ),
          ),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${entries.length}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text(ModStrings.totalFiles, style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(totalBytes.asReadableFileSize, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text(ModStrings.totalData, style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(largestBytes.asReadableFileSize, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text(ModStrings.largestFile, style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: ModStrings.searchHistoryHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Row(
                children: _HistoryFilter.values.map((filter) {
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: _selectedFilter == filter,
                      onSelected: (_) {
                        setState(() {
                          _selectedFilter = filter;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 15),
          if (filteredEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 100),
              child: Center(
                child: Text(
                  entries.isEmpty ? t.receiveHistoryPage.empty : ModStrings.noMatchingFiles,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            )
          else
            ...filteredEntries.asMap().entries.map((mapEntry) {
              final index = mapEntry.key;
              final entry = mapEntry.value;
              // The same corners as the thumbnail, which the focus highlight and ring hug.
              const borderRadius = BorderRadius.all(Radius.circular(10));
              final historyDispatcher = context.redux(receiveHistoryProvider);
              final canViewAsText = entry.path != null && isTextOrCodeFile(entry.fileName);
              return StaggeredEntry(
                key: ValueKey('history-${entry.id}'),
                index: index,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                child: InkWell(
                  borderRadius: borderRadius,
                  splashColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  hoverColor: Colors.transparent,
                  onTap: entry.path != null || entry.isMessage
                      ? () async {
                          if (entry.isMessage) {
                            final vm = ViewProvider((ref) {
                              return ReceivePageVm(
                                status: SessionStatus.waiting,
                                sender: Device(
                                  signalingId: null,
                                  ip: '0.0.0.0',
                                  version: '1.0.0',
                                  port: 8080,
                                  https: false,
                                  fingerprint: 'fingerprint',
                                  alias: entry.senderAlias,
                                  deviceModel: 'deviceModel',
                                  deviceType: DeviceType.web,
                                  download: true,
                                  channels: const [],
                                ),
                                showSenderInfo: false,
                                files: [],
                                message: entry.fileName,
                                onAccept: () {},
                                onDecline: () {},
                                onClose: () {},
                              );
                            });

                            // ignore: unawaited_futures
                            context.push(() => ReceivePage(vm));
                            return;
                          }

                          if (canViewAsText) {
                            await TextCodeViewerDialog.open(
                              context,
                              fileName: entry.fileName,
                              filePath: entry.path!,
                            );
                            return;
                          }

                          if (path.extension(entry.fileName).toLowerCase() == '.zip') {
                            await ZipPreviewDialog.open(
                              context,
                              fileName: entry.fileName,
                              filePath: entry.path!,
                            );
                            return;
                          }

                          if (const {'.jpg', '.jpeg', '.png', '.webp', '.gif'}.contains(path.extension(entry.fileName).toLowerCase())) {
                            await ImmersiveImageViewer.open(
                              context,
                              filePath: entry.path!,
                              title: entry.fileName,
                            );
                            return;
                          }

                          if (isExecutableOrApkFile(entry.fileName)) {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: Text(ModStrings.quarantineWarningTitle),
                                content: Text(ModStrings.quarantineWarningBody(entry.fileName)),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: Text(t.general.cancel)),
                                  FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade800),
                                    onPressed: () => Navigator.of(dCtx).pop(true),
                                    child: Text(ModStrings.openAnyway),
                                  ),
                                ],
                              ),
                            );
                            if (ok != true || !context.mounted) return;
                          }

                          await _openFile(context, entry, historyDispatcher);
                        }
                      : null,
                  child: TvFocusRing(
                    shape: const RoundedRectangleBorder(borderRadius: borderRadius),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FilePathThumbnail(
                              path: entry.path,
                              fileType: entry.fileType,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          entry.fileName,
                                          style: const TextStyle(fontSize: 16),
                                          maxLines: 1,
                                          overflow: TextOverflow.fade,
                                          softWrap: false,
                                        ),
                                      ),
                                      if (isExecutableOrApkFile(entry.fileName))
                                        Container(
                                          margin: const EdgeInsetsDirectional.only(start: 6),
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.orange.withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
                                          ),
                                          child: Text(
                                            ModStrings.quarantineWarningBadge,
                                            style: const TextStyle(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                    ],
                                  ),
                                  Text(
                                    '${entry.timestampString(context)} - ${entry.fileSize.asReadableFileSize} - ${entry.senderAlias}',
                                    maxLines: 1,
                                    overflow: TextOverflow.fade,
                                    softWrap: false,
                                    style: const TextStyle(color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            PopupMenuButton<_EntryOption>(
                              onSelected: (_EntryOption item) async {
                                switch (item) {
                                  case _EntryOption.open:
                                    await _openFile(context, entry, historyDispatcher);
                                    break;
                                  case _EntryOption.showInFolder:
                                    if (entry.path != null) {
                                      await openFolder(
                                        folderPath: File(entry.path!).parent.path,
                                        fileName: path.basename(entry.path!),
                                      );
                                    }
                                    break;
                                  case _EntryOption.info:
                                    // ignore: use_build_context_synchronously
                                    await showDialog(
                                      context: context,
                                      builder: (_) => FileInfoDialog(entry: entry),
                                    );
                                    break;
                                  case _EntryOption.delete:
                                    // ignore: use_build_context_synchronously
                                    await historyDispatcher.dispatchAsync(RemoveHistoryEntryAction(entry.id));
                                    break;
                                }
                              },
                              itemBuilder: (BuildContext context) {
                                return (entry.path != null ? _optionsAll : _optionsWithoutOpen).map((e) {
                                  return PopupMenuItem<_EntryOption>(
                                    value: e,
                                    child: Text(e.label),
                                  );
                                }).toList();
                              },
                            ),
                          ],
                        ),
                        if (entry.path != null)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 56),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: ModStrings.openWith,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.open_in_new),
                                  onPressed: () async => _openFile(context, entry, historyDispatcher),
                                ),
                                IconButton(
                                  tooltip: ModStrings.forwardToDevice,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.forward_to_inbox_outlined),
                                  onPressed: () async {
                                    final f = File(entry.path!);
                                    if (!await f.exists()) return;
                                    final cross = await CrossFileConverters.convertFile(f);
                                    await context.redux(selectedSendingFilesProvider).dispatchAsync(AddFilesAction(files: [cross], converter: (x) async => x));
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.forwardedToSendTab)));
                                    }
                                  },
                                ),
                                IconButton(
                                  tooltip: ModStrings.checksumVerifyTitle,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.verified_user_outlined),
                                  onPressed: () async => ChecksumVerifyDialog.open(
                                    context,
                                    fileName: entry.fileName,
                                    filePath: entry.path!,
                                  ),
                                ),
                                if (path.extension(entry.fileName).toLowerCase() == '.zip')
                                  IconButton(
                                    tooltip: ModStrings.zipPreviewTitle,
                                    iconSize: 18,
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.folder_zip_outlined),
                                    onPressed: () async => ZipPreviewDialog.open(
                                      context,
                                      fileName: entry.fileName,
                                      filePath: entry.path!,
                                    ),
                                  ),
                                if (canViewAsText)
                                  IconButton(
                                    tooltip: ModStrings.viewTextCode,
                                    iconSize: 18,
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.code),
                                    onPressed: () async => TextCodeViewerDialog.open(
                                      context,
                                      fileName: entry.fileName,
                                      filePath: entry.path!,
                                    ),
                                  ),
                                IconButton(
                                  tooltip: t.receiveHistoryPage.entryActions.open,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.open_in_new),
                                  onPressed: () async => _openFile(context, entry, historyDispatcher),
                                ),
                                IconButton(
                                  tooltip: ModStrings.copyPath,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.copy),
                                  onPressed: () async => _copyFilePath(context, entry.path!),
                                ),
                                IconButton(
                                  tooltip: ModStrings.sha256Checksum,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.verified_user_outlined),
                                  onPressed: () async => _showSha256Dialog(context, entry),
                                ),
                                IconButton(
                                  tooltip: ModStrings.deleteFromStorage,
                                  iconSize: 18,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async => _deleteFileFromStorage(context, entry, historyDispatcher),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
