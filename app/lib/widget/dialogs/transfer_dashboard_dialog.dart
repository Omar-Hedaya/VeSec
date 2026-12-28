import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';

/// Global Transfer Dashboard showing lifetime totals, largest file, and top category.
class TransferDashboardDialog extends StatelessWidget {
  final List<ReceiveHistoryEntry> history;

  const TransferDashboardDialog({required this.history, super.key});

  static Future<void> open(BuildContext context, List<ReceiveHistoryEntry> history) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TransferDashboardDialog(history: history),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalBytes = history.fold<int>(0, (sum, e) => sum + e.fileSize);
    final largestBytes = history.isEmpty ? 0 : history.map((e) => e.fileSize).reduce((a, b) => a > b ? a : b);
    final catCounts = <String, int>{};
    for (final e in history) {
      final cat = getFileSortSubfolder(e.fileName);
      catCounts[cat] = (catCounts[cat] ?? 0) + 1;
    }
    String topCategory = '—';
    var topCount = 0;
    for (final entry in catCounts.entries) {
      if (entry.value > topCount) {
        topCount = entry.value;
        topCategory = entry.key;
      }
    }

    return AlertDialog(
      title: Text(ModStrings.transferDashboard),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: Text(ModStrings.totalFiles),
            trailing: Text('${history.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.data_usage),
            title: Text(ModStrings.totalData),
            trailing: Text(totalBytes.asReadableFileSize, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.trending_up),
            title: Text(ModStrings.largestFile),
            trailing: Text(largestBytes.asReadableFileSize, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.category_outlined),
            title: Text(ModStrings.topCategoryLabel),
            trailing: Text(topCategory, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
