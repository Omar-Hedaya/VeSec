import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes a JSON backup of receive history and chat threads to Documents/LocalSend_Backup.
class AutoBackupHelper {
  AutoBackupHelper._();

  static const _oneDayMs = 24 * 60 * 60 * 1000;

  static Future<String?> backupNow(PersistenceService persistence) async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final backupDir = Directory(p.join(docs.path, 'LocalSend_Backup'));
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      final now = DateTime.now();
      final dateStamp = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final file = File(p.join(backupDir.path, 'localsend_backup_$dateStamp.json'));
      final payload = {
        'backupDate': now.toIso8601String(),
        'history': persistence.getReceiveHistory().map((e) => e.toJson()).toList(),
        'chatThreads': persistence.getChatThreadsJson() ?? '{}',
      };
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
      await persistence.setLastAutoBackupMs(now.millisecondsSinceEpoch);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<void> maybeRunDailyBackup(PersistenceService persistence) async {
    if (!persistence.isAutoBackupEnabled()) return;
    final lastMs = persistence.getLastAutoBackupMs();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - lastMs >= _oneDayMs) {
      await backupNow(persistence);
    }
  }
}
