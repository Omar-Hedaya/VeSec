import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/provider/avatar_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/widget/dialogs/chat_peer_info_sheet.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Shared avatar widget that reads pre-decoded in-memory bytes from [avatarProvider]
/// (zero synchronous disk I/O inside `ListView.builder`) and falls back gracefully
/// to deterministic colored initials.
class VesecAvatar extends StatelessWidget {
  final String? peerId;
  final bool isSelf;
  final String alias;
  final double radius;
  final bool showOnlineDot;
  final bool isOnline;
  final VoidCallback? onTap;
  final double fontSize;

  const VesecAvatar({
    required this.alias,
    this.peerId,
    this.isSelf = false,
    this.radius = 20,
    this.showOnlineDot = false,
    this.isOnline = false,
    this.onTap,
    this.fontSize = 13,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final avatarState = context.watch(avatarProvider);
    final bytes = isSelf ? avatarState.selfAvatar : (peerId != null ? avatarState.avatarForPeer(peerId!, alias: alias) : null);
    final bgColor = peerAvatarColor(isSelf ? alias : (peerId ?? alias));

    Widget avatar = CircleAvatar(
      radius: radius,
      backgroundColor: bgColor,
      backgroundImage: bytes != null ? MemoryImage(bytes) : null,
      child: bytes != null
          ? null
          : Text(
              peerInitials(alias),
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: fontSize),
            ),
    );

    if (showOnlineDot) {
      final dotSize = (radius * 0.52).clamp(8.0, 12.0);
      avatar = Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: isOnline ? Colors.green : Colors.grey,
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 1.5),
              ),
            ),
          ),
        ],
      );
    }

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: avatar);
    }
    return avatar;
  }
}

/// Wraps an avatar picker with a desktop drag-and-drop image target.
class VesecAvatarDropTarget extends StatefulWidget {
  final Widget child;
  final Future<bool> Function(File imageFile) onImageDropped;

  const VesecAvatarDropTarget({
    required this.child,
    required this.onImageDropped,
    super.key,
  });

  @override
  State<VesecAvatarDropTarget> createState() => _VesecAvatarDropTargetState();
}

class _VesecAvatarDropTargetState extends State<VesecAvatarDropTarget> {
  bool _hovering = false;

  static const _imgExts = {'.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif'};

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragEntered: (_) => setState(() => _hovering = true),
      onDragExited: (_) => setState(() => _hovering = false),
      onDragDone: (event) async {
        final messenger = ScaffoldMessenger.of(context);
        setState(() => _hovering = false);
        if (event.files.isEmpty) return;
        final path = event.files.first.path;
        final lower = path.toLowerCase();
        if (!_imgExts.any(lower.endsWith)) {
          messenger.showSnackBar(SnackBar(content: Text(ModStrings.avatarInvalidImage)));
          return;
        }
        final ok = await widget.onImageDropped(File(path));
        if (context.mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text(ok ? ModStrings.avatarUpdated : ModStrings.avatarInvalidImage)),
          );
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: _hovering ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2.5) : null,
        ),
        child: widget.child,
      ),
    );
  }
}
