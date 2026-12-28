import 'package:flutter/material.dart';

final _arabicRegex = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]');
final _latinRegex = RegExp(r'[A-Za-z0-9]');

/// Detects whether a single line of text should render RTL (Arabic) or LTR (Latin/code).
TextDirection detectLineDirection(String line) {
  final trimmed = line.trimLeft();
  for (final rune in trimmed.runes) {
    final char = String.fromCharCode(rune);
    if (_arabicRegex.hasMatch(char)) {
      return TextDirection.rtl;
    }
    if (_latinRegex.hasMatch(char)) {
      return TextDirection.ltr;
    }
  }
  return TextDirection.ltr;
}

/// Renders multi-line text where each line is automatically aligned RTL for Arabic
/// or LTR for Latin/code content.
class BidiAutoText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final bool selectable;

  const BidiAutoText(
    this.text, {
    this.style,
    this.selectable = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    if (lines.length == 1) {
      final dir = detectLineDirection(text);
      return Directionality(
        textDirection: dir,
        child: selectable ? SelectableText(text, style: style) : Text(text, style: style),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final line in lines)
          Directionality(
            textDirection: detectLineDirection(line),
            child: selectable
                ? SelectableText(line.isEmpty ? ' ' : line, style: style)
                : Text(line.isEmpty ? ' ' : line, style: style),
          ),
      ],
    );
  }
}
