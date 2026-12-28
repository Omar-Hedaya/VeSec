import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/provider/persistence_provider.dart';

/// Tracks auto-expiry / self-destruct timers (`1h`, `24h`, `7d`) for temporary files.
class ExpiryHelper {
  ExpiryHelper._();

  static Map<String, int> _load(PersistenceService persistence) {
    final raw = persistence.getExpiryTimersJson();
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return {
          for (final e in decoded.entries)
            if (e.value is int) e.key: e.value as int,
        };
      }
    } catch (_) {}
    return {};
  }

  static Future<void> scheduleExpiry(PersistenceService persistence, String filePath, Duration ttl) async {
    final map = _load(persistence);
    map[filePath] = DateTime.now().add(ttl).millisecondsSinceEpoch;
    await persistence.setExpiryTimersJson(jsonEncode(map));
  }

  static Future<int> purgeExpired(PersistenceService persistence) async {
    final map = _load(persistence);
    final now = DateTime.now().millisecondsSinceEpoch;
    final remaining = <String, int>{};
    var removed = 0;
    for (final entry in map.entries) {
      if (entry.value <= now) {
        try {
          final f = File(entry.key);
          if (await f.exists()) await f.delete();
        } catch (_) {}
        removed++;
      } else {
        remaining[entry.key] = entry.value;
      }
    }
    if (removed > 0) {
      await persistence.setExpiryTimersJson(jsonEncode(remaining));
    }
    return removed;
  }
}
