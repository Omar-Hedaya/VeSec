import 'package:flutter/material.dart';
import 'package:localsend_app/provider/chat_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';

/// Smooth rotating hourglass shown on messages queued while a peer is offline.
class OfflineQueueIndicator extends StatefulWidget {
  const OfflineQueueIndicator({super.key});

  @override
  State<OfflineQueueIndicator> createState() => _OfflineQueueIndicatorState();
}

class _OfflineQueueIndicatorState extends State<OfflineQueueIndicator> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: const Icon(Icons.hourglass_top_rounded, size: 12, color: Colors.amber),
    );
  }
}

/// Horizontal presence avatar bar showing online members with pulsing green rings.
class LiveGroupPresenceBar extends StatefulWidget {
  final List<({String alias, bool online})> members;

  const LiveGroupPresenceBar({required this.members, super.key});

  @override
  State<LiveGroupPresenceBar> createState() => _LiveGroupPresenceBarState();
}

class _LiveGroupPresenceBarState extends State<LiveGroupPresenceBar> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.members.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: widget.members.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final m = widget.members[i];
          final initial = m.alias.isNotEmpty ? m.alias.characters.first.toUpperCase() : '?';
          return AnimatedBuilder(
            animation: _controller,
            builder: (_, child) {
              final glow = m.online ? 0.35 + (_controller.value * 0.45) : 0.0;
              return Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: m.online ? Colors.green.withValues(alpha: glow) : Colors.grey.withValues(alpha: 0.3),
                    width: 2,
                  ),
                ),
                child: child,
              );
            },
            child: Tooltip(
              message: m.alias,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                child: Text(initial, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Compact dismissible chip sliding up above the Chat composer when the clipboard
/// contains a URL or code snippet.
class ClipboardSuggestionChip extends StatelessWidget {
  final String preview;
  final VoidCallback onSend;
  final VoidCallback onDismiss;

  const ClipboardSuggestionChip({
    required this.preview,
    required this.onSend,
    required this.onDismiss,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = preview.replaceAll('\n', ' ').trim();
    final short = trimmed.length > 32 ? '${trimmed.substring(0, 32)}…' : trimmed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: InputChip(
          avatar: const Icon(Icons.content_paste_go, size: 15),
          label: Text('${ModStrings.pasteAndSendSuggestion} "$short"', style: const TextStyle(fontSize: 11.5)),
          onPressed: onSend,
          onDeleted: onDismiss,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}

/// Animated stats card displaying chat totals inside Chat/Group details.
class AnimatedChatStatsCard extends StatelessWidget {
  final List<ChatMessage> messages;
  final String topPeer;

  const AnimatedChatStatsCard({required this.messages, required this.topPeer, super.key});

  @override
  Widget build(BuildContext context) {
    const imgExts = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};
    final images = messages.where((m) {
      final n = m.attachmentName?.toLowerCase() ?? '';
      return imgExts.any(n.endsWith);
    }).length;
    final files = messages.where((m) => m.attachmentName != null).length;
    final totalBytes = messages.fold<int>(0, (sum, m) => sum + (m.attachmentSize ?? 0));

    Widget counterTile(String label, int value) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('${v.round()}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      );
    }

    return AlertDialog(
      title: Text(ModStrings.chatStatsTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              counterTile(ModStrings.totalMessagesLabel, messages.length),
              counterTile(ModStrings.imagesLabel, images),
              counterTile(ModStrings.filesLabel, files),
            ],
          ),
          const Divider(height: 24),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.data_usage, size: 18),
            title: Text(ModStrings.totalData),
            trailing: Text(totalBytes.asReadableFileSize, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.star_outline, size: 18),
            title: Text(ModStrings.topPeerLabel),
            trailing: Text(topPeer, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(ModStrings.keepGoing)),
      ],
    );
  }
}
