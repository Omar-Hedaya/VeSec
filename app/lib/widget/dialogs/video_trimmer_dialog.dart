import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Result returned from [VideoTrimmerDialog] (either a real trimmed clip or safe fallback).
class VideoTrimResult {
  final List<File> files;
  final bool wasTrimmed;
  final String message;

  const VideoTrimResult({
    required this.files,
    required this.wasTrimmed,
    required this.message,
  });
}

enum _VideoQualityPreset { original, balanced, small }

/// Phase 1 Video Range Trimmer UI.
/// Uses `ffmpeg` (lossless `-c copy`) when available on desktop PATH; otherwise safely
/// falls back to queuing the original video + a `.trim.json` metadata sidecar inside
/// `getTemporaryDirectory()` (compatible with `ClearCacheAction`).
class VideoTrimmerDialog extends StatefulWidget {
  final File? initialVideoFile;

  const VideoTrimmerDialog({super.key, this.initialVideoFile});

  static Future<VideoTrimResult?> open(BuildContext context, {File? initialVideoFile}) async {
    return showDialog<VideoTrimResult>(
      context: context,
      builder: (_) => VideoTrimmerDialog(initialVideoFile: initialVideoFile),
    );
  }

  @override
  State<VideoTrimmerDialog> createState() => _VideoTrimmerDialogState();
}

class _VideoTrimmerDialogState extends State<VideoTrimmerDialog> {
  File? _videoFile;
  int _fileSize = 0;
  bool _ffmpegAvailable = false;
  bool _checkingFfmpeg = true;
  bool _processing = false;

