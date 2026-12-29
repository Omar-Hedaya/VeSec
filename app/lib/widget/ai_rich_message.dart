import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:url_launcher/url_launcher.dart';

/// Rich, cross-platform (Android + Windows) renderer for AI assistant responses.
/// Supports Markdown headings, bold/italic/strikethrough, inline code, lists,
/// blockquotes, horizontal rules, horizontally scrollable tables, LTR LaTeX math
/// blocks/inline formulas, and dark syntax-highlighted fenced code blocks with
/// a Copy Code button — with zero extra native/pub dependencies.
class AiRichMessage extends StatelessWidget {
  final String text;
  final TextStyle? baseStyle;

  const AiRichMessage({
    required this.text,
    this.baseStyle,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final defaultStyle = baseStyle ?? Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.55) ?? const TextStyle(height: 1.55);
    final blocks = _parseBlocks(text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _buildBlock(context, blocks[i], defaultStyle),
        ],
      ],
    );
  }

  Widget _buildBlock(BuildContext context, _MdBlock block, TextStyle baseStyle) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (block.type) {
      case _MdBlockType.code:
        return _SyntaxCodeBlock(code: block.content, language: block.meta);
      case _MdBlockType.math:
        return _LatexBlock(formula: block.content);
      case _MdBlockType.table:
        return _MarkdownTable(rawLines: block.lines, baseStyle: baseStyle);
      case _MdBlockType.hr:
        return Divider(height: 12, color: colors.outlineVariant.withValues(alpha: 0.45));
      case _MdBlockType.heading:
        final level = block.level.clamp(1, 4);
        final fontSize = switch (level) {
          1 => (baseStyle.fontSize ?? 14) + 6,
          2 => (baseStyle.fontSize ?? 14) + 4,
          3 => (baseStyle.fontSize ?? 14) + 2,
          _ => (baseStyle.fontSize ?? 14) + 1,
        };
        return _RichInlineText(
          text: block.content,
          baseStyle: baseStyle.copyWith(fontSize: fontSize, fontWeight: FontWeight.w700, height: 1.35),
        );
      case _MdBlockType.quote:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.04) : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(8),
            border: BorderDirectional(
              start: BorderSide(color: colors.primary.withValues(alpha: 0.75), width: 3),
            ),
          ),
          child: _RichInlineText(
            text: block.content,
            baseStyle: baseStyle.copyWith(color: colors.onSurfaceVariant, fontStyle: FontStyle.italic),
          ),
        );
      case _MdBlockType.bulletItem:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '•  ',
                style: baseStyle.copyWith(color: colors.primary, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: _RichInlineText(text: block.content, baseStyle: baseStyle),
            ),
          ],
        );
      case _MdBlockType.numberedItem:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6, top: 0.5),
              child: Text(
                '${block.meta}.',
                style: baseStyle.copyWith(color: colors.primary, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: _RichInlineText(text: block.content, baseStyle: baseStyle),
            ),
          ],
        );
      case _MdBlockType.paragraph:
        return _RichInlineText(text: block.content, baseStyle: baseStyle);
    }
  }
}

enum _MdBlockType { paragraph, heading, code, math, table, quote, bulletItem, numberedItem, hr }

class _MdBlock {
  final _MdBlockType type;
  final String content;
  final String meta;
  final int level;
  final List<String> lines;

  const _MdBlock({
    required this.type,
    this.content = '',
    this.meta = '',
    this.level = 0,
    this.lines = const [],
  });
}

