import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/chat_media_storage.dart';
import 'package:localsend_app/util/chat_media_stream_server.dart';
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
  final String? mediaId;
  final String? mediaMimeType;
  final String? mediaStreamUrl;
  final String? mediaThumbnailBase64;
  final List<String> reactions;
  final String? replyToText;
  final String? replyToId;
  final String? transferId;
  final bool isEdited;
  final bool isSpoiler;
  final bool isDeleted;

  /// `'sent'` | `'queued'` | `'sending'` | `'failed'`
  final String deliveryStatus;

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
    this.mediaId,
    this.mediaMimeType,
    this.mediaStreamUrl,
    this.mediaThumbnailBase64,
    this.reactions = const [],
    this.replyToText,
    this.replyToId,
    this.transferId,
    this.isEdited = false,
    this.isSpoiler = false,
    this.isDeleted = false,
    this.deliveryStatus = 'sent',
  });

  ChatMessage copyWith({
    String? text,
    String? attachmentName,
    String? attachmentPath,
    int? attachmentSize,
    String? mediaId,
    String? mediaMimeType,
    String? mediaStreamUrl,
    String? mediaThumbnailBase64,
    List<String>? reactions,
    bool? isEdited,
    bool? isSpoiler,
    bool? isDeleted,
    String? deliveryStatus,
  }) => ChatMessage(
    id: id,
    peerId: peerId,
    peerAlias: peerAlias,
    isMe: isMe,
    text: text ?? this.text,
    timestampMs: timestampMs,
    attachmentName: attachmentName ?? this.attachmentName,
    attachmentPath: attachmentPath ?? this.attachmentPath,
    attachmentSize: attachmentSize ?? this.attachmentSize,
    mediaId: mediaId ?? this.mediaId,
    mediaMimeType: mediaMimeType ?? this.mediaMimeType,
    mediaStreamUrl: mediaStreamUrl ?? this.mediaStreamUrl,
    mediaThumbnailBase64: mediaThumbnailBase64 ?? this.mediaThumbnailBase64,
    reactions: reactions ?? this.reactions,
    replyToText: replyToText,
    replyToId: replyToId,
    transferId: transferId,
    isEdited: isEdited ?? this.isEdited,
    isSpoiler: isSpoiler ?? this.isSpoiler,
    isDeleted: isDeleted ?? this.isDeleted,
    deliveryStatus: deliveryStatus ?? this.deliveryStatus,
  );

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
    'mediaId': mediaId,
    'mediaMimeType': mediaMimeType,
    'mediaStreamUrl': mediaStreamUrl,
    'mediaThumbnailBase64': mediaThumbnailBase64,
    'reactions': reactions,
    'replyToText': replyToText,
    'replyToId': replyToId,
    'transferId': transferId,
    'isEdited': isEdited,
    'isSpoiler': isSpoiler,
    'isDeleted': isDeleted,
    'deliveryStatus': deliveryStatus,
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
    mediaId: json['mediaId'] as String?,
    mediaMimeType: json['mediaMimeType'] as String?,
    mediaStreamUrl: json['mediaStreamUrl'] as String?,
    mediaThumbnailBase64: json['mediaThumbnailBase64'] as String?,
    reactions: (json['reactions'] as List?)?.whereType<String>().toList() ?? const [],
    replyToText: json['replyToText'] as String?,
    replyToId: json['replyToId'] as String?,
    transferId: json['transferId'] as String?,
    isEdited: json['isEdited'] as bool? ?? false,
    isSpoiler: json['isSpoiler'] as bool? ?? false,
    isDeleted: json['isDeleted'] as bool? ?? false,
    deliveryStatus: json['deliveryStatus'] as String? ?? 'sent',
  );
}

/// Persisted offline outbox entry waiting for a peer to come back online on the LAN.
class PendingOutboxItem {
  final String messageId;
  final String peerId;
  final String peerAlias;
  final String text;
  final String? attachmentName;
  final String? attachmentPath;
  final int? attachmentSize;
  final int createdAtMs;
  final int retryCount;

  const PendingOutboxItem({
    required this.messageId,
    required this.peerId,
    required this.peerAlias,
    required this.text,
    this.attachmentName,
    this.attachmentPath,
    this.attachmentSize,
    required this.createdAtMs,
    this.retryCount = 0,
  });

