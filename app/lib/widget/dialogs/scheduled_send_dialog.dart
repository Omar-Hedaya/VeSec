import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/scheduled_send_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Full Date/Time Scheduled Send dialog with recurring Daily/Weekly support and job list.
class ScheduledSendDialog extends StatefulWidget {
  const ScheduledSendDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const ScheduledSendDialog(),
    );
  }

  @override
  State<ScheduledSendDialog> createState() => _ScheduledSendDialogState();
}

class _ScheduledSendDialogState extends State<ScheduledSendDialog> with Refena {
  String? _targetFingerprint;
  DateTime _dateTime = DateTime.now().add(const Duration(minutes: 15));
  ScheduledRepeatMode _repeat = ScheduledRepeatMode.once;
  final Set<int> _weekdays = {DateTime.now().weekday};

  static const _dayLabels = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};

  String _formatDateTime(DateTime dt) {
    final y = dt.year;
    final mo = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$y-$mo-$d $h:$mi';
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime.now().subtract(const Duration(days: 0)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    if (time == null || !mounted) return;
    setState(() {
      _dateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _runNow(ScheduledSendJob job) async {
    final target = ref.read(nearbyDevicesProvider).devices.values.where((d) => d.fingerprint == job.targetFingerprint).firstOrNull;
    if (target == null) {
      await ref.notifier(scheduledSendProvider).updateStatus(job.id, ScheduledJobStatus.waitingForDevice);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.waitingForDevice)));
      }
      return;
    }

    final files = <dynamic>[];
    for (final p in job.filePaths) {
      final f = File(p);
      if (await f.exists()) {
        files.add(await CrossFileConverters.convertFile(f));
      }
    }
    if (files.isNotEmpty) {
      await ref.notifier(sendProvider).startSession(target: target, files: files.cast(), background: false);
    }
    final next = job.nextOccurrenceAfter(DateTime.now());
    if (next != null) {
      await ref.notifier(scheduledSendProvider).updateStatus(job.id, ScheduledJobStatus.scheduled, nextRun: next);
    } else {
      await ref.notifier(scheduledSendProvider).updateStatus(job.id, ScheduledJobStatus.completed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch(favoritesProvider);
    final jobs = context.watch(scheduledSendProvider);
    final selectedFiles = context.watch(selectedSendingFilesProvider);
    final activeFp = _targetFingerprint ?? (favorites.isNotEmpty ? favorites.first.fingerprint : null);

    return AlertDialog(
      title: Text(ModStrings.scheduleSend),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (favorites.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: activeFp,
                  items: favorites.map((f) => DropdownMenuItem(value: f.fingerprint, child: Text(f.alias))).toList(),
                  onChanged: (v) => setState(() => _targetFingerprint = v),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickDateTime,
                icon: const Icon(Icons.event, size: 18),
                label: Text('${ModStrings.pickDateAndTime}: ${_formatDateTime(_dateTime)}'),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(ModStrings.repeatOnce),
                    selected: _repeat == ScheduledRepeatMode.once,
                    onSelected: (_) => setState(() => _repeat = ScheduledRepeatMode.once),
                  ),
                  ChoiceChip(
                    label: Text(ModStrings.repeatDaily),
                    selected: _repeat == ScheduledRepeatMode.daily,
                    onSelected: (_) => setState(() => _repeat = ScheduledRepeatMode.daily),
                  ),
                  ChoiceChip(
                    label: Text(ModStrings.repeatWeekly),
                    selected: _repeat == ScheduledRepeatMode.weekly,
                    onSelected: (_) => setState(() => _repeat = ScheduledRepeatMode.weekly),
                  ),
                ],
              ),
              if (_repeat == ScheduledRepeatMode.weekly) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  children: _dayLabels.entries.map((e) {
                    final selected = _weekdays.contains(e.key);
                    return FilterChip(
                      label: Text(e.value),
                      selected: selected,
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _weekdays.add(e.key);
                          } else {
                            _weekdays.remove(e.key);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const Divider(height: 24),
              Text(ModStrings.scheduledTasks, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              if (jobs.isEmpty)
                Text(ModStrings.noScheduledTasks, style: const TextStyle(color: Colors.grey))
              else
                ...jobs.map((job) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${job.targetAlias} • ${_formatDateTime(job.scheduledAt)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${job.filePaths.length} file(s) • ${job.status.name}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: ModStrings.runNow,
                          icon: const Icon(Icons.play_arrow, size: 18),
                          onPressed: () async => _runNow(job),
                        ),
                        IconButton(
                          tooltip: t.general.cancel,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async => ref.notifier(scheduledSendProvider).removeJob(job.id),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
        FilledButton(
          onPressed: activeFp == null
              ? null
              : () async {
                  final fav = favorites.firstWhere((f) => f.fingerprint == activeFp);
                  final paths = selectedFiles.map((f) => f.path).whereType<String>().toList();
                  await ref
                      .notifier(scheduledSendProvider)
                      .addJob(
                        targetFingerprint: fav.fingerprint,
                        targetAlias: fav.alias,
                        filePaths: paths,
                        scheduledAt: _dateTime,
                        repeatMode: _repeat,
                        weekdays: _weekdays.toList(),
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ModStrings.scheduledSaved(_formatDateTime(_dateTime)))),
                    );
                  }
                },
          child: Text(ModStrings.scheduleSend),
        ),
      ],
    );
  }
}