List<_MdBlock> _parseBlocks(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').split('\n');
  final blocks = <_MdBlock>[];
  final para = <String>[];

  void flushPara() {
    if (para.isNotEmpty) {
      blocks.add(_MdBlock(type: _MdBlockType.paragraph, content: para.join('\n').trimRight()));
      para.clear();
    }
  }

  final headingRe = RegExp(r'^(#{1,6})\s+(.*)$');
  final bulletRe = RegExp(r'^\s*[-*•]\s+(.*)$');
  final numberedRe = RegExp(r'^\s*(\d+)[.)]\s+(.*)$');
  final hrRe = RegExp(r'^\s*(?:---+|\*\*\*+|___+)\s*$');

  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();

    // Fenced code block: ```lang ... ```
    if (trimmed.startsWith('```')) {
      flushPara();
      final lang = trimmed.substring(3).trim();
      final codeLines = <String>[];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        codeLines.add(lines[i]);
        i++;
      }
      if (i < lines.length) i++;
      blocks.add(_MdBlock(type: _MdBlockType.code, content: codeLines.join('\n'), meta: lang));
      continue;
    }

    // Display math block: $$ ... $$ or \[ ... \]
    if (trimmed.startsWith(r'$$') || trimmed.startsWith(r'\[')) {
      flushPara();
      final closeToken = trimmed.startsWith(r'$$') ? r'$$' : r'\]';
      final startTokenLen = 2;
      final rest = trimmed.substring(startTokenLen);
      if (rest.endsWith(closeToken) && rest.length >= closeToken.length) {
        final single = rest.substring(0, rest.length - closeToken.length).trim();
        blocks.add(_MdBlock(type: _MdBlockType.math, content: single));
        i++;
        continue;
      }
      final mathLines = <String>[if (rest.trim().isNotEmpty) rest];
      i++;
      while (i < lines.length) {
        final t = lines[i].trim();
        if (t.endsWith(closeToken)) {
          final before = t.substring(0, t.length - closeToken.length).trim();
          if (before.isNotEmpty) mathLines.add(before);
          i++;
          break;
        }
        mathLines.add(lines[i]);
        i++;
      }
      blocks.add(_MdBlock(type: _MdBlockType.math, content: mathLines.join('\n').trim()));
      continue;
    }

    // Markdown table: line with | followed by separator | --- |
    if (trimmed.contains('|') && i + 1 < lines.length && _isTableSeparator(lines[i + 1])) {
      flushPara();
      final tableLines = <String>[line, lines[i + 1]];
      i += 2;
      while (i < lines.length && lines[i].trim().contains('|') && lines[i].trim().isNotEmpty) {
        tableLines.add(lines[i]);
        i++;
      }
      blocks.add(_MdBlock(type: _MdBlockType.table, lines: tableLines));
      continue;
    }

    if (trimmed.isEmpty) {
      flushPara();
      i++;
      continue;
    }

    if (hrRe.hasMatch(trimmed)) {
      flushPara();
      blocks.add(const _MdBlock(type: _MdBlockType.hr));
      i++;
      continue;
    }

    final hMatch = headingRe.firstMatch(line);
    if (hMatch != null) {
      flushPara();
      blocks.add(
        _MdBlock(
          type: _MdBlockType.heading,
          level: hMatch.group(1)!.length,
          content: hMatch.group(2)!.trim(),
        ),
      );
      i++;
      continue;
    }

    if (trimmed.startsWith('> ')) {
      flushPara();
      final qLines = <String>[trimmed.substring(2)];
      i++;
      while (i < lines.length && lines[i].trim().startsWith('> ')) {
        qLines.add(lines[i].trim().substring(2));
        i++;
      }
      blocks.add(_MdBlock(type: _MdBlockType.quote, content: qLines.join('\n')));
      continue;
    }

    final bMatch = bulletRe.firstMatch(line);
    if (bMatch != null) {
      flushPara();
      blocks.add(_MdBlock(type: _MdBlockType.bulletItem, content: bMatch.group(1)!));
      i++;
      continue;
    }

    final nMatch = numberedRe.firstMatch(line);
    if (nMatch != null) {
      flushPara();
      blocks.add(_MdBlock(type: _MdBlockType.numberedItem, meta: nMatch.group(1)!, content: nMatch.group(2)!));
      i++;
      continue;
    }

    para.add(line);
    i++;
  }

  flushPara();
  return blocks;
}

bool _isTableSeparator(String line) {
  final t = line.trim();
  if (!t.contains('|') && !t.contains('-')) return false;
  return RegExp(r'^\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)+\|?$').hasMatch(t);
}

class _RichInlineText extends StatelessWidget {
  final String text;
  final TextStyle baseStyle;

  const _RichInlineText({
    required this.text,
    required this.baseStyle,
  });

