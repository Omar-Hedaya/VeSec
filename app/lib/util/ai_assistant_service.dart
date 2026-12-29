import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Structured proposal returned by the AI assistant when it wants to perform a VeSec action.
/// Always presented to the user in a Confirm / Cancel card before executing.
class AiToolProposal {
  final String name; // change_setting | send_message | translate_message | explain_feature
  final Map<String, dynamic> args;
  final String summary;

  const AiToolProposal({required this.name, required this.args, required this.summary});
}

class AiReply {
  final String text;
  final AiToolProposal? toolProposal;

  const AiReply({required this.text, this.toolProposal});
}

/// Supported multi-provider BYOK & local AI backends.
enum AiProviderKind {
  gemini('gemini', 'Gemini API', 'gemini-2.5-flash', ''),
  openrouter('openrouter', 'OpenRouter', 'google/gemini-2.5-flash', 'https://openrouter.ai/api/v1'),
  groq('groq', 'Groq', 'llama-3.3-70b-versatile', 'https://api.groq.com/openai/v1'),
  custom('custom', 'Custom OpenAI-Compatible', 'gpt-4o-mini', 'https://api.openai.com/v1'),
  local('local', 'Local (Ollama / LM Studio)', 'llama3.2', 'http://localhost:11434/v1')
  ;

  final String id;
  final String label;
  final String defaultModel;
  final String defaultBaseUrl;

  const AiProviderKind(this.id, this.label, this.defaultModel, this.defaultBaseUrl);

  static AiProviderKind fromId(String id) {
    return AiProviderKind.values.firstWhere((p) => p.id == id, orElse: () => AiProviderKind.gemini);
  }
}

/// Lightweight structured App Capability Map bundled at compile time so the AI assistant
/// accurately knows what VeSec can do without trying to read Dart source files on-device.
const String vesecCapabilitySchema = '''
VeSec (Velocity + Security) is a cross-platform local LAN file sharing & offline chat app (Android + Windows, port 53317, LocalSend v2 compatible).
Screens/Tabs: Receive (identity card, avatar, QR/link web share, update check), Send (nearby peers, favorites, quick-send tools dropdown, drag & drop), Chat (offline outbox queue, WhatsApp-style attachments, voice notes, translation, avatars, themes, peer info sheet), Settings (collapsed-by-default accordion cards: General, Receive, Send, Network, VeSec Extras, AI Assistant, Other).
Editable settings keys for change_setting(key, value):
- theme: "system" | "light" | "dark"
- enableAnimations: bool
- quickSave: bool
- sortFilesByType: bool
- stripExifMetadata: bool
- convertModernImagesToJpg: bool
- autoZipFolders: bool
- forceIpv4: bool
- enableHaptics: bool
Available safe tools (when the user asks to perform an action, output ONLY one JSON block fenced with ```tool ... ```):
- {"tool":"change_setting","args":{"key":"theme","value":"dark"},"summary":"Switch theme to dark mode"}
- {"tool":"send_message","args":{"peer":"<alias>","text":"<message>"},"summary":"Send LAN chat message"}
- {"tool":"translate_message","args":{"text":"<text>","targetLang":"ar"},"summary":"Translate text"}
- {"tool":"explain_feature","args":{"featureName":"<name>"},"summary":"Explain VeSec feature"}
Always respond concisely in the user's language (Arabic or English). Never invent unsupported actions.
''';

/// Unified BYOK + Local HTTP AI adapter using `dart:io` HttpClient (zero extra native dependencies).
class AiAssistantService {
  AiAssistantService._();

  static final _toolBlockRegex = RegExp(r'```tool\s*([\s\S]*?)\s*```', multiLine: true);

  static String resolveModel(PersistenceService p, AiProviderKind kind) {
    final stored = p.getAiModel(kind.id);
    return stored.isNotEmpty ? stored : kind.defaultModel;
  }

