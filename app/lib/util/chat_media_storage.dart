import 'dart:io';

import 'package:localsend_app/util/native/directories.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persists chat files, images, and voice notes into permanent app storage (`chat_media/`)
/// so attachments remain accessible offline even after Android clears `cache/file_picker/`.
class ChatMediaStorage {
  ChatMediaStorage._();

  static const _folderName = 'chat_media';
  static const _sortSubfolders = ['Documents', 'Images', 'Videos', 'APKs', 'Archives', 'Others'];

  /// Normalizes a filesystem path (removing duplicate slashes like `//`).
  static String normalizePath(String rawPath) {
    final normalized = p.normalize(rawPath.trim());
    // Also collapse any remaining duplicate forward slashes outside Windows UNC prefixes.
    if (Platform.isWindows) {
      return normalized;
    }
    return normalized.replaceAll(RegExp(r'/+'), '/');
  }

  /// Returns (and creates if needed) the permanent `chat_media/` directory inside app support storage.
  static Future<Directory> getMediaDirectory() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, _folderName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copies [sourcePath] into permanent `chat_media/` storage if it exists and is not already stored there.
  /// Always returns a normalized path; safely handles Arabic/UTF-8 filenames and spaces.
  static Future<String?> persistIfTemporary(String? sourcePath, {String? preferredName}) async {
    if (sourcePath == null || sourcePath.trim().isEmpty) return null;
    final normalized = normalizePath(sourcePath);
    try {
      final mediaDir = await getMediaDirectory();
      final mediaDirNorm = normalizePath(mediaDir.path);
      if (normalized.startsWith(mediaDirNorm)) {
        return normalized;
      }

      final srcFile = File(normalized);
      if (!await srcFile.exists()) {
        return normalized;
      }

      final rawName = (preferredName != null && preferredName.trim().isNotEmpty) ? p.basename(preferredName.trim()) : p.basename(normalized);
      final safeName = rawName.isEmpty ? 'attachment_${DateTime.now().millisecondsSinceEpoch}' : rawName;
      var destPath = normalizePath(p.join(mediaDir.path, safeName));
      final destFile = File(destPath);

      if (await destFile.exists()) {
        final srcLen = await srcFile.length();
        final dstLen = await destFile.length();
        if (srcLen == dstLen) {
          return destPath;
        }
        final ext = p.extension(safeName);
        final stem = p.basenameWithoutExtension(safeName);
        final uniqueName = '${stem}_${DateTime.now().millisecondsSinceEpoch}$ext';
        destPath = normalizePath(p.join(mediaDir.path, uniqueName));
      }

      await srcFile.copy(destPath);
      return destPath;
    } catch (_) {
      return normalized;
    }
  }

  /// Resolves an existing path for a chat attachment.
  /// Checks (1) normalized [storedPath], (2) permanent `chat_media/`, (3) [destinationDir] (+ sort subfolders),
  /// and (4) the default Downloads directory (+ sort subfolders).
  static Future<String?> resolveExistingPath(
    String? storedPath, {
    String? fileName,
    String? destinationDir,
  }) async {
    try {
      if (storedPath != null && storedPath.trim().isNotEmpty) {
        final normalized = normalizePath(storedPath);
        if (await File(normalized).exists()) {
          return normalized;
        }
      }

      final baseName = (fileName != null && fileName.trim().isNotEmpty)
          ? p.basename(fileName.trim())
          : (storedPath != null && storedPath.trim().isNotEmpty ? p.basename(normalizePath(storedPath)) : '');
      if (baseName.isEmpty) return null;

      // 2. Permanent chat_media directory
      try {
        final mediaDir = await getMediaDirectory();
        final candidate = normalizePath(p.join(mediaDir.path, baseName));
        if (await File(candidate).exists()) {
          return candidate;
        }
      } catch (_) {}

      // 3 & 4. Configured destination directory and default Downloads directory (+ smart sort subfolders)
      final roots = <String>[
        if (destinationDir != null && destinationDir.trim().isNotEmpty) normalizePath(destinationDir),
      ];
      try {
        final defDir = normalizePath(await getDefaultDestinationDirectory());
        if (!roots.contains(defDir)) {
          roots.add(defDir);
        }
      } catch (_) {}

      for (final root in roots) {
        final direct = normalizePath(p.join(root, baseName));
        if (await File(direct).exists()) {
          return direct;
        }
        for (final sub in _sortSubfolders) {
          final subCandidate = normalizePath(p.join(root, sub, baseName));
          if (await File(subCandidate).exists()) {
            return subCandidate;
          }
        }
      }
    } catch (_) {}
    return null;
  }
}