  PendingOutboxItem copyWith({int? retryCount}) => PendingOutboxItem(
    messageId: messageId,
    peerId: peerId,
    peerAlias: peerAlias,
    text: text,
    attachmentName: attachmentName,
    attachmentPath: attachmentPath,
    attachmentSize: attachmentSize,
    createdAtMs: createdAtMs,
    retryCount: retryCount ?? this.retryCount,
  );

  Map<String, dynamic> toJson() => {
    'messageId': messageId,
    'peerId': peerId,
    'peerAlias': peerAlias,
    'text': text,
    'attachmentName': attachmentName,
    'attachmentPath': attachmentPath,
    'attachmentSize': attachmentSize,
    'createdAtMs': createdAtMs,
    'retryCount': retryCount,
  };

  factory PendingOutboxItem.fromJson(Map<String, dynamic> json) => PendingOutboxItem(
    messageId: json['messageId'] as String,
    peerId: json['peerId'] as String,
    peerAlias: json['peerAlias'] as String,
    text: json['text'] as String? ?? '',
    attachmentName: json['attachmentName'] as String?,
    attachmentPath: json['attachmentPath'] as String?,
    attachmentSize: json['attachmentSize'] as int?,
    createdAtMs: json['createdAtMs'] as int? ?? 0,
    retryCount: json['retryCount'] as int? ?? 0,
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
    ChatMediaStreamServer.instance.onIncomingChatMessage = (payload, remoteIp) {
      unawaited(_handleIncomingJsonChat(payload, remoteIp));
    };
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(ChatMediaStreamServer.instance.ensureStarted().catchError((_) => 0));
    }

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

  Future<void> _handleIncomingJsonChat(Map<String, dynamic> payload, String? remoteIp) async {
    final type = (payload['type'] as String?) ?? 'text';
    final senderId = (payload['senderId'] as String?)?.trim();
    final senderAlias = (payload['senderAlias'] as String?)?.trim();
    final resolvedAlias = (senderAlias != null && senderAlias.isNotEmpty) ? senderAlias : (remoteIp ?? 'Peer');
    final peerKey = resolvePeerKey(peerFingerprint: senderId, peerAlias: resolvedAlias);

    final avatarB64 = payload['senderAvatarBase64'];
    if (avatarB64 is String && avatarB64.isNotEmpty) {
      ChatMediaStreamServer.instance.onIncomingPeerAvatar?.call(peerKey, avatarB64);
    }

    if (type == 'media') {
      final mediaMap = payload['media'];
      if (mediaMap is! Map<String, dynamic>) return;
      final meta = ChatMediaMetadata.fromJson(mediaMap);
      final overrideIp = (remoteIp != null && remoteIp.isNotEmpty) ? remoteIp : null;
      final streamUrl = meta.buildStreamUrl(overrideIp: overrideIp);
      await addMessage(
        peerId: peerKey,
        peerAlias: resolvedAlias,
        isMe: false,
        text: '',
        attachmentName: meta.fileName,
        attachmentSize: meta.fileSize,
        mediaId: meta.mediaId,
        mediaMimeType: meta.mimeType,
        mediaStreamUrl: streamUrl,
        mediaThumbnailBase64: meta.thumbnailBase64,
      );
      if (_persistence.getChatMediaAutoDownload() && !ChatMediaStreamServer.isAudioName(meta.fileName)) {
        final saved = await ChatMediaStreamServer.downloadToDownloads(streamUrl, meta.fileName);
        if (saved != null) {
          await updateMessageAttachmentByMediaId(peerKey, meta.mediaId, saved.path);
        }
      }
      return;
    }

    final text = (payload['text'] as String?) ?? '';
    if (text.isEmpty) return;
    await addMessage(
      peerId: peerKey,
      peerAlias: resolvedAlias,
      isMe: false,
      text: text,
      replyToText: payload['replyToText'] as String?,
      replyToId: payload['replyToId'] as String?,
    );
  }

  /// Resolves the canonical thread key: prefers non-empty [peerFingerprint],
  /// then matches any existing thread with the same [peerAlias] (case-insensitive),
  /// otherwise falls back to [peerAlias].
  String resolvePeerKey({String? peerFingerprint, required String peerAlias}) {
    final fp = peerFingerprint?.trim() ?? '';
    if (fp.isNotEmpty) {
      if (state.containsKey(fp)) return fp;
      return fp;
    }
    final normalizedAlias = peerAlias.trim().toLowerCase();
    if (normalizedAlias.isNotEmpty) {
      for (final entry in state.entries) {
        if (entry.key.trim().toLowerCase() == normalizedAlias) {
          return entry.key;
        }
        if (entry.value.isNotEmpty && entry.value.last.peerAlias.trim().toLowerCase() == normalizedAlias) {
          return entry.key;
        }
      }
    }
    return peerAlias.trim().isNotEmpty ? peerAlias.trim() : 'unknown';
  }