  double _maxSeconds = 60;
  RangeValues _range = const RangeValues(0, 30);
  _VideoQualityPreset _qualityPreset = _VideoQualityPreset.original;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialVideoFile;
    if (initial != null) {
      _videoFile = initial;
      unawaited(_loadFileSize(initial));
    }
    unawaited(_detectFfmpeg());
  }

  Future<void> _loadFileSize(File file) async {
    try {
      final size = await file.exists() ? await file.length() : 0;
      if (mounted) {
        setState(() => _fileSize = size);
      }
    } catch (_) {}
  }

  Future<void> _detectFfmpeg() async {
    var available = false;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        final cmd = Platform.isWindows ? 'where' : 'which';
        final res = await Process.run(cmd, ['ffmpeg']);
        available = res.exitCode == 0 && res.stdout.toString().trim().isNotEmpty;
      } catch (_) {
        available = false;
      }
    }
    if (mounted) {
      setState(() {
        _ffmpegAvailable = available;
        _checkingFfmpeg = false;
      });
    }
  }

  Future<void> _pickVideo() async {
    try {
      final res = await FilePicker.pickFiles(type: FileType.video);
      if (res == null || res.files.isEmpty) return;
      final path = res.files.first.path;
      if (path == null || path.isEmpty) return;
      final file = File(path);
      final size = await file.exists() ? await file.length() : 0;
      if (mounted) {
        setState(() {
          _videoFile = file;
          _fileSize = size;
          _range = RangeValues(0, (_maxSeconds / 2).clamp(1, _maxSeconds));
        });
      }
    } catch (_) {}
  }

  String _fmtSec(double s) {
    final total = s.round();
    final mins = total ~/ 60;
    final secs = total % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<File> _writeTrimMetadataFile(File source) async {
    final tempDir = await getTemporaryDirectory();
    final stem = p.basenameWithoutExtension(source.path);
    final metaFile = File('${tempDir.path}${Platform.pathSeparator}${stem}_${DateTime.now().millisecondsSinceEpoch}.trim.json');
    final payload = {
      'sourceFile': p.basename(source.path),
      'sourcePath': source.path,
      'startSeconds': _range.start.round(),
      'endSeconds': _range.end.round(),
      'durationSeconds': (_range.end - _range.start).round(),
      'qualityPreset': _qualityPreset.name,
      'createdAt': DateTime.now().toIso8601String(),
    };
    await metaFile.writeAsString(const JsonEncoder.withIndent('  ').convert(payload), flush: true);
    return metaFile;
  }

  List<String> _buildFfmpegArgs(File source, File outFile, String startArg, String endArg) {
    final base = <String>['-y', '-i', source.path, '-ss', startArg, '-to', endArg];
    switch (_qualityPreset) {
      case _VideoQualityPreset.original:
        return [...base, '-c', 'copy', outFile.path];
      case _VideoQualityPreset.balanced:
        return [...base, '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '24', '-c:a', 'aac', '-b:a', '128k', outFile.path];
      case _VideoQualityPreset.small:
        return [
          ...base,
          '-c:v',
          'libx264',
          '-preset',
          'veryfast',
          '-crf',
          '30',
          '-vf',
          "scale='min(720,iw)':-2",
          '-c:a',
          'aac',
          '-b:a',
          '96k',
          outFile.path,
        ];
    }
  }

  Future<void> _exportClipOrMetadata() async {
    final source = _videoFile;
    if (source == null) return;
    setState(() => _processing = true);

    try {
      if (_ffmpegAvailable && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
        final tempDir = await getTemporaryDirectory();
        final ext = _qualityPreset == _VideoQualityPreset.original
            ? (p.extension(source.path).isNotEmpty ? p.extension(source.path) : '.mp4')
            : '.mp4';
        final stem = p.basenameWithoutExtension(source.path);
        final outFile = File('${tempDir.path}${Platform.pathSeparator}vesec_trim_${stem}_${DateTime.now().millisecondsSinceEpoch}$ext');

        final startArg = _range.start.round().toString();
        final endArg = _range.end.round().toString();
        var proc = await Process.run('ffmpeg', _buildFfmpegArgs(source, outFile, startArg, endArg));
        if ((proc.exitCode != 0 || !await outFile.exists() || await outFile.length() == 0) &&
            _qualityPreset != _VideoQualityPreset.original) {
          // If libx264/aac encoding failed, retry lossless stream-copy.
          proc = await Process.run('ffmpeg', ['-y', '-i', source.path, '-ss', startArg, '-to', endArg, '-c', 'copy', outFile.path]);
        }
        if (proc.exitCode == 0 && await outFile.exists() && await outFile.length() > 0) {
          if (mounted) {
            Navigator.of(context).pop(
              VideoTrimResult(
                files: [outFile],
                wasTrimmed: true,
                message: ModStrings.videoTrimmedSuccess,
              ),
            );
          }
          return;
        }
        // Real trim failed: safely fall back to trim metadata + original video without crashing.
        final meta = await _writeTrimMetadataFile(source);
        if (mounted) {
          Navigator.of(context).pop(
            VideoTrimResult(
              files: [source, meta],
              wasTrimmed: false,
              message: ModStrings.videoTrimFallbackError,
            ),
          );
        }
        return;
      }

      // No native trimmer binary bundled on this platform: save `.trim.json` metadata sidecar safely.
      final meta = await _writeTrimMetadataFile(source);
      if (mounted) {
        Navigator.of(context).pop(
          VideoTrimResult(
            files: [source, meta],
            wasTrimmed: false,
            message: ModStrings.videoMetaQueuedSuccess,
          ),
        );
      }
    } catch (_) {
      final meta = await _writeTrimMetadataFile(source);
      if (mounted) {
        Navigator.of(context).pop(
          VideoTrimResult(
            files: [source, meta],
            wasTrimmed: false,
            message: ModStrings.videoTrimFallbackError,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasVideo = _videoFile != null;
    final noteColor = _ffmpegAvailable ? Colors.greenAccent : Colors.amber;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.content_cut_rounded, color: colors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(ModStrings.videoTrimmerTitle)),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_checkingFfmpeg)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: noteColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: noteColor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _ffmpegAvailable ? ModStrings.videoNativeAvailable : ModStrings.videoNativeUnavailable,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: noteColor),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _processing ? null : () => unawaited(_pickVideo()),
                icon: const Icon(Icons.video_library_outlined, size: 18),
                label: Text(ModStrings.pickVideoButton),
              ),
              const SizedBox(height: 12),
              if (!hasVideo)
                Text(
                  ModStrings.videoNoFileSelected,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.basename(_videoFile!.path), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(_fileSize.asReadableFileSize, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
                      ),
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _videoFile!.path,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(ModStrings.videoMaxDurationLabel, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final secs in [30.0, 60.0, 180.0, 600.0])
                      ChoiceChip(
                        label: Text('${secs.round()}s', style: const TextStyle(fontSize: 11)),
                        selected: _maxSeconds == secs,
                        onSelected: (_) => setState(() {
                          _maxSeconds = secs;
                          _range = RangeValues(_range.start.clamp(0, secs - 1), _range.end.clamp(1, secs));
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${ModStrings.videoTrimRangeLabel}: ${_fmtSec(_range.start)} - ${_fmtSec(_range.end)} (${_fmtSec(_range.end - _range.start)})',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                RangeSlider(
                  min: 0,
                  max: _maxSeconds,
                  divisions: _maxSeconds.round(),
                  values: _range,
                  labels: RangeLabels(_fmtSec(_range.start), _fmtSec(_range.end)),
                  onChanged: _processing ? null : (v) => setState(() => _range = v),
                ),
                const SizedBox(height: 8),
                Text(ModStrings.videoQualityPresetLabel, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in <(String, _VideoQualityPreset)>[
                      (ModStrings.videoQualityOriginal, _VideoQualityPreset.original),
                      (ModStrings.videoQualityBalanced, _VideoQualityPreset.balanced),
                      (ModStrings.videoQualitySmall, _VideoQualityPreset.small),
                    ])
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(preset.$1, style: const TextStyle(fontSize: 12)),
                        selected: _qualityPreset == preset.$2,
                        onSelected: _processing ? null : (_) => setState(() => _qualityPreset = preset.$2),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _processing ? null : () => Navigator.of(context).pop(), child: Text(ModStrings.cancel)),
        if (hasVideo)
          TextButton(
            onPressed: _processing
                ? null
                : () => Navigator.of(context).pop(
                    VideoTrimResult(files: [_videoFile!], wasTrimmed: false, message: ModStrings.videoMetaQueuedSuccess),
                  ),
            child: Text(ModStrings.videoQueueOriginal),
          ),
        FilledButton.icon(
          onPressed: (!hasVideo || _processing) ? null : () => unawaited(_exportClipOrMetadata()),
          icon: _processing
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.content_cut_rounded, size: 16),
          label: Text(ModStrings.videoQueueWithMeta),
        ),
      ],
    );
  }
}
