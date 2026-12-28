import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Generates a formatted minimal PDF transfer summary report (zero extra deps).
class TransferReportHelper {
  TransferReportHelper._();

  static Future<String> exportPdfReport(List<ReceiveHistoryEntry> entries) async {
    final docs = await getApplicationDocumentsDirectory();
    final outDir = Directory(p.join(docs.path, 'LocalSend_Reports'));
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final now = DateTime.now();
    final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour}${now.minute}';
    final file = File(p.join(outDir.path, 'localsend_report_$stamp.pdf'));

    final lines = <String>[
      'LocalSend Mod - Transfer Report',
      'Generated: ${now.toIso8601String()}',
      'Total entries: ${entries.length}',
      '------------------------------------------------------------',
      for (final e in entries.take(40))
        '${e.timestamp.toIso8601String().substring(0, 16)} | ${e.fileSize.asReadableFileSize} | ${e.senderAlias} | ${e.fileName}',
    ];

    final bytes = _buildSimplePdf(lines);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static String _escapePdf(String s) {
    final ascii = s.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
    return ascii.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');
  }

  static List<int> _buildSimplePdf(List<String> lines) {
    final content = StringBuffer('BT /F1 9 Tf 36 760 Td 13 TL\n');
    for (final line in lines) {
      content.writeln('(${_escapePdf(line)}) Tj T*');
    }
    content.write('ET');
    final streamBytes = latin1.encode(content.toString());

    final objects = <String>[
      '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n',
      '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n',
      '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n',
      '4 0 obj << /Length ${streamBytes.length} >> stream\n${latin1.decode(streamBytes)}\nendstream endobj\n',
      '5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n',
    ];

    final pdf = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(pdf.length);
      pdf.write(obj);
    }
    final xrefOffset = pdf.length;
    pdf.writeln('xref');
    pdf.writeln('0 ${objects.length + 1}');
    pdf.writeln('0000000000 65535 f ');
    for (var i = 1; i < offsets.length; i++) {
      pdf.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
    }
    pdf.writeln('trailer << /Size ${objects.length + 1} /Root 1 0 R >>');
    pdf.writeln('startxref');
    pdf.writeln('$xrefOffset');
    pdf.write('%%EOF');
    return latin1.encode(pdf.toString());
  }
}
