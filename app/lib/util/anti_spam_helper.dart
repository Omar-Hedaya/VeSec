/// Tracks consecutive rejected incoming requests from unknown peers and
/// applies a temporary 10-minute cooldown after 3 rejections.
class AntiSpamHelper {
  AntiSpamHelper._();

  static const int maxRejections = 3;
  static const Duration cooldown = Duration(minutes: 10);

  static final Map<String, int> _rejectCounts = {};
  static final Map<String, DateTime> _blockedUntil = {};

  static bool isBlocked(String peerKey) {
    final until = _blockedUntil[peerKey];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _blockedUntil.remove(peerKey);
      _rejectCounts.remove(peerKey);
      return false;
    }
    return true;
  }

  static void recordRejection(String peerKey) {
    final count = (_rejectCounts[peerKey] ?? 0) + 1;
    _rejectCounts[peerKey] = count;
    if (count >= maxRejections) {
      _blockedUntil[peerKey] = DateTime.now().add(cooldown);
    }
  }

  static void resetPeer(String peerKey) {
    _rejectCounts.remove(peerKey);
    _blockedUntil.remove(peerKey);
  }
}
