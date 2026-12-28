import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Quick Shared Checklist creator dialog returning formatted checklist text for Chat.
class ChatChecklistDialog extends StatefulWidget {
  const ChatChecklistDialog({super.key});

  static Future<String?> open(BuildContext context) {
    return showDialog<String>(context: context, builder: (_) => const ChatChecklistDialog());
  }

  @override
  State<ChatChecklistDialog> createState() => _ChatChecklistDialogState();
}

class _ChatChecklistDialogState extends State<ChatChecklistDialog> {
  final _titleController = TextEditingController();
  final _itemsController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _itemsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.createChecklist),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              decoration: InputDecoration(hintText: ModStrings.checklistTitleHint, border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _itemsController,
              maxLines: 4,
              decoration: InputDecoration(hintText: ModStrings.batchUrlHint, border: const OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        FilledButton(
          onPressed: () {
            final title = _titleController.text.trim();
            final items = _itemsController.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
            if (items.isEmpty) return;
            final header = title.isNotEmpty ? '☑️ *$title*\n' : '';
            final body = items.map((it) => '☐ $it').join('\n');
            Navigator.of(context).pop('$header$body');
          },
          child: Text(t.general.confirm),
        ),
      ],
    );
  }
}
