import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:url_launcher/url_launcher.dart';

/// Displays the full destination URL in a confirmation dialog before opening
/// external links (especially helpful for shortened URLs like bit.ly).
class UrlPreviewDialog {
  UrlPreviewDialog._();

  static const _shorteners = {'bit.ly', 'tinyurl.com', 't.co', 'goo.gl', 'is.gd', 'rb.gy', 'cutt.ly'};

  static bool isShortened(Uri uri) => _shorteners.contains(uri.host.toLowerCase());

  static Future<void> confirmAndOpen(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(ModStrings.urlPreviewTitle),
        content: SelectableText(uri.toString(), style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        actions: [
          TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: Text(t.general.cancel)),
          FilledButton(onPressed: () => Navigator.of(dCtx).pop(true), child: Text(ModStrings.openUrlAction)),
        ],
      ),
    );
    if (confirmed == true) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
