import 'dart:convert';

import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Prefix used to tag text messages sent from the in-app LAN Chat tab.
/// Keeps LocalSend's existing HTTP/HTTPS endpoints 100% backwards-compatible.
const chatMessagePrefix = '[LSCHAT]';

/// A single local chat message inside a peer conversation thread.
class ChatMessage {
  final String id;
  final String peerId;
  final String peerAlias;
  final bool isMe;
  final String text;
  final int timestampMs;
  final String? attachmentName;
  final String? attachmentPath;
  final int? attachmentSize;

  const ChatMessage({
    required this.id,
    required this.peerId,
    required this.peerAlias,
    required this.isMe,
    required this.text,
    required this.timestampMs,
    this.attachmentName,
    this.attachmentPath,
    this.attachmentSize,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'peerId': peerId,
    'peerAlias': peerAlias,
    'isMe': isMe,
    'text': text,
    'timestampMs': timestampMs,
    'attachmentName': attachmentName,
    'attachmentPath': attachmentPath,
    'attachmentSize': attachmentSize,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    peerId: json['peerId'] as String,
    peerAlias: json['peerAlias'] as String,
    isMe: json['isMe'] as bool,
    text: json['text'] as String,
    timestampMs: json['timestampMs'] as int,
    attachmentName: json['attachmentName'] as String?,
    attachmentPath: json['attachmentPath'] as String?,
    attachmentSize: json['attachmentSize'] as int?,
  );
}

final chatProvider = NotifierProvider<ChatService, Map<String, List<ChatMessage>>>((ref) {
  return ChatService(ref.read(persistenceProvider));
});

/// Manages locally persisted LAN chat threads keyed by peer ID (fingerprint or alias).
class ChatService extends PureNotifier<Map<String, List<ChatMessage>>> {
  final PersistenceService _persistence;

  ChatService(this._persistence);

  @override
  Map<String, List<ChatMessage>> init() {
    final raw = _persistence.getChatThreadsJson();
    if (raw == null || raw.isEmpty) {
      return const {};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final result = <String, List<ChatMessage>>{};
        for (final entry in decoded.entries) {
          if (entry.value is List) {
            result[entry.key] = List.unmodifiable(
              (entry.value as List).whereType<Map<String, dynamic>>().map(ChatMessage.fromJson),
            );
          }
        }
        return Map.unmodifiable(result);
      }
    } catch (_) {}
    return const {};
  }

  Future<void> addMessage({
    required String peerId,
    required String peerAlias,
    required bool isMe,
    required String text,
    String? attachmentName,
    String? attachmentPath,
    int? attachmentSize,
  }) async {
    final msg = ChatMessage(
      id: _uuid.v4(),
      peerId: peerId,
      peerAlias: peerAlias,
      isMe: isMe,
      text: text,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      attachmentName: attachmentName,
      attachmentPath: attachmentPath,
      attachmentSize: attachmentSize,
    );
    final updatedThread = List<ChatMessage>.unmodifiable([...(state[peerId] ?? const []), msg]);
    final updated = Map<String, List<ChatMessage>>.unmodifiable({
      ...state,
      peerId: updatedThread,
    });
    await _save(updated);
    state = updated;
  }

  Future<void> clearThread(String peerId) async {
    final updated = Map<String, List<ChatMessage>>.from(state)..remove(peerId);
    final unmodifiable = Map<String, List<ChatMessage>>.unmodifiable(updated);
    await _save(unmodifiable);
    state = unmodifiable;
  }

  Future<void> _save(Map<String, List<ChatMessage>> threads) async {
    final encoded = jsonEncode({
      for (final entry in threads.entries) entry.key: entry.value.map((m) => m.toJson()).toList(),
    });
    await _persistence.setChatThreadsJson(encoded);
  }
}
