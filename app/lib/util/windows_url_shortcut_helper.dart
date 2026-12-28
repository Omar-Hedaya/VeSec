import 'dart:io';

import 'package:path/path.dart' as p;

/// Guarded Windows helper saving a web URL as a `.url` Internet Shortcut file.
class WindowsUrlShortcutHelper {
  WindowsUrlShortcutHelper._();

  static Future<String?> saveShortcut({required String url, required String title, required String targetDir}) async {
    if (!Platform.isWindows) return null;
    try {
      final safe = title.replaceAll(RegExp(r'[^\w\- ]'), '_').trim();
      final name = safe.isEmpty ? 'link' : safe;
      final file = File(p.join(targetDir, '$name.url'));
      await file.writeAsString('[InternetShortcut]\r\nURL=$url\r\n');
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
