import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:url_launcher/url_launcher.dart';

/// Prefix for tagged batch URL bundles sent over LocalSend's existing text endpoint.
const batchUrlsPrefix = '[LSURLS]\n';

/// Parses valid http/https URLs from a multi-line string.
List<Uri> parseBatchUrls(String raw) {
  final result = <Uri>[];
  for (final line in raw.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty) {
      result.add(uri);
    }
  }
  return result;
}

/// Dialog for pasting multiple URLs (one per line) to send as one organized bundle.
class BatchUrlDialog extends StatefulWidget {
  const BatchUrlDialog({super.key});

  static Future<String?> open(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (_) => const BatchUrlDialog(),
    );
  }

  @override
  State<BatchUrlDialog> createState() => _BatchUrlDialogState();
}

class _BatchUrlDialogState extends State<BatchUrlDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = parseBatchUrls(_controller.text);
    return AlertDialog(
      title: Text(ModStrings.batchUrlSender),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الصق عدة روابط (رابط في كل سطر) لإرسالها معاً في خطوة واحدة.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              maxLines: 6,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: ModStrings.batchUrlHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(ModStrings.urlsCount(urls.length), style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.general.cancel),
        ),
        if (urls.isNotEmpty)
          TextButton.icon(
            onPressed: () async {
              for (final u in urls) {
                await launchUrl(u, mode: LaunchMode.externalApplication);
              }
            },
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(ModStrings.openAllUrls),
          ),
        FilledButton(
          onPressed: urls.isEmpty ? null : () => Navigator.of(context).pop('$batchUrlsPrefix${urls.map((u) => u.toString()).join('\n')}'),
          child: Text(t.general.confirm),
        ),
      ],
    );
  }
}