  static String resolveBaseUrl(PersistenceService p, AiProviderKind kind) {
    final stored = p.getAiBaseUrl(kind.id);
    return stored.isNotEmpty ? stored : kind.defaultBaseUrl;
  }

  /// Queries the active provider's live models list (`v1beta/models` for Gemini, `/models` for OpenAI-compatible).
  static Future<List<String>> fetchModels(PersistenceService persistence) async {
    final kind = AiProviderKind.fromId(persistence.getAiProvider());
    final apiKey = persistence.getAiApiKey(kind.id);
    final baseUrl = resolveBaseUrl(persistence, kind);

    if (kind != AiProviderKind.local && apiKey.isEmpty) {
      throw StateError(ModStrings.aiErrMissingKey);
    }

    final Uri uri;
    final headers = <String, String>{};
    if (kind == AiProviderKind.gemini) {
      uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey');
    } else {
      final normalized = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
      final endpoint = normalized.endsWith('/models') ? normalized : '$normalized/models';
      uri = Uri.parse(endpoint);
      if (apiKey.isNotEmpty) {
        headers[HttpHeaders.authorizationHeader] = 'Bearer $apiKey';
      }
    }

    final json = await _getJson(uri, headers);
    final ids = <String>[];
    if (kind == AiProviderKind.gemini) {
      final models = json['models'];
      if (models is List) {
        for (final item in models) {
          if (item is Map<String, dynamic>) {
            final methods = item['supportedGenerationMethods'];
            if (methods is List && !methods.contains('generateContent')) {
              continue;
            }
            final name = item['name']?.toString() ?? '';
            if (name.isNotEmpty) {
              ids.add(name.startsWith('models/') ? name.substring(7) : name);
            }
          }
        }
      }
    } else {
      final data = json['data'];
      if (data is List) {
        for (final item in data) {
          if (item is Map<String, dynamic>) {
            final id = item['id']?.toString() ?? '';
            if (id.isNotEmpty) ids.add(id);
          }
        }
      } else if (json['models'] is List) {
        for (final item in json['models'] as List) {
          if (item is Map<String, dynamic>) {
            final name = item['name']?.toString() ?? '';
            if (name.isNotEmpty) ids.add(name);
          }
        }
      }
    }

    ids.sort();
    return ids.toSet().toList();
  }

  static Future<String> translateText(
    PersistenceService persistence, {
    required String text,
    required String targetLang,
  }) async {
    final prompt =
        'Translate the following text into language code "$targetLang". Output ONLY the translated text with no quotes or explanation:\n\n$text';
    final reply = await sendPrompt(persistence, userPrompt: prompt, includeSchema: false);
    return reply.text.trim();
  }

  static Future<AiReply> sendPrompt(
    PersistenceService persistence, {
    required String userPrompt,
    bool includeSchema = true,
  }) async {
    final kind = AiProviderKind.fromId(persistence.getAiProvider());
    final apiKey = persistence.getAiApiKey(kind.id);
    final model = resolveModel(persistence, kind);
    final baseUrl = resolveBaseUrl(persistence, kind);

    if (kind != AiProviderKind.local && apiKey.isEmpty) {
      throw StateError(ModStrings.aiErrMissingKey);
    }

    final systemText = includeSchema ? vesecCapabilitySchema : 'You are a concise, accurate translator and assistant.';
    final rawText = kind == AiProviderKind.gemini
        ? await _callGemini(apiKey: apiKey, model: model, systemText: systemText, userPrompt: userPrompt)
        : await _callOpenAiCompatible(
            baseUrl: baseUrl,
            apiKey: apiKey,
            model: model,
            systemText: systemText,
            userPrompt: userPrompt,
          );

    final match = _toolBlockRegex.firstMatch(rawText);
    AiToolProposal? proposal;
    var cleanText = rawText;
    if (match != null) {
      final jsonStr = match.group(1)?.trim() ?? '';
      try {
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map<String, dynamic> && decoded['tool'] is String) {
          final args = decoded['args'] is Map<String, dynamic> ? decoded['args'] as Map<String, dynamic> : <String, dynamic>{};
          proposal = AiToolProposal(
            name: decoded['tool'] as String,
            args: args,
            summary: (decoded['summary'] as String?) ?? (decoded['tool'] as String),
          );
          cleanText = rawText.replaceFirst(match.group(0)!, '').trim();
        }
      } catch (_) {}
    }

