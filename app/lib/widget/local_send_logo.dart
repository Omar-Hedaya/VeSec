import 'package:flutter/material.dart';

/// Custom-painted VeSec emblem (geometric shield + "V" bolt in #00E5FF -> #2979FF gradient)
/// replacing the legacy LocalSend bitmap logo.
class LocalSendLogo extends StatelessWidget {
  final bool withText;

  const LocalSendLogo({required this.withText, super.key});

  @override
  Widget build(BuildContext context) {
    final logo = SizedBox(
      width: 172,
      height: 172,
      child: CustomPaint(
        painter: _VesecEmblemPainter(
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );

    if (withText) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          logo,
          const SizedBox(height: 6),
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [Color(0xFF00E5FF), Color(0xFF2979FF)],
            ).createShader(bounds),
            child: const Text(
              'VeSec',
              style: TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.0,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    } else {
      return logo;
    }
  }
}

class _VesecEmblemPainter extends CustomPainter {
  final bool isDark;

  const _VesecEmblemPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.5);

    // Subtle ambient cyan glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF00E5FF).withValues(alpha: isDark ? 0.24 : 0.14),
          const Color(0xFF2979FF).withValues(alpha: isDark ? 0.08 : 0.04),
          Colors.transparent,
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: w * 0.48));
    canvas.drawCircle(center, w * 0.48, glowPaint);

    final gradientShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF00E5FF), Color(0xFF2979FF)],
    ).createShader(Rect.fromLTWH(w * 0.15, h * 0.10, w * 0.70, h * 0.80));

    // Geometric shield path
    final shield = Path()
      ..moveTo(w * 0.50, h * 0.12)
      ..lineTo(w * 0.80, h * 0.22)
      ..lineTo(w * 0.77, h * 0.56)
      ..cubicTo(w * 0.74, h * 0.72, w * 0.62, h * 0.82, w * 0.50, h * 0.88)
      ..cubicTo(w * 0.38, h * 0.82, w * 0.26, h * 0.72, w * 0.23, h * 0.56)
      ..lineTo(w * 0.20, h * 0.22)
      ..close();

    // Shield interior fill
    final fillPaint = Paint()
      ..color = isDark ? const Color(0xFF07111C) : const Color(0xFF0D1B2A)
      ..style = PaintingStyle.fill;
    canvas.drawPath(shield, fillPaint);

    // Shield gradient border
    final strokePaint = Paint()
      ..shader = gradientShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.036
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shield, strokePaint);

    // Geometric "V" bolt glyph
    final vPath = Path()
      ..moveTo(w * 0.33, h * 0.34)
      ..lineTo(w * 0.43, h * 0.34)
      ..lineTo(w * 0.50, h * 0.59)
      ..lineTo(w * 0.57, h * 0.34)
      ..lineTo(w * 0.67, h * 0.34)
      ..lineTo(w * 0.54, h * 0.72)
      ..lineTo(w * 0.46, h * 0.72)
      ..close();

    final vPaint = Paint()
      ..shader = gradientShader
      ..style = PaintingStyle.fill;
    canvas.drawPath(vPath, vPaint);

    // Velocity diamond accent inside the top notch of the V
    final diamond = Path()
      ..moveTo(w * 0.50, h * 0.28)
      ..lineTo(w * 0.55, h * 0.365)
      ..lineTo(w * 0.50, h * 0.40)
      ..lineTo(w * 0.45, h * 0.365)
      ..close();
    canvas.drawPath(diamond, Paint()..color = const Color(0xFF00E5FF));
  }

  @override
  bool shouldRepaint(covariant _VesecEmblemPainter oldDelegate) => oldDelegate.isDark != isDark;
}
