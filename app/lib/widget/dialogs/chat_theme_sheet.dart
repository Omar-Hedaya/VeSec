import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:path_provider/path_provider.dart';

/// Shared background painter used by both [ChatTab] and [ChatThemeSheet] live preview.
/// Supports `dotted`, `lines`, `doodle`, and standalone `whatsapp_doodle` line-art tiles.
class ChatWallpaperPainter extends CustomPainter {
  final String style;
  final bool isDark;
  final double doodleOpacity;

  const ChatWallpaperPainter({
    required this.style,
    required this.isDark,
    this.doodleOpacity = 0.08,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseColor = isDark ? Colors.white : Colors.black;
    if (style == 'dotted') {
      final paint = Paint()..color = baseColor.withValues(alpha: isDark ? 0.09 : 0.07);
      const spacing = 22.0;
      for (double y = spacing / 2; y < size.height; y += spacing) {
        for (double x = spacing / 2; x < size.width; x += spacing) {
          canvas.drawCircle(Offset(x, y), 1.3, paint);
        }
      }
      return;
    }

    if (style == 'lines') {
      final paint = Paint()
        ..color = baseColor.withValues(alpha: isDark ? 0.06 : 0.05)
        ..strokeWidth = 1;
      const spacing = 24.0;
      for (double y = spacing; y < size.height; y += spacing) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
      return;
    }

    if (style == 'doodle') {
      final stroke = Paint()
        ..color = baseColor.withValues(alpha: isDark ? 0.055 : 0.045)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      const cell = 64.0;
      var row = 0;
      for (double y = 24; y < size.height + cell; y += cell) {
        var col = 0;
        for (double x = (row.isOdd ? 32 : 12); x < size.width + cell; x += cell) {
          final kind = (row + col) % 4;
          final c = Offset(x, y);
          if (kind == 0) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 18, height: 12), const Radius.circular(4)),
              stroke,
            );
          } else if (kind == 1) {
            final path = Path()
              ..moveTo(c.dx - 7, c.dy + 4)
              ..lineTo(c.dx + 8, c.dy - 4)
              ..lineTo(c.dx - 1, c.dy + 8)
              ..close();
            canvas.drawPath(path, stroke);
          } else if (kind == 2) {
            canvas.drawCircle(c, 6.5, stroke);
          } else {
            canvas.drawLine(Offset(c.dx - 5, c.dy), Offset(c.dx + 5, c.dy), stroke);
            canvas.drawLine(Offset(c.dx, c.dy - 5), Offset(c.dx, c.dy + 5), stroke);
            canvas.save();
            canvas.translate(c.dx + 14, c.dy - 10);
            canvas.rotate(math.pi / 4);
            canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 5, height: 5), stroke);
            canvas.restore();
          }
          col++;
        }
        row++;
      }
      return;
    }

    if (style == 'whatsapp_doodle') {
      final stroke = Paint()
        ..color = baseColor.withValues(alpha: doodleOpacity.clamp(0.02, 0.30))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      const cell = 72.0;
      var row = 0;
      for (double y = 26; y < size.height + cell; y += cell) {
        var col = 0;
        for (double x = (row.isOdd ? 38 : 16); x < size.width + cell; x += cell) {
          final kind = (row * 3 + col) % 7;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(((row + col) % 3 - 1) * 0.22);
          switch (kind) {
            case 0: // Chat bubble
              final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 20, height: 14), const Radius.circular(5));
              canvas.drawRRect(r, stroke);
              final tail = Path()
                ..moveTo(-5, 7)
                ..lineTo(-8, 11)
                ..lineTo(-1, 7);
              canvas.drawPath(tail, stroke);
            case 1: // Phone / device
              canvas.drawRRect(
                RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 12, height: 20), const Radius.circular(3)),
                stroke,
              );
              canvas.drawLine(const Offset(-2, 7), const Offset(2, 7), stroke);
            case 2: // Document / file
              final doc = Path()
                ..moveTo(-7, -9)
                ..lineTo(3, -9)
                ..lineTo(7, -5)
                ..lineTo(7, 9)
                ..lineTo(-7, 9)
                ..close();
              canvas.drawPath(doc, stroke);
              canvas.drawLine(const Offset(-4, -2), const Offset(4, -2), stroke);
              canvas.drawLine(const Offset(-4, 2), const Offset(4, 2), stroke);
              canvas.drawLine(const Offset(-4, 6), const Offset(2, 6), stroke);
            case 3: // Music note
              canvas.drawCircle(const Offset(-4, 6), 3, stroke);
              canvas.drawCircle(const Offset(5, 4), 3, stroke);
              final stem = Path()
                ..moveTo(-1, 6)
                ..lineTo(-1, -7)
                ..lineTo(8, -9)
                ..lineTo(8, 4);
              canvas.drawPath(stem, stroke);
            case 4: // Sparkle
              final sp = Path()
                ..moveTo(0, -9)
                ..quadraticBezierTo(1, -1, 9, 0)
                ..quadraticBezierTo(1, 1, 0, 9)
                ..quadraticBezierTo(-1, 1, -9, 0)
                ..quadraticBezierTo(-1, -1, 0, -9);
              canvas.drawPath(sp, stroke);
            case 5: // Star
              final star = Path();
              for (var i = 0; i < 10; i++) {
                final angle = (i * math.pi / 5) - math.pi / 2;
                final r = i.isEven ? 9.0 : 4.2;
                final pt = Offset(math.cos(angle) * r, math.sin(angle) * r);
                if (i == 0) {
                  star.moveTo(pt.dx, pt.dy);
                } else {
                  star.lineTo(pt.dx, pt.dy);
                }
              }
              star.close();
              canvas.drawPath(star, stroke);
            default: // Coffee cup
              canvas.drawRRect(
                RRect.fromRectAndCorners(
                  const Rect.fromLTWH(-7, -3, 12, 11),
                  bottomLeft: const Radius.circular(5),
                  bottomRight: const Radius.circular(5),
                ),
                stroke,
              );
              canvas.drawArc(const Rect.fromLTWH(3, -1, 6, 6), -math.pi / 2, math.pi, false, stroke);
              canvas.drawLine(const Offset(-4, -6), const Offset(-4, -9), stroke);
              canvas.drawLine(const Offset(0, -6), const Offset(0, -10), stroke);
          }
          canvas.restore();
          col++;
        }
        row++;
      }
    }
  }

  @override
  bool shouldRepaint(covariant ChatWallpaperPainter oldDelegate) {
    return oldDelegate.style != style || oldDelegate.isDark != isDark || oldDelegate.doodleOpacity != doodleOpacity;
  }
}

