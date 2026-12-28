import 'dart:convert';

import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// A transfer queued to be sent once a target favorite device comes online.
class DeferredSendItem {
  final String id;
  final String targetFingerprint;
  final String targetAlias;
  final List<String> filePaths;
  final String? message;
  final int createdAt;

  const DeferredSendItem({
    required this.id,
    required this.targetFingerprint,
    required this.targetAlias,
    required this.filePaths,
    required this.message,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetFingerprint': targetFingerprint,
    'targetAlias': targetAlias,
    'filePaths': filePaths,
    'message': message,
    'createdAt': createdAt,
  };

  factory DeferredSendItem.fromJson(Map<String, dynamic> json) => DeferredSendItem(
    id: json['id'] as String,
    targetFingerprint: json['targetFingerprint'] as String,
    targetAlias: json['targetAlias'] as String,
    filePaths: (json['filePaths'] as List<dynamic>).cast<String>(),
    message: json['message'] as String?,
    createdAt: json['createdAt'] as int,
  );
}

final deferredSendProvider = NotifierProvider<DeferredSendService, List<DeferredSendItem>>((ref) {
  return DeferredSendService(ref.read(persistenceProvider));
});

class DeferredSendService extends PureNotifier<List<DeferredSendItem>> {
  final PersistenceService _persistence;

  DeferredSendService(this._persistence);

  @override
  List<DeferredSendItem> init() {
    final raw = _persistence.getDeferredSendQueueJson();
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return List.unmodifiable(
          list.whereType<Map<String, dynamic>>().map(DeferredSendItem.fromJson),
        );
      }
    } catch (_) {}
    return const [];
  }

  Future<void> enqueue({
    required String targetFingerprint,
    required String targetAlias,
    required List<String> filePaths,
    String? message,
  }) async {
    final item = DeferredSendItem(
      id: _uuid.v4(),
      targetFingerprint: targetFingerprint,
      targetAlias: targetAlias,
      filePaths: filePaths,
      message: message,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final updated = List<DeferredSendItem>.unmodifiable([...state, item]);
    await _persistence.setDeferredSendQueueJson(jsonEncode(updated.map((e) => e.toJson()).toList()));
    state = updated;
  }

  Future<void> remove(String id) async {
    final updated = List<DeferredSendItem>.unmodifiable(state.where((e) => e.id != id));
    await _persistence.setDeferredSendQueueJson(jsonEncode(updated.map((e) => e.toJson()).toList()));
    state = updated;
  }
}
