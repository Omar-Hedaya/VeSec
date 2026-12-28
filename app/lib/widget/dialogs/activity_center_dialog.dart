import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/activity_log_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Unified Activity Center dialog showing recent background events.
class ActivityCenterDialog extends StatefulWidget {
  const ActivityCenterDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(context: context, builder: (_) => const ActivityCenterDialog());
  }

  @override
  State<ActivityCenterDialog> createState() => _ActivityCenterDialogState();
}

class _ActivityCenterDialogState extends State<ActivityCenterDialog> {
  @override
  Widget build(BuildContext context) {
    final events = ActivityLogHelper.events;
    return AlertDialog(
      title: Text(ModStrings.activityCenter),
      content: SizedBox(
        width: 400,
        height: 300,
        child: events.isEmpty
            ? Center(
                child: Text(ModStrings.noActivityYet, style: const TextStyle(color: Colors.grey)),
              )
            : ListView.builder(
                itemCount: events.length,
                itemBuilder: (_, i) {
                  final ev = events[i];
                  final ts = '${ev.timestamp.hour.toString().padLeft(2, '0')}:${ev.timestamp.minute.toString().padLeft(2, '0')}';
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.notifications_none, size: 18),
                    title: Text(ev.title),
                    subtitle: ev.detail.isEmpty ? null : Text(ev.detail, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(ts, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  );
                },
              ),
      ),
      actions: [
        if (events.isNotEmpty)
          TextButton(
            onPressed: () {
              ActivityLogHelper.clear();
              setState(() {});
            },
            child: Text(t.general.delete),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
