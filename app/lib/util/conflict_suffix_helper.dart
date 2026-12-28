import 'dart:io';

import 'package:path/path.dart' as p;

/// Resolves filename conflicts automatically using either:
/// - `number`: `file (2).pdf`
/// - `date`: `file_YYYY-MM-DD.pdf`
class ConflictSuffixHelper {
  ConflictSuffixHelper._();

  static Future<String> resolveUniquePath(String originalPath, {String style = 'number'}) async {
    if (!await File(originalPath).exists()) return originalPath;
    final dir = p.dirname(originalPath);
    final base = p.basenameWithoutExtension(originalPath);
    final ext = p.extension(originalPath);

    if (style == 'date') {
      final now = DateTime.now();
      final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final candidate = p.join(dir, '${base}_$dateStr$ext');
      if (!await File(candidate).exists()) return candidate;
    }

    var n = 2;
    while (true) {
      final candidate = p.join(dir, '$base ($n)$ext');
      if (!await File(candidate).exists()) return candidate;
      n++;
    }
  }
}
