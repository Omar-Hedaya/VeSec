import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:url_launcher/url_launcher.dart';

class BookmarksStore {
  BookmarksStore._();

  static List<String> loadAll(PersistenceService persistence) {
    final raw = persistence.getSavedBookmarksJson();
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.whereType<String>().toList();
    } catch (_) {}
    return [];
  }

  static Future<void> add(PersistenceService persistence, String url) async {
    final clean = url.trim();
    if (clean.isEmpty) return;
    final list = [clean, ...loadAll(persistence).where((u) => u != clean)];
    await persistence.setSavedBookmarksJson(jsonEncode(list));
  }

  static Future<void> removeAt(PersistenceService persistence, int index) async {
    final list = loadAll(persistence);
    if (index >= 0 && index < list.length) {
      list.removeAt(index);
      await persistence.setSavedBookmarksJson(jsonEncode(list));
    }
  }
}

/// Offline "Saved Links" bookmarks manager dialog.
class BookmarksDialog extends StatefulWidget {
  final PersistenceService persistence;

  const BookmarksDialog({required this.persistence, super.key});

  static Future<void> open(BuildContext context, PersistenceService persistence) async {
    await showDialog<void>(
      context: context,
      builder: (_) => BookmarksDialog(persistence: persistence),
    );
  }

  @override
  State<BookmarksDialog> createState() => _BookmarksDialogState();
}

class _BookmarksDialogState extends State<BookmarksDialog> {
  late List<String> _links = BookmarksStore.loadAll(widget.persistence);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.savedLinks),
      content: SizedBox(
        width: 400,
        height: 300,
        child: _links.isEmpty
            ? Center(
                child: Text(ModStrings.noSavedLinks, style: const TextStyle(color: Colors.grey)),
              )
            : ListView.builder(
                itemCount: _links.length,
                itemBuilder: (_, i) {
                  final url = _links[i];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.bookmark_outline, size: 18),
                    title: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () async {
                      final uri = Uri.tryParse(url);
                      if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: url));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.copied)));
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 16),
                          onPressed: () async {
                            await BookmarksStore.removeAt(widget.persistence, i);
                            setState(() => _links = BookmarksStore.loadAll(widget.persistence));
                          },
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
