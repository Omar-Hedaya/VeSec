import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Computes SHA-256 and MD5 checksums for a local file and compares against an expected hash.
class ChecksumVerifyDialog extends StatefulWidget {
  final String fileName;
  final String filePath;

  const ChecksumVerifyDialog({required this.fileName, required this.filePath, super.key});

  static Future<void> open(BuildContext context, {required String fileName, required String filePath}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ChecksumVerifyDialog(fileName: fileName, filePath: filePath),
    );
  }

  @override
  State<ChecksumVerifyDialog> createState() => _ChecksumVerifyDialogState();
}

class _ChecksumVerifyDialogState extends State<ChecksumVerifyDialog> {
  final _expectedController = TextEditingController();
  String? _sha256;
  String? _md5;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // ignore: discarded_futures
    _compute();
  }

  @override
  void dispose() {
    _expectedController.dispose();
    super.dispose();
  }

  Future<void> _compute() async {
    try {
      final bytes = await File(widget.filePath).readAsBytes();
      final sha = sha256.convert(bytes).toString();
      final m = md5.convert(bytes).toString();
      if (mounted) {
        setState(() {
          _sha256 = sha;
          _md5 = m;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expected = _expectedController.text.trim().toLowerCase();
    final matched = expected.isNotEmpty && (expected == _sha256?.toLowerCase() || expected == _md5?.toLowerCase());

    return AlertDialog(
      title: Text(ModStrings.checksumVerifyTitle),
      content: SizedBox(
        width: 420,
        child: _loading
            ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.fileName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text('SHA-256:', style: Theme.of(context).textTheme.bodySmall),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: SelectableText(_sha256 ?? ModStrings.checksumError, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                    ),
                    const SizedBox(height: 8),
                    Text('MD5:', style: Theme.of(context).textTheme.bodySmall),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: SelectableText(_md5 ?? ModStrings.checksumError, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                    ),
                    const SizedBox(height: 12),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        controller: _expectedController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: ModStrings.expectedHashHint,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (expected.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        matched ? ModStrings.hashMatch : ModStrings.hashMismatch,
                        style: TextStyle(color: matched ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        if (_sha256 != null)
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _sha256!));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.sha256Copied)));
              }
            },
            child: Text(ModStrings.copy),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
