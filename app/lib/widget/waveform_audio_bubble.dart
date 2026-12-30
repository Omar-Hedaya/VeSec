import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/util/chat_media_storage.dart';
import 'package:localsend_app/util/chat_media_stream_server.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';

/// Inline voice note bubble with Play/Pause toggle, interactive seek bar,
/// current/total duration, automatic reset on completion, optional remote stream caching,
/// explicit Save-to-Downloads action, and single-active-player behavior.
class WaveformAudioBubble extends StatefulWidget {
  final String label;
  final String? filePath;
  final String? streamUrl;
  final VoidCallback? onPlay;
  final VoidCallback? onSave;
  final bool isSaving;

  const WaveformAudioBubble({
    required this.label,
    this.filePath,
    this.streamUrl,
    this.onPlay,
    this.onSave,
    this.isSaving = false,
    super.key,
  });

  @override
  State<WaveformAudioBubble> createState() => _WaveformAudioBubbleState();
}

class _WaveformAudioBubbleState extends State<WaveformAudioBubble> {
  static _WaveformAudioBubbleState? _activePlayer;

  static const _bars = [0.3, 0.7, 0.5, 0.95, 0.6, 0.4, 0.85, 1.0, 0.55, 0.35, 0.75, 0.45, 0.65, 0.3];
  static const _speeds = [1.0, 1.5, 2.0];

  Timer? _pollTimer;
  int _speedIndex = 0;
  bool _isPlaying = false;
  bool _isLoaded = false;
  bool _isCaching = false;
  String? _cachedPath;
  int _positionMs = 0;
  int _durationMs = 0;

  @override
  void dispose() {
    _pollTimer?.cancel();
    if (_activePlayer == this) {
      _activePlayer = null;
      unawaited(stopAudioFile());
    }
    super.dispose();
  }

  void _resetUi() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _isLoaded = false;
        _positionMs = 0;
      });
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 200), (_) async {
      if (!mounted || _activePlayer != this) {
        _pollTimer?.cancel();
        return;
      }
      final state = await getAudioPlaybackState();
      if (!mounted || _activePlayer != this) return;
      if (state.completed || (!state.playing && state.durationMs > 0 && state.positionMs >= state.durationMs)) {
        _activePlayer = null;
        unawaited(stopAudioFile());
        _resetUi();
        return;
      }
      setState(() {
        _isPlaying = state.playing;
        _positionMs = state.positionMs;
        if (state.durationMs > 0) {
          _durationMs = state.durationMs;
        }
      });
    });
  }

  Future<void> _togglePlayPause() async {
    if (!isAudioPlaybackSupported) {
      widget.onPlay?.call();
      return;
    }

    String? resolvedPath;
    final rawPath = widget.filePath ?? _cachedPath;
    if (rawPath != null) {
      resolvedPath = await ChatMediaStorage.resolveExistingPath(rawPath, fileName: widget.label);
    }

    // Streamed voice note not yet cached locally: fetch into private app cache (NEVER Downloads).
    if ((resolvedPath == null || !await File(resolvedPath).exists()) && widget.streamUrl != null && widget.streamUrl!.isNotEmpty) {
      if (_isCaching) return;
      setState(() => _isCaching = true);
      try {
        final cached = await ChatMediaStreamServer.downloadToCache(widget.streamUrl!, widget.label);
        if (!mounted) return;
        if (cached == null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatMediaUnavailable)));
          return;
        }
        _cachedPath = cached.path;
        resolvedPath = cached.path;
      } finally {
        if (mounted) setState(() => _isCaching = false);
      }
    }

    if (resolvedPath == null || !await File(resolvedPath).exists()) {
      widget.onPlay?.call();
      return;
    }

    if (_activePlayer == this && _isLoaded) {
      if (_isPlaying) {
        await pauseAudioFile();
        _pollTimer?.cancel();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        await resumeAudioFile();
        if (mounted) setState(() => _isPlaying = true);
        _startPolling();
      }
      return;
    }

    // Stop any previously active player before starting this one.
    if (_activePlayer != null && _activePlayer != this) {
      final previous = _activePlayer!;
      _activePlayer = null;
      await stopAudioFile();
      previous._resetUi();
    }

    try {
      final durationMs = await playAudioFile(resolvedPath);
      if (!mounted) {
        await stopAudioFile();
        return;
      }
      _activePlayer = this;
      setState(() {
        _isLoaded = true;
        _isPlaying = true;
        _positionMs = 0;
        if (durationMs > 0) {
          _durationMs = durationMs;
        }
      });
      _startPolling();
    } catch (_) {
      widget.onPlay?.call();
    }
  }

  Future<void> _seekToFraction(double fraction) async {
    final clamped = fraction.clamp(0.0, 1.0);
    if (_activePlayer == this && _isLoaded && _durationMs > 0) {
      final targetMs = (clamped * _durationMs).round();
      await seekAudioFile(targetMs);
      if (mounted) {
        setState(() => _positionMs = targetMs);
      }
    }
  }

  String _formatDuration(int ms) {
    final totalSeconds = (ms / 1000).floor().clamp(0, 35999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final speed = _speeds[_speedIndex];
    final speedLabel = speed == speed.roundToDouble() ? '${speed.toInt()}x' : '${speed}x';
    final progress = _durationMs > 0 ? (_positionMs / _durationMs).clamp(0.0, 1.0) : 0.0;
    final durationLabel = _durationMs > 0 ? '${_formatDuration(_positionMs)} / ${_formatDuration(_durationMs)}' : _formatDuration(_positionMs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: _isCaching
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 30),
              color: primary,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              tooltip: _isPlaying ? ModStrings.stopRecording : ModStrings.playVoiceNote,
              onPressed: _isCaching ? null : _togglePlayPause,
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTapDown: (d) => unawaited(_seekToFraction(d.localPosition.dx / 98.0)),
              onHorizontalDragUpdate: (d) => unawaited(_seekToFraction(d.localPosition.dx / 98.0)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(_bars.length, (i) {
                  final active = _durationMs > 0 && ((i + 0.5) / _bars.length) <= progress;
                  return Container(
                    width: 3,
                    height: 22 * _bars[i],
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      color: active ? primary : Colors.grey.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _speedIndex = (_speedIndex + 1) % _speeds.length),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(speedLabel, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ),
            if (widget.onSave != null) ...[
              const SizedBox(width: 2),
              IconButton(
                icon: widget.isSaving
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                tooltip: ModStrings.chatDownloadMedia,
                onPressed: widget.isSaving ? null : widget.onSave,
              ),
            ],
          ],
        ),
        if (_isLoaded || _durationMs > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 38, top: 2),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                durationLabel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.grey),
              ),
            ),
          ),
      ],
    );
  }
}
