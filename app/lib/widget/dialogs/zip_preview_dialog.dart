import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;

/// Previews the contents and sizes of a local `.zip` archive and offers one-tap extraction.
class ZipPreviewDialog extends StatefulWidget {
  final String fileName;
  final String filePath;
  final VoidCallback? onOpenExternally;
  final VoidCallback? onSave;

  const ZipPreviewDialog({
    required this.fileName,
    required this.filePath,
    this.onOpenExternally,
    this.onSave,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String fileName,
    required String filePath,
    VoidCallback? onOpenExternally,
    VoidCallback? onSave,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ZipPreviewDialog(
        fileName: fileName,
        filePath: filePath,
        onOpenExternally: onOpenExternally,
        onSave: onSave,
      ),
    );
  }

  @override
  State<ZipPreviewDialog> createState() => _ZipPreviewDialogState();
}

class _ZipPreviewDialogState extends State<ZipPreviewDialog> {
  late final Future<Archive> _archiveFuture = _loadArchive();
  bool _extracting = false;

  Future<Archive> _loadArchive() async {
    final bytes = await File(widget.filePath).readAsBytes();
    return ZipDecoder().decodeBytes(bytes);
  }

  Future<void> _extractHere(Archive archive) async {
    setState(() => _extracting = true);
    try {
      final parentDir = p.dirname(widget.filePath);
      final targetDir = Directory(p.join(parentDir, p.basenameWithoutExtension(widget.filePath)));
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      for (final file in archive) {
        final safeName = p.normalize(file.name).replaceAll(RegExp(r'^[./\\]+'), '');
        if (safeName.isEmpty || safeName.contains('..')) continue;
        final outPath = p.join(targetDir.path, safeName);
        if (file.isFile) {
          final outFile = File(outPath);
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(file.content as List<int>);
        } else {
          await Directory(outPath).create(recursive: true);
        }
      }
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.extractedTo(targetDir.path))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.extractFailed(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _extracting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Archive>(
      future: _archiveFuture,
      builder: (context, snapshot) {
        final archive = snapshot.data;
        final entries = archive?.files.where((f) => f.isFile).toList() ?? const [];
        return AlertDialog(
          title: Text('${ModStrings.zipPreviewTitle}: ${widget.fileName}', maxLines: 1, overflow: TextOverflow.ellipsis),
          content: SizedBox(
            width: double.maxFinite,
            height: 320,
            child: snapshot.connectionState != ConnectionState.done
                ? const Center(child: CircularProgressIndicator())
                : snapshot.hasError || archive == null
                ? Center(child: Text(ModStrings.couldNotReadFile))
                : ListView.builder(
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.insert_drive_file_outlined, size: 18),
                        title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Text(entry.size.asReadableFileSize, style: Theme.of(context).textTheme.bodySmall),
                      );
                    },
                  ),
          ),
          actions: [
            if (widget.onOpenExternally != null)
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenExternally!();
                },
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(ModStrings.openExternally),
              ),
            if (widget.onSave != null)
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onSave!();
                },
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(ModStrings.chatDownloadMedia),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.general.close),
            ),
            if (archive != null)
              FilledButton.icon(
                onPressed: _extracting ? null : () async => _extractHere(archive),
                icon: _extracting
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.unarchive_outlined, size: 18),
                label: Text(ModStrings.extractHere),
              ),
          ],
        );
      },
    );
  }
}
