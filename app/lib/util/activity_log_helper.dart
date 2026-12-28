class ActivityEvent {
  final String title;
  final String detail;
  final DateTime timestamp;

  const ActivityEvent({required this.title, required this.detail, required this.timestamp});
}

/// Lightweight in-memory unified Activity Center feed.
class ActivityLogHelper {
  ActivityLogHelper._();

  static final List<ActivityEvent> _events = [];

  static List<ActivityEvent> get events => List.unmodifiable(_events);

  static void record(String title, [String detail = '']) {
    _events.insert(0, ActivityEvent(title: title, detail: detail, timestamp: DateTime.now()));
    if (_events.length > 80) {
      _events.removeLast();
    }
  }

  static void clear() => _events.clear();
}
