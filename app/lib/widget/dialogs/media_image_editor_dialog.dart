import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:localsend_app/util/native/windows_screenshot_helper.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:path_provider/path_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _EditorTool { draw, highlight, arrow, rect, circle, redact }

enum _ShapeKind { arrow, rect, circle }

enum _ExportFormat { png, jpg }

class _StrokeEntry {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final bool isHighlight;

  const _StrokeEntry({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isHighlight = false,
  });
}

class _ShapeEntry {
  final _ShapeKind kind;
  final Offset start;
  final Offset end;
  final Color color;
  final double strokeWidth;

  const _ShapeEntry({
    required this.kind,
    required this.start,
    required this.end,
    required this.color,
    required this.strokeWidth,
  });
}

class _RedactBox {
  final Rect rect;
  final double blurSigma;

  const _RedactBox(this.rect, {this.blurSigma = 16.0});

  Rect get normalized => Rect.fromLTRB(
    rect.left < rect.right ? rect.left : rect.right,
    rect.top < rect.bottom ? rect.top : rect.bottom,
    rect.left < rect.right ? rect.right : rect.left,
    rect.top < rect.bottom ? rect.bottom : rect.top,
  );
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

class _HistoryItem {
  final _StrokeEntry? stroke;
  final _ShapeEntry? shape;
  final _RedactBox? redact;
  final _TextStamp? text;

  const _HistoryItem.stroke(this.stroke) : shape = null, redact = null, text = null;
  const _HistoryItem.shape(this.shape) : stroke = null, redact = null, text = null;
  const _HistoryItem.redact(this.redact) : stroke = null, shape = null, text = null;
  const _HistoryItem.text(this.text) : stroke = null, shape = null, redact = null;
}

/// Pure-Flutter lightweight image editor supporting aspect framing/crop,
/// freehand draw, translucent highlighter, arrow/rect/circle shapes,
/// real Gaussian blur redaction with adjustable intensity, text annotations,
/// undo/redo/reset, clipboard copy, Save Only export, and Save & Queue for sending.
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
  static const _prefExportFormatKey = 'vesec_editor_export_format';
  static const _jpgQuality = 93;

  final _canvasKey = GlobalKey();

  ui.Image? _decodedOriginal;
  _ExportFormat _exportFormat = _ExportFormat.png;

  _EditorTool _tool = _EditorTool.draw;
  Color _selectedColor = const Color(0xFF00E5FF);
  double? _aspectRatio; // null = original

  double _strokeWidth = 4.0;
  double _highlightWidth = 22.0;
  double _blurSigma = 16.0;

  final _strokes = <_StrokeEntry>[];
  final _shapes = <_ShapeEntry>[];
  final _redacts = <_RedactBox>[];
  final _texts = <_TextStamp>[];
  final _undoStack = <_HistoryItem>[];
  final _redoStack = <_HistoryItem>[];

  List<Offset>? _activeStroke;
  Offset? _dragStart;
  Offset? _dragCurrent;
  Rect? _activeRedact;
  bool _saving = false;
  bool _copying = false;

