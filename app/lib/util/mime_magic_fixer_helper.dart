import 'dart:io';

/// Inspects magic bytes of extensionless or `.bin` files and suggests the real extension.
class MimeMagicFixerHelper {
  MimeMagicFixerHelper._();

  static Future<String?> detectExtension(String filePath) async {
    try {
      final raf = await File(filePath).open();
      final header = await raf.read(12);
      await raf.close();
      if (header.length < 4) return null;

      if (header[0] == 0xFF && header[1] == 0xD8 && header[2] == 0xFF) return '.jpg';
      if (header[0] == 0x89 && header[1] == 0x50 && header[2] == 0x4E && header[3] == 0x47) return '.png';
      if (header[0] == 0x25 && header[1] == 0x50 && header[2] == 0x44 && header[3] == 0x46) return '.pdf';
      if (header[0] == 0x50 && header[1] == 0x4B && header[2] == 0x03 && header[3] == 0x04) return '.zip';
      if (header[0] == 0x47 && header[1] == 0x49 && header[2] == 0x46 && header[3] == 0x38) return '.gif';
      if (header.length >= 12 &&
          header[0] == 0x52 &&
          header[1] == 0x49 &&
          header[2] == 0x46 &&
          header[3] == 0x46 &&
          header[8] == 0x57 &&
          header[9] == 0x45 &&
          header[10] == 0x42 &&
          header[11] == 0x50) {
        return '.webp';
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