/// Computes bubble border radius for all 6 VeSec bubble styles.
BorderRadius chatBubbleBorderRadius(String style, {required bool isMe}) {
  return switch (style) {
    'sharp' => BorderRadius.circular(4),
    'glass' => BorderRadius.circular(14),
    'minimal' => BorderRadius.circular(14),
    'neon' => BorderRadius.circular(16),
    'tail' => BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isMe ? 18 : 4),
      bottomRight: Radius.circular(isMe ? 4 : 18),
    ),
    _ => BorderRadius.circular(18),
  };
}

/// Builds the unified bubble [BoxDecoration] shared between [ChatTab] and [ChatThemeSheet].
BoxDecoration chatBubbleDecoration(
  BuildContext context,
  PersistenceService p, {
  required bool isMe,
}) {
  final colors = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final style = p.getChatBubbleStyle();
  final useGradient = p.isChatGradientSent();
  final radius = chatBubbleBorderRadius(style, isMe: isMe);

  final customSent1 = p.getChatSentBubbleColor();
  final customSent2 = p.getChatSentBubbleColor2();
  final customRecv = p.getChatRecvBubbleColor();

  final sentPrimary = customSent1 != null ? Color(customSent1) : (isDark ? colors.primary.withValues(alpha: 0.85) : colors.primaryContainer);
  final sentSecondary = customSent2 != null
      ? Color(customSent2)
      : (isDark ? const Color(0xFF00B8D4).withValues(alpha: 0.70) : colors.secondaryContainer);
  final recvBase = customRecv != null ? Color(customRecv) : colors.surfaceContainerHigh;

  if (style == 'glass') {
    final tint = isMe ? (customSent1 != null ? Color(customSent1) : colors.primary) : (customRecv != null ? Color(customRecv) : Colors.white);
    return BoxDecoration(
      color: isMe
          ? tint.withValues(alpha: isDark ? 0.24 : 0.18)
          : (customRecv != null
                ? tint.withValues(alpha: isDark ? 0.22 : 0.18)
                : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05))),
      borderRadius: radius,
      border: Border.all(
        color: isMe ? tint.withValues(alpha: 0.50) : (isDark ? Colors.white.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.10)),
      ),
    );
  }

  if (style == 'neon') {
    final glow = isMe
        ? (customSent1 != null ? Color(customSent1) : colors.primary)
        : (customRecv != null ? Color(customRecv) : const Color(0xFF7C4DFF));
    return BoxDecoration(
      color: isDark ? const Color(0xFF090C10).withValues(alpha: 0.88) : glow.withValues(alpha: 0.08),
      borderRadius: radius,
      border: Border.all(color: glow.withValues(alpha: isDark ? 0.85 : 0.65), width: 1.4),
      boxShadow: isDark
          ? [
              BoxShadow(
                color: glow.withValues(alpha: 0.26),
                blurRadius: 10,
                spreadRadius: 0.5,
              ),
            ]
          : null,
    );
  }

  if (style == 'minimal') {
    return BoxDecoration(
      gradient: isMe && useGradient
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [sentPrimary, sentSecondary],
            )
          : null,
      color: (isMe && useGradient) ? null : (isMe ? (customSent1 != null ? Color(customSent1) : colors.primaryContainer) : recvBase),
      borderRadius: radius,
    );
  }

  // rounded, sharp, tail
  return BoxDecoration(
    gradient: isMe && useGradient
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [sentPrimary, sentSecondary],
          )
        : null,
    color: (isMe && useGradient) ? null : (isMe ? (customSent1 != null ? Color(customSent1) : colors.primaryContainer) : recvBase),
    borderRadius: radius,
    border: isDark ? Border.all(color: Colors.white.withValues(alpha: 0.08)) : null,
  );
}

