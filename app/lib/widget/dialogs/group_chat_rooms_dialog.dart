import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

class GroupChatRoom {
  final String name;
  final List<String> memberIds;

  const GroupChatRoom({required this.name, required this.memberIds});

  Map<String, dynamic> toJson() => {'name': name, 'memberIds': memberIds};

  factory GroupChatRoom.fromJson(Map<String, dynamic> json) => GroupChatRoom(
    name: json['name'] as String,
    memberIds: (json['memberIds'] as List?)?.whereType<String>().toList() ?? const [],
  );
}

/// Manages named Local LAN Group Chat Rooms persisted locally.
class GroupChatRoomsDialog extends StatefulWidget {
  final PersistenceService persistence;
  final List<FavoriteDevice> favorites;

  const GroupChatRoomsDialog({required this.persistence, required this.favorites, super.key});

  static Future<void> open(BuildContext context, PersistenceService persistence, List<FavoriteDevice> favorites) async {
    await showDialog<void>(
      context: context,
      builder: (_) => GroupChatRoomsDialog(persistence: persistence, favorites: favorites),
    );
  }

  @override
  State<GroupChatRoomsDialog> createState() => _GroupChatRoomsDialogState();
}

class _GroupChatRoomsDialogState extends State<GroupChatRoomsDialog> {
  final _nameController = TextEditingController();
  final Set<String> _selected = {};
  late final List<GroupChatRoom> _rooms = _load();

  List<GroupChatRoom> _load() {
    final raw = widget.persistence.getChatRoomsJson();
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.whereType<Map<String, dynamic>>().map(GroupChatRoom.fromJson).toList();
    } catch (_) {}
    return [];
  }

  Future<void> _save() async {
    await widget.persistence.setChatRoomsJson(jsonEncode(_rooms.map((r) => r.toJson()).toList()));
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ModStrings.groupChatRooms),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_rooms.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(ModStrings.noRoomsYet, style: const TextStyle(color: Colors.grey)),
                )
              else
                ..._rooms.asMap().entries.map((e) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.forum_outlined),
                    title: Text(e.value.name),
                    subtitle: Text('${e.value.memberIds.length} members'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        setState(() => _rooms.removeAt(e.key));
                        await _save();
                      },
                    ),
                  );
                }),
              const Divider(),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(hintText: ModStrings.roomNameHint, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: widget.favorites.map((fav) {
                  final sel = _selected.contains(fav.fingerprint);
                  return FilterChip(
                    label: Text(fav.alias),
                    selected: sel,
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
        FilledButton(
          onPressed: () async {
            final name = _nameController.text.trim();
            if (name.isEmpty || _selected.isEmpty) return;
            setState(() {
              _rooms.add(GroupChatRoom(name: name, memberIds: _selected.toList()));
              _nameController.clear();
              _selected.clear();
            });
            await _save();
          },
          child: Text(ModStrings.createRoom),
        ),
      ],
    );
  }
}
