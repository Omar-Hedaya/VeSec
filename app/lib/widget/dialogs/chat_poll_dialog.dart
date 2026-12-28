import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Quick multiple-choice LAN Poll creator dialog returning formatted poll markdown text.
class ChatPollDialog extends StatefulWidget {
  const ChatPollDialog({super.key});

  static Future<String?> open(BuildContext context) {
    return showDialog<String>(context: context, builder: (_) => const ChatPollDialog());
  }

  @override
  State<ChatPollDialog> createState() => _ChatPollDialogState();
}

class _ChatPollDialogState extends State<ChatPollDialog> {
  final _qController = TextEditingController();
  final _o1Controller = TextEditingController();
  final _o2Controller = TextEditingController();
  final _o3Controller = TextEditingController();

  @override
  void dispose() {
    _qController.dispose();
    _o1Controller.dispose();
    _o2Controller.dispose();
    _o3Controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.createPoll),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _qController,
              decoration: InputDecoration(hintText: ModStrings.pollQuestionHint, border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _o1Controller,
              decoration: InputDecoration(hintText: '${ModStrings.pollOptionHint} 1'),
            ),
            TextField(
              controller: _o2Controller,
              decoration: InputDecoration(hintText: '${ModStrings.pollOptionHint} 2'),
            ),
            TextField(
              controller: _o3Controller,
              decoration: InputDecoration(hintText: '${ModStrings.pollOptionHint} 3'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        FilledButton(
          onPressed: () {
            final q = _qController.text.trim();
            final opts = [_o1Controller.text, _o2Controller.text, _o3Controller.text].map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
            if (q.isEmpty || opts.length < 2) return;
            final formatted = '📊 *$q*\n${opts.map((o) => '• $o').join('\n')}';
            Navigator.of(context).pop(formatted);
          },
          child: Text(t.general.confirm),
        ),
      ],
    );
  }
}
