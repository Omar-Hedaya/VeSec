import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Adds a lightweight text watermark to a temporary copy of an image without
/// modifying the original file.
class WatermarkHelper {
  WatermarkHelper._();

  static Future<File?> applyTextWatermark(File input, String text) async {
    final label = text.trim();
    if (label.isEmpty) return null;
    try {
      final decoded = img.decodeImage(await input.readAsBytes());
      if (decoded == null) return null;
      img.drawString(
        decoded,
        label,
        font: img.arial24,
        x: 16,
        y: decoded.height > 44 ? decoded.height - 40 : 12,
        color: img.ColorRgba8(255, 255, 255, 165),
      );
      final tempDir = await getTemporaryDirectory();
      final out = File(p.join(tempDir.path, 'wm_${p.basenameWithoutExtension(input.path)}.jpg'));
      await out.writeAsBytes(img.encodeJpg(decoded, quality: 88), flush: true);
      return out;
    } catch (_) {
      return null;
    }
  }
}