  @override
  Widget build(BuildContext context) {
    final spans = _buildInlineSpans(context, text, baseStyle);
    return SelectableText.rich(
      TextSpan(style: baseStyle, children: spans),
      strutStyle: StrutStyle.fromTextStyle(baseStyle),
    );
  }
}

List<InlineSpan> _buildInlineSpans(BuildContext context, String input, TextStyle baseStyle) {
  final colors = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final spans = <InlineSpan>[];

  // Order matters: inline code, markdown links, bare URLs, inline math $...$, bold **...**, italic *...*, strikethrough ~~...~~
  final tokenRe = RegExp(
    r'(`[^`\n]+`|\[[^\]\n]+\]\(https?://[^\s)]+\)|https?://[^\s<>()]+|\$[^$\n]+\$|\*\*[^*\n]+?\*\*|__[^_\n]+?__|~~[^~\n]+?~~|\*[^*\n]+?\*)',
  );
  final mdLinkRe = RegExp(r'^\[([^\]]+)\]\((https?://[^\s)]+)\)$');

  var pos = 0;
  for (final m in tokenRe.allMatches(input)) {
    if (m.start > pos) {
      spans.add(TextSpan(text: input.substring(pos, m.start)));
    }
    final tok = m.group(0)!;
    final linkMatch = mdLinkRe.firstMatch(tok);
    if (linkMatch != null || tok.startsWith('http://') || tok.startsWith('https://')) {
      final label = linkMatch != null ? linkMatch.group(1)! : tok;
      final url = linkMatch != null ? linkMatch.group(2)! : tok;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: InkWell(
            onTap: () async {
              try {
                await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              } catch (_) {}
            },
            child: Text(
              label,
              style: baseStyle.copyWith(
                color: colors.primary,
                decoration: TextDecoration.underline,
                decorationColor: colors.primary,
              ),
            ),
          ),
        ),
      );
    } else if (tok.startsWith('`') && tok.endsWith('`')) {
      final inner = tok.substring(1, tok.length - 1);
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.10) : colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                inner,
                style: baseStyle.copyWith(
                  fontFamily: 'monospace',
                  fontSize: (baseStyle.fontSize ?? 14) - 1,
                  color: isDark ? const Color(0xFF79C0FF) : colors.primary,
                ),
              ),
            ),
          ),
        ),
      );
    } else if (tok.startsWith(r'$') && tok.endsWith(r'$')) {
      final inner = _renderLatexUnicode(tok.substring(1, tok.length - 1));
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                inner,
                style: baseStyle.copyWith(
                  fontFamily: 'monospace',
                  fontSize: (baseStyle.fontSize ?? 14) - 0.5,
                  color: isDark ? const Color(0xFFA5D6FF) : colors.primary,
                ),
              ),
            ),
          ),
        ),
      );
    } else if ((tok.startsWith('**') && tok.endsWith('**')) || (tok.startsWith('__') && tok.endsWith('__'))) {
      spans.add(
        TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: baseStyle.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    } else if (tok.startsWith('~~') && tok.endsWith('~~')) {
      spans.add(
        TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: baseStyle.copyWith(decoration: TextDecoration.lineThrough, color: colors.onSurfaceVariant),
        ),
      );
    } else if (tok.startsWith('*') && tok.endsWith('*')) {
      spans.add(
        TextSpan(
          text: tok.substring(1, tok.length - 1),
          style: baseStyle.copyWith(fontStyle: FontStyle.italic),
        ),
      );
    } else {
      spans.add(TextSpan(text: tok));
    }
    pos = m.end;
  }

  if (pos < input.length) {
    spans.add(TextSpan(text: input.substring(pos)));
  }
  return spans;
}

