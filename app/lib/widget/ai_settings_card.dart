import 'package:flutter/material.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';
import 'package:localsend_app/util/mod_strings.dart';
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

  static const _translateLangs = <(String, String)>[
    ('ar', 'العربية'),
    ('en', 'English'),
    ('fr', 'Français'),
    ('de', 'Deutsch'),
    ('es', 'Español'),
    ('tr', 'Türkçe'),
  ];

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
  }

  Future<void> _testConnection() async {
    setState(() => _testing = true);
    try {
      final reply = await AiAssistantService.sendPrompt(
        ref.read(persistenceProvider),
        userPrompt: 'Reply with: OK',
        includeSchema: false,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('OK: ${reply.text.characters.take(60)}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                    padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: kind.id,
                          decoration: InputDecoration(labelText: ModStrings.aiProviderLabel, isDense: true),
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
                        const SizedBox(height: 10),
                        if (kind != AiProviderKind.local) ...[
                          TextField(
                            controller: _keyController,
                            obscureText: _obscureKey,
                            textDirection: TextDirection.ltr,
                            onChanged: (v) async => p.setAiApiKey(kind.id, v),
                            decoration: InputDecoration(
                              labelText: ModStrings.aiApiKeyLabel,
                              isDense: true,
                              suffixIcon: IconButton(
                                icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                                onPressed: () => setState(() => _obscureKey = !_obscureKey),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        TextField(
                          controller: _modelController,
                          textDirection: TextDirection.ltr,
                          onChanged: (v) async => p.setAiModel(kind.id, v),
                          decoration: InputDecoration(
                            labelText: ModStrings.aiModelLabel,
                            hintText: kind.defaultModel,
                            isDense: true,
                          ),
                        ),
                        if (kind == AiProviderKind.custom || kind == AiProviderKind.local) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _urlController,
                            textDirection: TextDirection.ltr,
                            onChanged: (v) async => p.setAiBaseUrl(kind.id, v),
                            decoration: InputDecoration(
                              labelText: ModStrings.aiBaseUrlLabel,
                              hintText: kind.defaultBaseUrl,
                              isDense: true,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _translateLangs.any((e) => e.$1 == targetLang) ? targetLang : 'ar',
                          decoration: InputDecoration(labelText: ModStrings.aiTranslateLangLabel, isDense: true),
                          items: _translateLangs.map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2))).toList(),
                          onChanged: (val) async {
                            if (val == null) return;
                            await p.setTranslateTargetLang(val);
                            if (mounted) setState(() {});
                          },
                        ),
                        if (kind == AiProviderKind.local) ...[
                          const SizedBox(height: 8),
                          Text(
                            ModStrings.aiLocalModelWarning,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.amber, fontSize: 11),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () async => AiAssistantDialog.open(context),
                              icon: const Icon(Icons.auto_awesome, size: 16),
                              label: Text(ModStrings.aiOpenAssistant),
                            ),
                            OutlinedButton.icon(
                              onPressed: _testing ? null : _testConnection,
                              icon: _testing
                                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.wifi_tethering, size: 16),
                              label: Text(ModStrings.aiTestConnection),
                            ),
                          ],
                        ),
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
