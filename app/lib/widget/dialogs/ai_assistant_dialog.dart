import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/chat_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:refena_flutter/refena_flutter.dart';

class _AiMessage {
  final bool isUser;
  final String text;
  final AiToolProposal? proposal;
  final bool proposalResolved;

  const _AiMessage({
    required this.isUser,
    required this.text,
    this.proposal,
    this.proposalResolved = false,
  });

  _AiMessage resolve() => _AiMessage(isUser: isUser, text: text, proposal: proposal, proposalResolved: true);
}

/// Interactive VeSec AI Assistant dialog with bundled capability schema and
/// mandatory Confirm / Cancel cards before executing sensitive tool actions.
class AiAssistantDialog extends StatefulWidget {
  const AiAssistantDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const AiAssistantDialog(),
    );
  }

  @override
  State<AiAssistantDialog> createState() => _AiAssistantDialogState();
}

class _AiAssistantDialogState extends State<AiAssistantDialog> with Refena {
  final _controller = TextEditingController();
  final _messages = <_AiMessage>[];
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final prompt = _controller.text.trim();
    if (prompt.isEmpty || _loading) return;
    _controller.clear();
    setState(() {
      _messages.add(_AiMessage(isUser: true, text: prompt));
      _loading = true;
    });

    try {
      final reply = await AiAssistantService.sendPrompt(
        ref.read(persistenceProvider),
        userPrompt: prompt,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(_AiMessage(isUser: false, text: reply.text, proposal: reply.toolProposal));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_AiMessage(isUser: false, text: '$e'));
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _executeProposal(int index, AiToolProposal proposal) async {
    final settingsNotifier = ref.notifier(settingsProvider);
    try {
      switch (proposal.name) {
        case 'change_setting':
          final key = proposal.args['key']?.toString() ?? '';
          final val = proposal.args['value'];
          if (key == 'theme' && val is String) {
            final mode = switch (val.toLowerCase()) {
              'light' => ThemeMode.light,
              'dark' => ThemeMode.dark,
              _ => ThemeMode.system,
            };
            await settingsNotifier.setTheme(mode);
          } else if (key == 'enableAnimations' && val is bool) {
            await settingsNotifier.setEnableAnimations(val);
          } else if (key == 'quickSave' && val is bool) {
            await settingsNotifier.setQuickSave(val);
          } else if (key == 'sortFilesByType' && val is bool) {
            await settingsNotifier.setSortFilesByType(val);
          } else if (key == 'stripExifMetadata' && val is bool) {
            await settingsNotifier.setStripExifMetadata(val);
          } else if (key == 'convertModernImagesToJpg' && val is bool) {
            await settingsNotifier.setConvertModernImagesToJpg(val);
          } else if (key == 'autoZipFolders' && val is bool) {
            await settingsNotifier.setAutoZipFolders(val);
          } else if (key == 'forceIpv4' && val is bool) {
            await settingsNotifier.setForceIpv4(val);
          } else if (key == 'enableHaptics' && val is bool) {
            await settingsNotifier.setEnableHaptics(val);
          }
        case 'send_message':
          final peerAlias = proposal.args['peer']?.toString().trim() ?? '';
          final text = proposal.args['text']?.toString().trim() ?? '';
          if (peerAlias.isNotEmpty && text.isNotEmpty) {
            final chatNotifier = ref.notifier(chatProvider);
            final peerKey = chatNotifier.resolvePeerKey(peerAlias: peerAlias);
            await chatNotifier.queueMessage(peerId: peerKey, peerAlias: peerAlias, text: text);
          }
        case 'translate_message':
          final text = proposal.args['text']?.toString() ?? '';
          final lang = proposal.args['targetLang']?.toString() ?? ref.read(persistenceProvider).getTranslateTargetLang();
          if (text.isNotEmpty) {
            final translated = await AiAssistantService.translateText(ref.read(persistenceProvider), text: text, targetLang: lang);
            if (mounted) {
              setState(() => _messages.add(_AiMessage(isUser: false, text: translated)));
            }
          }
        default:
          break;
      }
      if (mounted) {
        setState(() => _messages[index] = _messages[index].resolve());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.aiActionConfirmed)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = AiProviderKind.fromId(ref.read(persistenceProvider).getAiProvider());
    final colors = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.auto_awesome, color: colors.primary, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ModStrings.aiAssistantTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(kind.label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        height: 390,
        child: Column(
          children: [
            Expanded(
              child: _messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          ModStrings.aiAskHint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _messages.length,
                      itemBuilder: (context, i) {
                        final msg = _messages[i];
                        return Align(
                          alignment: msg.isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            constraints: const BoxConstraints(maxWidth: 320),
                            decoration: BoxDecoration(
                              color: msg.isUser ? colors.primaryContainer : colors.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (msg.text.isNotEmpty) SelectableText(msg.text),
                                if (msg.proposal != null && !msg.proposalResolved) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: colors.surface.withValues(alpha: 0.6),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          ModStrings.aiConfirmAction,
                                          style: TextStyle(color: colors.primary, fontSize: 11, fontWeight: FontWeight.w700),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(msg.proposal!.summary, style: const TextStyle(fontSize: 12)),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          children: [
                                            TextButton(
                                              onPressed: () => setState(() => _messages[i] = _messages[i].resolve()),
                                              child: Text(t.general.cancel),
                                            ),
                                            const SizedBox(width: 6),
                                            FilledButton(
                                              onPressed: () async => _executeProposal(i, msg.proposal!),
                                              child: Text(ModStrings.accept),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) async => _send(),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: ModStrings.aiAskHint,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  icon: const Icon(Icons.send, size: 18),
                  onPressed: _loading ? null : _send,
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
