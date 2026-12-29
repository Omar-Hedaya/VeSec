import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:path_provider/path_provider.dart';

enum _EditorTool { draw, highlight, redact }

class _StrokeEntry {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  const _StrokeEntry({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });
}

class _RedactBox {
  final Rect rect;
  const _RedactBox(this.rect);
}

class _TextStamp {
  final String text;
  final Offset position;
  final Color color;

  const _TextStamp({
    required this.text,
    required this.position,
    required this.color,
  });
}

enum _UndoKind { stroke, redact, text }

/// Pure-Flutter lightweight image editor supporting aspect framing/crop,
/// freehand draw/highlight, redact boxes, and text annotations.
/// Exports a PNG copy into `getTemporaryDirectory()` (compatible with `ClearCacheAction`).
class MediaImageEditorDialog extends StatefulWidget {
  final File imageFile;

  const MediaImageEditorDialog({required this.imageFile, super.key});

  static Future<File?> open(BuildContext context, File imageFile) async {
    return showDialog<File>(
      context: context,
      builder: (_) => MediaImageEditorDialog(imageFile: imageFile),
    );
  }

  @override
  State<MediaImageEditorDialog> createState() => _MediaImageEditorDialogState();
}

class _MediaImageEditorDialogState extends State<MediaImageEditorDialog> {
  final _repaintKey = GlobalKey();

  _EditorTool _tool = _EditorTool.draw;
  Color _selectedColor = const Color(0xFF00E5FF);
  double? _aspectRatio; // null = original

  final _strokes = <_StrokeEntry>[];
  final _redacts = <_RedactBox>[];
  final _texts = <_TextStamp>[];
  final _history = <_UndoKind>[];

  List<Offset>? _activeStroke;
  Offset? _dragStart;
  Rect? _activeRedact;
  bool _saving = false;

  static const _palette = <Color>[
    Color(0xFF00E5FF),
    Colors.redAccent,
    Colors.amber,
    Colors.greenAccent,
    Colors.white,
    Colors.black,
  ];

