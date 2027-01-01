import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Result returned from quick-insert actions, containing the snippet [text]
/// and optional [cursorOffset] inside the inserted snippet.
typedef QuickInsertResult = ({String text, int cursorOffset});

/// Converts multi-line tab-separated text (e.g., pasted from Excel/Sheets/Calc)
/// into a valid Markdown table with a `| --- |` header separator row.
/// Returns `null` if [raw] does not look like a spreadsheet TSV block.
String? convertTsvToMarkdownTable(String raw) {
  if (!raw.contains('\t')) return null;
  final lines = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n').where((l) => l.trim().isNotEmpty).toList();
  if (lines.length < 2) return null;

  final rows = lines.map((line) => line.split('\t').map((cell) => cell.trim().replaceAll('|', r'\|')).toList()).toList();
  final colCount = rows.fold<int>(0, (max, r) => r.length > max ? r.length : max);
  if (colCount < 2) return null;

  final buffer = StringBuffer();
  for (var r = 0; r < rows.length; r++) {
    final cells = List<String>.generate(colCount, (c) => c < rows[r].length ? rows[r][c] : '');
    buffer.writeln('| ${cells.join(' | ')} |');
    if (r == 0) {
      final sep = List<String>.filled(colCount, '---').join(' | ');
      buffer.writeln('| $sep |');
    }
  }
  return buffer.toString().trimRight();
}

/// Lightweight [TextInputFormatter] that automatically converts pasted
/// multi-line tab-separated spreadsheet blocks into Markdown tables.
/// Plain typing skips all parsing in O(1) via `contains('\t')`.
class SmartTsvPasteFormatter extends TextInputFormatter {
  final VoidCallback? onConverted;

  SmartTsvPasteFormatter({this.onConverted});

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final insertedLen = newValue.text.length - oldValue.text.length;
    if (insertedLen < 3 || !newValue.text.contains('\t') || !newValue.text.contains('\n')) {
      return newValue;
    }

    // Only inspect the newly inserted slice so existing composer text is preserved.
    final insertStart = oldValue.selection.isValid ? oldValue.selection.start.clamp(0, newValue.text.length) : 0;
    final insertEnd = (insertStart + insertedLen).clamp(insertStart, newValue.text.length);
    if (insertEnd <= insertStart) return newValue;

    final inserted = newValue.text.substring(insertStart, insertEnd);
    final table = convertTsvToMarkdownTable(inserted);
    if (table == null) return newValue;

    final updated = newValue.text.replaceRange(insertStart, insertEnd, table);
    onConverted?.call();
    return TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: insertStart + table.length),
    );
  }
}

/// Compact quick-insert menu for the chat composer (`+` button):
/// fenced code block (language picker), LaTeX math (block/inline),
/// and a flexible Markdown table builder (1–20 rows, 1–10 columns, alignment).
class ChatQuickInsertDialog {
  ChatQuickInsertDialog._();

  static const _languages = ['cpp', 'python', 'dart', 'js', 'html', 'sql', 'txt'];

