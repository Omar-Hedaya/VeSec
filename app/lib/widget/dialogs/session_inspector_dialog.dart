import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Displays active incoming and outgoing transfer sessions with peer details.
class SessionInspectorDialog extends StatelessWidget {
  const SessionInspectorDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const SessionInspectorDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final incoming = context.watch(serverProvider)?.session;
    final outgoingMap = context.watch(sendProvider);
    final hasAny = incoming != null || outgoingMap.isNotEmpty;

    return AlertDialog(
      title: Text(ModStrings.sessionInspector),
      content: SizedBox(
        width: 420,
        child: !hasAny
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(ModStrings.noActiveSessions, style: const TextStyle(color: Colors.grey)),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (incoming != null)
                      ListTile(
                        leading: const Icon(Icons.download, color: Colors.green),
                        title: Text(incoming.senderAlias),
                        subtitle: Text('${incoming.sender.ip}:${incoming.sender.port} • ${incoming.status.name}'),
                      ),
                    ...outgoingMap.values.map(
                      (s) => ListTile(
                        leading: const Icon(Icons.upload, color: Colors.blue),
                        title: Text(s.target.alias),
                        subtitle: Text('${s.target.ip}:${s.target.port} • ${s.status.name}'),
                      ),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
