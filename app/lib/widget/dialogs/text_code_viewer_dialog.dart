import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/bidi_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:path/path.dart' as p;

const _textCodeExtensions = {
  '.txt',
  '.json',
  '.md',
  '.cpp',
  '.c',
  '.h',
  '.hpp',
  '.py',
  '.dart',
  '.html',
  '.css',
  '.js',
  '.ts',
  '.jsx',
  '.tsx',
  '.xml',
  '.yaml',
  '.yml',
  '.sh',
  '.ps1',
  '.bat',
  '.cmd',
  '.log',
  '.ini',
  '.conf',
  '.toml',
  '.csv',
  '.sql',
  '.kt',
  '.java',
  '.rs',
  '.go',
};

String _highlightLanguageForFile(String fileName) {
  return switch (p.extension(fileName).toLowerCase()) {
    '.dart' => 'dart',
    '.cpp' || '.cc' || '.cxx' || '.hpp' => 'cpp',
    '.c' || '.h' => 'c',
    '.py' => 'python',
    '.js' || '.jsx' => 'javascript',
    '.ts' || '.tsx' => 'typescript',
    '.json' => 'json',
    '.yaml' || '.yml' => 'yaml',
    '.xml' => 'xml',
    '.html' || '.htm' => 'xml',
    '.css' => 'css',
    '.sh' => 'bash',
    '.ps1' => 'powershell',
    '.bat' || '.cmd' => 'dos',
    '.sql' => 'sql',
    '.kt' => 'kotlin',
    '.java' => 'java',
    '.rs' => 'rust',
    '.go' => 'go',
    '.md' => 'markdown',
    '.toml' || '.ini' || '.conf' => 'ini',
    _ => 'plaintext',
  };
}

/// Returns `true` if [fileName] is a plain-text or source-code file suitable for the in-app viewer.
bool isTextOrCodeFile(String fileName) {
  return _textCodeExtensions.contains(p.extension(fileName).toLowerCase());
}

/// Opens a syntax-highlighted viewer dialog for a plain-text or code file on disk.
class TextCodeViewerDialog extends StatelessWidget {
  final String fileName;
  final String filePath;
  final VoidCallback? onOpenExternally;
  final VoidCallback? onSave;

  const TextCodeViewerDialog({
    required this.fileName,
    required this.filePath,
    this.onOpenExternally,
    this.onSave,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String fileName,
    required String filePath,
    VoidCallback? onOpenExternally,
    VoidCallback? onSave,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TextCodeViewerDialog(
        fileName: fileName,
        filePath: filePath,
        onOpenExternally: onOpenExternally,
        onSave: onSave,
      ),
    );
  }

  Future<String> _readFile() async {
    final file = File(filePath);
    if (!await file.exists()) {
      return ModStrings.fileNotFound;
    }
    return file.readAsString();
  }

  @override
  Widget build(BuildContext context) {
    final isPlainText = const {'.txt', '.log'}.contains(p.extension(fileName).toLowerCase());
    return AlertDialog(
      title: Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: FutureBuilder<String>(
          future: _readFile(),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text(ModStrings.couldNotReadFile));
            }
            final content = snapshot.data ?? '';
            return Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: isPlainText ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4) : const Color(0xFF282C34),
                borderRadius: BorderRadius.circular(8),
              ),
              child: isPlainText
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(10),
                      child: BidiAutoText(
                        content,
                        selectable: true,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                      ),
                    )
                  : SingleChildScrollView(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: HighlightView(
                            content,
                            language: _highlightLanguageForFile(fileName),
                            theme: atomOneDarkTheme,
                            padding: const EdgeInsets.all(12),
                            textStyle: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          ),
                        ),
                      ),
                    ),
            );
          },
        ),
      ),
      actions: [
        if (onOpenExternally != null)
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onOpenExternally!();
            },
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(ModStrings.openExternally),
          ),
        if (onSave != null)
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onSave!();
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(ModStrings.chatDownloadMedia),
          ),
        TextButton.icon(
          onPressed: () async {
            try {
              final text = await _readFile();
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ModStrings.copied)),
                );
              }
            } catch (_) {}
          },
          icon: const Icon(Icons.copy, size: 18),
          label: Text(ModStrings.copy),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.general.close),
        ),
      ],
    );
  }
}
