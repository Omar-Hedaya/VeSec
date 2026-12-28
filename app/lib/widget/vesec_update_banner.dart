import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:url_launcher/url_launcher.dart';

enum _UpdatePhase { idle, downloading, verifying, extracting, relaunching, error }

/// Compact dismissible update banner shown on startup when a newer VeSec release is available.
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
  _UpdatePhase _phase = _UpdatePhase.idle;
  double _progress = 0;
  bool _cancelled = false;
  String? _errorMessage;

  bool get _isBusy =>
      _phase == _UpdatePhase.downloading ||
      _phase == _UpdatePhase.verifying ||
      _phase == _UpdatePhase.extracting ||
      _phase == _UpdatePhase.relaunching;

  void _cancelDownload() {
    _cancelled = true;
    if (mounted) {
      setState(() {
        _phase = _UpdatePhase.idle;
        _progress = 0;
      });
    }
  }

  Future<void> _startUpdate() async {
    if (_isBusy) return;
    _cancelled = false;
    final assetUrl = widget.update.assetDownloadUrl;

    if (Platform.isAndroid && assetUrl != null && assetUrl.toLowerCase().endsWith('.apk')) {
      final allowed = await canRequestPackageInstallsAndroid();
      if (!mounted) return;
      if (!allowed) {
        await showDialog<void>(
          context: context,
          builder: (pCtx) => AlertDialog(
            title: Text(ModStrings.installPermissionRequired),
            content: Text(ModStrings.installPermissionDesc),
            actions: [
              TextButton(onPressed: () => Navigator.of(pCtx).pop(), child: Text(ModStrings.keepGoing)),
              FilledButton(
                onPressed: () async {
                  Navigator.of(pCtx).pop();
                  await openInstallPermissionSettingsAndroid();
                },
                child: Text(ModStrings.openSettings),
              ),
            ],
          ),
        );
        return;
      }

      setState(() {
        _phase = _UpdatePhase.downloading;
        _progress = 0;
        _errorMessage = null;
      });

      final apkPath = await UpdateCheckerHelper.downloadApk(
        assetUrl,
        onProgress: (p) {
          if (mounted && !_cancelled) {
            setState(() => _progress = p);
          }
        },
        isCancelled: () => _cancelled,
      );
      if (!mounted || _cancelled) return;
      if (apkPath == null) {
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = ModStrings.updateIncompleteDownload;
        });
        return;
      }

      final expectedHash =
          widget.update.expectedSha256 ??
          (widget.update.sha256AssetUrl != null
              ? await UpdateCheckerHelper.fetchSha256FromAsset(
                  widget.update.sha256AssetUrl!,
                  assetFileName: widget.update.assetFileName,
                )
              : null);
      if (!mounted) return;

      setState(() => _phase = _UpdatePhase.verifying);
      final valid = await UpdateCheckerHelper.verifyApkIntegrity(apkPath, expectedSha256: expectedHash);
      if (!mounted) return;
      if (!valid) {
        await UpdateCheckerHelper.cleanupDownloadedApks();
        if (!mounted) return;
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = expectedHash != null ? ModStrings.updateChecksumMismatch : ModStrings.updateIncompleteDownload;
        });
        return;
      }

      setState(() => _phase = _UpdatePhase.relaunching);
      unawaited(cancelUpdateNotification());
      final launched = await installApkAndroid(apkPath);
      if (!mounted) return;
      if (!launched) {
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = ModStrings.updateInstallFailed;
        });
      } else {
        setState(() => _phase = _UpdatePhase.idle);
      }
      return;
    }

    if (Platform.isWindows && assetUrl != null && assetUrl.toLowerCase().endsWith('.zip')) {
      setState(() {
        _phase = _UpdatePhase.downloading;
        _progress = 0;
        _errorMessage = null;
      });

      final zipPath = await UpdateCheckerHelper.downloadWindowsUpdateZip(
        assetUrl,
        onProgress: (p) {
          if (mounted && !_cancelled) {
            setState(() => _progress = p);
          }
        },
        isCancelled: () => _cancelled,
      );
      if (!mounted || _cancelled) return;
      if (zipPath == null) {
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = ModStrings.updateIncompleteDownload;
        });
        return;
      }

      final expectedHash =
          widget.update.expectedSha256 ??
          (widget.update.sha256AssetUrl != null
              ? await UpdateCheckerHelper.fetchSha256FromAsset(
                  widget.update.sha256AssetUrl!,
                  assetFileName: widget.update.assetFileName,
                )
              : null);
      if (!mounted) return;
      if (expectedHash != null && expectedHash.isNotEmpty) {
        setState(() => _phase = _UpdatePhase.verifying);
        final valid = await UpdateCheckerHelper.verifyFileSha256(zipPath, expectedHash);
        if (!mounted) return;
        if (!valid) {
          try {
            await File(zipPath).delete();
          } catch (_) {}
          setState(() {
            _phase = _UpdatePhase.error;
            _errorMessage = ModStrings.updateChecksumMismatch;
          });
          return;
        }
      }

      setState(() => _phase = _UpdatePhase.extracting);
      final launched = await UpdateCheckerHelper.launchWindowsUpdater(zipPath);
      if (!mounted) return;
      if (!launched) {
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = ModStrings.updaterLaunchFailed;
        });
        return;
      }

      setState(() => _phase = _UpdatePhase.relaunching);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      // Exit cleanly so vesec-updater.ps1 can swap binaries and relaunch.
      await SystemNavigator.pop();
      return;
    }

    await launchUrl(Uri.parse(assetUrl ?? widget.update.releaseUrl), mode: LaunchMode.externalApplication);
  }

  String _statusText() {
    return switch (_phase) {
      _UpdatePhase.downloading =>
        _progress >= 0 ? '${ModStrings.downloadingUpdate} ${(_progress * 100).toStringAsFixed(0)}%' : ModStrings.downloadingUpdate,
      _UpdatePhase.verifying => ModStrings.verifyingUpdate,
      _UpdatePhase.extracting => ModStrings.extractingUpdate,
      _UpdatePhase.relaunching => ModStrings.relaunchingApp,
      _UpdatePhase.error => _errorMessage ?? ModStrings.updateDownloadFailed,
      _UpdatePhase.idle => ModStrings.updateAvailable('v${widget.update.latestVersion}'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0A0A0A) : Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _phase == _UpdatePhase.error ? Colors.redAccent.withValues(alpha: 0.45) : const Color(0xFF00E5FF).withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  _phase == _UpdatePhase.error ? Icons.error_outline : Icons.system_update_outlined,
                  size: 18,
                  color: _phase == _UpdatePhase.error ? Colors.redAccent : const Color(0xFF00E5FF),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _statusText(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 4),
                if (_phase == _UpdatePhase.downloading)
                  TextButton(
                    onPressed: _cancelDownload,
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: Text(ModStrings.cancel),
                  )
                else if (_phase == _UpdatePhase.error)
                  FilledButton.tonal(
                    onPressed: _startUpdate,
                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: Text(ModStrings.retry),
                  )
                else
                  FilledButton.tonal(
                    onPressed: _isBusy ? null : _startUpdate,
                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: Text(ModStrings.updateNow),
                  ),
                IconButton(
                  tooltip: ModStrings.dismiss,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    if (_phase == _UpdatePhase.downloading) {
                      _cancelDownload();
                    }
                    unawaited(cancelUpdateNotification());
                    widget.onDismiss();
                  },
                ),
              ],
            ),
            if (_isBusy) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: _phase == _UpdatePhase.downloading && _progress >= 0 ? _progress : null,
                minHeight: 3,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
