import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/chat_media_stream_server.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Prefix used to silently exchange compressed avatars over the existing LAN chat message channel
/// without altering the core LocalSend v2 wire protocol or polluting chat history.
const avatarMessagePrefix = '[LSAVATAR]';

/// Immutable snapshot of decoded in-memory avatar bytes so `ListView.builder` never hits disk.
class AvatarState {
  final Uint8List? selfAvatar;
  final Map<String, Uint8List> peerAvatars;

  const AvatarState({
    this.selfAvatar,
    this.peerAvatars = const {},
  });

  Uint8List? avatarForPeer(String peerId, {String? alias}) {
    final direct = peerAvatars[peerId];
    if (direct != null) return direct;
    if (alias != null && alias.trim().isNotEmpty) {
      final target = alias.trim().toLowerCase();
      for (final entry in peerAvatars.entries) {
        if (entry.key.trim().toLowerCase() == target) {
          return entry.value;
        }
      }
    }
    return null;
  }

  AvatarState copyWith({
    Uint8List? selfAvatar,
    bool clearSelf = false,
    Map<String, Uint8List>? peerAvatars,
  }) => AvatarState(
    selfAvatar: clearSelf ? null : (selfAvatar ?? this.selfAvatar),
    peerAvatars: peerAvatars ?? this.peerAvatars,
  );
}

final avatarProvider = NotifierProvider<AvatarService, AvatarState>((ref) {
  return AvatarService(ref.read(persistenceProvider));
});

/// Manages local profile avatar and per-peer cached/overridden avatars with center-square
/// JPEG compression (`<= 160x160`) and an in-memory `Uint8List` cache.
class AvatarService extends PureNotifier<AvatarState> {
  final PersistenceService _persistence;
  final Set<String> _fetchAttemptedKeys = {};
  final Set<String> _fetchInFlightKeys = {};
  final Map<String, DateTime> _lastMissAttemptAt = {};

  AvatarService(this._persistence);

  static const int _maxAvatarDim = 160;
  static const int _jpegQuality = 78;
  static const int _maxBase64Length = 120000; // ~90 KB safety guard for incoming LAN avatars
  static const Duration _missRetryCooldown = Duration(seconds: 60);

