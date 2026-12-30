import 'dart:async';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/util/bidi_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:url_launcher/url_launcher.dart';

const quickReactionEmojis = ['👍', '❤️', '😂', '✅', '🔥'];

/// Animated three-dot "Typing..." / "يكتب الآن..." indicator.
class TypingIndicatorDots extends StatefulWidget {
  const TypingIndicatorDots({super.key});

  @override
  State<TypingIndicatorDots> createState() => _TypingIndicatorDotsState();
}

class _TypingIndicatorDotsState extends State<TypingIndicatorDots> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(ModStrings.typingIndicator, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
        const SizedBox(width: 6),
        AnimatedBuilder(
          animation: _controller,
          builder: (_, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final phase = (_controller.value - i * 0.2) % 1.0;
                final dy = phase < 0.5 ? -3.0 * (phase * 2) : -3.0 * ((1.0 - phase) * 2);
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(color: primary, shape: BoxShape.circle),
                  ),
                );
              }),
            );
          },
        ),
      ],
    );
  }
}

/// Animated sent/delivered/read status ticks with smooth fade transitions.
class MessageStatusTicks extends StatelessWidget {
  final bool isDelivered;
  final bool isRead;

  const MessageStatusTicks({this.isDelivered = true, this.isRead = false, super.key});

  @override
  Widget build(BuildContext context) {
    final icon = isDelivered || isRead ? Icons.done_all : Icons.done;
    final color = isRead ? Theme.of(context).colorScheme.primary : Colors.grey;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Icon(icon, key: ValueKey('${isDelivered}_$isRead'), size: 13, color: color),
    );
  }
}

/// Displays emoji reaction pills beneath a chat bubble with subtle scale bounce.
class EmojiReactionPills extends StatelessWidget {
  final List<String> reactions;
  final ValueChanged<String> onTapEmoji;

  const EmojiReactionPills({required this.reactions, required this.onTapEmoji, super.key});

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 4,
        children: reactions.map((emoji) {
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1.0),
            duration: const Duration(milliseconds: 220),
            curve: Curves.elasticOut,
            builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onTapEmoji(emoji),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 12)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Spoiler blur overlay that reveals smoothly on tap.
class SpoilerBlurText extends StatefulWidget {
  final Widget child;

  const SpoilerBlurText({required this.child, super.key});

  @override
  State<SpoilerBlurText> createState() => _SpoilerBlurTextState();
}

class _SpoilerBlurTextState extends State<SpoilerBlurText> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    if (_revealed) return widget.child;
    return GestureDetector(
      onTap: () => setState(() => _revealed = true),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
              child: widget.child,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(ModStrings.tapToRevealSpoiler, style: const TextStyle(fontSize: 11, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight Markdown renderer supporting fenced ```code``` blocks (with Copy button),
/// `*bold*`, `_italic_`, and inline `` `code` ``.
class LightweightMarkdownText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const LightweightMarkdownText(this.text, {this.style, super.key});

  @override
  Widget build(BuildContext context) {
    final codeBlockRegex = RegExp(r'```[\w]*\n?([\s\S]*?)```');
    final matches = codeBlockRegex.allMatches(text).toList();
    if (matches.isEmpty) {
      return _buildInline(context, text);
    }

    final parts = <Widget>[];
    var cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        final before = text.substring(cursor, m.start).trim();
        if (before.isNotEmpty) parts.add(_buildInline(context, before));
      }
      final code = (m.group(1) ?? '').trimRight();
      parts.add(_CollapsibleCodeBlock(code: code));
      cursor = m.end;
    }
    if (cursor < text.length) {
      final after = text.substring(cursor).trim();
      if (after.isNotEmpty) parts.add(_buildInline(context, after));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: parts);
  }

  Widget _buildInline(BuildContext context, String raw) {
    return _InlineFormattedText(raw: raw, style: style);
  }
}

class _InlineFormattedText extends StatefulWidget {
  final String raw;
  final TextStyle? style;

