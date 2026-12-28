import 'dart:io';

/// Measures lightweight TCP connect latency to a discovered LAN device.
class LanPingHelper {
  LanPingHelper._();

  static final Map<String, int> _cache = {};

  static int? getCachedMs(String ip, int port) => _cache['$ip:$port'];

  static Future<int?> ping(String ip, int port) async {
    final key = '$ip:$port';
    final sw = Stopwatch()..start();
    try {
      final socket = await Socket.connect(ip, port, timeout: const Duration(milliseconds: 1200));
      sw.stop();
      socket.destroy();
      final ms = sw.elapsedMilliseconds;
      _cache[key] = ms;
      return ms;
    } catch (_) {
      return null;
    }
  }
}
