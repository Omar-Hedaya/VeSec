import 'dart:io';

import 'package:path/path.dart' as p;

/// Checks whether the target save folder exists and is writable.
class TargetFolderCheckHelper {
  TargetFolderCheckHelper._();

  static Future<bool> isWritable(String folderPath) async {
    try {
      final dir = Directory(folderPath);
      if (!await dir.exists()) return false;
      final probe = File(p.join(folderPath, '.ls_write_probe_${DateTime.now().millisecondsSinceEpoch}'));
      await probe.writeAsString('ok');
      await probe.delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}