    return AiReply(text: cleanText, toolProposal: proposal);
  }

  static Future<String> _callGemini({
    required String apiKey,
    required String model,
    required String systemText,
    required String userPrompt,
  }) async {
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey');
    final payload = {
      'systemInstruction': {
        'parts': [
          {'text': systemText},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userPrompt},
          ],
        },
      ],
    };
    final json = await _postJson(uri, payload, const {});
    final candidates = json['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final content = (candidates.first as Map<String, dynamic>)['content'];
      final parts = content is Map<String, dynamic> ? content['parts'] : null;
      if (parts is List && parts.isNotEmpty) {
        final text = (parts.first as Map<String, dynamic>)['text'];
        if (text is String && text.trim().isNotEmpty) return text.trim();
      }
    }
    throw StateError('Empty response from Gemini API.');
  }

  static Future<String> _callOpenAiCompatible({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String systemText,
    required String userPrompt,
  }) async {
    final normalized = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final endpoint = normalized.endsWith('/chat/completions') ? normalized : '$normalized/chat/completions';
    final uri = Uri.parse(endpoint);
    final headers = <String, String>{
      if (apiKey.isNotEmpty) HttpHeaders.authorizationHeader: 'Bearer $apiKey',
    };
    final payload = {
      'model': model,
      'messages': [
        {'role': 'system', 'content': systemText},
        {'role': 'user', 'content': userPrompt},
      ],
    };
    final json = await _postJson(uri, payload, headers);
    final choices = json['choices'];
    if (choices is List && choices.isNotEmpty) {
      final msg = (choices.first as Map<String, dynamic>)['message'];
      final content = msg is Map<String, dynamic> ? msg['content'] : null;
      if (content is String && content.trim().isNotEmpty) return content.trim();
    }
    throw StateError('Empty response from $endpoint.');
  }

  static Future<Map<String, dynamic>> _getJson(
    Uri uri,
    Map<String, String> extraHeaders,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 30));
      extraHeaders.forEach(req.headers.set);
      final res = await req.close().timeout(const Duration(seconds: 30));
      final body = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 30));
      if (res.statusCode == 404) {
        throw StateError(ModStrings.aiErrModelNotFound);
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw StateError('${ModStrings.aiErrInvalidKey} (HTTP ${res.statusCode})');
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError('HTTP ${res.statusCode}: ${body.length > 180 ? '${body.substring(0, 180)}…' : body}');
      }
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw StateError('Invalid JSON response.');
    } on TimeoutException {
      throw StateError(ModStrings.aiErrTimeout90);
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, dynamic> payload,
    Map<String, String> extraHeaders,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(uri).timeout(const Duration(seconds: 30));
      req.headers.contentType = ContentType.json;
      extraHeaders.forEach(req.headers.set);
      req.add(utf8.encode(jsonEncode(payload)));
      final res = await req.close().timeout(const Duration(seconds: 90));
      final body = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 45));
      if (res.statusCode == 404) {
        throw StateError(ModStrings.aiErrModelNotFound);
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw StateError('${ModStrings.aiErrInvalidKey} (HTTP ${res.statusCode})');
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError('HTTP ${res.statusCode}: ${body.length > 180 ? '${body.substring(0, 180)}…' : body}');
      }
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw StateError('Invalid JSON response.');
    } on TimeoutException {
      throw StateError(ModStrings.aiErrTimeout90);
    } finally {
      client.close(force: true);
    }
  }
}
