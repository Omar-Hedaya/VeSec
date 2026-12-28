import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Compresses image files on-the-fly according to the selected preset
/// without modifying the original file.
class ImageCompressionHelper {
  ImageCompressionHelper._();

  static const _compressibleExtensions = {'.jpg', '.jpeg', '.png', '.webp'};

  static bool isCompressible(String fileName) {
    return _compressibleExtensions.contains(p.extension(fileName).toLowerCase());
  }

  /// Returns the compressed temporary [File] path, or `null` if unchanged/skipped.
  static Future<File?> compressIfNeeded(File input, String preset) async {
    if (preset == 'original' || !isCompressible(input.path)) {
      return null;
    }
    try {
      final bytes = await input.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;

      final isCompact = preset == 'compact';
      final quality = isCompact ? 62 : 80;
      img.Image processed = decoded;
      if (isCompact && decoded.width > 1600) {
        processed = img.copyResize(decoded, width: 1600);
      }

      final jpgBytes = img.encodeJpg(processed, quality: quality);
      if (jpgBytes.length >= bytes.length) {
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final outName = '${p.basenameWithoutExtension(input.path)}_$preset.jpg';
      final outFile = File(p.join(tempDir.path, outName));
      await outFile.writeAsBytes(jpgBytes, flush: true);
      return outFile;
    } catch (_) {
      return null;
    }
  }
}
