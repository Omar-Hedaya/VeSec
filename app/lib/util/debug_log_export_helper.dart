import 'dart:io';

import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Exports diagnostic information into a timestamped `.log` file.
class DebugLogExportHelper {
  DebugLogExportHelper._();

  static Future<String> exportLogs(PersistenceService persistence) async {
    final docs = await getApplicationDocumentsDirectory();
    final outDir = Directory(p.join(docs.path, 'LocalSend_Logs'));
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final now = DateTime.now();
    final file = File(p.join(outDir.path, 'localsend_debug_${now.millisecondsSinceEpoch}.log'));

    final interfaces = await NetworkInterface.list(includeLoopback: false).catchError((_) => <NetworkInterface>[]);
    final buf = StringBuffer()
      ..writeln('LocalSend Mod Diagnostic Log')
      ..writeln('Timestamp: ${now.toIso8601String()}')
      ..writeln('OS: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
      ..writeln('Profile: ${persistence.getActiveProfile()}')
      ..writeln('Force IPv4: ${persistence.isForceIpv4()}')
      ..writeln('Sort Subfolders: ${persistence.isSortFilesByType()}')
      ..writeln('Auto-Extract ZIP: ${persistence.isAutoExtractIncomingZip()}')
      ..writeln('Anti-Spam Cooldown: ${persistence.isAntiSpamCooldownEnabled()}')
      ..writeln('Respect .gitignore: ${persistence.isRespectGitignore()}')
      ..writeln('Interfaces:');
    for (final iface in interfaces) {
      buf.writeln('  - ${iface.name}: ${iface.addresses.map((a) => a.address).join(', ')}');
    }
    await file.writeAsString(buf.toString());
    return file.path;
  }
}
