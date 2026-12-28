import 'dart:io';

import 'package:path/path.dart' as p;

/// Finds the newest image in standard Android/Windows Screenshots directories.
class ScreenshotHelper {
  ScreenshotHelper._();

  static const _imgExts = {'.png', '.jpg', '.jpeg', '.webp'};

  static Future<File?> findLastScreenshot() async {
    final candidates = <String>[
      if (Platform.isAndroid) ...[
        '/storage/emulated/0/Pictures/Screenshots',
        '/storage/emulated/0/DCIM/Screenshots',
      ],
      if (Platform.isWindows) ...[
        if (Platform.environment['USERPROFILE'] != null) p.join(Platform.environment['USERPROFILE']!, 'Pictures', 'Screenshots'),
        if (Platform.environment['USERPROFILE'] != null) p.join(Platform.environment['USERPROFILE']!, 'OneDrive', 'Pictures', 'Screenshots'),
      ],
    ];

    File? newest;
    DateTime? newestTime;
    for (final dirPath in candidates) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) continue;
      try {
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is! File) continue;
          if (!_imgExts.contains(p.extension(entity.path).toLowerCase())) continue;
          final stat = await entity.stat();
          if (newestTime == null || stat.modified.isAfter(newestTime)) {
            newestTime = stat.modified;
            newest = entity;
          }
        }
      } catch (_) {}
    }
    return newest;
  }
}