  Future<void> addMessage({
    required String peerId,
    required String peerAlias,
    required bool isMe,
    required String text,
    String? attachmentName,
    String? attachmentPath,
    int? attachmentSize,
    String? mediaId,
    String? mediaMimeType,
    String? mediaStreamUrl,
    String? mediaThumbnailBase64,
    String? replyToText,
    String? replyToId,
    String? transferId,
    bool isSpoiler = false,
  }) async {
    final persistedPath = await ChatMediaStorage.persistIfTemporary(
      attachmentPath,
      preferredName: attachmentName,
    );
    final msg = ChatMessage(
      id: _uuid.v4(),
      peerId: peerId,
      peerAlias: peerAlias,
      isMe: isMe,
      text: text,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      attachmentName: attachmentName,
      attachmentPath: persistedPath,
      attachmentSize: attachmentSize,
      mediaId: mediaId,
      mediaMimeType: mediaMimeType,
      mediaStreamUrl: mediaStreamUrl,
      mediaThumbnailBase64: mediaThumbnailBase64,
      replyToText: replyToText,
      replyToId: replyToId,
      transferId: transferId,
      isSpoiler: isSpoiler,
    );
    final updatedThread = List<ChatMessage>.unmodifiable([...(state[peerId] ?? const []), msg]);
    final updated = Map<String, List<ChatMessage>>.unmodifiable({
      ...state,
      peerId: updatedThread,
    });
    await _save(updated);
    state = updated;
    if (!isMe) {
      final currentUnread = _persistence.getChatUnreadCounts()[peerId] ?? 0;
      await _persistence.setChatUnreadCount(peerId, currentUnread + 1);
      if (_persistence.isChatMessageSound()) {
        unawaited(SystemSound.play(SystemSoundType.click));
      }
    }
  }

  /// Updates a chat message's local [attachmentPath] after the user downloads streamed media on demand.
  Future<void> updateMessageAttachmentPath(String peerId, String messageId, String localPath) async {
    final thread = state[peerId];
    if (thread == null) return;
    final idx = thread.indexWhere((m) => m.id == messageId);
    if (idx == -1) return;
    final nextThread = List<ChatMessage>.from(thread);
    nextThread[idx] = nextThread[idx].copyWith(attachmentPath: localPath);
    final updated = Map<String, List<ChatMessage>>.unmodifiable({
      ...state,
      peerId: List<ChatMessage>.unmodifiable(nextThread),
    });
    await _save(updated);
    state = updated;
  }

  /// Updates a message by [mediaId] with a newly downloaded local file path.
  Future<void> updateMessageAttachmentByMediaId(String peerId, String mediaId, String localPath) async {
    final thread = state[peerId];
    if (thread == null) return;
    final idx = thread.indexWhere((m) => m.mediaId == mediaId);
    if (idx == -1) return;
    final nextThread = List<ChatMessage>.from(thread);
    nextThread[idx] = nextThread[idx].copyWith(attachmentPath: localPath);
    final updated = Map<String, List<ChatMessage>>.unmodifiable({
      ...state,
      peerId: List<ChatMessage>.unmodifiable(nextThread),
    });
    await _save(updated);
    state = updated;
  }

