import 'dart:io';

/// Computes folder size and checks against an optional GB quota limit.
class FolderQuotaHelper {
  FolderQuotaHelper._();

  static Future<int> getFolderSizeBytes(String folderPath) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) return 0;
    var total = 0;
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

  static Future<bool> isOverQuota(String folderPath, int quotaGb) async {
    if (quotaGb <= 0) return false;
    final bytes = await getFolderSizeBytes(folderPath);
    return bytes > quotaGb * 1024 * 1024 * 1024;
  }
}
