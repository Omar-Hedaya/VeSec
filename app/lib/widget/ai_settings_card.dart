import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/translation_service.dart';
import 'package:localsend_app/widget/ai_usage_cards.dart';
import 'package:localsend_app/widget/dialogs/ai_assistant_dialog.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Uniform collapsed-by-default accordion card in Settings for configuring BYOK & local AI providers
/// and default in-chat translation language.
class AiSettingsCard extends StatefulWidget {
  const AiSettingsCard({super.key});

  @override
  State<AiSettingsCard> createState() => _AiSettingsCardState();
}

class _AiSettingsCardState extends State<AiSettingsCard> with Refena {
  late final TextEditingController _keyController;
  late final TextEditingController _modelController;
  late final TextEditingController _urlController;
  bool _obscureKey = true;
  bool _testing = false;
  bool _fetchingModels = false;
  bool _downloadingModel = false;
  bool? _offlineModelReady;
  bool? _lastTestOk;
  String? _lastTestMessage;

  static const _translateLangs = TranslationService.supportedLanguages;

  @override
  void initState() {
    super.initState();
    final p = ref.read(persistenceProvider);
    final kind = AiProviderKind.fromId(p.getAiProvider());
    _keyController = TextEditingController(text: p.getAiApiKey(kind.id));
    _modelController = TextEditingController(text: p.getAiModel(kind.id));
    _urlController = TextEditingController(text: p.getAiBaseUrl(kind.id));
  }

  @override
  void dispose() {
    _keyController.dispose();
    _modelController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _syncControllersFor(AiProviderKind kind) {
    final p = ref.read(persistenceProvider);
    _keyController.text = p.getAiApiKey(kind.id);
    _modelController.text = p.getAiModel(kind.id);
    _urlController.text = p.getAiBaseUrl(kind.id);
    _lastTestOk = null;
    _lastTestMessage = null;
  }

  String _friendlyError(Object e) {
    final raw = e.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('missing api key')) return ModStrings.aiErrMissingKey;
    if (lower.contains('http 401') || lower.contains('http 403') || lower.contains('api_key_invalid') || lower.contains('invalid api key')) {
      return '${ModStrings.aiErrInvalidKey}\n$raw';
    }
    if (lower.contains('timeoutexception') || lower.contains('timed out')) return ModStrings.aiErrTimeout;
    if (lower.contains('socketexception') || lower.contains('connection refused') || lower.contains('failed host lookup')) {
      return '${ModStrings.aiErrUnreachable}\n$raw';
    }
    return raw;
  }

