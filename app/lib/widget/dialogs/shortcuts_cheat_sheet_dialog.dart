import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Sleek overlay listing all supported keyboard shortcuts (`Ctrl+K`, `Ctrl+V`, `Ctrl+F`, `Ctrl+1..4`, `Ctrl+/`).
class ShortcutsCheatSheetDialog extends StatelessWidget {
  const ShortcutsCheatSheetDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(context: context, builder: (_) => const ShortcutsCheatSheetDialog());
  }

  @override
  Widget build(BuildContext context) {
    const shortcuts = [
      ('Ctrl + K', 'Command palette'),
      ('Ctrl + 1', 'Receive tab'),
      ('Ctrl + 2', 'Send tab'),
      ('Ctrl + 3', 'Chat tab'),
      ('Ctrl + 4', 'Settings tab'),
      ('Ctrl + F', 'Open history / search'),
      ('Ctrl + V', 'Paste clipboard to Send'),
      ('Ctrl + /', 'Keyboard shortcuts cheat sheet'),
    ];

    return AlertDialog(
      title: Text(ModStrings.shortcutsCheatSheet),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: shortcuts
              .map(
                (s) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          s.$2,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                        ),
                        child: Text(s.$1, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