  static Future<QuickInsertResult?> open(BuildContext context, {String selectedText = ''}) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.code_rounded),
                title: const Text('كود برمجي'),
                subtitle: const Text('إدراج كتلة كود مع اختيار اللغة'),
                onTap: () => Navigator.of(sheetCtx).pop('code'),
              ),
              ListTile(
                leading: const Icon(Icons.functions_rounded),
                title: const Text('معادلة رياضية (LaTeX)'),
                subtitle: const Text('إدراج معادلة كاملة أو داخل السطر'),
                onTap: () => Navigator.of(sheetCtx).pop('math'),
              ),
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('جدول مرن (Markdown)'),
                subtitle: const Text('اختر عدد الصفوف والأعمدة والمحاذاة'),
                onTap: () => Navigator.of(sheetCtx).pop('table'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !context.mounted) return null;

    switch (choice) {
      case 'code':
        return _openCodeLanguagePicker(context, selectedText: selectedText);
      case 'math':
        return _openMathPicker(context, selectedText: selectedText);
      case 'table':
        return _openTableBuilder(context);
      default:
        return null;
    }
  }

  static Future<QuickInsertResult?> _openCodeLanguagePicker(BuildContext context, {String selectedText = ''}) async {
    final lang = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('اختر لغة الكود'),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final l in _languages)
              ActionChip(
                label: Text(l.toUpperCase()),
                onPressed: () => Navigator.of(dlgCtx).pop(l),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('إلغاء'),
          ),
        ],
      ),
    );
    if (lang == null) return null;
    final header = '```$lang\n';
    if (selectedText.isNotEmpty) {
      final body = '$selectedText\n';
      return (text: '$header$body```', cursorOffset: header.length + selectedText.length);
    }
    return (text: '$header\n```', cursorOffset: header.length);
  }

  static Future<QuickInsertResult?> _openMathPicker(BuildContext context, {String selectedText = ''}) async {
    final mode = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => SimpleDialog(
        title: const Text('إدراج معادلة LaTeX'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(dlgCtx).pop('block'),
            child: const ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.view_agenda_outlined),
              title: Text('معادلة مستقلة (Block)'),
              subtitle: Text(r'$$ ... $$'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dlgCtx).pop('inline'),
            child: const ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.short_text_rounded),
              title: Text('معادلة داخل السطر (Inline)'),
              subtitle: Text(r'$...$'),
            ),
          ),
        ],
      ),
    );
    if (mode == null) return null;
    final trimmed = selectedText.trim();
    if (mode == 'inline') {
      if (trimmed.isEmpty) {
        return (text: r'$$', cursorOffset: 1);
      }
      return (text: '\$$trimmed\$', cursorOffset: trimmed.length + 2);
    }
    if (trimmed.isEmpty) {
      return (text: '\$\$\n\n\$\$', cursorOffset: 3);
    }
    return (text: '\$\$\n$trimmed\n\$\$', cursorOffset: trimmed.length + 3);
  }

  static Future<QuickInsertResult?> _openTableBuilder(BuildContext context) async {
    var rows = 3;
    var cols = 3;
    var alignment = 'ltr'; // 'rtl' | 'ltr' | 'center'

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('إنشاء جدول مرن'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('عدد الصفوف (1–20)'),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: rows > 1 ? () => setDlgState(() => rows--) : null,
                      ),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$rows',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: rows < 20 ? () => setDlgState(() => rows++) : null,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('عدد الأعمدة (1–10)'),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: cols > 1 ? () => setDlgState(() => cols--) : null,
                      ),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$cols',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: cols < 10 ? () => setDlgState(() => cols++) : null,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('المحاذاة', style: Theme.of(ctx).textTheme.bodySmall),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('RTL عربي'),
                    selected: alignment == 'rtl',
                    onSelected: (_) => setDlgState(() => alignment = 'rtl'),
                  ),
                  ChoiceChip(
                    label: const Text('LTR إنجليزي'),
                    selected: alignment == 'ltr',
                    onSelected: (_) => setDlgState(() => alignment = 'ltr'),
                  ),
                  ChoiceChip(
                    label: const Text('وسط'),
                    selected: alignment == 'center',
                    onSelected: (_) => setDlgState(() => alignment = 'center'),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: const Text('إدراج الجدول'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return null;

    final sepToken = switch (alignment) {
      'rtl' => '---:',
      'center' => ':---:',
      _ => ':---',
    };
    final buffer = StringBuffer();
    final headerCells = List.generate(cols, (c) => 'عمود ${c + 1}').join(' | ');
    final sepCells = List.filled(cols, sepToken).join(' | ');
    buffer.writeln('| $headerCells |');
    buffer.writeln('| $sepCells |');
    for (var r = 0; r < rows; r++) {
      final emptyCells = List.filled(cols, '   ').join(' | ');
      buffer.writeln('| $emptyCells |');
    }
    final tableText = buffer.toString().trimRight();
    return (text: tableText, cursorOffset: tableText.length);
  }
}