/// Converts common LaTeX commands into crisp Unicode math notation for zero-dependency rendering.
String _renderLatexUnicode(String raw) {
  var s = raw.trim();
  s = s.replaceAllMapped(RegExp(r'\\frac\{([^{}]+)\}\{([^{}]+)\}'), (m) => '(${m.group(1)})/(${m.group(2)})');
  s = s.replaceAllMapped(RegExp(r'\\sqrt\{([^{}]+)\}'), (m) => '√(${m.group(1)})');
  s = s.replaceAllMapped(RegExp(r'\\text\{([^{}]+)\}'), (m) => m.group(1) ?? '');
  s = s.replaceAllMapped(RegExp(r'\\mathrm\{([^{}]+)\}'), (m) => m.group(1) ?? '');
  s = s.replaceAllMapped(RegExp(r'\\mathbf\{([^{}]+)\}'), (m) => m.group(1) ?? '');

  const replacements = <String, String>{
    r'\alpha': 'α',
    r'\beta': 'β',
    r'\gamma': 'γ',
    r'\delta': 'δ',
    r'\epsilon': 'ε',
    r'\theta': 'θ',
    r'\lambda': 'λ',
    r'\mu': 'μ',
    r'\pi': 'π',
    r'\sigma': 'σ',
    r'\phi': 'φ',
    r'\omega': 'ω',
    r'\Delta': 'Δ',
    r'\Sigma': '∑',
    r'\Omega': 'Ω',
    r'\sum': '∑',
    r'\prod': '∏',
    r'\int': '∫',
    r'\infty': '∞',
    r'\pm': '±',
    r'\times': '×',
    r'\cdot': '·',
    r'\div': '÷',
    r'\leq': '≤',
    r'\le': '≤',
    r'\geq': '≥',
    r'\ge': '≥',
    r'\neq': '≠',
    r'\ne': '≠',
    r'\approx': '≈',
    r'\equiv': '≡',
    r'\rightarrow': '→',
    r'\to': '→',
    r'\leftarrow': '←',
    r'\Rightarrow': '⇒',
    r'\Leftrightarrow': '⇔',
    r'\in': '∈',
    r'\notin': '∉',
    r'\subset': '⊂',
    r'\forall': '∀',
    r'\exists': '∃',
    r'\partial': '∂',
    r'\nabla': '∇',
    r'\ldots': '…',
    r'\cdots': '⋯',
    r'\left': '',
    r'\right': '',
  };
  replacements.forEach((k, v) {
    s = s.replaceAll(k, v);
  });

  const supMap = {'0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹', '+': '⁺', '-': '⁻', 'n': 'ⁿ'};
  s = s.replaceAllMapped(RegExp(r'\^([0-9+\-n])'), (m) => supMap[m.group(1)!] ?? '^${m.group(1)}');
  return s;
}

class _LatexBlock extends StatelessWidget {
  final String formula;

