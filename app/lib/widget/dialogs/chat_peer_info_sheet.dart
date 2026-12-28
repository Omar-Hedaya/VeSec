import 'package:flutter/material.dart';
import 'package:localsend_app/provider/avatar_provider.dart';
import 'package:localsend_app/provider/chat_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/widget/vesec_avatar.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Deterministic accent color derived from a peer ID or alias.
Color peerAvatarColor(String seed) {
  const palette = [
    Color(0xFF00ACC1),
    Color(0xFF2979FF),
    Color(0xFF7E57C2),
    Color(0xFF26A69A),
    Color(0xFFEF5350),
    Color(0xFFFFA726),
    Color(0xFF66BB6A),
    Color(0xFFEC407A),
  ];
  var hash = 0;
  for (final code in seed.codeUnits) {
    hash = (hash * 31 + code) & 0x7FFFFFFF;
  }
  return palette[hash % palette.length];
}

/// Extracts up to 2 uppercase initials from a device alias.
String peerInitials(String alias) {
  final parts = alias.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.characters.take(2).toString().toUpperCase();
  }
  return (parts[0].characters.first + parts[1].characters.first).toUpperCase();
}

/// WhatsApp-style Peer / Group Info modal bottom sheet.
class ChatPeerInfoSheet extends StatefulWidget {
  final String peerId;
  final String peerAlias;
  final Device? onlineDevice;
  final List<ChatMessage> messages;
  final PersistenceService persistence;
  final VoidCallback onToggleTrust;
  final Future<void> Function(ChatMessage msg) onOpenAttachment;
  final Future<void> Function() onExportTxt;
  final Future<void> Function() onExportHtml;
  final Future<void> Function() onClearChat;

  const ChatPeerInfoSheet({
    required this.peerId,
    required this.peerAlias,
    required this.onlineDevice,
    required this.messages,
    required this.persistence,
    required this.onToggleTrust,
    required this.onOpenAttachment,
    required this.onExportTxt,
    required this.onExportHtml,
    required this.onClearChat,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String peerId,
    required String peerAlias,
    required Device? onlineDevice,
    required List<ChatMessage> messages,
    required PersistenceService persistence,
    required VoidCallback onToggleTrust,
    required Future<void> Function(ChatMessage msg) onOpenAttachment,
    required Future<void> Function() onExportTxt,
    required Future<void> Function() onExportHtml,
    required Future<void> Function() onClearChat,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ChatPeerInfoSheet(
        peerId: peerId,
        peerAlias: peerAlias,
        onlineDevice: onlineDevice,
        messages: messages,
        persistence: persistence,
        onToggleTrust: onToggleTrust,
        onOpenAttachment: onOpenAttachment,
        onExportTxt: onExportTxt,
        onExportHtml: onExportHtml,
        onClearChat: onClearChat,
      ),
    );
  }

  @override
  State<ChatPeerInfoSheet> createState() => _ChatPeerInfoSheetState();
}

