import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Lightweight waveform audio bubble with tap-to-seek bar and playback speed toggle (`1x`, `1.5x`, `2x`).
class WaveformAudioBubble extends StatefulWidget {
  final String label;
  final VoidCallback? onPlay;

  const WaveformAudioBubble({required this.label, this.onPlay, super.key});

  @override
  State<WaveformAudioBubble> createState() => _WaveformAudioBubbleState();
}

class _WaveformAudioBubbleState extends State<WaveformAudioBubble> {
  static const _bars = [0.3, 0.7, 0.5, 0.95, 0.6, 0.4, 0.85, 1.0, 0.55, 0.35, 0.75, 0.45, 0.65, 0.3];
  static const _speeds = [1.0, 1.5, 2.0];
  int _speedIndex = 0;
  double _seek = 0.0;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final speed = _speeds[_speedIndex];
    final speedLabel = speed == speed.roundToDouble() ? '${speed.toInt()}x' : '${speed}x';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.play_circle_fill, size: 28),
          color: primary,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          tooltip: ModStrings.playVoiceNote,
          onPressed: widget.onPlay,
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTapDown: (d) {
            final next = (d.localPosition.dx / 98.0).clamp(0.0, 1.0);
            setState(() => _seek = next);
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(_bars.length, (i) {
              final active = (i / _bars.length) <= _seek;
              return Container(
                width: 3,
                height: 22 * _bars[i],
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: active ? primary : Colors.grey.withValues(alpha: 0.5),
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
      ],
    );
  }
}
