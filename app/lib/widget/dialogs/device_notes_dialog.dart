import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

class DeviceMetadata {
  final List<String> tags;
  final String note;
  final String? customSaveFolder;

  const DeviceMetadata({
    this.tags = const [],
    this.note = '',
    this.customSaveFolder,
  });

  Map<String, dynamic> toJson() => {
    'tags': tags,
    'note': note,
    'customSaveFolder': customSaveFolder,
  };

  factory DeviceMetadata.fromJson(Map<String, dynamic> json) => DeviceMetadata(
    tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
    note: json['note'] as String? ?? '',
    customSaveFolder: json['customSaveFolder'] as String?,
  );
}

class DeviceMetadataStore {
  DeviceMetadataStore._();

  static Map<String, DeviceMetadata> loadAll(PersistenceService persistence) {
    final raw = persistence.getDeviceMetaJson();
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return {
          for (final e in decoded.entries)
            if (e.value is Map<String, dynamic>) e.key: DeviceMetadata.fromJson(e.value as Map<String, dynamic>),
        };
      }
    } catch (_) {}
    return {};
  }

  static Future<void> saveForDevice(PersistenceService persistence, String deviceId, DeviceMetadata meta) async {
    final all = loadAll(persistence);
    all[deviceId] = meta;
    await persistence.setDeviceMetaJson(jsonEncode({for (final e in all.entries) e.key: e.value.toJson()}));
  }
}

/// Dialog for editing a favorite device's custom tags, private note, and custom save folder.
class DeviceNotesDialog extends StatefulWidget {
  final String deviceAlias;
  final DeviceMetadata initial;

  const DeviceNotesDialog({
    required this.deviceAlias,
    required this.initial,
    super.key,
  });

  static Future<DeviceMetadata?> open(
    BuildContext context, {
    required String deviceAlias,
    required DeviceMetadata initial,
  }) {
    return showDialog<DeviceMetadata>(
      context: context,
      builder: (_) => DeviceNotesDialog(deviceAlias: deviceAlias, initial: initial),
    );
  }

  @override
  State<DeviceNotesDialog> createState() => _DeviceNotesDialogState();
}

class _DeviceNotesDialogState extends State<DeviceNotesDialog> {
  late final _tagsController = TextEditingController(text: widget.initial.tags.join(', '));
  late final _noteController = TextEditingController(text: widget.initial.note);
  late String? _folder = widget.initial.customSaveFolder;

  @override
  void dispose() {
    _tagsController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${ModStrings.deviceTagsAndNotes}: ${widget.deviceAlias}', maxLines: 1, overflow: TextOverflow.ellipsis),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _tagsController,
              decoration: InputDecoration(
                labelText: ModStrings.tagsLabel,
                hintText: 'Work, Study, Home',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: ModStrings.noteLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(ModStrings.customSaveFolder, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _folder ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await FilePicker.getDirectoryPath();
                    if (picked != null) {
                      setState(() => _folder = picked);
                    }
                  },
                  child: Text(ModStrings.pickSharedFolder),
                ),
                if (_folder != null)
                  IconButton(
                    tooltip: ModStrings.resetDefault,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _folder = null),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.general.cancel),
        ),
        FilledButton(
          onPressed: () {
            final tags = _tagsController.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
            Navigator.of(context).pop(
              DeviceMetadata(
                tags: tags,
                note: _noteController.text.trim(),
                customSaveFolder: _folder,
              ),
            );
          },
          child: Text(t.general.confirm),
        ),
      ],
    );
  }
}
