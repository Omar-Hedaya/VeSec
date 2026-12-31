import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/http_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/rust/api/model.dart';
import 'package:localsend_isolates/util/rust.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

enum ScheduledRepeatMode { once, daily, weekly }

enum ScheduledJobStatus { scheduled, sending, waitingForDevice, completed, failed, cancelled }

class ScheduledSendJob {
  final String id;
  final String targetFingerprint;
  final String targetAlias;
  final String? targetIp;
  final int? targetPort;
  final List<String> filePaths;
  final String? messageText;
  final DateTime scheduledAt;
  final ScheduledRepeatMode repeatMode;
  final List<int> weekdays; // 1=Mon .. 7=Sun
  final ScheduledJobStatus status;
  final String? lastError;

  const ScheduledSendJob({
    required this.id,
    required this.targetFingerprint,
    required this.targetAlias,
    this.targetIp,
    this.targetPort,
    required this.filePaths,
    required this.messageText,
    required this.scheduledAt,
    required this.repeatMode,
    required this.weekdays,
    required this.status,
    this.lastError,
  });

  ScheduledSendJob copyWith({
    DateTime? scheduledAt,
    ScheduledJobStatus? status,
    String? lastError,
    bool clearError = false,
  }) => ScheduledSendJob(
    id: id,
    targetFingerprint: targetFingerprint,
    targetAlias: targetAlias,
    targetIp: targetIp,
    targetPort: targetPort,
    filePaths: filePaths,
    messageText: messageText,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    repeatMode: repeatMode,
    weekdays: weekdays,
    status: status ?? this.status,
    lastError: clearError ? null : (lastError ?? this.lastError),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetFingerprint': targetFingerprint,
    'targetAlias': targetAlias,
    'targetIp': targetIp,
    'targetPort': targetPort,
    'filePaths': filePaths,
    'messageText': messageText,
    'scheduledAt': scheduledAt.toIso8601String(),
    'repeatMode': repeatMode.name,
    'weekdays': weekdays,
    'status': status.name,
    'lastError': lastError,
  };

  factory ScheduledSendJob.fromJson(Map<String, dynamic> json) => ScheduledSendJob(
    id: json['id'] as String,
    targetFingerprint: json['targetFingerprint'] as String,
    targetAlias: json['targetAlias'] as String,
    targetIp: json['targetIp'] as String?,
    targetPort: (json['targetPort'] as num?)?.toInt(),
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
    lastError: json['lastError'] as String?,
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
  Timer? _timer;
  Ref? _ref;
  final Set<String> _executingIds = {};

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

  /// Starts the persistent periodic scheduler (runs immediately to catch up on missed jobs).
  void startScheduler(Ref ref) {
    _ref = ref;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      // ignore: discarded_futures
      checkDueJobs();
    });
    // Catch up immediately on startup / resume for jobs whose scheduled time has passed.
    // ignore: discarded_futures
    checkDueJobs();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  Future<void> addJob({
    required String targetFingerprint,
    required String targetAlias,
    String? targetIp,
    int? targetPort,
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
      targetIp: targetIp,
      targetPort: targetPort,
      filePaths: filePaths,
      messageText: messageText,
      scheduledAt: scheduledAt,
      repeatMode: repeatMode,
      weekdays: weekdays,
      status: ScheduledJobStatus.scheduled,
    );
    await _save([...state, job]);
    if (!scheduledAt.isAfter(DateTime.now())) {
      unawaited(checkDueJobs());
    }
  }

  Future<void> updateStatus(
    String id,
    ScheduledJobStatus status, {
    DateTime? nextRun,
    String? lastError,
    bool clearError = false,
  }) async {
    final updated = [
      for (final j in state)
        if (j.id == id) j.copyWith(status: status, scheduledAt: nextRun, lastError: lastError, clearError: clearError) else j,
    ];
    await _save(updated);
  }

  Future<void> removeJob(String id) async {
    _executingIds.remove(id);
    await _save(state.where((j) => j.id != id).toList());
  }

  Future<void> checkDueJobs() async {
    final ref = _ref;
    if (ref == null) return;
    final now = DateTime.now();
    final due = state.where((j) {
      if (_executingIds.contains(j.id)) return false;
      final eligible = j.status == ScheduledJobStatus.scheduled || j.status == ScheduledJobStatus.waitingForDevice;
      return eligible && !j.scheduledAt.isAfter(now);
    }).toList();
    for (final job in due) {
      await _executeJob(ref, job);
    }
  }

