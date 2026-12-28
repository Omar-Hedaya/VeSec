import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/util/cache_cleaner_helper.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';

/// Visual storage breakdown analyzer dialog summarizing received categories + temp cache.
class StorageBreakdownDialog extends StatelessWidget {
  final List<ReceiveHistoryEntry> history;

  const StorageBreakdownDialog({required this.history, super.key});

  static Future<void> open(BuildContext context, List<ReceiveHistoryEntry> history) async {
    await showDialog<void>(
      context: context,
      builder: (_) => StorageBreakdownDialog(history: history),
    );
  }

  @override
  Widget build(BuildContext context) {
    final buckets = <String, int>{};
    for (final e in history) {
      final cat = getFileSortSubfolder(e.fileName);
      buckets[cat] = (buckets[cat] ?? 0) + e.fileSize;
    }
    final total = buckets.values.fold<int>(0, (a, b) => a + b);

    return AlertDialog(
      title: Text(ModStrings.storageBreakdown),
      content: SizedBox(
        width: 380,
        child: FutureBuilder<int>(
          future: CacheCleanerHelper.calculateTempCacheBytes(),
          builder: (_, snap) {
            final cacheBytes = snap.data ?? 0;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...buckets.entries.map((entry) {
                    final ratio = total <= 0 ? 0.0 : (entry.value / total).clamp(0.0, 1.0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(entry.key),
                              Text(entry.value.asReadableFileSize, style: const TextStyle(color: Colors.grey)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(value: ratio, minHeight: 6, borderRadius: BorderRadius.circular(4)),
                        ],
                      ),
                    );
                  }),
                  const Divider(),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cleaning_services_outlined, size: 18),
                    title: Text('Temp Cache'),
                    trailing: Text(cacheBytes.asReadableFileSize),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
