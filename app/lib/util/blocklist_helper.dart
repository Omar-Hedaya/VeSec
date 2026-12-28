import 'package:path/path.dart' as p;

/// Checks whether a filename matches any configured ignore/blocklist pattern
/// (e.g., `.tmp`, `.part`, `Thumbs.db`, `.DS_Store`).
class BlocklistHelper {
  BlocklistHelper._();

  static bool isBlocked(String filePathOrName, List<String> patterns) {
    final base = p.basename(filePathOrName).toLowerCase();
    final ext = p.extension(base).toLowerCase();
    for (final raw in patterns) {
      final pat = raw.trim().toLowerCase();
      if (pat.isEmpty) continue;
      if (pat.startsWith('.') && ext == pat) return true;
      if (base == pat) return true;
      if (pat.startsWith('*') && base.endsWith(pat.substring(1))) return true;
    }
    return false;
  }
}
