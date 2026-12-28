import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

/// Auto-extracts incoming `.zip` files into a matching subfolder and optionally
/// removes the archive afterward.
class AutoExtractZipHelper {
  AutoExtractZipHelper._();

  static Future<String?> extractIfZip(String filePath, {required bool deleteZipAfter}) async {
    if (p.extension(filePath).toLowerCase() != '.zip') return null;
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      final targetDir = Directory(p.join(p.dirname(filePath), p.basenameWithoutExtension(filePath)));
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      for (final entry in archive) {
        final safeName = p.normalize(entry.name).replaceAll(RegExp(r'^[./\\]+'), '');
        if (safeName.isEmpty || safeName.contains('..')) continue;
        final outPath = p.join(targetDir.path, safeName);
        if (entry.isFile) {
          final outFile = File(outPath);
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(entry.content as List<int>);
        } else {
          await Directory(outPath).create(recursive: true);
        }
      }
      if (deleteZipAfter) {
        await file.delete();
      }
      return targetDir.path;
    } catch (_) {
      return null;
    }
  }
}