  void _onPanStart(DragStartDetails details) {
    final pos = details.localPosition;
    if (_tool == _EditorTool.redact) {
      setState(() {
        _dragStart = pos;
        _activeRedact = Rect.fromPoints(pos, pos);
      });
    } else {
      setState(() {
        _activeStroke = [pos];
      });
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final pos = details.localPosition;
    if (_tool == _EditorTool.redact && _dragStart != null) {
      setState(() => _activeRedact = Rect.fromPoints(_dragStart!, pos));
    } else if (_activeStroke != null) {
      setState(() => _activeStroke!.add(pos));
    }
  }

  void _onPanEnd(DragEndDetails _) {
    if (_tool == _EditorTool.redact && _activeRedact != null) {
      final r = _activeRedact!;
      if (r.width.abs() > 6 && r.height.abs() > 6) {
        setState(() {
          _redacts.add(_RedactBox(r));
          _history.add(_UndoKind.redact);
        });
      }
      setState(() {
        _dragStart = null;
        _activeRedact = null;
      });
      return;
    }

    if (_activeStroke != null && _activeStroke!.isNotEmpty) {
      final isHighlight = _tool == _EditorTool.highlight;
      final stroke = _StrokeEntry(
        points: List<Offset>.from(_activeStroke!),
        color: isHighlight ? _selectedColor.withValues(alpha: 0.35) : _selectedColor,
        strokeWidth: isHighlight ? 18.0 : 3.8,
      );
      setState(() {
        _strokes.add(stroke);
        _history.add(_UndoKind.stroke);
        _activeStroke = null;
      });
    }
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      final last = _history.removeLast();
      switch (last) {
        case _UndoKind.stroke:
          if (_strokes.isNotEmpty) _strokes.removeLast();
        case _UndoKind.redact:
          if (_redacts.isNotEmpty) _redacts.removeLast();
        case _UndoKind.text:
          if (_texts.isNotEmpty) _texts.removeLast();
      }
    });
  }

  void _clearAll() {
    setState(() {
      _strokes.clear();
      _redacts.clear();
      _texts.clear();
      _history.clear();
      _aspectRatio = null;
    });
  }

  Future<void> _addTextAnnotation() async {
    final ctrl = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(ModStrings.editorToolText),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: ModStrings.editorAddTextHint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(), child: Text(t.general.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(ctrl.text.trim()), child: Text(ModStrings.accept)),
        ],
      ),
    );
    ctrl.dispose();
    if (value != null && value.isNotEmpty && mounted) {
      setState(() {
        _texts.add(
          _TextStamp(
            text: value,
            position: Offset(24.0 + (_texts.length * 14.0) % 80, 24.0 + (_texts.length * 24.0) % 120),
            color: _selectedColor,
          ),
        );
        _history.add(_UndoKind.text);
      });
    }
  }

  Future<void> _saveEditedImage() async {
    setState(() => _saving = true);
    try {
      final boundary = _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Render boundary unavailable');
      }
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('PNG encoding returned empty bytes');
      }
      final tempDir = await getTemporaryDirectory();
      final outFile = File('${tempDir.path}${Platform.pathSeparator}vesec_edited_${DateTime.now().millisecondsSinceEpoch}.png');
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      if (mounted) {
        Navigator.of(context).pop(outFile);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.editorSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final activePreviewStroke = _activeStroke == null
        ? null
        : _StrokeEntry(
            points: _activeStroke!,
            color: _tool == _EditorTool.highlight ? _selectedColor.withValues(alpha: 0.35) : _selectedColor,
            strokeWidth: _tool == _EditorTool.highlight ? 18.0 : 3.8,
          );

    Widget canvasContent = Stack(
      fit: StackFit.passthrough,
      children: [
        Image.file(
          widget.imageFile,
          fit: _aspectRatio == null ? BoxFit.contain : BoxFit.cover,
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: _EditorOverlayPainter(
              strokes: [..._strokes, if (activePreviewStroke != null) activePreviewStroke],
              redacts: [..._redacts, if (_activeRedact != null) _RedactBox(_activeRedact!)],
            ),
          ),
        ),
        for (var i = 0; i < _texts.length; i++)
          Positioned(
            left: _texts[i].position.dx,
            top: _texts[i].position.dy,
            child: GestureDetector(
              onPanUpdate: (d) {
                setState(() {
                  final old = _texts[i];
                  _texts[i] = _TextStamp(
                    text: old.text,
                    position: old.position + d.delta,
                    color: old.color,
                  );
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _texts[i].text,
                  style: TextStyle(color: _texts[i].color, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ),
      ],
    );

    if (_aspectRatio != null) {
      canvasContent = AspectRatio(
        aspectRatio: _aspectRatio!,
        child: ClipRect(child: canvasContent),
      );
    }

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      title: Row(
        children: [
          Icon(Icons.edit_rounded, color: colors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(ModStrings.imageEditorTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          IconButton(
            tooltip: ModStrings.editorUndo,
            icon: const Icon(Icons.undo_rounded, size: 20),
            onPressed: _history.isEmpty ? null : _undo,
          ),
          IconButton(
            tooltip: ModStrings.editorClear,
            icon: const Icon(Icons.restart_alt_rounded, size: 20),
            onPressed: _clearAll,
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.48),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GestureDetector(
                      onPanStart: _onPanStart,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: RepaintBoundary(
                        key: _repaintKey,
                        child: canvasContent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.brush_rounded, size: 15),
                    label: Text(ModStrings.editorToolDraw),
                    selected: _tool == _EditorTool.draw,
                    onSelected: (_) => setState(() => _tool = _EditorTool.draw),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.highlight_rounded, size: 15),
                    label: Text(ModStrings.editorToolHighlight),
                    selected: _tool == _EditorTool.highlight,
                    onSelected: (_) => setState(() => _tool = _EditorTool.highlight),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.blur_on_rounded, size: 15),
                    label: Text(ModStrings.editorToolRedact),
                    selected: _tool == _EditorTool.redact,
                    onSelected: (_) => setState(() => _tool = _EditorTool.redact),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.text_fields_rounded, size: 15),
                    label: Text(ModStrings.editorToolText),
                    onPressed: () => unawaited(_addTextAnnotation()),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final c in _palette)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedColor = c),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _selectedColor == c ? colors.primary : Colors.white30,
                            width: _selectedColor == c ? 2.5 : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final ratio in <(String, double?)>[
                    (ModStrings.editorAspectOriginal, null),
                    ('1:1', 1.0),
                    ('4:3', 4 / 3),
                    ('16:9', 16 / 9),
                    ('9:16', 9 / 16),
                  ])
                    ChoiceChip(
                      label: Text(ratio.$1, style: const TextStyle(fontSize: 12)),
                      selected: _aspectRatio == ratio.$2,
                      onSelected: (_) => setState(() => _aspectRatio = ratio.$2),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        FilledButton.icon(
          onPressed: _saving ? null : () => unawaited(_saveEditedImage()),
          icon: _saving
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.send_rounded, size: 16),
          label: Text(ModStrings.editorSaveAndQueue),
        ),
      ],
    );
  }
}

class _EditorOverlayPainter extends CustomPainter {
  final List<_StrokeEntry> strokes;
  final List<_RedactBox> redacts;

  const _EditorOverlayPainter({required this.strokes, required this.redacts});

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawCircle(s.points.first, s.strokeWidth / 2, paint..style = PaintingStyle.fill);
      } else {
        final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
        for (var i = 1; i < s.points.length; i++) {
          path.lineTo(s.points[i].dx, s.points[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    for (final box in redacts) {
      final fill = Paint()..color = const Color(0xFF101318).withValues(alpha: 0.94);
      final border = Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      final rrect = RRect.fromRectAndRadius(box.rect, const Radius.circular(4));
      canvas.drawRRect(rrect, fill);
      canvas.drawRRect(rrect, border);
    }
  }

  @override
  bool shouldRepaint(covariant _EditorOverlayPainter oldDelegate) => true;
}
