import 'package:flutter/material.dart';

/// Sleek path-drawn animated checkmark with a soft accent-color glow pulse.
class TransferCompleteAnimation extends StatefulWidget {
  final double size;

  const TransferCompleteAnimation({this.size = 56, super.key});

  @override
  State<TransferCompleteAnimation> createState() => _TransferCompleteAnimationState();
}

class _TransferCompleteAnimationState extends State<TransferCompleteAnimation> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final v = Curves.easeOutCubic.transform(_controller.value);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.14 * v),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35 * (1 - v * 0.4)),
                blurRadius: 16 * v,
              ),
            ],
          ),
          child: CustomPaint(
            painter: _CheckPainter(progress: v, color: color),
          ),
        );
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  _CheckPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.68)
      ..lineTo(size.width * 0.74, size.height * 0.34);

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) => oldDelegate.progress != progress;
}