  /// Manually executes a scheduled job immediately ("تجربة الآن" / Send Now).
  /// Returns a user-facing status message describing the outcome.
  Future<String> executeJobNow(Ref ref, String jobId) async {
    _ref = ref;
    final job = state.where((j) => j.id == jobId).firstOrNull;
    if (job == null) return 'لم يتم العثور على المهمة المجدولة';
    if (_executingIds.contains(jobId)) return 'جارٍ إرسال المهمة بالفعل...';
    return _executeJob(ref, job);
  }

  Future<Device?> _resolveTarget(Ref ref, ScheduledSendJob job) async {
    final nearby = ref.read(nearbyDevicesProvider).devices.values;
    final byFingerprint = nearby.where((d) => d.fingerprint == job.targetFingerprint).firstOrNull;
    if (byFingerprint != null) return byFingerprint;

    if (job.targetIp != null && job.targetIp!.isNotEmpty) {
      final byIp = nearby.where((d) => d.ip == job.targetIp).firstOrNull;
      if (byIp != null) return byIp;
    }

    String? probeIp = job.targetIp;
    int? probePort = job.targetPort;
    final fav = ref.read(favoritesProvider).where((f) => f.fingerprint == job.targetFingerprint).firstOrNull;
    if (fav != null) {
      probeIp = (probeIp != null && probeIp.isNotEmpty) ? probeIp : fav.ip;
      probePort ??= fav.port;
    }

    if (probeIp != null && probeIp.isNotEmpty && probePort != null && probePort > 0) {
      final https = ref.read(settingsProvider).https;
      final payload = ref.read(deviceFullInfoProvider).toRegisterDto();
      try {
        final response = await ref
            .read(httpProvider)
            .discovery
            .register(
              protocol: https ? ProtocolType.https : ProtocolType.http,
              ip: probeIp,
              port: probePort,
              payload: payload,
            );
        return response.toDevice(probeIp, probePort, https);
      } catch (_) {}
    }

    return null;
  }

  Future<String> _executeJob(Ref ref, ScheduledSendJob job) async {
    _executingIds.add(job.id);
    try {
      await updateStatus(job.id, ScheduledJobStatus.sending, clearError: true);

      final crossFiles = <CrossFile>[];
      final missing = <String>[];
      for (final filePath in job.filePaths) {
        final f = File(filePath);
        if (await f.exists()) {
          crossFiles.add(await CrossFileConverters.convertFile(f));
        } else {
          missing.add(filePath);
        }
      }

      if (crossFiles.isEmpty) {
        final reason = missing.isNotEmpty ? 'الملفات المجدولة لم تعد موجودة على الجهاز' : 'لا توجد ملفات مرفقة بهذه المهمة';
        await updateStatus(job.id, ScheduledJobStatus.failed, lastError: reason);
        return reason;
      }

      final target = await _resolveTarget(ref, job);
      if (target == null) {
        final reason = ModStrings.waitingForDevice;
        await updateStatus(job.id, ScheduledJobStatus.waitingForDevice, lastError: reason);
        return reason;
      }

      await ref.notifier(sendProvider).startSession(target: target, files: crossFiles, background: true);

      final next = job.nextOccurrenceAfter(DateTime.now());
      if (next != null) {
        await updateStatus(job.id, ScheduledJobStatus.scheduled, nextRun: next, clearError: true);
      } else {
        await updateStatus(job.id, ScheduledJobStatus.completed, clearError: true);
      }
      return 'تم بدء الإرسال إلى ${target.alias}';
    } catch (e) {
      final reason = 'فشل الإرسال: $e';
      await updateStatus(job.id, ScheduledJobStatus.failed, lastError: reason);
      return reason;
    } finally {
      _executingIds.remove(job.id);
    }
  }

  Future<void> _save(List<ScheduledSendJob> jobs) async {
    final unmod = List<ScheduledSendJob>.unmodifiable(jobs);
    await _persistence.setScheduledSendsJson(jsonEncode(unmod.map((j) => j.toJson()).toList()));
    state = unmod;
  }
}
