import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Prefix carried in `PrepareUpload` text payloads for on-demand chat media metadata.
const String chatMediaMessagePrefix = '__VESEC_MEDIA__:';

/// Lightweight metadata transmitted instead of pushing full image/video files in chat.
class ChatMediaMetadata {
  final String mediaId;
  final String fileName;
  final String mimeType;
  final int fileSize;
  final String senderIp;
  final int senderPort;
  final String token;
  final String? thumbnailBase64;

  const ChatMediaMetadata({
    required this.mediaId,
    required this.fileName,
    required this.mimeType,
    required this.fileSize,
    required this.senderIp,
    required this.senderPort,
    required this.token,
    this.thumbnailBase64,
  });

  String buildStreamUrl({String? overrideIp}) {
    final host = (overrideIp != null && overrideIp.trim().isNotEmpty) ? overrideIp.trim() : senderIp;
    final formattedHost = host.contains(':') && !host.startsWith('[') ? '[$host]' : host;
    return 'http://$formattedHost:$senderPort/api/chat/stream/$mediaId?token=${Uri.encodeQueryComponent(token)}';
  }

  Map<String, dynamic> toJson() => {
    'mediaId': mediaId,
    'fileName': fileName,
    'mimeType': mimeType,
    'fileSize': fileSize,
    'senderIp': senderIp,
    'senderPort': senderPort,
    'token': token,
    if (thumbnailBase64 != null) 'thumbnailBase64': thumbnailBase64,
  };

  factory ChatMediaMetadata.fromJson(Map<String, dynamic> json) => ChatMediaMetadata(
    mediaId: (json['mediaId'] as String?) ?? '',
    fileName: (json['fileName'] as String?) ?? 'media',
    mimeType: (json['mimeType'] as String?) ?? 'application/octet-stream',
    fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
    senderIp: (json['senderIp'] as String?) ?? '',
    senderPort: (json['senderPort'] as num?)?.toInt() ?? 0,
    token: (json['token'] as String?) ?? '',
    thumbnailBase64: json['thumbnailBase64'] as String?,
  );
}

class _StreamEntry {
  final File file;
  final String fileName;
  final String mimeType;
  final String token;
  final DateTime expiresAt;

  const _StreamEntry({
    required this.file,
    required this.fileName,
    required this.mimeType,
    required this.token,
    required this.expiresAt,
  });
}

/// Embedded local HTTP server for token-protected on-demand chat media preview & streaming.
/// Supports HTTP `Range` (`206 Partial Content`) so video players can seek smoothly.
class ChatMediaStreamServer {
  ChatMediaStreamServer._();

  static final ChatMediaStreamServer instance = ChatMediaStreamServer._();
  static const int preferredPort = 53318;
  static const Duration _tokenTtl = Duration(hours: 24);
  static const int _maxThumbnailBytes = 24 * 1024;
  static final _uuid = const Uuid();
  static final _rng = Random.secure();

  HttpServer? _server;
  int? _port;
  final Map<String, _StreamEntry> _entries = {};

  /// Callback invoked when a peer sends a lightweight JSON payload to `POST /api/chat/message`.
  void Function(Map<String, dynamic> payload, String? senderIp)? onIncomingChatMessage;

  /// Callback returning the current device's compressed JPEG avatar bytes for `GET /api/chat/avatar`.
  Uint8List? Function()? onGetSelfAvatar;

  /// Callback invoked when an incoming JSON chat message carries an embedded `senderAvatarBase64`.
  void Function(String peerId, String base64Avatar)? onIncomingPeerAvatar;

  int? get port => _port;

  static const Set<String> imageExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp'};
  static const Set<String> videoExtensions = {'.mp4', '.mkv', '.mov', '.avi', '.webm', '.m4v', '.3gp'};
  static const Set<String> audioExtensions = {'.m4a', '.wav', '.mp3', '.ogg', '.aac', '.opus', '.flac', '.3ga'};

  static bool isImageName(String? name) {
    if (name == null || name.isEmpty) return false;
    return imageExtensions.contains(p.extension(name).toLowerCase());
  }

  static bool isVideoName(String? name) {
    if (name == null || name.isEmpty) return false;
    return videoExtensions.contains(p.extension(name).toLowerCase());
  }

  static bool isAudioName(String? name) {
    if (name == null || name.isEmpty) return false;
    return audioExtensions.contains(p.extension(name).toLowerCase());
  }

  static bool isStreamableMediaName(String? name) => isImageName(name) || isVideoName(name) || isAudioName(name);

