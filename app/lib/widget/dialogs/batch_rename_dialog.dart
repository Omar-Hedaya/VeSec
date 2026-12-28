import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:path/path.dart' as p;

/// Dialog allowing users to apply a prefix + auto-numbering to outgoing transfer names
/// without modifying original files on disk.
class BatchRenameDialog extends StatefulWidget {
  final List<CrossFile> files;

  const BatchRenameDialog({required this.files, super.key});

  static Future<String?> open(BuildContext context, List<CrossFile> files) {
    return showDialog<String>(
      context: context,
      builder: (_) => BatchRenameDialog(files: files),
    );
  }

  /// Computes renamed transfer filenames preserving extensions.
  static List<String> previewNames(List<CrossFile> files, String prefix) {
    final clean = prefix.trim();
    if (clean.isEmpty) return files.map((f) => f.name).toList();
    return [
      for (var i = 0; i < files.length; i++) '$clean${(i + 1).toString().padLeft(2, '0')}${p.extension(files[i].name)}',
    ];
  }

  @override
  State<BatchRenameDialog> createState() => _BatchRenameDialogState();
}

class _BatchRenameDialogState extends State<BatchRenameDialog> {
  final _prefixController = TextEditingController(text: 'file_');

  @override
  void dispose() {
    _prefixController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final previews = BatchRenameDialog.previewNames(widget.files, _prefixController.text);
    return AlertDialog(
      title: Text(ModStrings.batchRename),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _prefixController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: ModStrings.renamePrefixHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: previews.length,
                itemBuilder: (_, i) => Text(
                  '${widget.files[i].name}  →  ${previews[i]}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_prefixController.text.trim()),
          child: Text(t.general.confirm),
        ),
      ],
    );
  }
}
