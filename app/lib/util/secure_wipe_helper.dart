import 'dart:io';
import 'dart:typed_data';

/// Overwrites a temporary file with zero bytes in 64 KB chunks before deleting it.
class SecureWipeHelper {
  SecureWipeHelper._();

  static const _chunkSize = 64 * 1024;

  static Future<void> secureDelete(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return;
      final length = await file.length();
      if (length > 0 && length <= 256 * 1024 * 1024) {
        final raf = await file.open(mode: FileMode.writeOnly);
        final zeros = Uint8List(_chunkSize);
        var remaining = length;
        while (remaining > 0) {
          final writeLen = remaining > _chunkSize ? _chunkSize : remaining;
          await raf.writeFrom(zeros, 0, writeLen);
          remaining -= writeLen;
        }
        await raf.flush();
        await raf.close();
      }
      await file.delete();
    } catch (_) {}
  }
}
