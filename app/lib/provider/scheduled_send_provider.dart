import 'dart:convert';

import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

enum ScheduledRepeatMode { once, daily, weekly }

enum ScheduledJobStatus { scheduled, waitingForDevice, completed, cancelled }

class ScheduledSendJob {
  final String id;
  final String targetFingerprint;
  final String targetAlias;
  final List<String> filePaths;
  final String? messageText;
  final DateTime scheduledAt;
  final ScheduledRepeatMode repeatMode;
  final List<int> weekdays; // 1=Mon .. 7=Sun
  final ScheduledJobStatus status;

  const ScheduledSendJob({
    required this.id,
    required this.targetFingerprint,
    required this.targetAlias,
    required this.filePaths,
    required this.messageText,
    required this.scheduledAt,
    required this.repeatMode,
    required this.weekdays,
    required this.status,
  });

  ScheduledSendJob copyWith({
    DateTime? scheduledAt,
    ScheduledJobStatus? status,
  }) => ScheduledSendJob(
    id: id,
    targetFingerprint: targetFingerprint,
    targetAlias: targetAlias,
    filePaths: filePaths,
    messageText: messageText,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    repeatMode: repeatMode,
    weekdays: weekdays,
    status: status ?? this.status,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetFingerprint': targetFingerprint,
    'targetAlias': targetAlias,
    'filePaths': filePaths,
    'messageText': messageText,
    'scheduledAt': scheduledAt.toIso8601String(),
    'repeatMode': repeatMode.name,
    'weekdays': weekdays,
    'status': status.name,
  };

  factory ScheduledSendJob.fromJson(Map<String, dynamic> json) => ScheduledSendJob(
    id: json['id'] as String,
    targetFingerprint: json['targetFingerprint'] as String,
    targetAlias: json['targetAlias'] as String,
    filePaths: (json['filePaths'] as List?)?.whereType<String>().toList() ?? const [],
    messageText: json['messageText'] as String?,
    scheduledAt: DateTime.tryParse(json['scheduledAt'] as String? ?? '') ?? DateTime.now(),
    repeatMode: ScheduledRepeatMode.values.firstWhere(
      (m) => m.name == json['repeatMode'],
      orElse: () => ScheduledRepeatMode.once,
    ),
    weekdays: (json['weekdays'] as List?)?.whereType<int>().toList() ?? const [],
    status: ScheduledJobStatus.values.firstWhere(
      (s) => s.name == json['status'],
      orElse: () => ScheduledJobStatus.scheduled,
    ),
  );

  /// Computes the next occurrence after [from] for recurring schedules.
  DateTime? nextOccurrenceAfter(DateTime from) {
    if (repeatMode == ScheduledRepeatMode.once) return null;
    if (repeatMode == ScheduledRepeatMode.daily) {
      var candidate = DateTime(from.year, from.month, from.day, scheduledAt.hour, scheduledAt.minute);
      if (!candidate.isAfter(from)) candidate = candidate.add(const Duration(days: 1));
      return candidate;
    }
    if (weekdays.isEmpty) return null;
    for (var offset = 0; offset <= 7; offset++) {
      final day = from.add(Duration(days: offset));
      if (!weekdays.contains(day.weekday)) continue;
      final candidate = DateTime(day.year, day.month, day.day, scheduledAt.hour, scheduledAt.minute);
      if (candidate.isAfter(from)) return candidate;
    }
    return null;
  }
}

final scheduledSendProvider = NotifierProvider<ScheduledSendService, List<ScheduledSendJob>>((ref) {
  return ScheduledSendService(ref.read(persistenceProvider));
});

class ScheduledSendService extends PureNotifier<List<ScheduledSendJob>> {
  final PersistenceService _persistence;

  ScheduledSendService(this._persistence);

  @override
  List<ScheduledSendJob> init() {
    final raw = _persistence.getScheduledSendsJson();
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return List.unmodifiable(decoded.whereType<Map<String, dynamic>>().map(ScheduledSendJob.fromJson));
      }
    } catch (_) {}
    return const [];
  }

  Future<void> addJob({
    required String targetFingerprint,
    required String targetAlias,
    required List<String> filePaths,
    String? messageText,
    required DateTime scheduledAt,
    required ScheduledRepeatMode repeatMode,
    List<int> weekdays = const [],
  }) async {
    final job = ScheduledSendJob(
      id: _uuid.v4(),
      targetFingerprint: targetFingerprint,
      targetAlias: targetAlias,
      filePaths: filePaths,
      messageText: messageText,
      scheduledAt: scheduledAt,
      repeatMode: repeatMode,
      weekdays: weekdays,
      status: ScheduledJobStatus.scheduled,
    );
    await _save([...state, job]);
  }

  Future<void> updateStatus(String id, ScheduledJobStatus status, {DateTime? nextRun}) async {
    final updated = [
      for (final j in state)
        if (j.id == id) j.copyWith(status: status, scheduledAt: nextRun) else j,
    ];
    await _save(updated);
  }

  Future<void> removeJob(String id) async {
    await _save(state.where((j) => j.id != id).toList());
  }

  Future<void> _save(List<ScheduledSendJob> jobs) async {
    final unmod = List<ScheduledSendJob>.unmodifiable(jobs);
    await _persistence.setScheduledSendsJson(jsonEncode(unmod.map((j) => j.toJson()).toList()));
    state = unmod;
  }
}
