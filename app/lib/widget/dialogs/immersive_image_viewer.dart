import 'dart:io';

import 'package:flutter/material.dart';

/// Pure-black (`#000000`) immersive image viewer with double-tap zoom
/// and swipe-down to dismiss.
class ImmersiveImageViewer extends StatefulWidget {
  final String filePath;
  final String title;

  const ImmersiveImageViewer({required this.filePath, required this.title, super.key});

  static Future<void> open(BuildContext context, {required String filePath, required String title}) async {
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        barrierColor: Colors.black,
        pageBuilder: (_, _, _) => ImmersiveImageViewer(filePath: filePath, title: title),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  State<ImmersiveImageViewer> createState() => _ImmersiveImageViewerState();
}

class _ImmersiveImageViewerState extends State<ImmersiveImageViewer> {
  final _transformController = TransformationController();
  double _dragOffsetY = 0;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transformController.value != Matrix4.identity()) {
      _transformController.value = Matrix4.identity();
    } else {
      _transformController.value = Matrix4.identity()..scaleByDouble(2.2, 2.2, 1.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragUpdate: (d) => setState(() => _dragOffsetY += d.delta.dy),
        onVerticalDragEnd: (_) {
          if (_dragOffsetY.abs() > 110) {
            Navigator.of(context).pop();
          } else {
            setState(() => _dragOffsetY = 0);
          }
        },
        onDoubleTap: _toggleZoom,
        child: Stack(
          children: [
            Transform.translate(
              offset: Offset(0, _dragOffsetY),
              child: Center(
                child: InteractiveViewer(
                  transformationController: _transformController,
                  minScale: 1,
                  maxScale: 4,
                  child: Image.file(File(widget.filePath), fit: BoxFit.contain),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
