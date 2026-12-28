import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Computes and clears temporary/cache directories safely without touching received files.
class CacheCleanerHelper {
  CacheCleanerHelper._();

  static Future<int> calculateTempCacheBytes() async {
    try {
      final tempDir = await getTemporaryDirectory();
      return _dirSizeBytes(tempDir);
    } catch (_) {
      return 0;
    }
  }

  static Future<int> clearTempCache() async {
    try {
      final tempDir = await getTemporaryDirectory();
      if (!await tempDir.exists()) return 0;
      var freed = 0;
      await for (final entity in tempDir.list(followLinks: false)) {
        try {
          if (entity is File) {
            final len = await entity.length();
            await entity.delete();
            freed += len;
          } else if (entity is Directory) {
            final len = await _dirSizeBytes(entity);
            await entity.delete(recursive: true);
            freed += len;
          }
        } catch (_) {}
      }
      return freed;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> _dirSizeBytes(Directory dir) async {
    var total = 0;
    if (!await dir.exists()) return 0;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            total += await entity.length();
          } catch (_) {}
        }
      }
    } catch (_) {}
    return total;
  }
}
