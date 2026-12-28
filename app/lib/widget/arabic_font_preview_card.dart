import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Live preview card displaying Arabic, English, numbers, and code symbols
/// in the currently active font family so users can compare fonts immediately.
class ArabicFontPreviewCard extends StatelessWidget {
  final String? fontFamily;

  const ArabicFontPreviewCard({this.fontFamily, super.key});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: fontFamily, fontSize: 14, height: 1.5);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ModStrings.fontPreviewTitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
            const SizedBox(height: 6),
            Text(
              'مرحباً بك في LocalSend Mod — نقل ملفات سريع وآمن 123456',
              textDirection: TextDirection.rtl,
              style: style,
            ),
            const SizedBox(height: 4),
            Text(
              'Hello World • 2026 • const x = [1, 2, 3];',
              textDirection: TextDirection.ltr,
              style: style.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}
