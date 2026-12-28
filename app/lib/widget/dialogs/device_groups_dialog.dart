import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

class DeviceGroup {
  final String name;
  final List<String> fingerprints;

  const DeviceGroup({required this.name, required this.fingerprints});

  Map<String, dynamic> toJson() => {'name': name, 'fingerprints': fingerprints};

  factory DeviceGroup.fromJson(Map<String, dynamic> json) => DeviceGroup(
    name: json['name'] as String,
    fingerprints: (json['fingerprints'] as List?)?.whereType<String>().toList() ?? const [],
  );
}

class DeviceGroupsStore {
  DeviceGroupsStore._();

  static List<DeviceGroup> loadAll(PersistenceService persistence) {
    final raw = persistence.getDeviceGroupsJson();
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().map(DeviceGroup.fromJson).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveAll(PersistenceService persistence, List<DeviceGroup> groups) async {
    await persistence.setDeviceGroupsJson(jsonEncode(groups.map((g) => g.toJson()).toList()));
  }
}

/// Dialog for creating/managing named device groups for broadcast sending.
class DeviceGroupsDialog extends StatefulWidget {
  final PersistenceService persistence;
  final List<FavoriteDevice> favorites;

  const DeviceGroupsDialog({
    required this.persistence,
    required this.favorites,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required PersistenceService persistence,
    required List<FavoriteDevice> favorites,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DeviceGroupsDialog(persistence: persistence, favorites: favorites),
    );
  }

  @override
  State<DeviceGroupsDialog> createState() => _DeviceGroupsDialogState();
}

class _DeviceGroupsDialogState extends State<DeviceGroupsDialog> {
  late List<DeviceGroup> _groups = DeviceGroupsStore.loadAll(widget.persistence);
  final _nameController = TextEditingController();
  final Set<String> _selected = {};

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addGroup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _selected.isEmpty) return;
    setState(() {
      _groups = [..._groups, DeviceGroup(name: name, fingerprints: _selected.toList())];
      _nameController.clear();
      _selected.clear();
    });
    await DeviceGroupsStore.saveAll(widget.persistence, _groups);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.deviceGroups),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(ModStrings.noGroupsYet, style: const TextStyle(color: Colors.grey)),
                )
              else
                ..._groups.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final g = entry.value;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.group_outlined),
                    title: Text(g.name),
                    subtitle: Text('${g.fingerprints.length} devices'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        setState(() => _groups.removeAt(idx));
                        await DeviceGroupsStore.saveAll(widget.persistence, _groups);
                      },
                    ),
                  );
                }),
              const Divider(),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: ModStrings.groupNameHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: widget.favorites.map((fav) {
                  final selected = _selected.contains(fav.fingerprint);
                  return FilterChip(
                    label: Text(fav.alias),
                    selected: selected,
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selected.add(fav.fingerprint);
                        } else {
                          _selected.remove(fav.fingerprint);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
        FilledButton(onPressed: _addGroup, child: Text(ModStrings.createGroup)),
      ],
    );
  }
}
