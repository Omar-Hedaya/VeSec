import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/duplicate_file_scanner_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;

/// Scans the save folder for duplicate files by size + SHA-256 and offers one-tap cleanup.
class DuplicateScannerDialog extends StatefulWidget {
  final String folderPath;

  const DuplicateScannerDialog({required this.folderPath, super.key});

  static Future<void> open(BuildContext context, String folderPath) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DuplicateScannerDialog(folderPath: folderPath),
    );
  }

  @override
  State<DuplicateScannerDialog> createState() => _DuplicateScannerDialogState();
}

class _DuplicateScannerDialogState extends State<DuplicateScannerDialog> {
  late Future<List<DuplicateGroup>> _scanFuture = DuplicateFileScannerHelper.scanFolder(widget.folderPath);

  Future<void> _cleanDuplicates(List<DuplicateGroup> groups) async {
    var deleted = 0;
    for (final g in groups) {
      for (var i = 1; i < g.files.length; i++) {
        try {
          await g.files[i].delete();
          deleted++;
        } catch (_) {}
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.duplicatesCleaned(deleted))));
      setState(() {
        _scanFuture = DuplicateFileScannerHelper.scanFolder(widget.folderPath);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DuplicateGroup>>(
      future: _scanFuture,
      builder: (context, snapshot) {
        final groups = snapshot.data ?? const [];
        return AlertDialog(
          title: Text(ModStrings.duplicateScanner),
          content: SizedBox(
            width: 400,
            height: 280,
            child: snapshot.connectionState != ConnectionState.done
                ? const Center(child: CircularProgressIndicator())
                : groups.isEmpty
                ? Center(
                    child: Text(ModStrings.noDuplicatesFound, style: const TextStyle(color: Colors.grey)),
                  )
                : ListView.builder(
                    itemCount: groups.length,
                    itemBuilder: (_, i) {
                      final g = groups[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.copy_all, size: 18),
                        title: Text(p.basename(g.files.first.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${g.files.length} copies • ${g.sizeBytes.asReadableFileSize} each'),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
            if (groups.isNotEmpty)
              FilledButton(
                onPressed: () async => _cleanDuplicates(groups),
                child: Text(ModStrings.cleanDuplicates),
              ),
          ],
        );
      },
    );
  }
}
