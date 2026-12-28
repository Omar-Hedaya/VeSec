import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/widget/dialogs/batch_rename_dialog.dart';
import 'package:localsend_app/widget/dialogs/batch_url_dialog.dart';
import 'package:localsend_app/widget/dialogs/bookmarks_dialog.dart';
import 'package:localsend_app/widget/dialogs/device_groups_dialog.dart';
import 'package:localsend_app/widget/dialogs/favorites_qr_dialog.dart';
import 'package:localsend_app/widget/dialogs/hotspot_qr_dialog.dart';
import 'package:localsend_app/widget/dialogs/quick_connect_dialog.dart';
import 'package:localsend_app/widget/dialogs/scheduled_send_dialog.dart';
import 'package:localsend_app/widget/dialogs/scratchpad_dialog.dart';
import 'package:localsend_app/widget/dialogs/vcard_share_dialog.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;
import 'package:refena_flutter/refena_flutter.dart';

/// Compact LocalSend Mod quick-action bar mounted inside the Send tab:
/// - Batch URL Sender, Quick Connect, Batch Rename, Schedule Send, Hotspot QR, Scratchpad,
///   Camera Snap, vCard Share, Saved Links, Favorites QR
/// - Pinned Quick Files (up to 4)
/// - Device Groups manager
/// - Pre-send file count / total size / estimated ETA summary
class SendTabModBar extends StatefulWidget {
  const SendTabModBar({super.key});

  @override
  State<SendTabModBar> createState() => _SendTabModBarState();
}

class _SendTabModBarState extends State<SendTabModBar> with Refena {
  String _formatEta(int bytes, int bps) {
    if (bps <= 0 || bytes <= 0) return '1s';
    final secs = (bytes / bps).ceil();
    if (secs < 60) return '${secs}s';
    final mins = secs ~/ 60;
    final rem = secs % 60;
    return '${mins}m ${rem}s';
  }

  Future<void> _openBatchUrls() async {
    final bundle = await BatchUrlDialog.open(context);
    if (bundle == null || !mounted) return;
    ref.redux(selectedSendingFilesProvider).dispatch(AddMessageAction(message: bundle));
  }

  Future<void> _openScratchpad() async {
    final file = await ScratchpadDialog.open(context);
    if (file == null || !mounted) return;
    final cross = await CrossFileConverters.convertFile(file);
    ref.redux(selectedSendingFilesProvider).dispatch(AddFilesAction(files: [cross], converter: (x) async => x));
  }

  Future<void> _snapCameraPhoto() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 90);
      if (photo == null || !mounted) return;
      final cross = await CrossFileConverters.convertFile(File(photo.path));
      ref.redux(selectedSendingFilesProvider).dispatch(AddFilesAction(files: [cross], converter: (x) async => x));
    } catch (_) {}
  }

  Future<void> _shareVcard() async {
    final file = await VcardShareDialog.open(context);
    if (file == null || !mounted) return;
    final cross = await CrossFileConverters.convertFile(file);
    ref.redux(selectedSendingFilesProvider).dispatch(AddFilesAction(files: [cross], converter: (x) async => x));
  }

  Future<void> _pinNewFile() async {
    final persistence = ref.read(persistenceProvider);
    final result = await FilePicker.pickFiles();
    if (result == null || result.files.isEmpty) return;
    final filePath = result.files.first.path;
    if (filePath == null) return;
    final current = List<String>.from(persistence.getPinnedQuickFiles());
    if (!current.contains(filePath)) {
      current.add(filePath);
      await persistence.setPinnedQuickFiles(current);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final persistence = ref.read(persistenceProvider);
    final favorites = context.watch(favoritesProvider);
    final selectedFiles = context.watch(selectedSendingFilesProvider);
    final pinned = persistence.getPinnedQuickFiles();
    final totalBytes = selectedFiles.fold<int>(0, (sum, f) => sum + f.size);
    final etaStr = _formatEta(totalBytes, persistence.getRecentAvgSpeedBps());

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (Platform.isAndroid || Platform.isIOS)
                ActionChip(
                  avatar: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: Text(ModStrings.directCameraSnap),
                  onPressed: _snapCameraPhoto,
                ),
              ActionChip(
                avatar: const Icon(Icons.wifi_tethering, size: 16),
                label: Text(ModStrings.createLocalNetwork),
                onPressed: () async => HotspotQrDialog.open(context, persistence),
              ),
              ActionChip(
                avatar: const Icon(Icons.edit_note, size: 16),
                label: Text(ModStrings.scratchpadTitle),
                onPressed: _openScratchpad,
              ),
              ActionChip(
                avatar: const Icon(Icons.contact_page_outlined, size: 16),
                label: Text(ModStrings.shareVcard),
                onPressed: _shareVcard,
              ),
              ActionChip(
                avatar: const Icon(Icons.bookmarks_outlined, size: 16),
                label: Text(ModStrings.savedLinks),
                onPressed: () async => BookmarksDialog.open(context, persistence),
              ),
              ActionChip(
                avatar: const Icon(Icons.qr_code_2, size: 16),
                label: Text(ModStrings.favoritesQrTitle),
                onPressed: () async => FavoritesQrDialog.open(context, favorites),
              ),
              ActionChip(
                avatar: const Icon(Icons.link, size: 16),
                label: Text(ModStrings.batchUrlSender),
                onPressed: _openBatchUrls,
              ),
              ActionChip(
                avatar: const Icon(Icons.lan_outlined, size: 16),
                label: Text(ModStrings.quickConnect),
                onPressed: () async {
                  await QuickConnectDialog.open(context, persistence);
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.schedule_send_outlined, size: 16),
                label: Text(ModStrings.scheduleSend),
                onPressed: () async => ScheduledSendDialog.open(context),
              ),
              if (selectedFiles.length > 1)
                ActionChip(
                  avatar: const Icon(Icons.drive_file_rename_outline, size: 16),
                  label: Text(ModStrings.batchRename),
                  onPressed: () async {
                    final prefix = await BatchRenameDialog.open(context, selectedFiles);
                    if (prefix != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.renameApplied)));
                    }
                  },
                ),
              ActionChip(
                avatar: const Icon(Icons.group_outlined, size: 16),
                label: Text(ModStrings.deviceGroups),
                onPressed: () async {
                  await DeviceGroupsDialog.open(context, persistence: persistence, favorites: favorites);
                },
              ),
              if (pinned.length < 4)
                ActionChip(
                  avatar: const Icon(Icons.push_pin_outlined, size: 16),
                  label: Text(ModStrings.pinFile),
                  onPressed: _pinNewFile,
                ),
            ],
          ),
          if (pinned.isNotEmpty) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: pinned.map((filePath) {
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: InputChip(
                      avatar: const Icon(Icons.push_pin, size: 14),
                      label: Text(p.basename(filePath), maxLines: 1, overflow: TextOverflow.ellipsis),
                      onPressed: () async {
                        final f = File(filePath);
                        if (await f.exists()) {
                          final cross = await CrossFileConverters.convertFile(f);
                          ref.redux(selectedSendingFilesProvider).dispatch(AddFilesAction(files: [cross], converter: (x) async => x));
                        }
                      },
                      onDeleted: () async {
                        final updated = List<String>.from(pinned)..remove(filePath);
                        await persistence.setPinnedQuickFiles(updated);
                        if (mounted) setState(() {});
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          if (selectedFiles.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              ModStrings.preSendSummary(selectedFiles.length, totalBytes.asReadableFileSize, etaStr),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
          ],
        ],
      ),
    );
  }
}
