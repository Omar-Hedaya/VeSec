import 'dart:io';

import 'package:crypto/crypto.dart';

class DuplicateGroup {
  final String hash;
  final int sizeBytes;
  final List<File> files;

  const DuplicateGroup({required this.hash, required this.sizeBytes, required this.files});
}

/// Scans a folder for duplicate files matching by byte size and SHA-256 hash.
class DuplicateFileScannerHelper {
  DuplicateFileScannerHelper._();

  static Future<List<DuplicateGroup>> scanFolder(String folderPath) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) return const [];

    final bySize = <int, List<File>>{};
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        try {
          final size = await entity.length();
          if (size <= 0 || size > 200 * 1024 * 1024) continue;
          bySize.putIfAbsent(size, () => []).add(entity);
        } catch (_) {}
      }
    } catch (_) {}

    final groups = <DuplicateGroup>[];
    for (final entry in bySize.entries) {
      if (entry.value.length < 2) continue;
      final byHash = <String, List<File>>{};
      for (final file in entry.value) {
        try {
          final digest = await sha256.bind(file.openRead()).first;
          byHash.putIfAbsent(digest.toString(), () => []).add(file);
        } catch (_) {}
      }
      for (final hEntry in byHash.entries) {
        if (hEntry.value.length >= 2) {
          groups.add(DuplicateGroup(hash: hEntry.key, sizeBytes: entry.key, files: hEntry.value));
        }
      }
    }
    return groups;
  }
}