  const _InlineFormattedText({required this.raw, this.style});

  @override
  State<_InlineFormattedText> createState() => _InlineFormattedTextState();
}

class _InlineFormattedTextState extends State<_InlineFormattedText> {
  static final _tokenRegex = RegExp(
    r'(`[^`]+`|\*[^*]+\*|_[^_]+_|(?:https?://|www\.)[^\s<>"]+)',
    caseSensitive: false,
  );
  static final _trailingPunctuation = RegExp(r'[.,;!?\)\]]+$');

  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    super.dispose();
  }

  Future<void> _openUrl(String rawUrl) async {
    final normalized = rawUrl.toLowerCase().startsWith('www.') ? 'https://$rawUrl' : rawUrl;
    final uri = Uri.tryParse(normalized);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final raw = widget.raw;
    final matches = _tokenRegex.allMatches(raw).toList();
    if (matches.isEmpty) {
      return BidiAutoText(raw, style: widget.style);
    }

    final baseStyle = widget.style ?? DefaultTextStyle.of(context).style;
    final linkColor = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF00E5FF) : Theme.of(context).colorScheme.primary;
    final spans = <TextSpan>[];
    var cursor = 0;

    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: raw.substring(cursor, m.start)));
      }
      final tok = m.group(0)!;
      final lowerTok = tok.toLowerCase();
      if (tok.startsWith('`')) {
        spans.add(
          TextSpan(
            text: tok.substring(1, tok.length - 1),
            style: const TextStyle(fontFamily: 'monospace', backgroundColor: Colors.black38),
          ),
        );
      } else if (tok.startsWith('*')) {
        spans.add(
          TextSpan(
            text: tok.substring(1, tok.length - 1),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      } else if (tok.startsWith('_')) {
        spans.add(
          TextSpan(
            text: tok.substring(1, tok.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else if (lowerTok.startsWith('http://') || lowerTok.startsWith('https://') || lowerTok.startsWith('www.')) {
        final trimmed = tok.replaceFirst(_trailingPunctuation, '');
        final trailing = tok.substring(trimmed.length);
        final recognizer = TapGestureRecognizer()..onTap = () => unawaited(_openUrl(trimmed));
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: trimmed,
            style: TextStyle(
              color: linkColor,
              decoration: TextDecoration.underline,
              decorationColor: linkColor,
            ),
            recognizer: recognizer,
          ),
        );
        if (trailing.isNotEmpty) {
          spans.add(TextSpan(text: trailing));
        }
      } else {
        spans.add(TextSpan(text: tok));
      }
      cursor = m.end;
    }
    if (cursor < raw.length) {
      spans.add(TextSpan(text: raw.substring(cursor)));
    }

    return Directionality(
      textDirection: detectLineDirection(raw),
      child: RichText(
        softWrap: true,
        text: TextSpan(style: baseStyle, children: spans),
      ),
    );
  }
}

class _CollapsibleCodeBlock extends StatefulWidget {
  final String code;

  const _CollapsibleCodeBlock({required this.code});

  @override
  State<_CollapsibleCodeBlock> createState() => _CollapsibleCodeBlockState();
}

class _CollapsibleCodeBlockState extends State<_CollapsibleCodeBlock> {
  static const _maxCollapsedLines = 12;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final lines = widget.code.split('\n');
    final isLong = lines.length > _maxCollapsedLines;
    final displayCode = (isLong && !_expanded) ? lines.take(_maxCollapsedLines).join('\n') : widget.code;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 28),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      displayCode,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: Color(0xFFE0E0E0)),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: -6,
                  end: -6,
                  child: IconButton(
                    icon: const Icon(Icons.copy, size: 14),
                    visualDensity: VisualDensity.compact,
                    tooltip: ModStrings.copy,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: widget.code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(ModStrings.copied), duration: const Duration(seconds: 1)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            if (isLong)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 4)),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(
                    _expanded ? ModStrings.collapseCode : '${ModStrings.showFullCode} (${lines.length})',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
