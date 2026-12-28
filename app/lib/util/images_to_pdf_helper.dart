import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Pure-Dart multi-image-to-PDF bundler (zero extra dependencies).
/// Encodes each image as JPEG (`DCTDecode`) and writes one ordered PDF page per image.
class ImagesToPdfHelper {
  ImagesToPdfHelper._();

  static Future<File?> mergeImagesToPdf(List<File> imageFiles) async {
    if (imageFiles.isEmpty) return null;
    try {
      final pages = <({int width, int height, Uint8List jpg})>[];
      for (final file in imageFiles) {
        if (!await file.exists()) continue;
        final raw = await file.readAsBytes();
        final decoded = img.decodeImage(raw);
        if (decoded == null) continue;
        final jpg = Uint8List.fromList(img.encodeJpg(decoded, quality: 85));
        pages.add((width: decoded.width, height: decoded.height, jpg: jpg));
      }
      if (pages.isEmpty) return null;

      final pdfBytes = _buildPdfFromJpegs(pages);
      final tempDir = await getTemporaryDirectory();
      final out = File(p.join(tempDir.path, 'merged_${DateTime.now().millisecondsSinceEpoch}.pdf'));
      await out.writeAsBytes(pdfBytes, flush: true);
      return out;
    } catch (_) {
      return null;
    }
  }

  static Uint8List _buildPdfFromJpegs(List<({int width, int height, Uint8List jpg})> pages) {
    final builder = BytesBuilder();
    final offsets = <int>[0];

    void writeStr(String s) => builder.add(latin1.encode(s));
    void startObj(int id) {
      offsets.add(builder.length);
      writeStr('$id 0 obj\n');
    }

    writeStr('%PDF-1.4\n');
    // 1: Catalog, 2: Pages
    final pageIds = <int>[];
    for (var i = 0; i < pages.length; i++) {
      pageIds.add(3 + i * 3);
    }

    startObj(1);
    writeStr('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    startObj(2);
    writeStr('<< /Type /Pages /Kids [${pageIds.map((id) => '$id 0 R').join(' ')}] /Count ${pages.length} >>\nendobj\n');

    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      final pageId = 3 + i * 3;
      final imgId = pageId + 1;
      final contentId = pageId + 2;

      final pw = 595.0;
      final ph = page.width > 0 ? (pw * page.height / page.width) : 842.0;
      final contentCmd = 'q ${pw.toStringAsFixed(2)} 0 0 ${ph.toStringAsFixed(2)} 0 0 cm /Im0 Do Q';
      final contentBytes = latin1.encode(contentCmd);

      startObj(pageId);
      writeStr(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pw.toStringAsFixed(2)} ${ph.toStringAsFixed(2)}] '
        '/Resources << /XObject << /Im0 $imgId 0 R >> >> /Contents $contentId 0 R >>\nendobj\n',
      );

      startObj(imgId);
      writeStr(
        '<< /Type /XObject /Subtype /Image /Width ${page.width} /Height ${page.height} '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${page.jpg.length} >>\nstream\n',
      );
      builder.add(page.jpg);
      writeStr('\nendstream\nendobj\n');

      startObj(contentId);
      writeStr('<< /Length ${contentBytes.length} >>\nstream\n');
      builder.add(contentBytes);
      writeStr('\nendstream\nendobj\n');
    }

    final xrefOffset = builder.length;
    writeStr('xref\n0 ${offsets.length}\n0000000000 65535 f \n');
    for (var i = 1; i < offsets.length; i++) {
      writeStr('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeStr('trailer << /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF');
    return builder.toBytes();
  }
}
