import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

class PaletteCommand {
  final IconData icon;
  final String label;
  final VoidCallback onRun;

  const PaletteCommand({required this.icon, required this.label, required this.onRun});
}

/// Floating Windows/Desktop Command Palette (`Ctrl+K`) for rapid navigation and actions.
class CommandPaletteDialog extends StatefulWidget {
  final List<PaletteCommand> commands;

  const CommandPaletteDialog({required this.commands, super.key});

  static Future<void> open(BuildContext context, List<PaletteCommand> commands) async {
    await showDialog<void>(
      context: context,
      builder: (_) => CommandPaletteDialog(commands: commands),
    );
  }

  @override
  State<CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends State<CommandPaletteDialog> {
  final _queryController = TextEditingController();

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _queryController.text.trim().toLowerCase();
    final filtered = widget.commands.where((c) => q.isEmpty || c.label.toLowerCase().contains(q)).toList();
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.only(top: 80, left: 24, right: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 360),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _queryController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: ModStrings.commandPaletteHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final cmd = filtered[i];
                    return ListTile(
                      dense: true,
                      leading: Icon(cmd.icon, size: 20),
                      title: Text(cmd.label),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        cmd.onRun();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
