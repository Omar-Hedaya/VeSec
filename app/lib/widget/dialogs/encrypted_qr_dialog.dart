import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/encrypted_note_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

/// Encrypts text/notes with a passphrase using EncryptedNoteHelper and renders a QR code.
class EncryptedQrDialog extends StatefulWidget {
  const EncryptedQrDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(context: context, builder: (_) => const EncryptedQrDialog());
  }

  @override
  State<EncryptedQrDialog> createState() => _EncryptedQrDialogState();
}

class _EncryptedQrDialogState extends State<EncryptedQrDialog> {
  final _textController = TextEditingController();
  final _passController = TextEditingController();
  String? _encryptedPayload;

  @override
  void dispose() {
    _textController.dispose();
    _passController.dispose();
    super.dispose();
  }

  void _generate() {
    final text = _textController.text.trim();
    final pass = _passController.text;
    if (text.isEmpty || pass.isEmpty) return;
    setState(() {
      _encryptedPayload = EncryptedNoteHelper.encryptText(text, pass);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.encryptedQrTitle),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _textController,
                maxLines: 3,
                decoration: InputDecoration(hintText: ModStrings.textToEncryptHint, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passController,
                obscureText: true,
                decoration: InputDecoration(hintText: ModStrings.passphraseHint, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (_encryptedPayload != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: SizedBox(width: 200, height: 200, child: PrettyQrView.data(data: _encryptedPayload!)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
        FilledButton(onPressed: _generate, child: Text(ModStrings.generateQrAction)),
      ],
    );
  }
}
