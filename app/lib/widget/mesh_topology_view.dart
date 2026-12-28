import 'dart:math';

import 'package:flutter/material.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Visual LAN Mesh Topology screen rendering connected peers as glowing nodes
/// with animated light pulses travelling along the links.
class MeshTopologyView extends StatefulWidget {
  const MeshTopologyView({super.key});

  @override
  State<MeshTopologyView> createState() => _MeshTopologyViewState();
}

class _MeshTopologyViewState extends State<MeshTopologyView> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final devices = context.watch(nearbyDevicesProvider).devices.values.toList();
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(ModStrings.meshTopologyTitle)),
      body: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, __) {
            return CustomPaint(
              painter: _MeshPainter(
                peers: devices.map((d) => d.alias).toList(),
                pulse: _controller.value,
                color: primary,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _MeshPainter extends CustomPainter {
  final List<String> peers;
  final double pulse;
  final Color color;

  _MeshPainter({required this.peers, required this.pulse, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.34;

    final linkPaint = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..strokeWidth = 1.5;
    final glowPaint = Paint()..color = color.withValues(alpha: 0.25);
    final nodePaint = Paint()..color = color;

    for (var i = 0; i < peers.length; i++) {
      final angle = (2 * pi * i / max(1, peers.length)) - pi / 2;
      final peerPos = Offset(center.dx + cos(angle) * radius, center.dy + sin(angle) * radius);
      canvas.drawLine(center, peerPos, linkPaint);

      final t = (pulse + i * 0.17) % 1.0;
      final pulsePos = Offset.lerp(center, peerPos, t)!;
      canvas.drawCircle(pulsePos, 4, nodePaint);

      canvas.drawCircle(peerPos, 22, glowPaint);
      canvas.drawCircle(peerPos, 11, nodePaint);

      final tp = TextPainter(
        text: TextSpan(
          text: peers[i],
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 110);
      tp.paint(canvas, Offset(peerPos.dx - tp.width / 2, peerPos.dy + 20));
    }

    canvas.drawCircle(center, 28, glowPaint);
    canvas.drawCircle(center, 15, nodePaint);
  }

  @override
  bool shouldRepaint(covariant _MeshPainter oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.peers.length != peers.length || oldDelegate.color != color;
}
