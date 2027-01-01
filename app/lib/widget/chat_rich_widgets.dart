import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/bidi_helper.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:path_provider/path_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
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

/// Fast O(n) check for markdown, code, math, table, or hex color markers so plain-text messages skip all regex parsing.
bool hasChatRichFormatting(String text) {
  return text.contains('`') || text.contains(r'$') || text.contains('*') || text.contains('_') || text.contains('|') || text.contains('#');
}

/// Lightweight, offline-first chat message renderer supporting:
/// - Fast-path plain text (`BidiAutoText`) when no markdown/code/math markers are present
/// - Fenced `` ```lang ... ``` `` code blocks with `flutter_highlight`, LTR horizontal scroll,
///   language header, Copy button, Save as File button, and collapse/expand (> 20 lines)
/// - Pure-Flutter LTR LaTeX math (`$$...$$` blocks and `$...$` inline) with safe raw fallback
/// - Horizontally scrollable Markdown tables with proper LTR/RTL alignment
/// - Inline `**bold**`, `*italic*`, `_italic_`, `` `code` ``, `#RRGGBB` color chips, and clickable URLs
/// - Partial text selection via `SelectableText.rich`
class LightweightMarkdownText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const LightweightMarkdownText(this.text, {this.style, super.key});

  static final _blockRegex = RegExp(
    r'```([a-zA-Z0-9_+#.-]*)[ \t]*\n?([\s\S]*?)```|\$\$([\s\S]+?)\$\$',
  );
  static final _tableSepRegex = RegExp(r'^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)+\|?\s*$');

  @override
  Widget build(BuildContext context) {
    // Fast-path: keep plain-text messages lightweight with zero regex scanning.
    if (!hasChatRichFormatting(text) && !text.contains('http') && !text.contains('www.')) {
      return BidiAutoText(text, style: style);
    }

    final matches = _blockRegex.allMatches(text).toList();
    if (matches.isEmpty) {
      return _buildTextWithTables(context, text);
    }

    final parts = <Widget>[];
    var cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        final before = text.substring(cursor, m.start).trim();
        if (before.isNotEmpty) parts.add(_buildTextWithTables(context, before));
      }
      final mathContent = m.group(3);
      if (mathContent != null) {
        parts.add(_LatexBlock(formula: mathContent.trim()));
      } else {
        final lang = (m.group(1) ?? '').trim();
        final code = (m.group(2) ?? '').trimRight();
        parts.add(_CollapsibleCodeBlock(code: code, language: lang));
      }
      cursor = m.end;
    }
    if (cursor < text.length) {
      final after = text.substring(cursor).trim();
      if (after.isNotEmpty) parts.add(_buildTextWithTables(context, after));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: parts);
  }

  Widget _buildTextWithTables(BuildContext context, String segment) {
    if (!segment.contains('|') || !segment.contains('\n')) {
      return _InlineFormattedText(raw: segment, style: style);
    }
    final lines = segment.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    final para = <String>[];

    void flushPara() {
      if (para.isNotEmpty) {
        final chunk = para.join('\n').trim();
        if (chunk.isNotEmpty) {
          widgets.add(_InlineFormattedText(raw: chunk, style: style));
        }
        para.clear();
      }
    }

    var i = 0;
    while (i < lines.length) {
      if (i + 1 < lines.length && lines[i].contains('|') && _tableSepRegex.hasMatch(lines[i + 1])) {
        flushPara();
        final tableLines = <String>[lines[i], lines[i + 1]];
        i += 2;
        while (i < lines.length && lines[i].trim().isNotEmpty && lines[i].contains('|')) {
          tableLines.add(lines[i]);
          i++;
        }
        widgets.add(_ChatMarkdownTable(rawLines: tableLines, baseStyle: style));
      } else {
        para.add(lines[i]);
        i++;
      }
    }
    flushPara();

    if (widgets.length == 1) return widgets.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: widgets);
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
    r'(`[^`\n]+`|\$(?!\s*\$)[^$\n]+?\$|\*\*[^*\n]+\*\*|\*[^*\n]+\*|_[^_\n]+_|#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?\b|(?:https?://|www\.)[^\s<>"]+)',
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

  Color? _parseHexColor(String token) {
    final hex = token.replaceFirst('#', '');
    if (hex.length == 6) {
      final val = int.tryParse('FF$hex', radix: 16);
      return val != null ? Color(val) : null;
    }
    if (hex.length == 8) {
      final val = int.tryParse(hex, radix: 16);
      return val != null ? Color(val) : null;
    }
    return null;
  }

  static final _ltrRunRegex = RegExp(
    r'\$\d+(?:[.,]\d+)*|[A-Za-z][A-Za-z0-9_./:-]*(?:\s*\([0-9A-Za-z.+_-]+\))?(?:[+]{1,2}|#|\(\)|;)?',
  );

  String _isolateLtrRuns(String segment, bool isRtl) {
    if (!isRtl || !segment.contains(RegExp(r'[A-Za-z$]'))) {
      return segment;
    }
    return segment.replaceAllMapped(_ltrRunRegex, (m) => '\u2066${m.group(0)}\u2069');
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final raw = widget.raw;
    final lineDir = detectLineDirection(raw);
    final isRtl = lineDir == TextDirection.rtl;
    final matches = _tokenRegex.allMatches(raw).toList();
    if (matches.isEmpty) {
      return BidiAutoText(_isolateLtrRuns(raw, isRtl), style: widget.style, selectable: true);
    }

    final baseStyle = widget.style ?? DefaultTextStyle.of(context).style;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final linkColor = isDark ? const Color(0xFF00E5FF) : Theme.of(context).colorScheme.primary;
    final mathColor = isDark ? const Color(0xFFA5D6FF) : Theme.of(context).colorScheme.primary;
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: _isolateLtrRuns(raw.substring(cursor, m.start), isRtl)));
      }
      final tok = m.group(0)!;
      final lowerTok = tok.toLowerCase();
      if (tok.startsWith('`')) {
        final codeText = tok.substring(1, tok.length - 1);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  codeText,
                  textDirection: TextDirection.ltr,
                  style: baseStyle.copyWith(
                    fontFamily: 'monospace',
                    fontSize: (baseStyle.fontSize ?? 14) - 0.5,
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (tok.startsWith(r'$') && tok.endsWith(r'$') && tok.length > 2) {
        final expr = tok.substring(1, tok.length - 1).trim();
        if (expr.isEmpty || (RegExp(r'^\d').hasMatch(expr) && !expr.contains(r'\') && !RegExp(r'[=+\-*/^_{}()<>]').hasMatch(expr))) {
          spans.add(TextSpan(text: _isolateLtrRuns(tok, isRtl)));
          cursor = m.end;
          continue;
        }
        final mathTextStyle = baseStyle.copyWith(color: mathColor);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Math.tex(
                  expr,
                  mathStyle: MathStyle.text,
                  textStyle: mathTextStyle,
                  onErrorFallback: (_) => Text(
                    expr,
                    textDirection: TextDirection.ltr,
                    style: baseStyle.copyWith(
                      fontFamily: 'monospace',
                      color: mathColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (tok.startsWith('#') && _parseHexColor(tok) != null) {
        final swatchColor = _parseHexColor(tok)!;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 1.5),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: swatchColor,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: isDark ? Colors.white54 : Colors.black26,
                          width: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      tok,
                      textDirection: TextDirection.ltr,
                      style: baseStyle.copyWith(
                        fontFamily: 'monospace',
                        fontSize: (baseStyle.fontSize ?? 14) - 0.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      } else if (tok.startsWith('**') && tok.endsWith('**') && tok.length > 4) {
        spans.add(
          TextSpan(
            text: _isolateLtrRuns(tok.substring(2, tok.length - 2), isRtl),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      } else if (tok.startsWith('*') && tok.endsWith('*') && tok.length > 2) {
        spans.add(
          TextSpan(
            text: _isolateLtrRuns(tok.substring(1, tok.length - 1), isRtl),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else if (tok.startsWith('_') && tok.endsWith('_') && tok.length > 2) {
        spans.add(
          TextSpan(
            text: _isolateLtrRuns(tok.substring(1, tok.length - 1), isRtl),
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
            text: '\u2066$trimmed\u2069',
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
        spans.add(TextSpan(text: _isolateLtrRuns(tok, isRtl)));
      }
      cursor = m.end;
    }
    if (cursor < raw.length) {
      spans.add(TextSpan(text: _isolateLtrRuns(raw.substring(cursor), isRtl)));
    }

    return Directionality(
      textDirection: lineDir,
      child: SelectableText.rich(
        TextSpan(style: baseStyle.copyWith(height: 1.45), children: spans),
        textAlign: TextAlign.start,
        textDirection: lineDir,
      ),
    );
  }
}

class _LatexBlock extends StatelessWidget {
  final String formula;

  const _LatexBlock({required this.formula});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mathColor = isDark ? const Color(0xFFA5D6FF) : colors.primary;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        alignment: Alignment.centerLeft,
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: isDark ? 0.12 : 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Math.tex(
              formula,
              mathStyle: MathStyle.display,
              textStyle: TextStyle(
                fontSize: 15.5,
                color: mathColor,
              ),
              onErrorFallback: (_) => SelectableText(
                formula,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  height: 1.45,
                  color: mathColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatMarkdownTable extends StatelessWidget {
  final List<String> rawLines;
  final TextStyle? baseStyle;

  const _ChatMarkdownTable({
    required this.rawLines,
    this.baseStyle,
  });

  List<String> _splitRow(String line) {
    var t = line.trim();
    if (t.startsWith('|')) t = t.substring(1);
    if (t.endsWith('|')) t = t.substring(0, t.length - 1);
    return t.split('|').map((c) => c.trim()).toList();
  }

  Widget _buildCell(String raw, TextStyle style, TextDirection tableDir, {bool isHeader = false}) {
    final hasMathOrCode = raw.contains(r'$') || raw.contains('`');
    final scrollDir = hasMathOrCode ? TextDirection.ltr : tableDir;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: isHeader ? 8 : 7),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Directionality(
          textDirection: scrollDir,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _InlineFormattedText(
              raw: raw,
              style: style,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (rawLines.length < 2) return const SizedBox.shrink();
    final headers = _splitRow(rawLines.first);
    final rows = rawLines.skip(2).map(_splitRow).toList();
    final colCount = headers.length;
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = baseStyle ?? DefaultTextStyle.of(context).style;
    final headerStyle = style.copyWith(fontWeight: FontWeight.w700, fontSize: (style.fontSize ?? 14) - 0.5);
    final cellStyle = style.copyWith(fontSize: (style.fontSize ?? 14) - 0.5);
    final dir = detectLineDirection(rawLines.first);
    final dividerColor = colors.outlineVariant.withValues(alpha: 0.35);

    return Directionality(
      textDirection: dir,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(
              horizontalInside: BorderSide(color: dividerColor, width: 0.8),
            ),
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : colors.surfaceContainerHighest,
                ),
                children: [
                  for (final h in headers) _buildCell(h, headerStyle, dir, isHeader: true),
                ],
              ),
              for (final row in rows)
                TableRow(
                  children: [
                    for (var c = 0; c < colCount; c++) _buildCell(c < row.length ? row[c] : '', cellStyle, dir),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollapsibleCodeBlock extends StatefulWidget {
  final String code;
  final String language;

  const _CollapsibleCodeBlock({
    required this.code,
    this.language = '',
  });

  @override
  State<_CollapsibleCodeBlock> createState() => _CollapsibleCodeBlockState();
}

class _CollapsibleCodeBlockState extends State<_CollapsibleCodeBlock> {
  static const _maxCollapsedLines = 20;
  bool _expanded = false;
  bool _copied = false;
  bool _saving = false;

  static const _langExtensions = <String, String>{
    'dart': 'dart',
    'python': 'py',
    'py': 'py',
    'cpp': 'cpp',
    'c++': 'cpp',
    'cc': 'cpp',
    'c': 'c',
    'h': 'h',
    'java': 'java',
    'kotlin': 'kt',
    'kt': 'kt',
    'javascript': 'js',
    'js': 'js',
    'typescript': 'ts',
    'ts': 'ts',
    'html': 'html',
    'css': 'css',
    'json': 'json',
    'yaml': 'yaml',
    'yml': 'yaml',
    'xml': 'xml',
    'sql': 'sql',
    'bash': 'sh',
    'sh': 'sh',
    'shell': 'sh',
    'markdown': 'md',
    'md': 'md',
    'rust': 'rs',
    'rs': 'rs',
    'go': 'go',
    'php': 'php',
    'ruby': 'rb',
    'rb': 'rb',
    'csharp': 'cs',
    'cs': 'cs',
    'swift': 'swift',
  };

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ModStrings.copied), duration: const Duration(seconds: 1)),
    );
    unawaited(
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _copied = false);
      }),
    );
  }

  Future<void> _saveCodeAsFile() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final settings = context.ref.read(settingsProvider);
      final basePath = settings.destination ?? await getDefaultDestinationDirectory();
      final targetDirPath = await resolveVeSecSaveDirectory(
        basePath: basePath,
        autoSort: settings.sortFilesByType,
        category: 'Docs',
      );
      var targetDir = Directory(targetDirPath);
      if (!await targetDir.exists()) {
        targetDir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      }
      final ext = _langExtensions[widget.language.toLowerCase()] ?? 'txt';
      final fileName = 'vesec_code_${DateTime.now().millisecondsSinceEpoch}.$ext';
      final outFile = File('${targetDir.path}${Platform.pathSeparator}$fileName');
      await outFile.writeAsString(widget.code, flush: true);
      if (mounted) {
        final shortLabel = settings.sortFilesByType ? 'VeSec/Docs/$fileName' : 'VeSec/$fileName';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حفظ الكود في: $shortLabel')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ ملف الكود')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.code.split('\n');
    final isLong = lines.length > _maxCollapsedLines;
    final displayCode = (isLong && !_expanded) ? lines.take(_maxCollapsedLines).join('\n') : widget.code;
    final langLabel = widget.language.isNotEmpty ? widget.language.toLowerCase() : 'code';

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF282C34),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                color: const Color(0xFF21252B),
                child: Row(
                  children: [
                    Text(
                      langLabel,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9DA5B4),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: _saving ? null : () => unawaited(_saveCodeAsFile()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.save_alt_rounded,
                              size: 13,
                              color: _saving ? Colors.white38 : const Color(0xFF9DA5B4),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'حفظ كملف',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _saving ? Colors.white38 : const Color(0xFF9DA5B4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => unawaited(_copyCode()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _copied ? Icons.check_rounded : Icons.copy_rounded,
                              size: 13,
                              color: _copied ? Colors.greenAccent : const Color(0xFF9DA5B4),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _copied ? ModStrings.copied : ModStrings.copy,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _copied ? Colors.greenAccent : const Color(0xFF9DA5B4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SelectionArea(
                  child: widget.language.isNotEmpty
                      ? HighlightView(
                          displayCode,
                          language: widget.language.toLowerCase(),
                          theme: atomOneDarkTheme,
                          padding: const EdgeInsets.all(10),
                          textStyle: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.45),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(
                            displayCode,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.45, color: Color(0xFFABB2BF)),
                          ),
                        ),
                ),
              ),
              if (isLong)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded ? ModStrings.collapseCode : '${ModStrings.showFullCode} (${lines.length})',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF61AFEF)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