  /// Records or reconciles a completed incoming/outgoing file transfer inside the peer's chat thread.
  /// Deduplicates by [transferId] and avoids duplicating an attachment already sent from ChatTab
  /// within the last 60 seconds.
  Future<void> addOrUpdateTransferMessage({
    required String transferId,
    String? peerFingerprint,
    required String peerAlias,
    required bool isMe,
    required String attachmentName,
    String? attachmentPath,
    int? attachmentSize,
  }) async {
    final persistedPath = await ChatMediaStorage.persistIfTemporary(
      attachmentPath,
      preferredName: attachmentName,
    );
    final key = resolvePeerKey(peerFingerprint: peerFingerprint, peerAlias: peerAlias);
    final existingThread = List<ChatMessage>.from(state[key] ?? const []);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    var matchIndex = existingThread.indexWhere((m) => m.transferId == transferId);
    if (matchIndex == -1 && isMe) {
      // Reconcile an outgoing attachment already logged from ChatTab within the last minute.
      matchIndex = existingThread.lastIndexWhere(
        (m) =>
            m.isMe &&
            m.transferId == null &&
            m.attachmentName == attachmentName &&
            m.attachmentSize == attachmentSize &&
            (nowMs - m.timestampMs).abs() < 60000,
      );
    }

    if (matchIndex != -1) {
      final old = existingThread[matchIndex];
      existingThread[matchIndex] = ChatMessage(
        id: old.id,
        peerId: key,
        peerAlias: peerAlias.isNotEmpty ? peerAlias : old.peerAlias,
        isMe: old.isMe,
        text: old.text,
        timestampMs: old.timestampMs,
        attachmentName: attachmentName,
        attachmentPath: persistedPath ?? old.attachmentPath,
        attachmentSize: attachmentSize ?? old.attachmentSize,
        reactions: old.reactions,
        replyToText: old.replyToText,
        replyToId: old.replyToId,
        transferId: transferId,
        isEdited: old.isEdited,
        isSpoiler: old.isSpoiler,
      );
    } else {
      existingThread.add(
        ChatMessage(
          id: _uuid.v4(),
          peerId: key,
          peerAlias: peerAlias,
          isMe: isMe,
          text: '',
          timestampMs: nowMs,
          attachmentName: attachmentName,
          attachmentPath: persistedPath,
          attachmentSize: attachmentSize,
          transferId: transferId,
        ),
      );
    }

    final updated = Map<String, List<ChatMessage>>.unmodifiable({
      ...state,
      key: List<ChatMessage>.unmodifiable(existingThread),
    });
    await _save(updated);
    state = updated;
  }

  Future<void> toggleReaction(String peerId, String messageId, String emoji) async {
    final thread = state[peerId];
    if (thread == null) return;
    final updatedThread = List<ChatMessage>.unmodifiable(
      thread.map((m) {
        if (m.id != messageId) return m;
        final list = List<String>.from(m.reactions);
        if (list.contains(emoji)) {
          list.remove(emoji);
        } else {
          list.add(emoji);
        }
        return m.copyWith(reactions: List.unmodifiable(list));
      }),
    );
    final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
    await _save(updated);
    state = updated;
  }

  Future<void> editMessage(String peerId, String messageId, String newText) async {
    final thread = state[peerId];
    if (thread == null) return;
    final updatedThread = List<ChatMessage>.unmodifiable(
      thread.map((m) => m.id == messageId ? m.copyWith(text: newText, isEdited: true) : m),
    );
    final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
    await _save(updated);
    state = updated;
  }

  Future<void> deleteMessage(String peerId, String messageId) async {
    final thread = state[peerId];
    if (thread == null) return;
    final updatedThread = List<ChatMessage>.unmodifiable(thread.where((m) => m.id != messageId));
    final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
    await _save(updated);
    state = updated;
  }

  /// Replaces a message locally with a subtle "This message was deleted" placeholder.
  Future<void> markMessageDeleted(String peerId, String messageId) async {
    final thread = state[peerId];
    if (thread == null) return;
    final updatedThread = List<ChatMessage>.unmodifiable(
      thread.map(
        (m) => m.id == messageId
            ? ChatMessage(
                id: m.id,
                peerId: m.peerId,
                peerAlias: m.peerAlias,
                isMe: m.isMe,
                text: '',
                timestampMs: m.timestampMs,
                transferId: m.transferId,
                isDeleted: true,
              )
            : m,
      ),
    );
    final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
    await _save(updated);
    state = updated;
  }

  Future<void> markThreadRead(String peerId) async {
    await _persistence.setChatUnreadCount(peerId, 0);
  }

  Future<void> clearThread(String peerId) async {
    final updated = Map<String, List<ChatMessage>>.from(state)..remove(peerId);
    final unmodifiable = Map<String, List<ChatMessage>>.unmodifiable(updated);
    await _save(unmodifiable);
    await _persistence.setChatUnreadCount(peerId, 0);
    await _saveOutbox(pendingOutbox.where((item) => item.peerId != peerId).toList());
    state = unmodifiable;
  }