  const _LatexBlock({required this.formula});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final formatted = _renderLatexUnicode(formula);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: isDark ? 0.10 : 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SelectableText(
            formatted,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              height: 1.45,
              color: isDark ? const Color(0xFFA5D6FF) : colors.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkdownTable extends StatelessWidget {
  final List<String> rawLines;
  final TextStyle baseStyle;

  const _MarkdownTable({
    required this.rawLines,
    required this.baseStyle,
  });

  List<String> _splitRow(String line) {
    var t = line.trim();
    if (t.startsWith('|')) t = t.substring(1);
    if (t.endsWith('|')) t = t.substring(0, t.length - 1);
    return t.split('|').map((c) => c.trim()).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (rawLines.length < 2) return const SizedBox.shrink();
    final headers = _splitRow(rawLines.first);
    final rows = rawLines.skip(2).map(_splitRow).toList();
    final colCount = headers.length;
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: DataTable(
          headingRowHeight: 38,
          dataRowMinHeight: 34,
          dataRowMaxHeight: 72,
          horizontalMargin: 12,
          columnSpacing: 18,
          headingRowColor: WidgetStatePropertyAll(
            isDark ? Colors.white.withValues(alpha: 0.07) : colors.surfaceContainerHighest,
          ),
          columns: [
            for (final h in headers)
              DataColumn(
                label: Text(
                  h,
                  style: baseStyle.copyWith(fontWeight: FontWeight.w700, fontSize: (baseStyle.fontSize ?? 14) - 0.5),
                ),
              ),
          ],
          rows: [
            for (final row in rows)
              DataRow(
                cells: [
                  for (var c = 0; c < colCount; c++)
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 240),
                        child: Text(
                          c < row.length ? row[c] : '',
                          softWrap: true,
                          style: baseStyle.copyWith(fontSize: (baseStyle.fontSize ?? 14) - 0.5),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SyntaxCodeBlock extends StatefulWidget {
  final String code;
  final String language;

  const _SyntaxCodeBlock({
    required this.code,
    required this.language,
  });

  @override
  State<_SyntaxCodeBlock> createState() => _SyntaxCodeBlockState();
}

class _SyntaxCodeBlockState extends State<_SyntaxCodeBlock> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    unawaited(
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _copied = false);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final langLabel = widget.language.isNotEmpty ? widget.language.toLowerCase() : 'code';

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF0D1117),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: const Color(0xFF161B22),
              child: Row(
                children: [
                  Text(
                    langLabel,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF8B949E),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => unawaited(_copy()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _copied ? Icons.check_rounded : Icons.copy_rounded,
                            size: 13,
                            color: _copied ? Colors.greenAccent : const Color(0xFF8B949E),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _copied ? ModStrings.aiCodeCopied : ModStrings.aiCopyCode,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _copied ? Colors.greenAccent : const Color(0xFF8B949E),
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
              padding: const EdgeInsets.all(12),
              child: SelectableText.rich(
                TextSpan(
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    height: 1.5,
                    color: Color(0xFFE6EDF3),
                  ),
                  children: _highlightCode(widget.code),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<TextSpan> _highlightCode(String code) {
  final tokenRe = RegExp(
    r'(//.*|#.*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|'
    r"'(?:\\.|[^'\\])*'|"
    r'\b(?:import|export|from|package|class|enum|struct|impl|fn|def|function|const|final|var|let|static|void|async|await|return|if|else|switch|case|default|for|while|break|continue|try|catch|finally|throw|new|true|false|null|None|True|False|extends|implements|with|override|public|private|protected|in|is|as|mut|pub|use|match)\b|'
    r'\b\d+(?:\.\d+)?\b|'
    r'@[A-Za-z_]\w*|'
    r'\b[A-Z][A-Za-z0-9_]*\b)',
    multiLine: true,
  );
  const keywordSet = {
    'import',
    'export',
    'from',
    'package',
    'class',
    'enum',
    'struct',
    'impl',
    'fn',
    'def',
    'function',
    'const',
    'final',
    'var',
    'let',
    'static',
    'void',
    'async',
    'await',
    'return',
    'if',
    'else',
    'switch',
    'case',
    'default',
    'for',
    'while',
    'break',
    'continue',
    'try',
    'catch',
    'finally',
    'throw',
    'new',
    'true',
    'false',
    'null',
    'None',
    'True',
    'False',
    'extends',
    'implements',
    'with',
    'override',
    'public',
    'private',
    'protected',
    'in',
    'is',
    'as',
    'mut',
    'pub',
    'use',
    'match',
  };

  final spans = <TextSpan>[];
  var pos = 0;
  for (final m in tokenRe.allMatches(code)) {
    if (m.start > pos) {
      spans.add(TextSpan(text: code.substring(pos, m.start)));
    }
    final tok = m.group(0)!;
    Color color;
    if (tok.startsWith('//') || tok.startsWith('#') || tok.startsWith('/*')) {
      color = const Color(0xFF8B949E);
    } else if (tok.startsWith('"') || tok.startsWith("'")) {
      color = const Color(0xFF7EE787);
    } else if (tok.startsWith('@')) {
      color = const Color(0xFFD2A8FF);
    } else if (keywordSet.contains(tok)) {
      color = const Color(0xFFFF7B72);
    } else if (RegExp(r'^\d').hasMatch(tok)) {
      color = const Color(0xFF79C0FF);
    } else {
      color = const Color(0xFFFFA657);
    }
    spans.add(
      TextSpan(
        text: tok,
        style: TextStyle(color: color),
      ),
    );
    pos = m.end;
  }
  if (pos < code.length) {
    spans.add(TextSpan(text: code.substring(pos)));
  }
  return spans;
}
