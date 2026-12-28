import 'dart:convert';

import 'package:localsend_app/provider/persistence_provider.dart';

class DeviceBandwidthStats {
  final int sentBytes;
  final int receivedBytes;
  final int weeklyBytes;

  const DeviceBandwidthStats({
    this.sentBytes = 0,
    this.receivedBytes = 0,
    this.weeklyBytes = 0,
  });

  Map<String, dynamic> toJson() => {
    'sentBytes': sentBytes,
    'receivedBytes': receivedBytes,
    'weeklyBytes': weeklyBytes,
  };

  factory DeviceBandwidthStats.fromJson(Map<String, dynamic> json) => DeviceBandwidthStats(
    sentBytes: json['sentBytes'] as int? ?? 0,
    receivedBytes: json['receivedBytes'] as int? ?? 0,
    weeklyBytes: json['weeklyBytes'] as int? ?? 0,
  );
}

/// Tracks cumulative sent/received bytes and weekly totals per device.
class BandwidthTrackerHelper {
  BandwidthTrackerHelper._();

  static Map<String, DeviceBandwidthStats> loadAll(PersistenceService persistence) {
    final raw = persistence.getDeviceBandwidthJson();
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return {
          for (final e in decoded.entries)
            if (e.value is Map<String, dynamic>) e.key: DeviceBandwidthStats.fromJson(e.value as Map<String, dynamic>),
        };
      }
    } catch (_) {}
    return {};
  }

  static Future<void> recordTransfer({
    required PersistenceService persistence,
    required String deviceId,
    required int bytes,
    required bool isSent,
  }) async {
    final all = loadAll(persistence);
    final prev = all[deviceId] ?? const DeviceBandwidthStats();
    all[deviceId] = DeviceBandwidthStats(
      sentBytes: prev.sentBytes + (isSent ? bytes : 0),
      receivedBytes: prev.receivedBytes + (isSent ? 0 : bytes),
      weeklyBytes: prev.weeklyBytes + bytes,
    );
    await persistence.setDeviceBandwidthJson(jsonEncode({for (final e in all.entries) e.key: e.value.toJson()}));
  }
}
