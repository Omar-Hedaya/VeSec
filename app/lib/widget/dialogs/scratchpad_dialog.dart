import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Quick in-app Scratchpad dialog to write/paste notes or code and immediately
/// convert them into a `.txt` or `.md` file ready to send.
class ScratchpadDialog extends StatefulWidget {
  const ScratchpadDialog({super.key});

  static Future<File?> open(BuildContext context) {
    return showDialog<File>(
      context: context,
      builder: (_) => const ScratchpadDialog(),
    );
  }

  @override
  State<ScratchpadDialog> createState() => _ScratchpadDialogState();
}

class _ScratchpadDialogState extends State<ScratchpadDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveAndReturn(String ext) async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, 'note_${DateTime.now().millisecondsSinceEpoch}$ext'));
    await file.writeAsString(text);
    if (mounted) Navigator.of(context).pop(file);
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(ModStrings.scratchpadTitle),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _controller,
          maxLines: 8,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: ModStrings.scratchpadHint,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        TextButton(
          onPressed: hasText ? () async => _saveAndReturn('.md') : null,
          child: Text(ModStrings.sendAsMd),
        ),
        FilledButton(
          onPressed: hasText ? () async => _saveAndReturn('.txt') : null,
          child: Text(ModStrings.sendAsTxt),
        ),
      ],
    );
  }
}
