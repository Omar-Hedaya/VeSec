import 'package:localsend_app/model/persistence/receive_history_entry.dart';

/// Detects files with matching name and size transferred within the last 24 hours.
class DuplicateDetectionHelper {
  DuplicateDetectionHelper._();

  static const _window = Duration(hours: 24);

  static ReceiveHistoryEntry? findRecentDuplicate({
    required List<ReceiveHistoryEntry> history,
    required String fileName,
    required int fileSize,
  }) {
    final cutoff = DateTime.now().toUtc().subtract(_window);
    final lowerName = fileName.toLowerCase();
    for (final entry in history) {
      if (entry.timestamp.isBefore(cutoff)) continue;
      if (entry.fileName.toLowerCase() == lowerName && entry.fileSize == fileSize) {
        return entry;
      }
    }
    return null;
  }
}
