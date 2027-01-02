import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// On-demand, offline Arabic Voice-to-Text service backed by TinyASR (WASM)
/// running inside a hidden Android WebView bridge (`TinyAsrBridge.kt`).
///
/// - No model weights are bundled in the base app binary (~866 KB WASM only).
/// - Arabic model (`ar.tzf.gz`, ~29.8 MB) + Silero VAD (`silero_vad.onnx.gz`, ~1.8 MB)
///   are downloaded strictly on first user opt-in into app support storage.
/// - Zero audio leaves the device.
class TinyAsrService {
  TinyAsrService._();
  static final TinyAsrService instance = TinyAsrService._();

  static const String arModelUrl = 'https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/ar.tzf.gz';
  static const String vadModelUrl = 'https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/silero_vad.onnx.gz';
  static const int arModelExpectedBytes = 31288180;
  static const int vadModelExpectedBytes = 1936861;
  static const int totalExpectedBytes = arModelExpectedBytes + vadModelExpectedBytes;

  static const String arFileName = 'ar.tzf.gz';
  static const String vadFileName = 'silero_vad.onnx.gz';

  static const String _prefCachePrefix = 'vesec_tinyasr_cache_';
  static const String _prefFirstUseSeen = 'vesec_tinyasr_first_use_seen';

  static const String firstUseNote = 'التفريغ الصوتي يتم محلياً على جهازك وقد يخطئ في الكلمات الإنجليزية';

  final ValueNotifier<int> modelSizeNotifier = ValueNotifier<int>(0);
  bool _downloadCancelled = false;
  bool _isDownloading = false;
  HttpClient? _activeClient;

  bool get isSupported => Platform.isAndroid;
  bool get isDownloading => _isDownloading;

  String get expectedSizeLabel => '${(totalExpectedBytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  Future<Directory> getModelDir() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, 'tinyasr'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<bool> isModelReady() async {
    try {
      final dir = await getModelDir();
      final ar = File(p.join(dir.path, arFileName));
      final vad = File(p.join(dir.path, vadFileName));
      return await ar.exists() && await ar.length() > 1000000 && await vad.exists() && await vad.length() > 100000;
    } catch (_) {
      return false;
    }
  }

  Future<int> getDownloadedModelBytes() async {
    try {
      final dir = await getModelDir();
      var total = 0;
      for (final name in const [arFileName, vadFileName]) {
        final f = File(p.join(dir.path, name));
        if (await f.exists()) {
          total += await f.length();
        }
      }
      modelSizeNotifier.value = total;
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> refreshModelSize() async {
    await getDownloadedModelBytes();
  }

  /// Deletes downloaded TinyASR model weights to free storage.
  Future<void> deleteModel() async {
    cancelDownload();
    try {
      final dir = await getModelDir();
      for (final name in const [arFileName, vadFileName, '$arFileName.part', '$vadFileName.part']) {
        final f = File(p.join(dir.path, name));
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {}
    modelSizeNotifier.value = 0;
  }

  void cancelDownload() {
    _downloadCancelled = true;
    try {
      _activeClient?.close(force: true);
    } catch (_) {}
    _activeClient = null;
  }

  Future<bool> downloadModel({
    required void Function(double progress, int receivedBytes, int totalBytes) onProgress,
  }) async {
    if (_isDownloading) return false;
    _isDownloading = true;
    _downloadCancelled = false;

    try {
      final dir = await getModelDir();
      final files = <(String url, String name, int expected)>[
        (vadModelUrl, vadFileName, vadModelExpectedBytes),
        (arModelUrl, arFileName, arModelExpectedBytes),
      ];

      var completedBefore = 0;
      for (final entry in files) {
        if (_downloadCancelled) return false;
        final (url, name, expected) = entry;
        final target = File(p.join(dir.path, name));
        if (await target.exists() && await target.length() > (expected * 0.8).round()) {
          completedBefore += await target.length();
          onProgress((completedBefore / totalExpectedBytes).clamp(0.0, 1.0), completedBefore, totalExpectedBytes);
          continue;
        }

        final part = File(p.join(dir.path, '$name.part'));
        if (await part.exists()) {
          await part.delete();
        }

        final client = HttpClient();
        _activeClient = client;
        try {
          final req = await client.getUrl(Uri.parse(url));
          final res = await req.close();
          if (res.statusCode < 200 || res.statusCode >= 300) {
            throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
          }
          final sink = part.openWrite();
          var received = 0;
          try {
            await for (final chunk in res) {
              if (_downloadCancelled) {
                await sink.close();
                if (await part.exists()) await part.delete();
                return false;
              }
              sink.add(chunk);
              received += chunk.length;
              final overall = completedBefore + received;
              onProgress((overall / totalExpectedBytes).clamp(0.0, 1.0), overall, totalExpectedBytes);
            }
            await sink.flush();
            await sink.close();
          } catch (_) {
            await sink.close();
            if (await part.exists()) await part.delete();
            rethrow;
          }
          await part.rename(target.path);
          completedBefore += received;
        } finally {
          try {
            client.close(force: true);
          } catch (_) {}
          if (identical(_activeClient, client)) {
            _activeClient = null;
          }
        }
      }

      await refreshModelSize();
      return await isModelReady();
    } catch (_) {
      return false;
    } finally {
      _isDownloading = false;
      _activeClient = null;
    }
  }

  Future<bool> hasSeenFirstUseNote() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefFirstUseSeen) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> markFirstUseNoteSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefFirstUseSeen, true);
    } catch (_) {}
  }

  String _cacheKey(String id) {
    final hash = id.codeUnits.fold<int>(0, (h, c) => ((h * 31) + c) & 0x7fffffff);
    return '$_prefCachePrefix${id.length}_$hash';
  }

  Future<String?> getCachedTranscript(String cacheId) async {
    if (cacheId.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_cacheKey(cacheId));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCachedTranscript(String cacheId, String text) async {
    if (cacheId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey(cacheId), text);
    } catch (_) {}
  }

  /// Trims extra whitespace, normalizes punctuation spacing, and removes obvious duplicate word artifacts.
  static String cleanTranscriptText(String raw) {
    var cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return '';
    cleaned = cleaned.replaceAllMapped(RegExp(r'([،.,!؟?])\1+'), (m) => m.group(1)!);
    final words = cleaned.split(' ');
    final out = <String>[];
    for (var i = 0; i < words.length; i++) {
      if (i > 0 && words[i] == words[i - 1]) continue;
      out.add(words[i]);
    }
    return out.join(' ').trim();
  }

  /// Runs offline TinyASR transcription via the hidden Android WebView bridge.
  Future<String> transcribeFile({
    required String audioPath,
    required void Function(double progress, String partial) onProgress,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('التفريغ الصوتي المحلي متاح حاليًا على Android فقط.');
    }
    final dir = await getModelDir();
    setTinyAsrProgressHandler((progress, partial) {
      onProgress(progress, cleanTranscriptText(partial));
    });
    final raw = await tinyAsrTranscribe(audioPath: audioPath, modelDir: dir.path);
    return cleanTranscriptText(raw);
  }

  Future<void> cancelTranscription() async {
    if (!isSupported) return;
    await tinyAsrCancel();
  }
}
