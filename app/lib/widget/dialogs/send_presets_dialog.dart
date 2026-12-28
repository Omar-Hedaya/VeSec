import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

class SendPreset {
  final String name;
  final String compression;

  const SendPreset({required this.name, required this.compression});

  Map<String, dynamic> toJson() => {'name': name, 'compression': compression};

  factory SendPreset.fromJson(Map<String, dynamic> json) => SendPreset(
    name: json['name'] as String,
    compression: json['compression'] as String? ?? 'original',
  );
}

/// Manages up to 5 reusable send presets.
class SendPresetsDialog extends StatefulWidget {
  final PersistenceService persistence;

  const SendPresetsDialog({required this.persistence, super.key});

  static Future<void> open(BuildContext context, PersistenceService persistence) async {
    await showDialog<void>(
      context: context,
      builder: (_) => SendPresetsDialog(persistence: persistence),
    );
  }

  @override
  State<SendPresetsDialog> createState() => _SendPresetsDialogState();
}

class _SendPresetsDialogState extends State<SendPresetsDialog> {
  final _nameController = TextEditingController();
  late final List<SendPreset> _presets = _load();

  List<SendPreset> _load() {
    final raw = widget.persistence.getSendPresetsJson();
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.whereType<Map<String, dynamic>>().map(SendPreset.fromJson).toList();
    } catch (_) {}
    return [];
  }

  Future<void> _save() async {
    await widget.persistence.setSendPresetsJson(jsonEncode(_presets.take(5).map((p) => p.toJson()).toList()));
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.sendPresets),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_presets.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(ModStrings.noPresetsYet, style: const TextStyle(color: Colors.grey)),
                )
              else
                ..._presets.asMap().entries.map((e) {
                  final p = e.value;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmark_border, size: 18),
                    title: Text(p.name),
                    subtitle: Text(p.compression),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        setState(() => _presets.removeAt(e.key));
                        await _save();
                      },
                    ),
                  );
                }),
              if (_presets.length < 5) ...[
                const Divider(),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(hintText: ModStrings.presetNameHint, border: const OutlineInputBorder()),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
        if (_presets.length < 5)
          FilledButton(
            onPressed: () async {
              final name = _nameController.text.trim();
              if (name.isEmpty) return;
              setState(() {
                _presets.add(SendPreset(name: name, compression: widget.persistence.getImageCompressionPreset()));
                _nameController.clear();
              });
              await _save();
            },
            child: Text(ModStrings.savePreset),
          ),
      ],
    );
  }
}