  Future<void> _testConnection() async {
    final p = ref.read(persistenceProvider);
    final kind = AiProviderKind.fromId(p.getAiProvider());
    final activeModel = AiAssistantService.resolveModel(p, kind);
    setState(() {
      _testing = true;
      _lastTestOk = null;
      _lastTestMessage = null;
    });
    try {
      await AiAssistantService.sendPrompt(
        p,
        userPrompt: 'Reply with: OK',
        includeSchema: false,
      );
      final msg = ModStrings.aiConnectionOk(activeModel);
      if (mounted) {
        setState(() {
          _lastTestOk = true;
          _lastTestMessage = msg;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      final msg = _friendlyError(e);
      if (mounted) {
        setState(() {
          _lastTestOk = false;
          _lastTestMessage = msg;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _fetchAndPickModel(AiProviderKind kind) async {
    final p = ref.read(persistenceProvider);
    setState(() => _fetchingModels = true);
    try {
      final models = await AiAssistantService.fetchModels(p);
      if (!mounted) return;
      if (models.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.aiNoModelsFound)));
        return;
      }
      var query = '';
      final selected = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              final filtered = query.isEmpty ? models : models.where((m) => m.toLowerCase().contains(query.toLowerCase())).toList();
              return SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.72),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              ModStrings.aiSelectModel,
                              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              autofocus: false,
                              onChanged: (v) => setSheetState(() => query = v.trim()),
                              decoration: InputDecoration(
                                hintText: ModStrings.aiSearchModelsHint,
                                prefixIcon: const Icon(Icons.search, size: 18),
                                isDense: true,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(ModStrings.aiNoModelsFound),
                        )
                      else
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final modelId = filtered[i];
                              final isCurrent = modelId == _modelController.text.trim();
                              return ListTile(
                                dense: true,
                                selected: isCurrent,
                                leading: Icon(
                                  isCurrent ? Icons.check_circle_rounded : Icons.memory_rounded,
                                  size: 18,
                                ),
                                title: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(modelId, overflow: TextOverflow.ellipsis),
                                ),
                                onTap: () => Navigator.of(sheetCtx).pop(modelId),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
      if (selected != null && selected.isNotEmpty) {
        _modelController.text = selected;
        await p.setAiModel(kind.id, selected);
        if (mounted) setState(() {});
      }
    } catch (e) {
      if (mounted) {
        final msg = _friendlyError(e);
        setState(() {
          _lastTestOk = false;
          _lastTestMessage = msg;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _fetchingModels = false);
    }
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    String? hintText,
    Widget? suffixIcon,
  }) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(12);
    return InputDecoration(
      hintText: hintText,
      filled: true,
      fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.45),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: colors.primary, width: 1.4),
      ),
      suffixIcon: suffixIcon,
    );
  }

  Widget _fieldLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.read(persistenceProvider);
    final expanded = p.isSettingsSectionExpanded('ai_assistant', defaultValue: false);
    final kind = AiProviderKind.fromId(p.getAiProvider());
    final targetLang = p.getTranslateTargetLang();
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () async {
              await p.setSettingsSectionExpanded('ai_assistant', !expanded);
              if (mounted) setState(() {});
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, size: 20, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ModStrings.aiAssistantTitle,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ModStrings.aiAssistantSub,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Builder(
                          builder: (ctx) {
                            final activeMode = (!Platform.isAndroid && p.getTranslationMode() == 'offline') ? 'online' : p.getTranslationMode();
                            final modeShort = switch (activeMode) {
                              'offline' => ModStrings.translationModeOffline,
                              'ai' => ModStrings.translationModeAi,
                              _ => ModStrings.translationModeOnline,
                            };
                            final langMatch = _translateLangs.where((e) => e.$1 == targetLang).firstOrNull;
                            final langLabel = langMatch != null ? '${langMatch.$2} (${langMatch.$1.toUpperCase()})' : targetLang.toUpperCase();
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: colors.primary.withValues(alpha: 0.28)),
                              ),
                              child: Text(
                                '$modeShort • $langLabel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down, color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(15, 2, 15, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _fieldLabel(context, ModStrings.aiProviderLabel),
                        DropdownButtonFormField<String>(
                          initialValue: kind.id,
                          isExpanded: true,
                          decoration: _fieldDecoration(context),
                          items: AiProviderKind.values
                              .map(
                                (k) => DropdownMenuItem(
                                  value: k.id,
                                  child: Text(k.label, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (val) async {
                            if (val == null) return;
                            final next = AiProviderKind.fromId(val);
                            await p.setAiProvider(next.id);
                            _syncControllersFor(next);
                            if (mounted) setState(() {});
                          },
                        ),
                        if (kind != AiProviderKind.local) ...[
                          const SizedBox(height: 12),
                          _fieldLabel(context, ModStrings.aiApiKeyLabel),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: TextField(
                              controller: _keyController,
                              obscureText: _obscureKey,
                              textDirection: TextDirection.ltr,
                              onChanged: (v) async => p.setAiApiKey(kind.id, v),
                              decoration: _fieldDecoration(
                                context,
                                hintText: kind == AiProviderKind.gemini ? 'AIza...' : 'sk-...',
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (kind == AiProviderKind.custom || kind == AiProviderKind.local) ...[
                          const SizedBox(height: 12),
                          _fieldLabel(context, ModStrings.aiBaseUrlLabel),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: TextField(
                              controller: _urlController,
                              textDirection: TextDirection.ltr,
                              onChanged: (v) async => p.setAiBaseUrl(kind.id, v),
                              decoration: _fieldDecoration(
                                context,
                                hintText: kind == AiProviderKind.local ? 'http://127.0.0.1:11434/v1' : kind.defaultBaseUrl,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        _fieldLabel(context, ModStrings.aiModelLabel),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: TextField(
                                  controller: _modelController,
                                  textDirection: TextDirection.ltr,
                                  onChanged: (v) async => p.setAiModel(kind.id, v),
                                  decoration: _fieldDecoration(
                                    context,
                                    hintText: kind.defaultModel,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 48,
                              child: FilledButton.tonalIcon(
                                onPressed: _fetchingModels ? null : () => _fetchAndPickModel(kind),
                                icon: _fetchingModels
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.cloud_download_outlined, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(ModStrings.aiFetchModels, maxLines: 1),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _fieldLabel(context, ModStrings.aiTranslateLangLabel),
                        DropdownButtonFormField<String>(
                          initialValue: _translateLangs.any((e) => e.$1 == targetLang) ? targetLang : 'ar',
                          isExpanded: true,
                          decoration: _fieldDecoration(context),
                          items: _translateLangs
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e.$1,
                                  child: Text(e.$2, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (val) async {
                            if (val == null) return;
                            await p.setTranslateTargetLang(val);
                            if (mounted) {
                              setState(() => _offlineModelReady = null);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        _fieldLabel(context, ModStrings.translationModeLabel),
                        DropdownButtonFormField<String>(
                          initialValue: (!Platform.isAndroid && p.getTranslationMode() == 'offline') ? 'online' : p.getTranslationMode(),
                          isExpanded: true,
                          decoration: _fieldDecoration(context),
                          items: [
                            DropdownMenuItem(
                              value: 'online',
                              child: Text(ModStrings.translationModeOnline, overflow: TextOverflow.ellipsis),
                            ),
                            if (Platform.isAndroid)
                              DropdownMenuItem(
                                value: 'offline',
                                child: Text(ModStrings.translationModeOffline, overflow: TextOverflow.ellipsis),
                              ),
                            DropdownMenuItem(
                              value: 'ai',
                              child: Text(ModStrings.translationModeAi, overflow: TextOverflow.ellipsis),
                            ),
                          ],
                          onChanged: (val) async {
                            if (val == null) return;
                            await p.setTranslationMode(val);
                            if (val == 'offline' && Platform.isAndroid) {
                              final ready = await TranslationService.isOfflineModelDownloaded(p.getTranslateTargetLang());
                              if (mounted) setState(() => _offlineModelReady = ready);
                            } else if (mounted) {
                              setState(() {});
                            }
                          },
                        ),
                        if (Platform.isAndroid && p.getTranslationMode() == 'offline') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _downloadingModel
                                      ? ModStrings.translationModelDownloading
                                      : (_offlineModelReady == true ? ModStrings.translationModelReady : ModStrings.translationDownloadModel),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: _offlineModelReady == true ? Colors.greenAccent : null,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: _downloadingModel
                                    ? null
                                    : () async {
                                        final messenger = ScaffoldMessenger.of(context);
                                        setState(() => _downloadingModel = true);
                                        try {
                                          final ok = await TranslationService.downloadOfflineModel(p.getTranslateTargetLang());
                                          if (mounted) {
                                            setState(() => _offlineModelReady = ok);
                                          }
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(ok ? ModStrings.translationModelReady : ModStrings.translationModelDownloadFailed),
                                            ),
                                          );
                                        } catch (_) {
                                          if (mounted) setState(() => _offlineModelReady = false);
                                          messenger.showSnackBar(
                                            SnackBar(content: Text(ModStrings.translationModelDownloadFailed)),
                                          );
                                        } finally {
                                          if (mounted) setState(() => _downloadingModel = false);
                                        }
                                      },
                                icon: _downloadingModel
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                    : Icon(_offlineModelReady == true ? Icons.check_circle_outline : Icons.download_rounded, size: 16),
                                label: Text(_offlineModelReady == true ? 'OK' : ModStrings.chatDownloadMedia),
                              ),
                            ],
                          ),
                        ],
                        if (kind == AiProviderKind.local) ...[
                          const SizedBox(height: 10),
                          Text(
                            ModStrings.aiLocalModelWarning,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.amber, fontSize: 11),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () async => AiAssistantDialog.open(context),
                                icon: const Icon(Icons.auto_awesome, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(ModStrings.aiOpenAssistant, maxLines: 1),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _testing ? null : _testConnection,
                                icon: _testing
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.wifi_tethering, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(ModStrings.aiTestConnection, maxLines: 1),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_lastTestMessage != null && _lastTestOk != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: (_lastTestOk! ? Colors.green : Colors.redAccent).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: (_lastTestOk! ? Colors.green : Colors.redAccent).withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _lastTestOk! ? Icons.check_circle_outline : Icons.error_outline,
                                  size: 18,
                                  color: _lastTestOk! ? Colors.greenAccent : Colors.redAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _lastTestMessage!,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: _lastTestOk! ? Colors.greenAccent : Colors.redAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        AiUsageCards(providerKind: kind),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
