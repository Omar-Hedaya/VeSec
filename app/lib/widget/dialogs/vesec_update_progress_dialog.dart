import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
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

class _VesecUpdateProgressDialogState extends State<VesecUpdateProgressDialog> with Refena {
  String _stageText = ModStrings.updateStageDownloading;
  double _progress = 0; // -1 for indeterminate
  int _receivedBytes = 0;
  int _totalBytes = 0;
  bool _cancelled = false;
  bool _paused = false;
  bool _isDownloading = false;
  String? _error;
  bool _done = false;
  String? _partPath;
  String? _metaPath;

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

  Future<void> _deleteFileQuietly(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _installOrLaunch(String packagePath, String? expectedSha) async {
    if (Platform.isAndroid) {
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

      final installResult = await installApkWithErrorAndroid(packagePath);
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

    // Windows: Save pending update flag, show clear restarting message, launch visible updater, and exit VeSec.exe
    if (mounted) {
      setState(() {
        _stageText = ModStrings.updateRestartingStage;
        _progress = -1;
      });
    }

    final running = await UpdateCheckerHelper.getRunningVersionInfo();
    final targetVer = widget.update.latestVersion;
    final targetCode = widget.update.latestVersionCode ?? 0;
    final persistence = ref.read(persistenceProvider);
    await persistence.setPendingUpdate(
      targetVersion: targetVer,
      targetVersionCode: targetCode,
      fromVersionCode: running.versionCode,
    );

    final logFile = File(UpdateCheckerHelper.getWindowsUpdateLogPath());
    DateTime? preLaunchLogModified;
    int preLaunchLogSize = 0;
    try {
      if (await logFile.exists()) {
        preLaunchLogModified = await logFile.lastModified();
        preLaunchLogSize = await logFile.length();
      }
    } catch (_) {}

    final launchResult = await UpdateCheckerHelper.launchWindowsUpdater(
      packagePath,
      expectedSha256: expectedSha,
      oldVersion: running.version,
      oldVersionCode: running.versionCode,
      targetVersion: targetVer,
      targetVersionCode: targetCode,
    );
    if (!launchResult.ok) {
      await persistence.clearPendingUpdate();
      if (mounted) {
        final detail = launchResult.error;
        setState(
          () => _error = detail != null && detail.isNotEmpty
              ? '${ModStrings.updaterLaunchFailed}\n$detail\n${logFile.path}'
              : ModStrings.updaterLaunchFailed,
        );
      }
      return;
    }

    final isInnoInstaller = packagePath.toLowerCase().endsWith('.exe');
    // For non-elevated legacy PowerShell launches, briefly verify update.log shows updater activity before closing VeSec.
    if (!isInnoInstaller && !launchResult.elevated) {
      var sawActivity = false;
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        try {
          if (await logFile.exists()) {
            final modified = await logFile.lastModified();
            final size = await logFile.length();
            final grew = size > preLaunchLogSize;
            final touched = preLaunchLogModified == null || modified.isAfter(preLaunchLogModified);
            if (grew || touched) {
              final tail = await logFile.readAsString();
              if (tail.contains('VeSec Updater started')) {
                sawActivity = true;
                break;
              }
            }
          }
        } catch (_) {}
      }
      if (!sawActivity) {
        await persistence.clearPendingUpdate();
        if (mounted) {
          setState(() => _error = '${ModStrings.updaterLaunchFailed}\nNo startup activity detected in:\n${logFile.path}');
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        _stageText = ModStrings.updateRestartingStage;
        _done = true;
      });
    }
    await Future<void>.delayed(Duration(milliseconds: isInnoInstaller ? 500 : 900));
    exit(0);
  }

  Future<void> _runUpdate() async {
    final assetUrl = widget.update.assetDownloadUrl;
    if (assetUrl == null) {
      await _openInBrowserFallback();
      if (mounted) Navigator.of(context).pop();
      return;
    }

    setState(() {
      _paused = false;
      _cancelled = false;
      _error = null;
      _isDownloading = false;
    });

    try {
      final paths = await UpdateCheckerHelper.getUpdatePaths(widget.update);
      _partPath = paths.partPath;
      _metaPath = paths.metaPath;
      await UpdateCheckerHelper.cleanupSupersededUpdates(paths.versionKey);

      String? expectedSha = widget.update.expectedSha256;
      if (expectedSha == null && widget.update.sha256AssetUrl != null) {
        expectedSha = await UpdateCheckerHelper.fetchSha256FromAsset(
          widget.update.sha256AssetUrl!,
          assetFileName: widget.update.assetFileName,
        );
      }

      // Reuse already-downloaded verified installer for this versionKey.
      final finalFile = File(paths.finalPath);
      if (await finalFile.exists() && await finalFile.length() > 0) {
        if (mounted) {
          setState(() {
            _stageText = ModStrings.updateReusingVerified;
            _progress = -1;
          });
        }
        var reusedOk = await UpdateCheckerHelper.verifyApkIntegrity(paths.finalPath);
        if (reusedOk && expectedSha != null && expectedSha.isNotEmpty) {
          reusedOk = await UpdateCheckerHelper.verifyFileSha256(paths.finalPath, expectedSha);
        }
        if (reusedOk) {
          await _installOrLaunch(paths.finalPath, expectedSha);
          return;
        }
        await _deleteFileQuietly(paths.finalPath);
      }

      // Restore saved .part progress immediately before resuming.
      final saved = await UpdateCheckerHelper.readPartialDownloadState(widget.update);
      final initialExpectedSha = (expectedSha != null && expectedSha.isNotEmpty) ? expectedSha : saved.expectedSha256;

      if (mounted) {
        setState(() {
          _stageText = ModStrings.updateStageDownloading;
          _isDownloading = true;
          _receivedBytes = saved.receivedBytes;
          _totalBytes = saved.totalBytes;
          _progress = saved.totalBytes > 0 ? (saved.receivedBytes / saved.totalBytes).clamp(0.0, 1.0) : 0;
        });
      }

      final result = await UpdateCheckerHelper.downloadUpdateResumable(
        update: widget.update,
        url: assetUrl,
        expectedSha256: initialExpectedSha,
        onProgress: (p) {
          if (mounted && !_paused) setState(() => _progress = p);
        },
        onBytesProgress: (r, t) {
          if (mounted) {
            setState(() {
              _receivedBytes = r;
              _totalBytes = t;
            });
          }
        },
        isPaused: () => _paused,
        isCancelled: () => _cancelled,
      );

      if (mounted) {
        setState(() => _isDownloading = false);
      }

      if (result.status == 'cancelled' || _cancelled) {
        await UpdateCheckerHelper.deletePartialFiles(paths.partPath, paths.metaPath);
        if (mounted) Navigator.of(context).pop();
        return;
      }

      if (result.status == 'paused' || _paused) {
        if (mounted) {
          setState(() {
            _paused = true;
            _stageText = ModStrings.updatePausedStatus;
            _receivedBytes = result.receivedBytes;
            _totalBytes = result.totalBytes;
            _progress = result.totalBytes > 0 ? (result.receivedBytes / result.totalBytes).clamp(0.0, 1.0) : _progress;
          });
        }
        return;
      }

      if (result.status != 'completed' || result.filePath == null) {
        // Keep .part on transient failure so Retry resumes seamlessly.
        if (mounted) {
          setState(() {
            _error = ModStrings.updateDownloadFailed;
            _receivedBytes = result.receivedBytes;
            _totalBytes = result.totalBytes;
          });
        }
        return;
      }

      // Stage 2: Strict SHA-256 + archive verification before promoting .part -> final.
      if (mounted) {
        setState(() {
          _stageText = ModStrings.updateStageVerifying;
          _progress = -1;
        });
      }

      if (initialExpectedSha != null && initialExpectedSha.isNotEmpty) {
        final shaOk = await UpdateCheckerHelper.verifyFileSha256(result.filePath!, initialExpectedSha);
        if (!shaOk) {
          await UpdateCheckerHelper.deletePartialFiles(paths.partPath, paths.metaPath);
          if (mounted) {
            setState(() => _error = ModStrings.updateChecksumMismatch);
          }
          return;
        }
      }

      final validArchive = await UpdateCheckerHelper.verifyApkIntegrity(result.filePath!);
      if (!validArchive) {
        await UpdateCheckerHelper.deletePartialFiles(paths.partPath, paths.metaPath);
        if (mounted) {
          setState(() => _error = ModStrings.updateIncompleteDownload);
        }
        return;
      }

      final promotedPath = await UpdateCheckerHelper.promotePartFile(
        paths.partPath,
        paths.finalPath,
        paths.metaPath,
      );
      await _installOrLaunch(promotedPath, initialExpectedSha);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _error = ModStrings.updateDownloadFailed;
        });
      }
    }
  }

  Future<void> _onCancelPressed() async {
    _cancelled = true;
    _paused = false;
    if (!_isDownloading) {
      if (_partPath != null && _metaPath != null) {
        await UpdateCheckerHelper.deletePartialFiles(_partPath!, _metaPath!);
      }
      if (mounted) Navigator.of(context).pop();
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
      canPop: hasError || _done || _paused,
      child: AlertDialog(
        title: Row(
          children: [
            Icon(
              hasError ? Icons.error_outline : (_paused ? Icons.pause_circle_outline : Icons.system_update_outlined),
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
          ] else if (_paused && !_done) ...[
            TextButton(
              onPressed: _onCancelPressed,
              child: Text(ModStrings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(ModStrings.dismiss),
            ),
            FilledButton.icon(
              onPressed: _runUpdate,
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text(ModStrings.updateResume),
            ),
          ] else if (!_done) ...[
            TextButton(
              onPressed: _onCancelPressed,
              child: Text(ModStrings.cancel),
            ),
            if (_isDownloading)
              FilledButton.tonalIcon(
                onPressed: () {
                  setState(() {
                    _paused = true;
                    _stageText = ModStrings.updatePausedStatus;
                  });
                },
                icon: const Icon(Icons.pause_rounded, size: 18),
                label: Text(ModStrings.updatePause),
              ),
          ],
        ],
      ),
    );
  }
}