  static String inferMimeType(String fileName) {
    switch (p.extension(fileName).toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      case '.bmp':
        return 'image/bmp';
      case '.mp4':
      case '.m4v':
        return 'video/mp4';
      case '.webm':
        return 'video/webm';
      case '.mov':
        return 'video/quicktime';
      case '.mkv':
        return 'video/x-matroska';
      case '.avi':
        return 'video/x-msvideo';
      case '.3gp':
        return 'video/3gpp';
      case '.m4a':
        return 'audio/mp4';
      case '.wav':
        return 'audio/wav';
      case '.mp3':
        return 'audio/mpeg';
      case '.ogg':
      case '.opus':
        return 'audio/ogg';
      case '.aac':
        return 'audio/aac';
      case '.flac':
        return 'audio/flac';
      case '.3ga':
        return 'audio/3gpp';
      default:
        return 'application/octet-stream';
    }
  }

  Future<int> ensureStarted() async {
    final existing = _server;
    if (existing != null && _port != null) {
      return _port!;
    }
    try {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, preferredPort, shared: true);
      _server = server;
      _port = server.port;
      unawaited(_listen(server));
      return _port!;
    } catch (_) {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, 0, shared: true);
      _server = server;
      _port = server.port;
      unawaited(_listen(server));
      return _port!;
    }
  }

  Future<void> _listen(HttpServer server) async {
    await for (final req in server) {
      unawaited(_handleRequest(req));
    }
  }

  static String _generateToken() {
    final bytes = List<int>.generate(24, (_) => _rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  void _pruneExpired() {
    final now = DateTime.now();
    _entries.removeWhere((_, entry) => now.isAfter(entry.expiresAt));
  }

  Future<String> _resolveLocalLanIp(String? peerIp) async {
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      final peerPrefix = (peerIp != null && peerIp.split('.').length == 4)
          ? '${peerIp.split('.')[0]}.${peerIp.split('.')[1]}.${peerIp.split('.')[2]}.'
          : null;
      String? fallback;
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (peerPrefix != null && ip.startsWith(peerPrefix)) {
            return ip;
          }
          fallback ??= ip;
        }
      }
      return fallback ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<String?> _buildImageThumbnailBase64(File file) async {
    try {
      final len = await file.length();
      // Skip decoding huge raw images (> 20 MB) to keep UI responsive.
      if (len <= 0 || len > 20 * 1024 * 1024) return null;
      final raw = await file.readAsBytes();
      final decoded = img.decodeImage(raw);
      if (decoded == null) return null;
      final thumb = decoded.width > 160 ? img.copyResize(decoded, width: 160) : decoded;
      final jpg = img.encodeJpg(thumb, quality: 52);
      if (jpg.isEmpty || jpg.length > _maxThumbnailBytes) return null;
      return base64Encode(jpg);
    } catch (_) {
      return null;
    }
  }

  /// Registers [file] for token-protected streaming and returns metadata to send in chat.
  Future<ChatMediaMetadata> registerMedia({
    required File file,
    required String fileName,
    String? peerIp,
  }) async {
    final activePort = await ensureStarted();
    _pruneExpired();

    final mediaId = _uuid.v4();
    final token = _generateToken();
    final mimeType = inferMimeType(fileName);
    final fileSize = await file.exists() ? await file.length() : 0;
    final senderIp = await _resolveLocalLanIp(peerIp);
    final thumbB64 = isImageName(fileName) ? await _buildImageThumbnailBase64(file) : null;

    _entries[mediaId] = _StreamEntry(
      file: file,
      fileName: fileName,
      mimeType: mimeType,
      token: token,
      expiresAt: DateTime.now().add(_tokenTtl),
    );

    return ChatMediaMetadata(
      mediaId: mediaId,
      fileName: fileName,
      mimeType: mimeType,
      fileSize: fileSize,
      senderIp: senderIp,
      senderPort: activePort,
      token: token,
      thumbnailBase64: thumbB64,
    );
  }

  Future<void> _handleRequest(HttpRequest req) async {
    final res = req.response;
    try {
      res.headers.set('Cache-Control', 'no-store');
      res.headers.set('X-Content-Type-Options', 'nosniff');

      final segments = req.uri.pathSegments;
      if (req.method == 'POST' && segments.length == 3 && segments[0] == 'api' && segments[1] == 'chat' && segments[2] == 'message') {
        final rawBody = await utf8.decoder.bind(req).join();
        if (rawBody.length > 512 * 1024) {
          res.statusCode = HttpStatus.requestEntityTooLarge;
          await res.close();
          return;
        }
        final decoded = jsonDecode(rawBody);
        if (decoded is! Map<String, dynamic>) {
          res.statusCode = HttpStatus.badRequest;
          await res.close();
          return;
        }
        final remoteIp = req.connectionInfo?.remoteAddress.address;
        onIncomingChatMessage?.call(decoded, remoteIp);
        res.statusCode = HttpStatus.ok;
        res.headers.contentType = ContentType.json;
        res.write('{"ok":true}');
        await res.close();
        return;
      }

      final isAvatarPath =
          (segments.length == 3 && segments[0] == 'api' && segments[1] == 'chat' && segments[2] == 'avatar') ||
          (segments.length == 4 && segments[0] == 'api' && segments[1] == 'localsend' && segments[2] == 'v2' && segments[3] == 'avatar');
      if ((req.method == 'GET' || req.method == 'HEAD') && isAvatarPath) {
        final avatarBytes = onGetSelfAvatar?.call();
        if (avatarBytes == null || avatarBytes.isEmpty) {
          res.statusCode = HttpStatus.notFound;
          await res.close();
          return;
        }
        res.statusCode = HttpStatus.ok;
        res.headers.set(HttpHeaders.contentTypeHeader, 'image/jpeg');
        res.headers.set(HttpHeaders.contentLengthHeader, avatarBytes.length);
        if (req.method != 'HEAD') {
          res.add(avatarBytes);
        }
        await res.close();
        return;
      }

      if ((req.method != 'GET' && req.method != 'HEAD') ||
          segments.length != 4 ||
          segments[0] != 'api' ||
          segments[1] != 'chat' ||
          segments[2] != 'stream') {
        res.statusCode = HttpStatus.notFound;
        await res.close();
        return;
      }

      _pruneExpired();
      final mediaId = segments[3];
      final entry = _entries[mediaId];
      if (entry == null) {
        res.statusCode = HttpStatus.notFound;
        await res.close();
        return;
      }

      final suppliedToken = req.uri.queryParameters['token'] ?? '';
      if (suppliedToken.isEmpty || !_constantTimeEquals(suppliedToken, entry.token)) {
        res.statusCode = HttpStatus.forbidden;
        await res.close();
        return;
      }

      if (!await entry.file.exists()) {
        res.statusCode = HttpStatus.notFound;
        await res.close();
        return;
      }

      final totalLength = await entry.file.length();
      res.headers.set(HttpHeaders.contentTypeHeader, entry.mimeType);
      res.headers.set('Accept-Ranges', 'bytes');
      res.headers.set('Content-Disposition', 'inline; filename="${entry.fileName.replaceAll('"', '_')}"');

      final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
      if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
        final spec = rangeHeader.substring('bytes='.length).split(',').first.trim();
        final dashIndex = spec.indexOf('-');
        if (dashIndex != -1) {
          final startStr = spec.substring(0, dashIndex).trim();
          final endStr = spec.substring(dashIndex + 1).trim();

          int start;
          int end;
          if (startStr.isEmpty && endStr.isNotEmpty) {
            final suffixLen = int.tryParse(endStr) ?? 0;
            start = max(0, totalLength - suffixLen);
            end = max(0, totalLength - 1);
          } else {
            start = int.tryParse(startStr) ?? 0;
            end = endStr.isEmpty ? max(0, totalLength - 1) : (int.tryParse(endStr) ?? max(0, totalLength - 1));
          }

          if (totalLength == 0 || start < 0 || start >= totalLength || end < start) {
            res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
            res.headers.set('Content-Range', 'bytes */$totalLength');
            await res.close();
            return;
          }

          end = min(end, totalLength - 1);
          final contentLength = end - start + 1;
          res.statusCode = HttpStatus.partialContent;
          res.headers.set('Content-Range', 'bytes $start-$end/$totalLength');
          res.headers.set(HttpHeaders.contentLengthHeader, contentLength);
          if (req.method == 'HEAD') {
            await res.close();
            return;
          }
          await res.addStream(entry.file.openRead(start, end + 1));
          await res.close();
          return;
        }
      }

      res.statusCode = HttpStatus.ok;
      res.headers.set(HttpHeaders.contentLengthHeader, totalLength);
      if (req.method == 'HEAD') {
        await res.close();
        return;
      }
      await res.addStream(entry.file.openRead());
      await res.close();
    } catch (_) {
      try {
        res.statusCode = HttpStatus.internalServerError;
        await res.close();
      } catch (_) {}
    }
  }

  /// Checks quickly whether a remote stream URL is still reachable on the LAN.
  static Future<bool> isStreamReachable(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.headUrl(uri);
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>();
      return res.statusCode >= 200 && res.statusCode < 400;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads a remote stream URL to the user's Downloads folder (non-destructive unique naming).
  static Future<File?> downloadToDownloads(String url, String fileName) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    IOSink? sink;
    File? targetFile;
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        await res.drain<void>();
        return null;
      }

      Directory? dir;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        dir = await getDownloadsDirectory();
      }
      dir ??= await getApplicationDocumentsDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final safeName = p.basename(fileName).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final stem = p.basenameWithoutExtension(safeName);
      final ext = p.extension(safeName);
      var candidate = File(p.join(dir.path, safeName));
      var index = 1;
      while (await candidate.exists()) {
        candidate = File(p.join(dir.path, '$stem ($index)$ext'));
        index++;
      }

      targetFile = candidate;
      final activeSink = candidate.openWrite();
      sink = activeSink;
      await activeSink.addStream(res);
      await activeSink.flush();
      await activeSink.close();
      sink = null;
      return candidate;
    } catch (_) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (targetFile != null && await targetFile.exists()) {
        try {
          await targetFile.delete();
        } catch (_) {}
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Sends a lightweight JSON chat payload (`type: "text"` or `type: "media"`) directly
  /// to the peer's `POST /api/chat/message` endpoint on [port] (default `preferredPort`).
  /// Returns `true` when the peer acknowledges with HTTP 2xx.
  static Future<bool> sendJsonChatMessage({
    required String peerIp,
    required Map<String, dynamic> payload,
    int port = preferredPort,
  }) async {
    if (peerIp.trim().isEmpty) return false;
    final formattedHost = peerIp.contains(':') && !peerIp.startsWith('[') ? '[$peerIp]' : peerIp;
    final uri = Uri.tryParse('http://$formattedHost:$port/api/chat/message');
    if (uri == null) return false;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      final body = utf8.encode(jsonEncode(payload));
      req.contentLength = body.length;
      req.add(body);
      final res = await req.close().timeout(const Duration(seconds: 5));
      await res.drain<void>();
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads a remote voice note or media file into the app's private cache directory
  /// (`getTemporaryDirectory()/vesec_chat_cache`) for inline playback — NEVER to `Downloads`.
  static Future<File?> downloadToCache(String url, String fileName) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'vesec_chat_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final safeName = p.basename(fileName).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final cacheKey = url.hashCode.toUnsigned(32).toRadixString(16);
    final target = File(p.join(cacheDir.path, '${cacheKey}_$safeName'));
    if (await target.exists() && await target.length() > 0) {
      return target;
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    IOSink? sink;
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        await res.drain<void>();
        return null;
      }
      final activeSink = target.openWrite();
      sink = activeSink;
      await activeSink.addStream(res);
      await activeSink.flush();
      await activeSink.close();
      sink = null;
      return target;
    } catch (_) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (await target.exists()) {
        try {
          await target.delete();
        } catch (_) {}
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Returns the app-private chat cache directory (`<temp>/vesec_chat_cache`).
  static Future<Directory> getCacheDirectory() async {
    final tempDir = await getTemporaryDirectory();
    return Directory(p.join(tempDir.path, 'vesec_chat_cache'));
  }

  /// Computes the deterministic private cache path for a streamed media URL.
  static Future<String> getPrivateCacheFilePath(String url, String fileName) async {
    final cacheDir = await getCacheDirectory();
    final safeName = p.basename(fileName).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final cacheKey = url.hashCode.toUnsigned(32).toRadixString(16);
    return p.join(cacheDir.path, '${cacheKey}_$safeName');
  }

  static bool _isPathInsideDir(String filePath, String dirPath) {
    final normFile = p.normalize(filePath).replaceAll('\\', '/').toLowerCase();
    var normDir = p.normalize(dirPath).replaceAll('\\', '/').toLowerCase();
    if (!normDir.endsWith('/')) normDir = '$normDir/';
    return normFile.startsWith(normDir);
  }

  static bool _isAppVoiceTempFileName(String fileName) {
    final lower = p.basename(fileName).toLowerCase();
    return (lower.startsWith('vesec_voice_') || lower.startsWith('voice_note_') || lower.startsWith('vesec_rec_')) && isAudioName(lower);
  }

  /// Returns `true` ONLY for files owned by VeSec chat (`vesec_chat_cache/`, `chat_media/`,
  /// or app-recorded voice notes inside the app temp directory).
  /// Never returns `true` for user personal folders, Gallery, Downloads, Desktop, or Documents.
  static Future<bool> isAppOwnedChatFile(String? rawPath) async {
    if (rawPath == null || rawPath.trim().isEmpty) return false;
    try {
      final normalized = p.normalize(rawPath.trim());
      final cacheDir = await getCacheDirectory();
      if (_isPathInsideDir(normalized, cacheDir.path)) return true;

      final supportDir = await getApplicationSupportDirectory();
      final mediaDir = Directory(p.join(supportDir.path, 'chat_media'));
      if (_isPathInsideDir(normalized, mediaDir.path)) return true;

      final tempDir = await getTemporaryDirectory();
      if (_isPathInsideDir(normalized, tempDir.path) && _isAppVoiceTempFileName(normalized)) {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Safely deletes app-owned chat cache/recording files ONLY (never user personal files).
  /// Returns total bytes freed.
  static Future<int> deleteAppOwnedFileIfSafe({
    String? path,
    String? streamUrl,
    String? fileName,
  }) async {
    var freed = 0;
    final candidates = <String>{};
    if (path != null && path.trim().isNotEmpty) {
      candidates.add(path.trim());
    }
    if (streamUrl != null && streamUrl.isNotEmpty && fileName != null && fileName.isNotEmpty) {
      try {
        candidates.add(await getPrivateCacheFilePath(streamUrl, fileName));
      } catch (_) {}
    }

    for (final candidate in candidates) {
      if (!await isAppOwnedChatFile(candidate)) continue;
      try {
        final f = File(candidate);
        if (await f.exists()) {
          freed += await f.length();
          await f.delete();
        }
      } catch (_) {}
    }
    return freed;
  }

  /// Calculates total bytes used by app-owned chat media, voice notes, and cache only.
  static Future<int> calculateAppOwnedChatCacheBytes() async {
    var total = 0;
    try {
      final cacheDir = await getCacheDirectory();
      if (await cacheDir.exists()) {
        await for (final entity in cacheDir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            try {
              total += await entity.length();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}

    try {
      final supportDir = await getApplicationSupportDirectory();
      final mediaDir = Directory(p.join(supportDir.path, 'chat_media'));
      if (await mediaDir.exists()) {
        await for (final entity in mediaDir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            try {
              total += await entity.length();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}

    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list(recursive: false, followLinks: false)) {
          if (entity is File && _isAppVoiceTempFileName(entity.path)) {
            try {
              total += await entity.length();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
    return total;
  }

  /// Deletes ONLY app-owned chat files (`chat_media/`), streamed cache (`vesec_chat_cache/`),
  /// and app-recorded voice notes in temp. Never touches user personal folders or Downloads.
  static Future<({int deletedCount, int freedBytes})> clearAllAppOwnedChatCache() async {
    var count = 0;
    var freed = 0;

    Future<void> clearDir(Directory dir) async {
      if (!await dir.exists()) return;
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            final len = await entity.length();
            await entity.delete();
            freed += len;
            count++;
          } catch (_) {}
        }
      }
    }

    try {
      await clearDir(await getCacheDirectory());
    } catch (_) {}

    try {
      final supportDir = await getApplicationSupportDirectory();
      await clearDir(Directory(p.join(supportDir.path, 'chat_media')));
    } catch (_) {}

    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list(recursive: false, followLinks: false)) {
          if (entity is File && _isAppVoiceTempFileName(entity.path)) {
            try {
              final len = await entity.length();
              await entity.delete();
              freed += len;
              count++;
            } catch (_) {}
          }
        }
      }
    } catch (_) {}

    instance._entries.clear();
    return (deletedCount: count, freedBytes: freed);
  }

  /// Fetches a peer's compressed JPEG avatar from `GET /api/chat/avatar` on [port].
  /// Returns `null` if unset (`404`), unreachable, or larger than 90 KB.
  static Future<Uint8List?> fetchPeerAvatar(String peerIp, {int port = preferredPort}) async {
    if (peerIp.trim().isEmpty) return null;
    final formattedHost = peerIp.contains(':') && !peerIp.startsWith('[') ? '[$peerIp]' : peerIp;
    final uri = Uri.tryParse('http://$formattedHost:$port/api/chat/avatar');
    if (uri == null) return null;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(uri);
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        if (builder.length + chunk.length > 90 * 1024) {
          return null;
        }
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
