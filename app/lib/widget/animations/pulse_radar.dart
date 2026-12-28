import 'package:flutter/material.dart';

/// Lightweight pulsing radar ring animation drawn behind the Receive tab logo.
/// Uses a single [AnimationController] and pauses cleanly when [active] is false.
class PulseRadar extends StatefulWidget {
  final bool active;
  final Widget child;
  final Color color;
  final double size;

  const PulseRadar({
    required this.active,
    required this.child,
    required this.color,
    this.size = 220,
    super.key,
  });

  @override
  State<PulseRadar> createState() => _PulseRadarState();
}

class _PulseRadarState extends State<PulseRadar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.active) {
      // ignore: discarded_futures
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PulseRadar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        // ignore: discarded_futures
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) {
      return widget.child;
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final progress = _controller.value;
              final secondProgress = (progress + 0.5) % 1.0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  _buildRing(progress),
                  _buildRing(secondProgress),
                ],
              );
            },
          ),
          widget.child,
        ],
      ),
    );
  }

  Widget _buildRing(double progress) {
    final scale = 0.65 + (progress * 0.45);
    final opacity = (1.0 - progress) * 0.25;
    return Transform.scale(
      scale: scale,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: widget.color.withValues(alpha: opacity),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
