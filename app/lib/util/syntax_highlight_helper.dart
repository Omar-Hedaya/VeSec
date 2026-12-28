import 'package:flutter/material.dart';

/// Lightweight regex-based syntax highlighter tuned for pure-black AMOLED backgrounds.
class SyntaxHighlightHelper {
  SyntaxHighlightHelper._();

  static final _tokenRegex = RegExp(
    r'(//[^\n]*|#[^\n]*)|' // line comments
    r'("(?:\\.|[^"\\])*"|'
    "'"
    r"(?:\\.|[^'\\])*"
    r')|' // strings
    r'\b(final|const|var|void|class|enum|import|export|return|if|else|for|while|switch|case|break|continue|async|await|try|catch|def|function|let|struct|int|double|bool|String|true|false|null|None|True|False)\b|' // keywords
    r'\b\d+(?:\.\d+)?\b', // numbers
  );

  static TextSpan buildSpan(String code, {double fontSize = 12}) {
    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in _tokenRegex.allMatches(code)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: code.substring(cursor, match.start)));
      }
      final token = match.group(0) ?? '';
      Color color = const Color(0xFFE6E6E6);
      if (match.group(1) != null) {
        color = const Color(0xFF6A9955); // comment green
      } else if (match.group(2) != null) {
        color = const Color(0xFFCE9178); // string amber
      } else if (match.group(3) != null) {
        color = const Color(0xFF569CD6); // keyword cyan-blue
      } else {
        color = const Color(0xFFB5CEA8); // number mint
      }
      spans.add(
        TextSpan(
          text: token,
          style: TextStyle(color: color),
        ),
      );
      cursor = match.end;
    }

    if (cursor < code.length) {
      spans.add(TextSpan(text: code.substring(cursor)));
    }

    return TextSpan(
      style: TextStyle(
        fontFamily: 'monospace',
        fontSize: fontSize,
        color: const Color(0xFFE6E6E6),
        height: 1.4,
      ),
      children: spans,
    );
  }
}
