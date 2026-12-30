import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/bidi_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/syntax_highlight_helper.dart';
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

/// Returns `true` if [fileName] is a plain-text or source-code file suitable for the in-app viewer.
bool isTextOrCodeFile(String fileName) {
  return _textCodeExtensions.contains(p.extension(fileName).toLowerCase());
}

/// Opens a lightweight monospace viewer dialog for a plain-text or code file on disk.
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
    return AlertDialog(
      title: Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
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
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                child: const {'.txt', '.md', '.log'}.contains(p.extension(fileName).toLowerCase())
                    ? BidiAutoText(
                        content,
                        selectable: true,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                      )
                    : SelectableText.rich(SyntaxHighlightHelper.buildSpan(content)),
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
