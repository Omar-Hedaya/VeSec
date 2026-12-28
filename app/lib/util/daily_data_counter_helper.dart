import 'package:localsend_app/provider/persistence_provider.dart';

/// Tracks daily sent and received LAN bytes, resetting automatically at midnight.
class DailyDataCounterHelper {
  DailyDataCounterHelper._();

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<void> _ensureToday(PersistenceService persistence) async {
    final today = _todayKey();
    if (persistence.getDailyCounterDate() != today) {
      await persistence.setDailyCounterDate(today);
      await persistence.setDailySentBytes(0);
      await persistence.setDailyReceivedBytes(0);
    }
  }

  static Future<void> recordSent(PersistenceService persistence, int bytes) async {
    await _ensureToday(persistence);
    await persistence.setDailySentBytes(persistence.getDailySentBytes() + bytes);
  }

  static Future<void> recordReceived(PersistenceService persistence, int bytes) async {
    await _ensureToday(persistence);
    await persistence.setDailyReceivedBytes(persistence.getDailyReceivedBytes() + bytes);
  }
}
