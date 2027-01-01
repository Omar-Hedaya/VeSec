import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/scheduled_send_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Full Date/Time Scheduled Send dialog with recurring Daily/Weekly support,
/// clear Arabic statuses, target IP/Port persistence, and immediate "تجربة الآن" button.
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

class _ScheduledTargetOption {
  final String fingerprint;
  final String alias;
  final String? ip;
  final int? port;
  final bool isOnline;

  const _ScheduledTargetOption({
    required this.fingerprint,
    required this.alias,
    this.ip,
    this.port,
    this.isOnline = false,
  });
}

class _ScheduledSendDialogState extends State<ScheduledSendDialog> with Refena {
  String? _targetFingerprint;
  DateTime _dateTime = DateTime.now().add(const Duration(minutes: 5));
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

  String _statusLabel(ScheduledJobStatus status) {
    return switch (status) {
      ScheduledJobStatus.scheduled => 'مجدول',
      ScheduledJobStatus.sending => 'جارٍ الإرسال...',
      ScheduledJobStatus.waitingForDevice => 'بانتظار الجهاز',
      ScheduledJobStatus.completed => 'تم الإرسال',
      ScheduledJobStatus.failed => 'فشل',
      ScheduledJobStatus.cancelled => 'ملغي',
    };
  }

  Color _statusColor(ScheduledJobStatus status) {
    return switch (status) {
      ScheduledJobStatus.scheduled => const Color(0xFF00E5FF),
      ScheduledJobStatus.sending => Colors.amber,
      ScheduledJobStatus.waitingForDevice => Colors.orangeAccent,
      ScheduledJobStatus.completed => Colors.greenAccent,
      ScheduledJobStatus.failed => Colors.redAccent,
      ScheduledJobStatus.cancelled => Colors.grey,
    };
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final initial = _dateTime.isBefore(now) ? now.add(const Duration(minutes: 5)) : _dateTime;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(() {
      _dateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _runNow(ScheduledSendJob job) async {
    final msg = await ref.notifier(scheduledSendProvider).executeJobNow(ref, job.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  List<_ScheduledTargetOption> _buildTargets() {
    final favorites = context.watch(favoritesProvider);
    final nearby = context.watch(nearbyDevicesProvider).devices.values;
    final map = <String, _ScheduledTargetOption>{};
    for (final d in nearby) {
      map[d.fingerprint] = _ScheduledTargetOption(
        fingerprint: d.fingerprint,
        alias: d.alias,
        ip: d.ip,
        port: d.port,
        isOnline: true,
      );
    }
    for (final f in favorites) {
      map.putIfAbsent(
        f.fingerprint,
        () => _ScheduledTargetOption(
          fingerprint: f.fingerprint,
          alias: f.alias,
          ip: f.ip,
          port: f.port,
          isOnline: false,
        ),
      );
    }
    return map.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final targets = _buildTargets();
    final jobs = context.watch(scheduledSendProvider);
    final selectedFiles = context.watch(selectedSendingFilesProvider);
    final activeFp = targets.any((t) => t.fingerprint == _targetFingerprint)
        ? _targetFingerprint
        : (targets.isNotEmpty ? targets.first.fingerprint : null);

    return AlertDialog(
      title: Text(ModStrings.scheduleSend),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'جدول ملفاً ليُرسل تلقائياً إلى جهاز محدد في الوقت الذي تختاره.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              if (targets.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                  ),
                  child: const Text(
                    'لا توجد أجهزة متاحة حالياً. تأكد من ظهور الجهاز أو إضافته إلى المفضلة أولاً.',
                    style: TextStyle(fontSize: 12, color: Colors.amber),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: activeFp,
                  isExpanded: true,
                  items: targets
                      .map(
                        (t) => DropdownMenuItem(
                          value: t.fingerprint,
                          child: Text(
                            t.isOnline ? '${t.alias} (متصل)' : '${t.alias} (مفضلة)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _targetFingerprint = v),
                ),
              const SizedBox(height: 8),
              Text(
                selectedFiles.isEmpty
                    ? 'تنبيه: لم تحدد أي ملفات بعد — اختر ملفاً من تبويب إرسال قبل الجدولة.'
                    : 'الملفات المحددة للجدولة: ${selectedFiles.length}',
                style: TextStyle(
                  fontSize: 12,
                  color: selectedFiles.isEmpty ? Colors.amber : Colors.grey,
                ),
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
                  final color = _statusColor(job.status);
                  final statusText = _statusLabel(job.status);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                      color: color.withValues(alpha: 0.06),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${job.targetAlias} • ${_formatDateTime(job.scheduledAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                statusText,
                                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${job.filePaths.length} ملف(ات)${job.targetIp != null ? ' • ${job.targetIp}:${job.targetPort ?? 53317}' : ''}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        if (job.lastError != null && job.lastError!.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            job.lastError!,
                            style: TextStyle(fontSize: 11, color: color),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              onPressed: job.status == ScheduledJobStatus.sending ? null : () async => _runNow(job),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 16),
                              label: const Text('تجربة الآن'),
                            ),
                            TextButton.icon(
                              onPressed: () async => ref.notifier(scheduledSendProvider).removeJob(job.id),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: Colors.redAccent,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: const Icon(Icons.delete_outline, size: 16),
                              label: Text(t.general.cancel),
                            ),
                          ],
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
                  final paths = selectedFiles.map((f) => f.path).whereType<String>().toList();
                  if (paths.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('اختر ملفاً واحداً على الأقل قبل جدولة الإرسال')),
                    );
                    return;
                  }
                  final target = targets.firstWhere((t) => t.fingerprint == activeFp);
                  await ref
                      .notifier(scheduledSendProvider)
                      .addJob(
                        targetFingerprint: target.fingerprint,
                        targetAlias: target.alias,
                        targetIp: target.ip,
                        targetPort: target.port,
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
