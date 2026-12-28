import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Shared background painter used by both [ChatTab] and [ChatThemeSheet] live preview.
/// Supports `dotted`, `lines`, and subtle WhatsApp-style `doodle` patterns.
class ChatWallpaperPainter extends CustomPainter {
  final String style;
  final bool isDark;

  const ChatWallpaperPainter({required this.style, required this.isDark});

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
            // Subtle chat bubble outline
            canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 18, height: 12), const Radius.circular(4)),
              stroke,
            );
          } else if (kind == 1) {
            // Small paper plane / triangle
            final path = Path()
              ..moveTo(c.dx - 7, c.dy + 4)
              ..lineTo(c.dx + 8, c.dy - 4)
              ..lineTo(c.dx - 1, c.dy + 8)
              ..close();
            canvas.drawPath(path, stroke);
          } else if (kind == 2) {
            // Ring / circle
            canvas.drawCircle(c, 6.5, stroke);
          } else {
            // Subtle plus / sparkle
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
    }
  }

  @override
  bool shouldRepaint(covariant ChatWallpaperPainter oldDelegate) {
    return oldDelegate.style != style || oldDelegate.isDark != isDark;
  }
}

/// Modal bottom sheet letting users customize Chat bubble shape, gradient,
/// wallpaper/background style, density, and timestamp format with a live preview.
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

    final radius = switch (bubbleStyle) {
      'sharp' => BorderRadius.circular(4),
      'glass' => BorderRadius.circular(14),
      _ => BorderRadius.circular(18),
    };

    BoxDecoration sentDecoration;
    BoxDecoration recvDecoration;
    if (bubbleStyle == 'glass') {
      sentDecoration = BoxDecoration(
        color: colors.primary.withValues(alpha: isDark ? 0.22 : 0.16),
        borderRadius: radius,
        border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
      );
      recvDecoration = BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
        borderRadius: radius,
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.10)),
      );
    } else {
      sentDecoration = BoxDecoration(
        gradient: useGradient
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [colors.primary.withValues(alpha: 0.85), const Color(0xFF00B8D4).withValues(alpha: 0.70)]
                    : [colors.primaryContainer, colors.secondaryContainer],
              )
            : null,
        color: useGradient ? null : colors.primaryContainer,
        borderRadius: radius,
      );
      recvDecoration = BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: radius,
        border: isDark ? Border.all(color: Colors.white.withValues(alpha: 0.08)) : null,
      );
    }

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
                  Text(ModStrings.sampleIncomingMsg, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 2),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(sampleTime, style: const TextStyle(fontSize: 10, color: Colors.grey)),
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
                  Text(ModStrings.sampleOutgoingMsg, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 2),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(sampleTime, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                        const SizedBox(width: 4),
                        Icon(Icons.done_all, size: 12, color: colors.primary),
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

    Widget previewBg = previewContent;
    if (bgStyle == 'dotted' || bgStyle == 'lines' || bgStyle == 'doodle') {
      previewBg = CustomPaint(
        painter: ChatWallpaperPainter(style: bgStyle, isDark: isDark),
        child: previewContent,
      );
    } else if (bgStyle == 'gradient') {
      previewBg = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF000000), Color(0xFF041C24), Color(0xFF000000)]
                : [colors.surface, colors.primaryContainer.withValues(alpha: 0.25), colors.surface],
          ),
        ),
        child: previewContent,
      );
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