/// Safe contrast-aware text/timestamp color helper for chat bubbles.
Color? chatBubbleTextAccent(
  BuildContext context,
  PersistenceService p, {
  required bool isMe,
}) {
  final custom = p.getChatBubbleTextAccent();
  if (custom != null) return Color(custom);
  final bgInt = isMe ? p.getChatSentBubbleColor() : p.getChatRecvBubbleColor();
  if (bgInt != null && p.getChatBubbleStyle() != 'glass' && p.getChatBubbleStyle() != 'neon') {
    return Color(bgInt).computeLuminance() > 0.55 ? Colors.black87 : Colors.white;
  }
  return null;
}

/// Renders the exact independent background mode selected by the user.
Widget buildChatBackgroundLayer(
  BuildContext context,
  PersistenceService p, {
  required Widget child,
}) {
  final colors = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bgStyle = p.getChatBackgroundStyle();

  if (bgStyle == 'whatsapp_doodle') {
    final base = isDark ? const Color(0xFF0B141A) : const Color(0xFFECE5DD);
    return DecoratedBox(
      decoration: BoxDecoration(color: base),
      child: CustomPaint(
        painter: ChatWallpaperPainter(
          style: 'whatsapp_doodle',
          isDark: isDark,
          doodleOpacity: p.getChatDoodleOpacity(),
        ),
        child: child,
      ),
    );
  }

  if (bgStyle == 'custom_solid') {
    final solid = p.getChatBgSolidColor();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: solid != null ? Color(solid) : (isDark ? const Color(0xFF000000) : colors.surfaceContainerLow),
      ),
      child: child,
    );
  }

  if (bgStyle == 'custom_gradient') {
    final startInt = p.getChatBgGradStart();
    final endInt = p.getChatBgGradEnd();
    final angle = p.getChatBgGradAngle();
    final begin = switch (angle) {
      'horizontal' => Alignment.centerLeft,
      'diagonal' => Alignment.topLeft,
      _ => Alignment.topCenter,
    };
    final end = switch (angle) {
      'horizontal' => Alignment.centerRight,
      'diagonal' => Alignment.bottomRight,
      _ => Alignment.bottomCenter,
    };
    final c1 = startInt != null ? Color(startInt) : (isDark ? const Color(0xFF041C24) : colors.primaryContainer.withValues(alpha: 0.35));
    final c2 = endInt != null ? Color(endInt) : (isDark ? const Color(0xFF000000) : colors.surface);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: begin, end: end, colors: [c1, c2]),
      ),
      child: child,
    );
  }

  if (bgStyle == 'custom_image') {
    final path = p.getChatWallpaperPath();
    final exists = path != null && path.isNotEmpty && File(path).existsSync();
    if (exists) {
      final blur = p.getChatWallpaperBlur();
      final dim = p.getChatWallpaperDim();
      Widget image = Image.file(
        File(path),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
      if (blur > 0.2) {
        image = ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: image,
        );
      }
      return Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: ClipRect(child: image)),
          if (dim > 0)
            Positioned.fill(
              child: ColoredBox(color: Colors.black.withValues(alpha: dim)),
            ),
          child,
        ],
      );
    }
  }

  if (bgStyle == 'dotted' || bgStyle == 'lines' || bgStyle == 'doodle') {
    return CustomPaint(
      painter: ChatWallpaperPainter(style: bgStyle, isDark: isDark),
      child: child,
    );
  }

  if (bgStyle == 'gradient') {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF000000), Color(0xFF041C24), Color(0xFF000000)]
              : [colors.surface, colors.primaryContainer.withValues(alpha: 0.25), colors.surface],
        ),
      ),
      child: child,
    );
  }

  return child;
}

