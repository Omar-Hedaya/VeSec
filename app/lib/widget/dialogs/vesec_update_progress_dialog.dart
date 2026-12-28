import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:url_launcher/url_launcher.dart';

/// Seamless in-app auto-updater dialog with live step-by-step progress UI
/// for both Windows (`windows-x64` ZIP + `vesec-updater.ps1`) and Android (`android-arm64` APK).
class VesecUpdateProgressDialog extends StatefulWidget {
  final UpdateCheckResult update;

  const VesecUpdateProgressDialog({required this.update, super.key});

  /// Opens the non-dismissible (while active) update progress dialog and starts the update flow.
  static Future<void> start(BuildContext context, UpdateCheckResult update) async {
    final targetUrl = update.assetDownloadUrl ?? update.releaseUrl;
    if (update.assetDownloadUrl == null || (!Platform.isAndroid && !Platform.isWindows)) {
      try {
        await launchUrl(Uri.parse(targetUrl), mode: LaunchMode.externalApplication);
      } catch (_) {}
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VesecUpdateProgressDialog(update: update),
    );
  }

  @override
  State<VesecUpdateProgressDialog> createState() => _VesecUpdateProgressDialogState();
}

class _VesecUpdateProgressDialogState extends State<VesecUpdateProgressDialog> {
  String _stageText = ModStrings.updateStageDownloading;
  double _progress = 0; // -1 for indeterminate
  int _receivedBytes = 0;
  int _totalBytes = 0;
  bool _cancelled = false;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    unawaited(_runUpdate());
  }

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _openInBrowserFallback() async {
    final url = widget.update.assetDownloadUrl ?? widget.update.releaseUrl;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _deleteTempQuietly(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _runUpdate() async {
    final assetUrl = widget.update.assetDownloadUrl;
    if (assetUrl == null) {
      await _openInBrowserFallback();
      if (mounted) Navigator.of(context).pop();
      return;
    }

    String? downloadedPath;
    try {
      // Stage 1: Download with real percentage & MB progress
      if (mounted) {
        setState(() {
          _stageText = ModStrings.updateStageDownloading;
          _progress = 0;
          _receivedBytes = 0;
          _totalBytes = 0;
          _error = null;
        });
      }

      if (Platform.isWindows) {
        downloadedPath = await UpdateCheckerHelper.downloadWindowsUpdateZip(
          assetUrl,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onBytesProgress: (r, t) {
            if (mounted) {
              setState(() {
                _receivedBytes = r;
                _totalBytes = t;
              });
            }
          },
          isCancelled: () => _cancelled,
        );
      } else {
        downloadedPath = await UpdateCheckerHelper.downloadApk(
          assetUrl,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onBytesProgress: (r, t) {
            if (mounted) {
              setState(() {
                _receivedBytes = r;
                _totalBytes = t;
              });
            }
          },
          isCancelled: () => _cancelled,
        );
      }

      if (_cancelled) {
        await _deleteTempQuietly(downloadedPath);
        if (mounted) Navigator.of(context).pop();
        return;
      }

      if (downloadedPath == null) {
        if (mounted) {
          setState(() => _error = ModStrings.updateDownloadFailed);
        }
        return;
      }

      // Stage 2: Strict SHA-256 verification when checksum is available
      if (mounted) {
        setState(() {
          _stageText = ModStrings.updateStageVerifying;
          _progress = -1;
        });
      }

      String? expectedSha = widget.update.expectedSha256;
      if (expectedSha == null && widget.update.sha256AssetUrl != null) {
        expectedSha = await UpdateCheckerHelper.fetchSha256FromAsset(
          widget.update.sha256AssetUrl!,
          assetFileName: widget.update.assetFileName,
        );
      }
      if (expectedSha != null && expectedSha.isNotEmpty) {
        final ok = await UpdateCheckerHelper.verifyFileSha256(downloadedPath, expectedSha);
        if (!ok) {
          await _deleteTempQuietly(downloadedPath);
          if (mounted) {
            setState(() => _error = ModStrings.updateChecksumMismatch);
          }
          return;
        }
      }

      if (Platform.isAndroid) {
        final validApk = await UpdateCheckerHelper.verifyApkIntegrity(downloadedPath);
        if (!validApk) {
          await _deleteTempQuietly(downloadedPath);
          if (mounted) {
            setState(() => _error = ModStrings.updateIncompleteDownload);
          }
          return;
        }

        // Stage 3: Launch Android package installer
        if (mounted) {
          setState(() {
            _stageText = ModStrings.updateStageInstalling;
            _progress = -1;
          });
        }

        final canInstall = await canRequestPackageInstallsAndroid();
        if (!canInstall) {
          await openInstallPermissionSettingsAndroid();
          if (mounted) {
            setState(() => _error = ModStrings.installPermissionDesc);
          }
          return;
        }

        final installResult = await installApkWithErrorAndroid(downloadedPath);
        if (installResult.ok) {
          if (mounted) {
            setState(() => _done = true);
            Navigator.of(context).pop();
          }
          return;
        }

        if (mounted) {
          final detail = installResult.error;
          setState(
            () => _error = detail != null && detail.isNotEmpty ? '${ModStrings.updateInstallFailed}\n$detail' : ModStrings.updateInstallFailed,
          );
        }
        return;
      }

      // Windows: Stage 3 & 4 — Verify archive integrity, launch vesec-updater.ps1 with PID, and exit VeSec.exe
      final validZip = await UpdateCheckerHelper.verifyApkIntegrity(downloadedPath);
      if (!validZip) {
        await _deleteTempQuietly(downloadedPath);
        if (mounted) {
          setState(() => _error = ModStrings.updateIncompleteDownload);
        }
        return;
      }

      if (mounted) {
        setState(() {
          _stageText = ModStrings.updateStageInstalling;
          _progress = -1;
        });
      }

      final launched = await UpdateCheckerHelper.launchWindowsUpdater(
        downloadedPath,
        expectedSha256: expectedSha,
      );
      if (!launched) {
        if (mounted) {
          setState(() => _error = ModStrings.updaterLaunchFailed);
        }
        return;
      }

      if (mounted) {
        setState(() {
          _stageText = ModStrings.updateStageRelaunching;
          _done = true;
        });
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
      exit(0);
    } catch (_) {
      await _deleteTempQuietly(downloadedPath);
      if (mounted) {
        setState(() => _error = ModStrings.updateDownloadFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasError = _error != null;
    final pct = _progress >= 0 ? '${(_progress * 100).round()}%' : '';
    final sizeText = _totalBytes > 0
        ? '${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)} MB'
        : (_receivedBytes > 0 ? '${_formatMb(_receivedBytes)} MB' : '');

    return PopScope(
      canPop: hasError || _done,
      child: AlertDialog(
        title: Row(
          children: [
            Icon(
              hasError ? Icons.error_outline : Icons.system_update_outlined,
              color: hasError ? Colors.redAccent : const Color(0xFF00E5FF),
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ModStrings.updateAvailable(widget.update.displayVersionLabel),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasError)
              Text(_error!, style: const TextStyle(color: Colors.redAccent))
            else ...[
              Text(_stageText, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              LinearProgressIndicator(value: _progress >= 0 ? _progress : null),
              if (pct.isNotEmpty || sizeText.isNotEmpty) ...[
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(sizeText, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
                      Text(pct, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
        actions: [
          if (hasError) ...[
            TextButton(
              onPressed: () async {
                await _openInBrowserFallback();
                if (context.mounted) Navigator.of(context).pop();
              },
              child: Text(ModStrings.updateOpenInBrowser),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(ModStrings.dismiss),
            ),
            FilledButton(
              onPressed: _runUpdate,
              child: Text(ModStrings.retry),
            ),
          ] else if (!_done) ...[
            TextButton(
              onPressed: () {
                _cancelled = true;
              },
              child: Text(ModStrings.cancel),
            ),
          ],
        ],
      ),
    );
  }
}
