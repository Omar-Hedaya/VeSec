import 'dart:io';

/// Lightweight polling helper that detects newly added files in a designated watch folder.
class WatchFolderHelper {
  final String folderPath;
  final Set<String> _knownPaths = {};

  WatchFolderHelper(this.folderPath);

  /// Captures the initial baseline of files so existing files aren't re-sent on startup.
  Future<void> seedExisting() async {
    _knownPaths.clear();
    final dir = Directory(folderPath);
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) _knownPaths.add(entity.path);
    }
  }

  /// Returns newly added files since the last poll.
  Future<List<File>> pollNewFiles() async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) return const [];
    final added = <File>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && !_knownPaths.contains(entity.path)) {
        _knownPaths.add(entity.path);
        added.add(entity);
      }
    }
    return added;
  }
}
