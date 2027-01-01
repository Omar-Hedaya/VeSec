import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

class QuickConnectResult {
  final String ip;
  final int port;

  const QuickConnectResult({required this.ip, required this.port});
}

/// Fast manual IP:Port connect dialog with saved recent connections.
class QuickConnectDialog extends StatefulWidget {
  final PersistenceService persistence;

  const QuickConnectDialog({required this.persistence, super.key});

  static Future<QuickConnectResult?> open(BuildContext context, PersistenceService persistence) {
    return showDialog<QuickConnectResult>(
      context: context,
      builder: (_) => QuickConnectDialog(persistence: persistence),
    );
  }

  static QuickConnectResult? parseEndpoint(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.contains(RegExp(r'\s'))) return null;
    final parts = trimmed.split(':');
    if (parts.length > 2) return null;
    final ip = parts[0].trim();
    if (ip.isEmpty) return null;
    final port = parts.length == 2 ? int.tryParse(parts[1].trim()) : 53317;
    if (port == null || port <= 0 || port > 65535) return null;
    return QuickConnectResult(ip: ip, port: port);
  }

  @override
  State<QuickConnectDialog> createState() => _QuickConnectDialogState();
}

class _QuickConnectDialogState extends State<QuickConnectDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit(String raw) async {
    final parsed = QuickConnectDialog.parseEndpoint(raw);
    if (parsed == null) {
      setState(() => _error = ModStrings.invalidEndpoint);
      return;
    }
    await widget.persistence.addRecentEndpoint('${parsed.ip}:${parsed.port}');
    if (mounted) Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final recents = widget.persistence.getRecentEndpoints();
    final helperStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      height: 1.4,
    );
    return AlertDialog(
      title: Text(ModStrings.quickConnect),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'للإرسال المباشر لجهاز غير ظاهر في الأجهزة القريبة (أو عبر شبكة أخرى / VPN). افتح تبويب «استلام» على الجهاز الآخر لمعرفة عنوان الـ IP الخاص به.',
              textDirection: TextDirection.rtl,
              style: helperStyle,
            ),
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _controller,
                autofocus: true,
                textDirection: TextDirection.ltr,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: _submit,
                decoration: InputDecoration(
                  hintText: ModStrings.quickConnectHint,
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            if (recents.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(ModStrings.recentConnections, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: recents.map((ep) {
                  return ActionChip(
                    label: Text(ep, textDirection: TextDirection.ltr),
                    onPressed: () async => _submit(ep),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        FilledButton(onPressed: () async => _submit(_controller.text), child: Text(t.general.confirm)),
      ],
    );
  }
}
