// dart format off
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';

enum TranslationMode {
  online('online'),
  offline('offline'),
  ai('ai');

  final String id;
  const TranslationMode(this.id);

  static TranslationMode fromId(String id) {
    return TranslationMode.values.firstWhere((m) => m.id == id, orElse: () => TranslationMode.online);
  }
}

enum TranslationStatus { translated, skippedCode, alreadyTargetLang }

class TranslationResult {
  final TranslationStatus status;
  final String text;
  final bool usedFallback;
  final String sourceLang;
  final String targetLang;

  const TranslationResult({
    required this.status,
    required this.text,
    this.usedFallback = false,
    this.sourceLang = 'auto',
    this.targetLang = '',
  });

  String get languagePairLabel {
    final src = sourceLang.trim().isEmpty ? 'AUTO' : sourceLang.trim().split('-').first.toUpperCase();
    final dst = targetLang.trim().isEmpty ? '' : targetLang.trim().split('-').first.toUpperCase();
    return dst.isEmpty ? src : '$src → $dst';
  }
}

class TranslationOfflineException implements Exception {
  final String message;
  const TranslationOfflineException(this.message);

  @override
  String toString() => message;
}

class TranslationService {
  TranslationService._();

  static const List<(String, String)> supportedLanguages = <(String, String)>[
    ('ar', 'العربية'),
    ('en', 'English'),
    ('fr', 'Français'),
    ('de', 'Deutsch'),
    ('es', 'Español'),
    ('tr', 'Türkçe'),
  ];

  static final RegExp _arabicChars = RegExp(r'[\u0600-\u06FF]');
  static final RegExp _latinChars = RegExp(r'[A-Za-z]');
  static const List<String> _cliCommands = [
    r'powershell(\.exe)?',
    r'cmd(\.exe)?',
    'pwsh',
    'bash',
    'sh',
    'sudo',
    'git',
    'flutter',
    'dart',
    'npm',
    'pnpm',
    'yarn',
    'cargo',
    'python3?',
    'pip3?',
    'curl',
    'wget',
    'netsh',
    'adb',
    'docker',
    'kubectl',
    'ssh',
    'scp',
    'cd',
    'ls',
    'dir',
    'mkdir',
    'rm',
    'del',
    'copy',
    'move',
  ];
  static final RegExp _cliPrefix = RegExp('^\\s*(${_cliCommands.join('|')})\\b', caseSensitive: false);
  static final RegExp _pureUrl = RegExp(r'^\s*https?://\S+\s*$', caseSensitive: false);
  static final RegExp _windowsPath = RegExp(r'^\s*[A-Za-z]:\\');

