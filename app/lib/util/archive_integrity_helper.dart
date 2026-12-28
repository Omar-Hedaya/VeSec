import 'dart:io';

import 'package:archive/archive.dart';

class ArchiveCheckResult {
  final bool valid;
  final int fileCount;
  final int uncompressedBytes;

  const ArchiveCheckResult({required this.valid, required this.fileCount, required this.uncompressedBytes});
}

/// Performs a quick integrity check on a `.zip` file before extraction.
class ArchiveIntegrityHelper {
  ArchiveIntegrityHelper._();

  static Future<ArchiveCheckResult> verifyZip(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      var count = 0;
      var total = 0;
      for (final f in archive) {
        if (f.isFile) {
          count++;
          total += f.size;
        }
      }
      return ArchiveCheckResult(valid: true, fileCount: count, uncompressedBytes: total);
    } catch (_) {
      return const ArchiveCheckResult(valid: false, fileCount: 0, uncompressedBytes: 0);
    }
  }
}
