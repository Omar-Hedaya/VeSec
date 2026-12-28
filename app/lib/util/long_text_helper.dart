import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Automatically converts very long text/code messages (> 5000 chars) into
/// a `.txt` or `.md` attachment file so History/Chat stays responsive.
class LongTextHelper {
  LongTextHelper._();

  static const int thresholdChars = 5000;

  static bool shouldSaveAsFile(String text) => text.length > thresholdChars;

  static Future<File> saveAsTempFile(String text) async {
    final isMarkdown = text.contains('```') || text.contains('# ') || text.contains('## ');
    final ext = isMarkdown ? '.md' : '.txt';
    final tempDir = await getTemporaryDirectory();
    final name = 'message_${DateTime.now().millisecondsSinceEpoch}$ext';
    final file = File(p.join(tempDir.path, name));
    await file.writeAsString(text);
    return file;
  }
}
