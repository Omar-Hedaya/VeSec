import 'dart:io';

import 'package:path/path.dart' as p;

/// Parses `.gitignore` rules (plus common heavy build folders) for coding project transfers.
class GitignoreHelper {
  GitignoreHelper._();

  static const _defaultIgnoredDirs = {'.git', 'node_modules', 'build', '.dart_tool', 'target', '__pycache__'};

  static Future<List<String>> loadRules(String rootDir) async {
    final file = File(p.join(rootDir, '.gitignore'));
    if (!await file.exists()) return const [];
    try {
      final lines = await file.readAsLines();
      return lines.map((l) => l.trim()).where((l) => l.isNotEmpty && !l.startsWith('#')).toList();
    } catch (_) {
      return const [];
    }
  }

  static bool shouldIgnore(String relativePath, List<String> rules) {
    final normalized = relativePath.replaceAll('\\', '/');
    final segments = normalized.split('/');
    for (final seg in segments) {
      if (_defaultIgnoredDirs.contains(seg)) return true;
    }
    final base = p.basename(normalized);
    for (final rule in rules) {
      final clean = rule.endsWith('/') ? rule.substring(0, rule.length - 1) : rule;
      if (clean.startsWith('*.') && base.endsWith(clean.substring(1))) return true;
      if (segments.contains(clean) || base == clean) return true;
    }
    return false;
  }
}