const _curatedSwatches = <int>[
  0xFF000000,
  0xFF0B141A,
  0xFF121820,
  0xFF1E293B,
  0xFF041C24,
  0xFF0F2C3F,
  0xFF005C4B,
  0xFF00897B,
  0xFF00B8D4,
  0xFF00E5FF,
  0xFF1565C0,
  0xFF2979FF,
  0xFF3F51B5,
  0xFF6A1B9A,
  0xFF7C4DFF,
  0xFFAD1457,
  0xFFD81B60,
  0xFFEF6C00,
  0xFFECE5DD,
  0xFFFFFFFF,
];

/// Modal bottom sheet letting users customize Chat bubble shape, manual bubble colors,
/// independent background modes (including WhatsApp Doodle, solid color, 2-color gradient,
/// and custom image wallpaper with dim/blur), density, and timestamp format with live preview.
class ChatThemeSheet extends StatefulWidget {
  final PersistenceService persistence;

  const ChatThemeSheet({required this.persistence, super.key});

  static Future<void> open(BuildContext context, PersistenceService persistence) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ChatThemeSheet(persistence: persistence),
    );
  }

  @override
  State<ChatThemeSheet> createState() => _ChatThemeSheetState();
}

class _ChatThemeSheetState extends State<ChatThemeSheet> {
  Future<int?> _pickColor(BuildContext context, {required String title, int? initialArgb, bool allowDefault = true}) async {
    var current = Color(initialArgb ?? 0xFF00B8D4);
    final hexCtrl = TextEditingController(
      text: '#${(current.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
    );

    final result = await showDialog<({bool useDefault, int? argb})>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            void syncFromColor(Color c) {
              current = c;
              hexCtrl.text = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
              setDialogState(() {});
            }

            final r = (current.r * 255).round();
            final g = (current.g * 255).round();
            final b = (current.b * 255).round();

            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: current,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white24),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final hex in _curatedSwatches)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => syncFromColor(Color(hex)),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(hex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: current.toARGB32() == hex ? const Color(0xFF00E5FF) : Colors.white24,
                                  width: current.toARGB32() == hex ? 2.5 : 1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(ModStrings.chatHexLabel, style: Theme.of(ctx).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        controller: hexCtrl,
                        onChanged: (v) {
                          final clean = v.trim().replaceAll('#', '');
                          if (clean.length == 6) {
                            final parsed = int.tryParse('FF$clean', radix: 16);
                            if (parsed != null) {
                              setDialogState(() => current = Color(parsed));
                            }
                          }
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _RgbSlider(label: 'R', value: r, color: Colors.redAccent, onChanged: (v) => syncFromColor(Color.fromARGB(255, v, g, b))),
                    _RgbSlider(label: 'G', value: g, color: Colors.greenAccent, onChanged: (v) => syncFromColor(Color.fromARGB(255, r, v, b))),
                    _RgbSlider(label: 'B', value: b, color: Colors.blueAccent, onChanged: (v) => syncFromColor(Color.fromARGB(255, r, g, v))),
                  ],
                ),
              ),
              actions: [
                if (allowDefault)
                  TextButton(
                    onPressed: () => Navigator.of(dialogCtx).pop((useDefault: true, argb: null)),
                    child: Text(ModStrings.chatUseDefaultColor),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(t.general.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogCtx).pop((useDefault: false, argb: current.toARGB32())),
                  child: Text(ModStrings.accept),
                ),
              ],
            );
          },
        );
      },
    );
    hexCtrl.dispose();
    if (result == null) return initialArgb;
    return result.useDefault ? null : result.argb;
  }

  Future<void> _pickWallpaperImage() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.image);
      if (result == null || result.files.isEmpty) return;
      final pickedPath = result.files.first.path;
      if (pickedPath == null || pickedPath.isEmpty) return;

      final supportDir = await getApplicationSupportDirectory();
      final wallDir = Directory('${supportDir.path}${Platform.pathSeparator}chat_wallpaper');
      if (!await wallDir.exists()) {
        await wallDir.create(recursive: true);
      }

      // Clean old wallpaper copy so storage does not grow unboundedly.
      final oldPath = widget.persistence.getChatWallpaperPath();
      if (oldPath != null && oldPath.isNotEmpty) {
        try {
          final oldFile = File(oldPath);
          if (await oldFile.exists()) await oldFile.delete();
        } catch (_) {}
      }

      final dotIdx = pickedPath.lastIndexOf('.');
      final ext = dotIdx != -1 ? pickedPath.substring(dotIdx) : '.jpg';
      final destPath = '${wallDir.path}${Platform.pathSeparator}bg_${DateTime.now().millisecondsSinceEpoch}$ext';
      await File(pickedPath).copy(destPath);
      await widget.persistence.setChatWallpaperPath(destPath);
      await widget.persistence.setChatBackgroundStyle('custom_image');
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _removeWallpaper() async {
    final oldPath = widget.persistence.getChatWallpaperPath();
    if (oldPath != null && oldPath.isNotEmpty) {
      try {
        final f = File(oldPath);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    await widget.persistence.setChatWallpaperPath(null);
    if (mounted) setState(() {});
  }

  Widget _colorTile({
    required String label,
    required int? colorArgb,
    required Color fallbackColor,
    required VoidCallback onTap,
  }) {
    final displayColor = colorArgb != null ? Color(colorArgb) : fallbackColor;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: displayColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.persistence;
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bubbleStyle = p.getChatBubbleStyle();
    final useGradient = p.isChatGradientSent();
    final bgStyle = p.getChatBackgroundStyle();
    final density = p.getChatDensity();
    final tsFormat = p.getTimestampFormat();
    final isCompact = density == 'compact';

    final sentDecoration = chatBubbleDecoration(context, p, isMe: true);
    final recvDecoration = chatBubbleDecoration(context, p, isMe: false);
    final sentTextColor = chatBubbleTextAccent(context, p, isMe: true);
    final recvTextColor = chatBubbleTextAccent(context, p, isMe: false);

    final sampleTime = switch (tsFormat) {
      'exact12' => '9:41 PM',
      'relative' => 'now',
      _ => '21:41',
    };

    final previewContent = Padding(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: isCompact ? 8 : 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 9 : 13, vertical: isCompact ? 5 : 9),
              decoration: recvDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ModStrings.sampleIncomingMsg, style: TextStyle(fontSize: 13, color: recvTextColor)),
                  const SizedBox(height: 2),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(sampleTime, style: TextStyle(fontSize: 10, color: recvTextColor?.withValues(alpha: 0.72) ?? Colors.grey)),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: isCompact ? 4 : 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 9 : 13, vertical: isCompact ? 5 : 9),
              decoration: sentDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ModStrings.sampleOutgoingMsg, style: TextStyle(fontSize: 13, color: sentTextColor)),
                  const SizedBox(height: 2),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(sampleTime, style: TextStyle(fontSize: 10, color: sentTextColor?.withValues(alpha: 0.72) ?? Colors.grey)),
                        const SizedBox(width: 4),
                        Icon(Icons.done_all, size: 12, color: sentTextColor ?? colors.primary),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final previewBg = buildChatBackgroundLayer(context, p, child: previewContent);
    final hasWallpaper = p.getChatWallpaperPath() != null && File(p.getChatWallpaperPath()!).existsSync();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ModStrings.chatThemeTitle, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(ModStrings.chatLivePreview, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF000000) : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.10) : colors.outlineVariant),
                  ),
                  child: previewBg,
                ),
              ),
              const SizedBox(height: 14),
              Text(ModStrings.chatBubbleStyle, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final item in [
                    (key: 'rounded', label: ModStrings.styleRounded),
                    (key: 'sharp', label: ModStrings.styleSharp),
                    (key: 'glass', label: ModStrings.styleGlass),
                    (key: 'tail', label: ModStrings.styleTail),
                    (key: 'neon', label: ModStrings.styleNeon),
                    (key: 'minimal', label: ModStrings.styleMinimal),
                  ])
                    ChoiceChip(
                      label: Text(item.label),
                      selected: bubbleStyle == item.key,
                      onSelected: (_) async {
                        await p.setChatBubbleStyle(item.key);
                        if (mounted) setState(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.gradient),
                title: Text(ModStrings.chatGradientSent),
                value: useGradient,
                onChanged: (val) async {
                  await p.setChatGradientSent(val);
                  if (mounted) setState(() {});
                },
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: Text(ModStrings.chatBubbleColorsTitle, style: Theme.of(context).textTheme.labelLarge)),
                  TextButton.icon(
                    onPressed: () async {
                      await p.resetChatAppearanceColors();
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                    label: Text(ModStrings.chatResetColors),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _colorTile(
                    label: ModStrings.chatSentColor,
                    colorArgb: p.getChatSentBubbleColor(),
                    fallbackColor: colors.primary,
                    onTap: () async {
                      final next = await _pickColor(context, title: ModStrings.chatSentColor, initialArgb: p.getChatSentBubbleColor());
                      await p.setChatSentBubbleColor(next);
                      if (mounted) setState(() {});
                    },
                  ),
                  if (useGradient)
                    _colorTile(
                      label: ModStrings.chatSentColor2,
                      colorArgb: p.getChatSentBubbleColor2(),
                      fallbackColor: const Color(0xFF00B8D4),
                      onTap: () async {
                        final next = await _pickColor(context, title: ModStrings.chatSentColor2, initialArgb: p.getChatSentBubbleColor2());
                        await p.setChatSentBubbleColor2(next);
                        if (mounted) setState(() {});
                      },
                    ),
                  _colorTile(
                    label: ModStrings.chatRecvColor,
                    colorArgb: p.getChatRecvBubbleColor(),
                    fallbackColor: colors.surfaceContainerHigh,
                    onTap: () async {
                      final next = await _pickColor(context, title: ModStrings.chatRecvColor, initialArgb: p.getChatRecvBubbleColor());
                      await p.setChatRecvBubbleColor(next);
                      if (mounted) setState(() {});
                    },
                  ),
                  _colorTile(
                    label: ModStrings.chatTextAccentColor,
                    colorArgb: p.getChatBubbleTextAccent(),
                    fallbackColor: isDark ? Colors.white : Colors.black87,
                    onTap: () async {
                      final next = await _pickColor(context, title: ModStrings.chatTextAccentColor, initialArgb: p.getChatBubbleTextAccent());
                      await p.setChatBubbleTextAccent(next);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(ModStrings.chatBackgroundStyle, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final item in [
                    (key: 'plain', label: ModStrings.bgPlain),
                    (key: 'gradient', label: ModStrings.bgGradient),
                    (key: 'dotted', label: ModStrings.bgDotted),
                    (key: 'lines', label: ModStrings.bgLines),
                    (key: 'doodle', label: ModStrings.bgDoodle),
                    (key: 'whatsapp_doodle', label: ModStrings.bgWhatsappDoodle),
                    (key: 'custom_solid', label: ModStrings.bgCustomSolid),
                    (key: 'custom_gradient', label: ModStrings.bgCustomGradient),
                    (key: 'custom_image', label: ModStrings.bgCustomImage),
                  ])
                    ChoiceChip(
                      label: Text(item.label),
                      selected: bgStyle == item.key,
                      onSelected: (_) async {
                        await p.setChatBackgroundStyle(item.key);
                        if (mounted) setState(() {});
                      },
                    ),
                ],
              ),
              if (bgStyle == 'whatsapp_doodle') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(ModStrings.chatDoodleOpacity, style: Theme.of(context).textTheme.bodySmall),
                    Expanded(
                      child: Slider(
                        min: 0.02,
                        max: 0.25,
                        value: p.getChatDoodleOpacity().clamp(0.02, 0.25),
                        onChanged: (v) async {
                          await p.setChatDoodleOpacity(v);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                    Text('${(p.getChatDoodleOpacity() * 100).round()}%', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ],
              if (bgStyle == 'custom_solid') ...[
                const SizedBox(height: 10),
                _colorTile(
                  label: ModStrings.chatBgColor,
                  colorArgb: p.getChatBgSolidColor(),
                  fallbackColor: isDark ? const Color(0xFF000000) : colors.surfaceContainerLow,
                  onTap: () async {
                    final next = await _pickColor(context, title: ModStrings.chatBgColor, initialArgb: p.getChatBgSolidColor());
                    await p.setChatBgSolidColor(next);
                    if (mounted) setState(() {});
                  },
                ),
              ],
              if (bgStyle == 'custom_gradient') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _colorTile(
                      label: ModStrings.chatGradStart,
                      colorArgb: p.getChatBgGradStart(),
                      fallbackColor: const Color(0xFF041C24),
                      onTap: () async {
                        final next = await _pickColor(context, title: ModStrings.chatGradStart, initialArgb: p.getChatBgGradStart());
                        await p.setChatBgGradStart(next);
                        if (mounted) setState(() {});
                      },
                    ),
                    _colorTile(
                      label: ModStrings.chatGradEnd,
                      colorArgb: p.getChatBgGradEnd(),
                      fallbackColor: const Color(0xFF000000),
                      onTap: () async {
                        final next = await _pickColor(context, title: ModStrings.chatGradEnd, initialArgb: p.getChatBgGradEnd());
                        await p.setChatBgGradEnd(next);
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(ModStrings.chatGradAngle, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final a in [
                      (key: 'vertical', label: ModStrings.chatAngleVertical),
                      (key: 'horizontal', label: ModStrings.chatAngleHorizontal),
                      (key: 'diagonal', label: ModStrings.chatAngleDiagonal),
                    ])
                      ChoiceChip(
                        label: Text(a.label),
                        selected: p.getChatBgGradAngle() == a.key,
                        onSelected: (_) async {
                          await p.setChatBgGradAngle(a.key);
                          if (mounted) setState(() {});
                        },
                      ),
                  ],
                ),
              ],
              if (bgStyle == 'custom_image') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => unawaited(_pickWallpaperImage()),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: Text(ModStrings.chatPickWallpaper),
                    ),
                    if (hasWallpaper)
                      OutlinedButton.icon(
                        onPressed: () => unawaited(_removeWallpaper()),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: Text(ModStrings.chatRemoveWallpaper),
                      ),
                  ],
                ),
                if (hasWallpaper) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(ModStrings.chatWallpaperDim, style: Theme.of(context).textTheme.bodySmall),
                      Expanded(
                        child: Slider(
                          min: 0.0,
                          max: 0.85,
                          value: p.getChatWallpaperDim(),
                          onChanged: (v) async {
                            await p.setChatWallpaperDim(v);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                      Text('${(p.getChatWallpaperDim() * 100).round()}%', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                  Row(
                    children: [
                      Text(ModStrings.chatWallpaperBlur, style: Theme.of(context).textTheme.bodySmall),
                      Expanded(
                        child: Slider(
                          min: 0.0,
                          max: 20.0,
                          value: p.getChatWallpaperBlur(),
                          onChanged: (v) async {
                            await p.setChatWallpaperBlur(v);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                      Text('${p.getChatWallpaperBlur().round()}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Text(ModStrings.chatDensity, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(ModStrings.densityCozy),
                    selected: density == 'cozy',
                    onSelected: (_) async {
                      await p.setChatDensity('cozy');
                      if (mounted) setState(() {});
                    },
                  ),
                  ChoiceChip(
                    label: Text(ModStrings.densityCompact),
                    selected: density == 'compact',
                    onSelected: (_) async {
                      await p.setChatDensity('compact');
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(ModStrings.timestampFormatLabel, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(ModStrings.tsExact24),
                    selected: tsFormat == 'exact24',
                    onSelected: (_) async {
                      await p.setTimestampFormat('exact24');
                      if (mounted) setState(() {});
                    },
                  ),
                  ChoiceChip(
                    label: Text(ModStrings.tsExact12),
                    selected: tsFormat == 'exact12',
                    onSelected: (_) async {
                      await p.setTimestampFormat('exact12');
                      if (mounted) setState(() {});
                    },
                  ),
                  ChoiceChip(
                    label: Text(ModStrings.tsRelative),
                    selected: tsFormat == 'relative',
                    onSelected: (_) async {
                      await p.setTimestampFormat('relative');
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RgbSlider extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;

  const _RgbSlider({
    required this.label,
    required this.value,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 12),
          ),
        ),
        Expanded(
          child: Slider(
            min: 0,
            max: 255,
            activeColor: color,
            value: value.toDouble(),
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          ),
        ),
      ],
    );
  }
}
