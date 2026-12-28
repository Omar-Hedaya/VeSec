import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Builds a lightweight vCard (`.vcf`) contact file ready to send over LocalSend.
class VcardShareDialog extends StatefulWidget {
  const VcardShareDialog({super.key});

  static Future<File?> open(BuildContext context) {
    return showDialog<File>(
      context: context,
      builder: (_) => const VcardShareDialog(),
    );
  }

  @override
  State<VcardShareDialog> createState() => _VcardShareDialogState();
}

class _VcardShareDialogState extends State<VcardShareDialog> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _saveAndReturn() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();

    final buf = StringBuffer()
      ..writeln('BEGIN:VCARD')
      ..writeln('VERSION:3.0')
      ..writeln('FN:$name');
    if (phone.isNotEmpty) buf.writeln('TEL:$phone');
    if (email.isNotEmpty) buf.writeln('EMAIL:$email');
    buf.writeln('END:VCARD');

    final tempDir = await getTemporaryDirectory();
    final safeName = name.replaceAll(RegExp(r'[^\w\-]'), '_');
    final file = File(p.join(tempDir.path, '$safeName.vcf'));
    await file.writeAsString(buf.toString());
    if (mounted) Navigator.of(context).pop(file);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.shareVcard),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(labelText: ModStrings.contactNameLabel, border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: ModStrings.contactPhoneLabel, border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: ModStrings.contactEmailLabel, border: const OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.cancel)),
        FilledButton(onPressed: _saveAndReturn, child: Text(t.general.confirm)),
      ],
    );
  }
}