class _ChatPeerInfoSheetState extends State<ChatPeerInfoSheet> {
  @override
  Widget build(BuildContext context) {
    final isOnline = widget.onlineDevice != null;
    final dev = widget.onlineDevice;
    final isTrusted = widget.persistence.isPeerAlwaysTrusted(widget.peerId);
    final isLocked = widget.persistence.isChatLocked(widget.peerId);

    final activeMsgs = widget.messages.where((m) => !m.isDeleted).toList();
    final attachments = activeMsgs.where((m) => m.attachmentName != null).toList();
    final linkCount = activeMsgs.where((m) {
      final lower = m.text.toLowerCase();
      return lower.contains('http://') || lower.contains('https://') || lower.contains('www.');
    }).length;
    final totalBytes = attachments.fold<int>(0, (sum, m) => sum + (m.attachmentSize ?? 0));
    final shortFp = widget.peerId.length > 12 ? '${widget.peerId.substring(0, 12)}…' : widget.peerId;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Avatar & Alias header (supports drag-drop image override on desktop)
              Center(
                child: VesecAvatarDropTarget(
                  onImageDropped: (file) => context.ref.notifier(avatarProvider).setPeerAvatarFromFile(widget.peerId, file),
                  child: VesecAvatar(
                    peerId: widget.peerId,
                    alias: widget.peerAlias,
                    radius: 38,
                    fontSize: 24,
                    showOnlineDot: true,
                    isOnline: isOnline,
                    onTap: () async {
                      await context.ref.notifier(avatarProvider).pickAndSetPeerAvatar(widget.peerId);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      await context.ref.notifier(avatarProvider).pickAndSetPeerAvatar(widget.peerId);
                    },
                    icon: const Icon(Icons.photo_camera_outlined, size: 16),
                    label: Text(ModStrings.changeAvatar),
                  ),
                  if (context.watch(avatarProvider).avatarForPeer(widget.peerId) != null)
                    TextButton.icon(
                      onPressed: () async {
                        await context.ref.notifier(avatarProvider).clearPeerAvatar(widget.peerId);
                      },
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: Text(ModStrings.removeAvatar),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SelectableText(
                widget.peerAlias,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                isOnline ? ModStrings.onlineLabel : ModStrings.offlineLabel,
                textAlign: TextAlign.center,
                style: TextStyle(color: isOnline ? Colors.green : Colors.grey, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Center(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: SelectableText(
                    dev != null ? '${dev.deviceModel ?? dev.deviceType.name} • ${dev.ip ?? '—'}:${dev.port} • $shortFp' : shortFp,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Storage usage card
              Card(
                child: ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: Text(ModStrings.threadStorageUsage),
                  subtitle: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('${totalBytes.asReadableFileSize} • ${attachments.length} files • $linkCount links'),
                  ),
                ),
              ),

              // Media, Links & Docs strip
              if (attachments.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(ModStrings.mediaLinksDocs, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 6),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: attachments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final msg = attachments[attachments.length - 1 - i];
                      final name = msg.attachmentName!;
                      final lower = name.toLowerCase();
                      final icon = (lower.endsWith('.jpg') || lower.endsWith('.jpeg') || lower.endsWith('.png') || lower.endsWith('.webp'))
                          ? Icons.image_outlined
                          : (lower.endsWith('.m4a') || lower.endsWith('.wav') || lower.endsWith('.ogg') || lower.endsWith('.mp3'))
                          ? Icons.graphic_eq
                          : Icons.insert_drive_file_outlined;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          Navigator.of(context).pop();
                          await widget.onOpenAttachment(msg);
                        },
                        child: Container(
                          width: 110,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(height: 4),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: Icon(
                        isTrusted ? Icons.verified_user : Icons.shield_outlined,
                        color: isTrusted ? const Color(0xFF00E5FF) : null,
                      ),
                      title: Text(ModStrings.alwaysTrustDevice),
                      value: isTrusted,
                      onChanged: (_) {
                        widget.onToggleTrust();
                        setState(() {});
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: Icon(isLocked ? Icons.lock : Icons.lock_open_outlined),
                      title: Text(ModStrings.chatLockLabel),
                      subtitle: Text(ModStrings.chatLockSub),
                      value: isLocked,
                      onChanged: (val) async {
                        await widget.persistence.setChatLocked(widget.peerId, val);
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.messages.isEmpty
                        ? null
                        : () async {
                            Navigator.of(context).pop();
                            await widget.onExportTxt();
                          },
                    icon: const Icon(Icons.save_alt, size: 16),
                    label: Text(ModStrings.exportChatToFile),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.messages.isEmpty
                        ? null
                        : () async {
                            Navigator.of(context).pop();
                            await widget.onExportHtml();
                          },
                    icon: const Icon(Icons.html, size: 16),
                    label: Text(ModStrings.exportChatHtml),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
                    ),
                    onPressed: widget.messages.isEmpty
                        ? null
                        : () async {
                            Navigator.of(context).pop();
                            await widget.onClearChat();
                          },
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: Text(ModStrings.clearChat),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
