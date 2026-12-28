import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:url_launcher/url_launcher.dart';

/// Compact dismissible update banner shown when a VeSec release is available.
/// Tapping **Update Now** opens the matched platform asset URL (or release page fallback) in the browser.
class VesecUpdateBanner extends StatefulWidget {
  final UpdateCheckResult update;
  final VoidCallback onDismiss;

  const VesecUpdateBanner({
    required this.update,
    required this.onDismiss,
    super.key,
  });

  @override
  State<VesecUpdateBanner> createState() => _VesecUpdateBannerState();
}

class _VesecUpdateBannerState extends State<VesecUpdateBanner> {
  bool _opening = false;
  String? _errorMessage;

  Future<void> _openUpdateUrl() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _errorMessage = null;
    });

    final targetUrl = widget.update.assetDownloadUrl ?? widget.update.releaseUrl;
    try {
      unawaited(cancelUpdateNotification());
      final opened = await launchUrl(Uri.parse(targetUrl), mode: LaunchMode.externalApplication);
      if (!mounted) return;
      if (!opened) {
        setState(() => _errorMessage = ModStrings.updateDownloadFailed);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = ModStrings.updateDownloadFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = _errorMessage != null;
    final versionLabel = widget.update.latestVersion.startsWith('rolling') ? widget.update.latestVersion : 'v${widget.update.latestVersion}';

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0A0A0A) : Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasError ? Colors.redAccent.withValues(alpha: 0.45) : const Color(0xFF00E5FF).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Icon(
              hasError ? Icons.error_outline : Icons.system_update_outlined,
              size: 18,
              color: hasError ? Colors.redAccent : const Color(0xFF00E5FF),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hasError ? _errorMessage! : ModStrings.updateAvailable(versionLabel),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 4),
            FilledButton.tonal(
              onPressed: _opening ? null : _openUpdateUrl,
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(hasError ? ModStrings.retry : ModStrings.updateNow),
            ),
            IconButton(
              tooltip: ModStrings.dismiss,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                unawaited(cancelUpdateNotification());
                widget.onDismiss();
              },
            ),
          ],
        ),
      ),
    );
  }
}
