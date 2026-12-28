import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:url_launcher/url_launcher.dart';

/// Compact dismissible update banner shown when a VeSec release is available.
/// Displays the new version identifier, a **View Details** changelog dialog,
/// and an **Update Now** button opening the matched asset URL in the browser.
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

  Future<void> _showDetailsDialog() async {
    final versionLabel = widget.update.displayVersionLabel;
    final notes = widget.update.releaseNotes.trim();
    final targetUrl = widget.update.assetDownloadUrl ?? widget.update.releaseUrl;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.system_update_outlined, size: 20, color: Color(0xFF00E5FF)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ModStrings.updateAvailable(versionLabel),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(dialogCtx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320, maxWidth: 440),
          child: SingleChildScrollView(
            child: SelectableText(
              notes.isNotEmpty ? notes : ModStrings.noReleaseNotes,
              style: Theme.of(dialogCtx).textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(ModStrings.dismiss),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              unawaited(cancelUpdateNotification());
              try {
                await launchUrl(Uri.parse(targetUrl), mode: LaunchMode.externalApplication);
              } catch (_) {
                if (mounted) {
                  setState(() => _errorMessage = ModStrings.updateDownloadFailed);
                }
              }
            },
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(ModStrings.updateNow),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = _errorMessage != null;
    final versionLabel = widget.update.displayVersionLabel;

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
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
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: _showDetailsDialog,
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: Text(ModStrings.viewDetails),
                ),
                FilledButton.tonal(
                  onPressed: _opening ? null : _openUpdateUrl,
                  style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: Text(hasError ? ModStrings.retry : ModStrings.updateNow),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