  /// Returns `true` when [text] is pure code, a CLI command, a path, or a URL that should not be translated.
  static bool isPureCodeOrCommand(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return true;
    if (_pureUrl.hasMatch(trimmed)) return true;
    if (trimmed.startsWith('```') && trimmed.endsWith('```')) return true;
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) || (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      return true;
    }
    if (_cliPrefix.hasMatch(trimmed) || _windowsPath.hasMatch(trimmed)) {
      return true;
    }
    return false;
  }

  /// Heuristic check for whether [text] already appears to be written in [targetLang].
  static bool isLikelyInTargetLanguage(String text, String targetLang) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return true;
    final arabicCount = _arabicChars.allMatches(trimmed).length;
    final latinCount = _latinChars.allMatches(trimmed).length;
    final totalLetters = arabicCount + latinCount;
    if (totalLetters == 0) return true;

    final code = targetLang.toLowerCase().split('-').first;
    if (code == 'ar') {
      return arabicCount > 0 && (arabicCount / totalLetters) >= 0.75;
    }
    if (code == 'en') {
      return arabicCount == 0 && RegExp(r'^[\x00-\x7F\s\p{P}\p{S}]*$', unicode: true).hasMatch(trimmed);
    }
    return false;
  }

  static TranslateLanguage? _toMlKitLanguage(String langCode) {
    return switch (langCode.toLowerCase().split('-').first) {
      'ar' => TranslateLanguage.arabic,
      'en' => TranslateLanguage.english,
      'fr' => TranslateLanguage.french,
      'de' => TranslateLanguage.german,
      'es' => TranslateLanguage.spanish,
      'it' => TranslateLanguage.italian,
      'pt' => TranslateLanguage.portuguese,
      'ru' => TranslateLanguage.russian,
      'tr' => TranslateLanguage.turkish,
      'zh' => TranslateLanguage.chinese,
      'ja' => TranslateLanguage.japanese,
      'ko' => TranslateLanguage.korean,
      'hi' => TranslateLanguage.hindi,
      'id' => TranslateLanguage.indonesian,
      'fa' => TranslateLanguage.persian,
      'ur' => TranslateLanguage.urdu,
      _ => null,
    };
  }

  static TranslateLanguage _detectSourceMlKitLanguage(String text, TranslateLanguage target) {
    final arabicCount = _arabicChars.allMatches(text).length;
    if (arabicCount > 0 && target != TranslateLanguage.arabic) {
      return TranslateLanguage.arabic;
    }
    if (target == TranslateLanguage.english) {
      return TranslateLanguage.arabic;
    }
    return TranslateLanguage.english;
  }

  /// Checks whether the Android on-device ML Kit model for [langCode] is already downloaded.
  static Future<bool> isOfflineModelDownloaded(String langCode) async {
    if (!Platform.isAndroid) return false;
    final lang = _toMlKitLanguage(langCode);
    if (lang == null) return false;
    final manager = OnDeviceTranslatorModelManager();
    return manager.isModelDownloaded(lang.bcpCode);
  }

  /// Downloads the Android on-device ML Kit model for [langCode].
  static Future<bool> downloadOfflineModel(String langCode) async {
    if (!Platform.isAndroid) return false;
    final lang = _toMlKitLanguage(langCode);
    if (lang == null) return false;
    final manager = OnDeviceTranslatorModelManager();
    final already = await manager.isModelDownloaded(lang.bcpCode);
    if (already) return true;
    return manager.downloadModel(lang.bcpCode);
  }

  /// Translates [text] to [targetLang] using the configured [mode].
  static Future<TranslationResult> translate(
    PersistenceService persistence, {
    required String text,
    required String targetLang,
    TranslationMode? modeOverride,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const TranslationResult(status: TranslationStatus.skippedCode, text: '');
    }
    if (isPureCodeOrCommand(trimmed)) {
      return const TranslationResult(status: TranslationStatus.skippedCode, text: '');
    }
    if (isLikelyInTargetLanguage(trimmed, targetLang)) {
      return const TranslationResult(status: TranslationStatus.alreadyTargetLang, text: '');
    }

    final mode = modeOverride ?? TranslationMode.fromId(persistence.getTranslationMode());
    String translated;
    String detectedSource = 'auto';
    var usedFallback = false;

    switch (mode) {
      case TranslationMode.online:
        final res = await _translateOnline(trimmed, targetLang);
        translated = res.text;
        detectedSource = res.sourceLang;
      case TranslationMode.offline:
        if (Platform.isAndroid) {
          final res = await _translateOfflineAndroid(trimmed, targetLang);
          translated = res.text;
          detectedSource = res.sourceLang;
        } else {
          // ML Kit is mobile-only; gracefully fall back to online standard translation on desktop.
          usedFallback = true;
          final res = await _translateOnline(trimmed, targetLang);
          translated = res.text;
          detectedSource = res.sourceLang;
        }
      case TranslationMode.ai:
        translated = await AiAssistantService.translateText(persistence, text: trimmed, targetLang: targetLang);
        detectedSource = _arabicChars.hasMatch(trimmed) && !targetLang.toLowerCase().startsWith('ar') ? 'ar' : 'auto';
    }

    final clean = translated.trim();
    if (clean.isEmpty || clean.toLowerCase() == trimmed.toLowerCase()) {
      return TranslationResult(
        status: TranslationStatus.alreadyTargetLang,
        text: '',
        sourceLang: detectedSource,
        targetLang: targetLang,
      );
    }
    return TranslationResult(
      status: TranslationStatus.translated,
      text: clean,
      usedFallback: usedFallback,
      sourceLang: detectedSource,
      targetLang: targetLang,
    );
  }

  static Future<({String text, String sourceLang})> _translateOnline(String text, String targetLang) async {
    final normalizedTarget = targetLang.trim().isEmpty ? 'ar' : targetLang.trim().split('-').first;
    final query = {'client': 'gtx', 'sl': 'auto', 'tl': normalizedTarget, 'dt': 't', 'q': text};
    final uri = Uri.https('translate.googleapis.com', '/translate_a/single', query);

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 10));
      if (response.statusCode != HttpStatus.ok) {
        throw TranslationOfflineException('HTTP ${response.statusCode}');
      }
      final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(body);
      if (decoded is List && decoded.isNotEmpty && decoded.first is List) {
        final buffer = StringBuffer();
        for (final part in decoded.first as List) {
          if (part is List && part.isNotEmpty && part.first is String) {
            buffer.write(part.first as String);
          }
        }
        final detected = (decoded.length > 2 && decoded[2] is String && (decoded[2] as String).trim().isNotEmpty)
            ? (decoded[2] as String).trim()
            : 'auto';
        return (text: buffer.toString(), sourceLang: detected);
      }
      throw const TranslationOfflineException('Invalid translation response');
    } on SocketException {
      throw const TranslationOfflineException('offline');
    } on TimeoutException {
      throw const TranslationOfflineException('timeout');
    } finally {
      client.close(force: true);
    }
  }

  static Future<({String text, String sourceLang})> _translateOfflineAndroid(String text, String targetLang) async {
    final target = _toMlKitLanguage(targetLang);
    if (target == null) {
      throw UnsupportedError('Unsupported offline language: $targetLang');
    }
    final source = _detectSourceMlKitLanguage(text, target);
    final manager = OnDeviceTranslatorModelManager();
    if (!await manager.isModelDownloaded(source.bcpCode)) {
      await manager.downloadModel(source.bcpCode);
    }
    if (!await manager.isModelDownloaded(target.bcpCode)) {
      await manager.downloadModel(target.bcpCode);
    }

    final translator = OnDeviceTranslator(sourceLanguage: source, targetLanguage: target);
    try {
      final out = await translator.translateText(text);
      return (text: out, sourceLang: source.bcpCode);
    } finally {
      await translator.close();
    }
  }
}