  static const _palette = <Color>[
    Color(0xFF00E5FF),
    Colors.redAccent,
    Colors.amber,
    Colors.greenAccent,
    Colors.white,
    Colors.black,
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_loadExportFormat());
    unawaited(_preloadOriginalImage());
  }

  @override
  void dispose() {
    _decodedOriginal?.dispose();
    _decodedOriginal = null;
    super.dispose();
  }

  Future<void> _loadExportFormat() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefExportFormatKey);
      if (saved == _ExportFormat.jpg.name && mounted) {
        setState(() => _exportFormat = _ExportFormat.jpg);
      }
    } catch (_) {
      // Keep default PNG if preferences are unavailable.
    }
  }

  Future<void> _setExportFormat(_ExportFormat format) async {
    if (_exportFormat == format) return;
    setState(() => _exportFormat = format);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefExportFormatKey, format.name);
    } catch (_) {
      // Ignore persistence failures.
    }
  }

  Future<ui.Image> _decodeOriginalFromFile() async {
    final bytes = await widget.imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  Future<void> _preloadOriginalImage() async {
    try {
      final decoded = await _decodeOriginalFromFile();
      if (!mounted) {
        decoded.dispose();
        return;
      }
      _decodedOriginal?.dispose();
      _decodedOriginal = decoded;
    } catch (_) {
      // Will retry on export if needed.
    }
  }

  bool get _isShapeTool => _tool == _EditorTool.arrow || _tool == _EditorTool.rect || _tool == _EditorTool.circle;

  _ShapeKind? get _activeShapeKind {
    switch (_tool) {
      case _EditorTool.arrow:
        return _ShapeKind.arrow;
      case _EditorTool.rect:
        return _ShapeKind.rect;
      case _EditorTool.circle:
        return _ShapeKind.circle;
      default:
        return null;
    }
  }

  void _record(_HistoryItem item) {
    _undoStack.add(item);
    _redoStack.clear();
  }

  void _onPanStart(DragStartDetails details) {
    final pos = details.localPosition;
    if (_tool == _EditorTool.redact) {
      setState(() {
        _dragStart = pos;
        _activeRedact = Rect.fromPoints(pos, pos);
      });
    } else if (_isShapeTool) {
      setState(() {
        _dragStart = pos;
        _dragCurrent = pos;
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
    } else if (_isShapeTool && _dragStart != null) {
      setState(() => _dragCurrent = pos);
    } else if (_activeStroke != null) {
      setState(() => _activeStroke!.add(pos));
    }
  }

  void _onPanEnd(DragEndDetails _) {
    if (_tool == _EditorTool.redact && _activeRedact != null) {
      final r = _activeRedact!;
      if (r.width.abs() > 6 && r.height.abs() > 6) {
        final box = _RedactBox(r, blurSigma: _blurSigma);
        setState(() {
          _redacts.add(box);
          _record(_HistoryItem.redact(box));
        });
      }
      setState(() {
        _dragStart = null;
        _activeRedact = null;
      });
      return;
    }

    if (_isShapeTool && _dragStart != null && _dragCurrent != null) {
      final kind = _activeShapeKind!;
      if ((_dragCurrent! - _dragStart!).distance > 6) {
        final entry = _ShapeEntry(
          kind: kind,
          start: _dragStart!,
          end: _dragCurrent!,
          color: _selectedColor,
          strokeWidth: _strokeWidth,
        );
        setState(() {
          _shapes.add(entry);
          _record(_HistoryItem.shape(entry));
        });
      }
      setState(() {
        _dragStart = null;
        _dragCurrent = null;
      });
      return;
    }

    if (_activeStroke != null && _activeStroke!.isNotEmpty) {
      final isHighlight = _tool == _EditorTool.highlight;
      final stroke = _StrokeEntry(
        points: List<Offset>.from(_activeStroke!),
        color: isHighlight ? _selectedColor.withValues(alpha: 0.40) : _selectedColor,
        strokeWidth: isHighlight ? _highlightWidth : _strokeWidth,
        isHighlight: isHighlight,
      );
      setState(() {
        _strokes.add(stroke);
        _record(_HistoryItem.stroke(stroke));
        _activeStroke = null;
      });
    }
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    setState(() {
      final item = _undoStack.removeLast();
      _redoStack.add(item);
      if (item.stroke != null && _strokes.isNotEmpty) {
        _strokes.removeLast();
      } else if (item.shape != null && _shapes.isNotEmpty) {
        _shapes.removeLast();
      } else if (item.redact != null && _redacts.isNotEmpty) {
        _redacts.removeLast();
      } else if (item.text != null && _texts.isNotEmpty) {
        _texts.removeLast();
      }
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() {
      final item = _redoStack.removeLast();
      _undoStack.add(item);
      if (item.stroke != null) {
        _strokes.add(item.stroke!);
      } else if (item.shape != null) {
        _shapes.add(item.shape!);
      } else if (item.redact != null) {
        _redacts.add(item.redact!);
      } else if (item.text != null) {
        _texts.add(item.text!);
      }
    });
  }

  void _clearAll() {
    setState(() {
      _strokes.clear();
      _shapes.clear();
      _redacts.clear();
      _texts.clear();
      _undoStack.clear();
      _redoStack.clear();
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
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(), child: Text(ModStrings.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(ctrl.text.trim()), child: Text(ModStrings.accept)),
        ],
      ),
    );
    ctrl.dispose();
    if (value != null && value.isNotEmpty && mounted) {
      final stamp = _TextStamp(
        text: value,
        position: Offset(24.0 + (_texts.length * 14.0) % 80, 24.0 + (_texts.length * 24.0) % 120),
        color: _selectedColor,
      );
      setState(() {
        _texts.add(stamp);
        _record(_HistoryItem.text(stamp));
      });
    }
  }

  Future<ui.Image> _ensureOriginalImage() async {
    final existing = _decodedOriginal;
    if (existing != null) return existing;
    final decoded = await _decodeOriginalFromFile();
    if (mounted) {
      _decodedOriginal?.dispose();
      _decodedOriginal = decoded;
    }
    return decoded;
  }

  Future<Uint8List> _renderEditedBytes({required _ExportFormat format}) async {
    final renderBox = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize || renderBox.size.isEmpty) {
      throw StateError('Editor canvas size unavailable');
    }
    final previewSize = renderBox.size;
    final textDirection = Directionality.of(context);
    final aspectRatio = _aspectRatio;
    final strokesSnapshot = List<_StrokeEntry>.from(_strokes);
    final shapesSnapshot = List<_ShapeEntry>.from(_shapes);
    final redactsSnapshot = List<_RedactBox>.from(_redacts);
    final textsSnapshot = List<_TextStamp>.from(_texts);

    final original = await _ensureOriginalImage();
    final ownsOriginal = _decodedOriginal != original;

    ui.Picture? picture;
    ui.Image? rendered;
    try {
      final imgW = original.width.toDouble();
      final imgH = original.height.toDouble();

      final Rect srcRect;
      final int outW;
      final int outH;
      final double scaleX;
      final double scaleY;
      final Offset previewOrigin;

      if (aspectRatio == null) {
        final fitted = applyBoxFit(BoxFit.contain, Size(imgW, imgH), previewSize);
        final dstPreview = Alignment.center.inscribe(fitted.destination, Offset.zero & previewSize);
        srcRect = Rect.fromLTWH(0, 0, imgW, imgH);
        outW = original.width;
        outH = original.height;
        scaleX = imgW / dstPreview.width;
        scaleY = imgH / dstPreview.height;
        previewOrigin = dstPreview.topLeft;
      } else {
        final fitted = applyBoxFit(BoxFit.cover, Size(imgW, imgH), previewSize);
        srcRect = Alignment.center.inscribe(fitted.source, Rect.fromLTWH(0, 0, imgW, imgH));
        outW = srcRect.width.round().clamp(1, original.width);
        outH = srcRect.height.round().clamp(1, original.height);
        scaleX = outW / previewSize.width;
        scaleY = outH / previewSize.height;
        previewOrigin = Offset.zero;
      }

      final scale = (scaleX + scaleY) / 2.0;
      Offset toCanvas(Offset p) => Offset((p.dx - previewOrigin.dx) * scaleX, (p.dy - previewOrigin.dy) * scaleY);

      final outSize = Size(outW.toDouble(), outH.toDouble());
      final dstCanvasRect = Offset.zero & outSize;
      final imagePaint = Paint()..filterQuality = FilterQuality.high;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, dstCanvasRect);

      // 1. Base image at full native resolution (or full-resolution cropped sub-rect).
      canvas.drawImageRect(original, srcRect, dstCanvasRect, imagePaint);

      // 2. Real Gaussian blur redaction regions at scaled full resolution.
      for (final box in redactsSnapshot) {
        final r = box.normalized;
        final tl = toCanvas(r.topLeft);
        final br = toCanvas(r.bottomRight);
        final clampedRect = Rect.fromLTRB(tl.dx, tl.dy, br.dx, br.dy).intersect(dstCanvasRect);
        if (clampedRect.isEmpty) continue;

        final radius = Radius.circular(4.0 * scale);
        final rrect = RRect.fromRectAndRadius(clampedRect, radius);
        final sigma = box.blurSigma * scale;

        canvas.save();
        canvas.clipRRect(rrect);
        canvas.saveLayer(
          clampedRect.inflate(sigma * 3),
          Paint()
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: ui.TileMode.clamp,
            ),
        );
        canvas.drawImageRect(original, srcRect, dstCanvasRect, imagePaint);
        canvas.restore();
        canvas.drawRRect(rrect, Paint()..color = Colors.black.withValues(alpha: 0.08));
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0 * scale,
        );
        canvas.restore();
      }

      // 3. Vector strokes, highlighter strokes, and shapes scaled to full resolution.
      final scaledStrokes = strokesSnapshot
          .map(
            (s) => _StrokeEntry(
              points: s.points.map(toCanvas).toList(growable: false),
              color: s.color,
              strokeWidth: s.strokeWidth * scale,
              isHighlight: s.isHighlight,
            ),
          )
          .toList(growable: false);
      final scaledShapes = shapesSnapshot
          .map(
            (sh) => _ShapeEntry(
              kind: sh.kind,
              start: toCanvas(sh.start),
              end: toCanvas(sh.end),
              color: sh.color,
              strokeWidth: sh.strokeWidth * scale,
            ),
          )
          .toList(growable: false);

      _EditorOverlayPainter.paintOverlay(canvas, outSize, scaledStrokes, scaledShapes, scale: scale);

      // 4. Crisp vector text annotations scaled to full resolution.
      for (final stamp in textsSnapshot) {
        final pos = toCanvas(stamp.position);
        final padH = 8.0 * scale;
        final padV = 4.0 * scale;
        final textPainter = TextPainter(
          text: TextSpan(
            text: stamp.text,
            style: TextStyle(
              color: stamp.color,
              fontWeight: FontWeight.w700,
              fontSize: 15.0 * scale,
            ),
          ),
          textDirection: textDirection,
        )..layout();

        final bgRect = Rect.fromLTWH(
          pos.dx,
          pos.dy,
          textPainter.width + padH * 2,
          textPainter.height + padV * 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, Radius.circular(6.0 * scale)),
          Paint()..color = Colors.black.withValues(alpha: 0.65),
        );
        textPainter.paint(canvas, Offset(pos.dx + padH, pos.dy + padV));
      }

      picture = recorder.endRecording();
      rendered = await picture.toImage(outW, outH);

      if (format == _ExportFormat.png) {
        final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          throw StateError('PNG encoding returned empty bytes');
        }
        return byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
      } else {
        final rawRgba = await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (rawRgba == null) {
          throw StateError('RGBA extraction returned empty bytes');
        }
        final rgbaCopy = Uint8List.fromList(rawRgba.buffer.asUint8List(rawRgba.offsetInBytes, rawRgba.lengthInBytes));
        return Isolate.run(() {
          final imgData = img.Image.fromBytes(
            width: outW,
            height: outH,
            bytes: rgbaCopy.buffer,
            numChannels: 4,
          );
          return Uint8List.fromList(img.encodeJpg(imgData, quality: _jpgQuality));
        });
      }
    } finally {
      rendered?.dispose();
      picture?.dispose();
      if (ownsOriginal) {
        original.dispose();
      }
    }
  }

  Future<void> _copyToClipboard() async {
    setState(() => _copying = true);
    try {
      final bytes = await _renderEditedBytes(format: _ExportFormat.png);
      bool ok;
      if (Platform.isWindows) {
        ok = await WindowsScreenshotHelper.copyImageToClipboard(bytes);
      } else {
        try {
          await Pasteboard.writeImage(bytes);
          ok = true;
        } catch (_) {
          ok = false;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ok ? ModStrings.editorCopiedClipboard : ModStrings.editorCopyFailed)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.editorCopyFailed)));
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _saveEditedImage({bool queueForSend = true}) async {
    setState(() => _saving = true);
    try {
      final settings = context.ref.read(settingsProvider);
      final format = _exportFormat;
      final ext = format == _ExportFormat.jpg ? 'jpg' : 'png';
      final bytes = await _renderEditedBytes(format: format);
      if (queueForSend) {
        final tempDir = await getTemporaryDirectory();
        final outFile = File('${tempDir.path}${Platform.pathSeparator}vesec_edited_${DateTime.now().millisecondsSinceEpoch}.$ext');
        await outFile.writeAsBytes(bytes, flush: true);
        if (mounted) {
          Navigator.of(context).pop(outFile);
        }
      } else {
        final basePath = settings.destination ?? await getDefaultDestinationDirectory();
        final resolvedDirPath = await resolveVeSecSaveDirectory(
          basePath: basePath,
          autoSort: settings.sortFilesByType,
          category: 'Images',
        );
        Directory targetDir = Directory(resolvedDirPath);
        if (!await targetDir.exists()) {
          targetDir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
        }
        final outFile = File('${targetDir.path}${Platform.pathSeparator}VeSec_edited_${DateTime.now().millisecondsSinceEpoch}.$ext');
        await outFile.writeAsBytes(bytes, flush: true);
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          Navigator.of(context).pop();
          messenger.showSnackBar(
            SnackBar(content: Text('تم حفظ الصورة في: ${outFile.path}')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.editorSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildBlurBox(_RedactBox box) {
    final r = box.normalized;
    return Positioned(
      left: r.left,
      top: r.top,
      width: r.width.clamp(1.0, double.infinity),
      height: r.height.clamp(1.0, double.infinity),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: box.blurSigma, sigmaY: box.blurSigma),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIntensitySlider(ColorScheme colors) {
    final bool isRedact = _tool == _EditorTool.redact;
    final bool isHighlight = _tool == _EditorTool.highlight;
    final String label = isRedact ? ModStrings.editorBlurIntensityLabel : ModStrings.editorStrokeWidthLabel;
    final double value = isRedact ? _blurSigma : (isHighlight ? _highlightWidth : _strokeWidth);
    final double min = isRedact ? 6.0 : (isHighlight ? 10.0 : 2.0);
    final double max = isRedact ? 36.0 : (isHighlight ? 42.0 : 18.0);

    return Row(
      children: [
        Icon(isRedact ? Icons.blur_on_rounded : Icons.line_weight_rounded, size: 16, color: colors.primary),
        const SizedBox(width: 6),
        Text('$label: ${value.round()}', style: const TextStyle(fontSize: 12)),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChanged: (v) {
              setState(() {
                if (isRedact) {
                  _blurSigma = v;
                } else if (isHighlight) {
                  _highlightWidth = v;
                } else {
                  _strokeWidth = v;
                }
              });
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final activeIsHighlight = _tool == _EditorTool.highlight;
    final activePreviewStroke = _activeStroke == null
        ? null
        : _StrokeEntry(
            points: _activeStroke!,
            color: activeIsHighlight ? _selectedColor.withValues(alpha: 0.40) : _selectedColor,
            strokeWidth: activeIsHighlight ? _highlightWidth : _strokeWidth,
            isHighlight: activeIsHighlight,
          );
    final activePreviewShape = (_isShapeTool && _dragStart != null && _dragCurrent != null)
        ? _ShapeEntry(
            kind: _activeShapeKind!,
            start: _dragStart!,
            end: _dragCurrent!,
            color: _selectedColor,
            strokeWidth: _strokeWidth,
          )
        : null;
    final allRedacts = <_RedactBox>[
      ..._redacts,
      if (_activeRedact != null) _RedactBox(_activeRedact!, blurSigma: _blurSigma),
    ];

    Widget canvasContent = Stack(
      fit: StackFit.passthrough,
      children: [
        Image.file(
          widget.imageFile,
          fit: _aspectRatio == null ? BoxFit.contain : BoxFit.cover,
        ),
        // Real Gaussian blur layers clipped to each redaction box so underlying pixels
        // are genuinely obscured both on screen and in the exported PNG.
        for (final box in allRedacts) _buildBlurBox(box),
        Positioned.fill(
          child: CustomPaint(
            painter: _EditorOverlayPainter(
              strokes: [..._strokes, ?activePreviewStroke],
              shapes: [..._shapes, ?activePreviewShape],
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

    final busy = _saving || _copying;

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
            onPressed: _undoStack.isEmpty ? null : _undo,
          ),
          IconButton(
            tooltip: ModStrings.editorRedo,
            icon: const Icon(Icons.redo_rounded, size: 20),
            onPressed: _redoStack.isEmpty ? null : _redo,
          ),
          IconButton(
            tooltip: ModStrings.editorClear,
            icon: const Icon(Icons.restart_alt_rounded, size: 20),
            onPressed: (_undoStack.isEmpty && _aspectRatio == null) ? null : _clearAll,
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GestureDetector(
                      onPanStart: _onPanStart,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: KeyedSubtree(
                        key: _canvasKey,
                        child: canvasContent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _toolChip(Icons.brush_rounded, ModStrings.editorToolDraw, _EditorTool.draw),
                    _toolChip(Icons.highlight_rounded, ModStrings.editorToolHighlight, _EditorTool.highlight),
                    _toolChip(Icons.arrow_outward_rounded, ModStrings.editorToolArrow, _EditorTool.arrow),
                    _toolChip(Icons.crop_square_rounded, ModStrings.editorToolRect, _EditorTool.rect),
                    _toolChip(Icons.circle_outlined, ModStrings.editorToolCircle, _EditorTool.circle),
                    _toolChip(Icons.blur_on_rounded, ModStrings.editorToolRedact, _EditorTool.redact),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.text_fields_rounded, size: 15),
                        label: Text(ModStrings.editorToolText, style: const TextStyle(fontSize: 12)),
                        onPressed: () => unawaited(_addTextAnnotation()),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _buildIntensitySlider(colors),
              const SizedBox(height: 4),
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final ratio in <(String, double?)>[
                      (ModStrings.editorAspectOriginal, null),
                      ('1:1', 1.0),
                      ('4:3', 4 / 3),
                      ('16:9', 16 / 9),
                      ('9:16', 9 / 16),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                          label: Text(ratio.$1, style: const TextStyle(fontSize: 12)),
                          selected: _aspectRatio == ratio.$2,
                          onSelected: (_) => setState(() => _aspectRatio = ratio.$2),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.image_outlined, size: 16, color: colors.primary),
                  const SizedBox(width: 6),
                  Text(
                    '${ModStrings.editorExportFormatLabel}:',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  for (final fmt in _ExportFormat.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                        label: Text(fmt.name.toUpperCase(), style: const TextStyle(fontSize: 12)),
                        selected: _exportFormat == fmt,
                        onSelected: (_) => unawaited(_setExportFormat(fmt)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(), child: Text(ModStrings.cancel)),
        OutlinedButton.icon(
          onPressed: busy ? null : () => unawaited(_copyToClipboard()),
          icon: _copying
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.copy_rounded, size: 16),
          label: Text(ModStrings.editorCopyClipboard),
        ),
        FilledButton.tonalIcon(
          onPressed: busy ? null : () => unawaited(_saveEditedImage(queueForSend: false)),
          icon: const Icon(Icons.save_alt_rounded, size: 16),
          label: const Text('حفظ فقط'),
        ),
        FilledButton.icon(
          onPressed: busy ? null : () => unawaited(_saveEditedImage(queueForSend: true)),
          icon: _saving
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.send_rounded, size: 16),
          label: Text(ModStrings.editorSaveAndQueue),
        ),
      ],
    );
  }

  Widget _toolChip(IconData icon, String label, _EditorTool tool) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(icon, size: 15),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: _tool == tool,
        onSelected: (_) => setState(() => _tool = tool),
      ),
    );
  }
}

class _EditorOverlayPainter extends CustomPainter {
  final List<_StrokeEntry> strokes;
  final List<_ShapeEntry> shapes;

  const _EditorOverlayPainter({
    required this.strokes,
    required this.shapes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    paintOverlay(canvas, size, strokes, shapes);
  }

  static void paintOverlay(
    Canvas canvas,
    Size size,
    List<_StrokeEntry> strokes,
    List<_ShapeEntry> shapes, {
    double scale = 1.0,
  }) {
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = s.isHighlight ? s.color.withValues(alpha: 1.0) : s.color
        ..strokeWidth = s.strokeWidth
        ..strokeCap = s.isHighlight ? StrokeCap.square : StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..blendMode = BlendMode.srcOver
        ..style = PaintingStyle.stroke;

      if (s.isHighlight) {
        // Render opaque stroke into a translucent layer so overlapping segments
        // composite ONCE at uniform opacity and underlying text stays readable.
        canvas.saveLayer(
          Offset.zero & size,
          Paint()..color = Colors.white.withValues(alpha: s.color.a),
        );
      }
      if (s.points.length == 1) {
        canvas.drawCircle(s.points.first, s.strokeWidth / 2, paint..style = PaintingStyle.fill);
      } else {
        final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
        for (var i = 1; i < s.points.length; i++) {
          path.lineTo(s.points[i].dx, s.points[i].dy);
        }
        canvas.drawPath(path, paint);
      }
      if (s.isHighlight) {
        canvas.restore();
      }
    }

    for (final sh in shapes) {
      final paint = Paint()
        ..color = sh.color
        ..strokeWidth = sh.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      switch (sh.kind) {
        case _ShapeKind.rect:
          canvas.drawRect(Rect.fromPoints(sh.start, sh.end), paint);
        case _ShapeKind.circle:
          canvas.drawOval(Rect.fromPoints(sh.start, sh.end), paint);
        case _ShapeKind.arrow:
          _drawArrow(canvas, sh.start, sh.end, paint, sh.strokeWidth, scale: scale);
      }
    }
  }

  static void _drawArrow(Canvas canvas, Offset start, Offset end, Paint paint, double strokeWidth, {double scale = 1.0}) {
    canvas.drawLine(start, end, paint);
    final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
    final headLen = (strokeWidth * 3.8).clamp(12.0 * scale, 32.0 * scale);
    const spread = math.pi / 6;
    final p1 = Offset(end.dx - headLen * math.cos(angle - spread), end.dy - headLen * math.sin(angle - spread));
    final p2 = Offset(end.dx - headLen * math.cos(angle + spread), end.dy - headLen * math.sin(angle + spread));
    final head = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(
      head,
      Paint()
        ..color = paint.color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _EditorOverlayPainter oldDelegate) => true;
}