  /// Reads all persisted offline outbox items waiting for peers to reconnect.
  List<PendingOutboxItem> get pendingOutbox {
    final raw = _persistence.getPendingOutboxJson();
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().map(PendingOutboxItem.fromJson).toList();
      }
    } catch (_) {}
    return const [];
  }

  int pendingCountForPeer(String peerId) {
    return pendingOutbox.where((item) => item.peerId == peerId).length;
  }

  List<PendingOutboxItem> getOutboxForPeer(String peerId) {
    final items = pendingOutbox.where((item) => item.peerId == peerId).toList();
    items.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    return items;
  }

  static const int maxPendingOutboxItems = 100;
  static const int maxPendingOutboxBytes = 250 * 1024 * 1024; // 250 MB

  int get pendingOutboxTotalBytes {
    return pendingOutbox.fold<int>(0, (sum, item) => sum + (item.attachmentSize ?? 0));
  }

  /// Adds a message locally with `deliveryStatus: 'queued'` and appends it to the persisted outbox.
  /// Returns `null` if the outbox count or byte cap would be exceeded.
  Future<ChatMessage?> queueMessage({
    required String peerId,
    required String peerAlias,
    required String text,
    String? attachmentName,
    String? attachmentPath,
    int? attachmentSize,
    String? replyToText,
    String? replyToId,
  }) async {
    final currentOutbox = pendingOutbox;
    final incomingBytes = attachmentSize ?? 0;
    final currentBytes = currentOutbox.fold<int>(0, (sum, item) => sum + (item.attachmentSize ?? 0));
    if (currentOutbox.length >= maxPendingOutboxItems || (currentBytes + incomingBytes) > maxPendingOutboxBytes) {
      return null;
    }

    final persistedPath = await ChatMediaStorage.persistIfTemporary(
      attachmentPath,
      preferredName: attachmentName,
    );
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final msgId = _uuid.v4();
    final msg = ChatMessage(
      id: msgId,
      peerId: peerId,
      peerAlias: peerAlias,
      isMe: true,
      text: text,
      timestampMs: nowMs,
      attachmentName: attachmentName,
      attachmentPath: persistedPath,
      attachmentSize: attachmentSize,
      replyToText: replyToText,
      replyToId: replyToId,
      deliveryStatus: 'queued',
    );
    final updatedThread = List<ChatMessage>.unmodifiable([...(state[peerId] ?? const []), msg]);
    final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
    await _save(updated);

    final outbox = List<PendingOutboxItem>.from(currentOutbox);
    if (!outbox.any((item) => item.messageId == msgId)) {
      outbox.add(
        PendingOutboxItem(
          messageId: msgId,
          peerId: peerId,
          peerAlias: peerAlias,
          text: text,
          attachmentName: attachmentName,
          attachmentPath: persistedPath,
          attachmentSize: attachmentSize,
          createdAtMs: nowMs,
        ),
      );
      await _saveOutbox(outbox);
    }

    state = updated;
    return msg;
  }

  Future<void> clearOutboxForPeer(String peerId) async {
    final items = getOutboxForPeer(peerId);
    if (items.isEmpty) return;
    final ids = items.map((e) => e.messageId).toSet();
    await _saveOutbox(pendingOutbox.where((item) => item.peerId != peerId).toList());
    final thread = state[peerId];
    if (thread != null) {
      final updatedThread = List<ChatMessage>.unmodifiable(thread.where((m) => !ids.contains(m.id)));
      final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
      await _save(updated);
      state = updated;
    }
  }

  Future<void> updateMessageStatus(String peerId, String messageId, String status) async {
    final thread = state[peerId];
    if (thread == null) return;
    final updatedThread = List<ChatMessage>.unmodifiable(
      thread.map((m) => m.id == messageId ? m.copyWith(deliveryStatus: status) : m),
    );
    final updated = Map<String, List<ChatMessage>>.unmodifiable({...state, peerId: updatedThread});
    await _save(updated);
    state = updated;
  }

  Future<void> removeOutboxItem(String messageId, {bool deleteMessageFromThread = false, String? peerId}) async {
    final remaining = pendingOutbox.where((item) => item.messageId != messageId).toList();
    await _saveOutbox(remaining);
    if (deleteMessageFromThread && peerId != null) {
      await deleteMessage(peerId, messageId);
    }
  }

  Future<void> incrementOutboxRetry(String messageId) async {
    final updated = pendingOutbox.map((item) => item.messageId == messageId ? item.copyWith(retryCount: item.retryCount + 1) : item).toList();
    await _saveOutbox(updated);
  }

  Future<void> _saveOutbox(List<PendingOutboxItem> items) async {
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await _persistence.setPendingOutboxJson(encoded);
  }

  Future<void> _save(Map<String, List<ChatMessage>> threads) async {
    final encoded = jsonEncode({
      for (final entry in threads.entries) entry.key: entry.value.map((m) => m.toJson()).toList(),
    });
    await _persistence.setChatThreadsJson(encoded);
  }
}