  @override
  AvatarState init() {
    ChatMediaStreamServer.instance.onGetSelfAvatar = () => state.selfAvatar;
    ChatMediaStreamServer.instance.onIncomingPeerAvatar = (peerId, b64) {
      unawaited(setPeerAvatarFromBase64(peerId, b64));
    };

    Uint8List? selfBytes;
    final selfRaw = _persistence.getSelfAvatarBase64();
    if (selfRaw != null && selfRaw.isNotEmpty) {
      try {
        selfBytes = base64Decode(selfRaw);
      } catch (_) {}
    }

    final peersMap = <String, Uint8List>{};
    final peersRaw = _persistence.getPeerAvatarsJson();
    if (peersRaw != null && peersRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(peersRaw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final v = entry.value;
            if (v is String && v.isNotEmpty) {
              try {
                peersMap[entry.key] = base64Decode(v);
              } catch (_) {}
            }
          }
        }
      } catch (_) {}
    }

    return AvatarState(
      selfAvatar: selfBytes,
      peerAvatars: Map.unmodifiable(peersMap),
    );
  }

  /// Decodes, center-crops to square, resizes to `160x160`, and JPEG-encodes raw image bytes.
  static Uint8List? compressToAvatarBytes(Uint8List rawBytes) {
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return null;

      final size = decoded.width < decoded.height ? decoded.width : decoded.height;
      final offsetX = (decoded.width - size) ~/ 2;
      final offsetY = (decoded.height - size) ~/ 2;
      final cropped = img.copyCrop(decoded, x: offsetX, y: offsetY, width: size, height: size);
      final targetDim = size > _maxAvatarDim ? _maxAvatarDim : size;
      final resized = img.copyResize(cropped, width: targetDim, height: targetDim, interpolation: img.Interpolation.linear);
      final encoded = img.encodeJpg(resized, quality: _jpegQuality);
      return Uint8List.fromList(encoded);
    } catch (_) {
      return null;
    }
  }

  Future<bool> pickAndSetSelfAvatar() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return false;
      return await setSelfAvatarFromFile(File(picked.path));
    } catch (_) {
      return false;
    }
  }

  Future<bool> setSelfAvatarFromFile(File file) async {
    try {
      if (!await file.exists()) return false;
      final raw = await file.readAsBytes();
      final compressed = compressToAvatarBytes(raw);
      if (compressed == null) return false;
      await _persistence.setSelfAvatarBase64(base64Encode(compressed));
      state = state.copyWith(selfAvatar: compressed);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearSelfAvatar() async {
    await _persistence.setSelfAvatarBase64(null);
    state = state.copyWith(clearSelf: true);
  }

  String? getSelfAvatarPayload() {
    final bytes = state.selfAvatar;
    if (bytes == null || bytes.isEmpty) return null;
    return '$avatarMessagePrefix${base64Encode(bytes)}';
  }

  /// Returns a compact base64 JPEG thumbnail of the current device avatar (or `null` if unset/too large).
  String? getSelfAvatarBase64() {
    final bytes = state.selfAvatar;
    if (bytes == null || bytes.isEmpty) return null;
    final b64 = base64Encode(bytes);
    if (b64.length > 48000) return null;
    return b64;
  }

  /// Fetches a peer's avatar from their embedded `GET /api/chat/avatar` endpoint and caches it locally.
  /// Deduplicated per `(peerId, peerIp)` per session after a successful fetch unless [force] is `true`,
  /// and cooled down briefly after a miss/404 so discovery refreshes do not spam the LAN.
  Future<bool> fetchAndCachePeerAvatar({
    required String peerId,
    required String peerIp,
    bool force = false,
  }) async {
    if (peerId.isEmpty || peerIp.isEmpty) return false;
    final dedupeKey = '$peerId@$peerIp';
    if (!force && _fetchAttemptedKeys.contains(dedupeKey)) return false;
    if (!force) {
      final lastMiss = _lastMissAttemptAt[dedupeKey];
      if (lastMiss != null && DateTime.now().difference(lastMiss) < _missRetryCooldown) {
        return false;
      }
    }
    if (!_fetchInFlightKeys.add(dedupeKey)) return false;

    try {
      final raw = await ChatMediaStreamServer.fetchPeerAvatar(peerIp);
      if (raw == null || raw.isEmpty) {
        _lastMissAttemptAt[dedupeKey] = DateTime.now();
        return false;
      }
      final compressed = compressToAvatarBytes(raw);
      if (compressed == null) {
        _lastMissAttemptAt[dedupeKey] = DateTime.now();
        return false;
      }
      await _storePeerAvatar(peerId, compressed);
      _lastMissAttemptAt.remove(dedupeKey);
      _fetchAttemptedKeys.add(dedupeKey);
      return true;
    } finally {
      _fetchInFlightKeys.remove(dedupeKey);
    }
  }

  Future<bool> pickAndSetPeerAvatar(String peerId) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return false;
      return await setPeerAvatarFromFile(peerId, File(picked.path));
    } catch (_) {
      return false;
    }
  }

  Future<bool> setPeerAvatarFromFile(String peerId, File file) async {
    if (peerId.isEmpty) return false;
    try {
      if (!await file.exists()) return false;
      final raw = await file.readAsBytes();
      final compressed = compressToAvatarBytes(raw);
      if (compressed == null) return false;
      await _storePeerAvatar(peerId, compressed);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setPeerAvatarFromBase64(String peerId, String b64) async {
    if (peerId.isEmpty || b64.isEmpty || b64.length > _maxBase64Length) return false;
    try {
      final raw = base64Decode(b64.trim());
      final compressed = compressToAvatarBytes(raw);
      if (compressed == null) return false;
      await _storePeerAvatar(peerId, compressed);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearPeerAvatar(String peerId) async {
    if (!state.peerAvatars.containsKey(peerId)) return;
    final next = Map<String, Uint8List>.from(state.peerAvatars)..remove(peerId);
    await _savePeersMap(next);
    state = state.copyWith(peerAvatars: Map.unmodifiable(next));
  }

  Future<void> _storePeerAvatar(String peerId, Uint8List bytes) async {
    final next = Map<String, Uint8List>.from(state.peerAvatars);
    next[peerId] = bytes;
    await _savePeersMap(next);
    unawaited(_writePeerAvatarCacheFile(peerId, bytes));
    state = state.copyWith(peerAvatars: Map.unmodifiable(next));
  }

  Future<void> _writePeerAvatarCacheFile(String peerId, Uint8List bytes) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final dir = Directory(p.join(tempDir.path, 'vesec_avatars'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final safeId = peerId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final file = File(p.join(dir.path, '$safeId.jpg'));
      await file.writeAsBytes(bytes, flush: true);
    } catch (_) {}
  }

  Future<void> _savePeersMap(Map<String, Uint8List> map) async {
    final jsonMap = <String, String>{
      for (final entry in map.entries) entry.key: base64Encode(entry.value),
    };
    await _persistence.setPeerAvatarsJson(jsonEncode(jsonMap));
  }
}
