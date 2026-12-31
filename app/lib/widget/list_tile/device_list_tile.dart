import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/provider/avatar_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/widget/custom_progress_bar.dart';
import 'package:localsend_app/widget/device_bage.dart';
import 'package:localsend_app/widget/dialogs/chat_peer_info_sheet.dart';
import 'package:localsend_app/widget/list_tile/custom_list_tile.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';

class DeviceListTile extends StatelessWidget {
  final Device device;
  final bool isFavorite;

  /// If not null, this name is used instead of [Device.alias].
  /// This is the case when the device is marked as favorite.
  final String? nameOverride;

  /// When true, fetches/reads the peer's cached profile avatar from [avatarProvider]
  /// and displays it next to the device icon with an online status dot when available.
  final bool showPeerAvatar;

  final String? info;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onDetailsTap;

  const DeviceListTile({
    required this.device,
    this.isFavorite = false,
    this.nameOverride,
    this.showPeerAvatar = false,
    this.info,
    this.progress,
    this.onTap,
    this.onDetailsTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = Color.lerp(Theme.of(context).colorScheme.secondaryContainer, Colors.white, 0.3)!;
    final displayName = nameOverride ?? device.alias;
    return CustomListTile(
      icon: showPeerAvatar ? _PeerAvatarBesideIcon(device: device, displayName: displayName) : Icon(device.deviceType.icon, size: 46),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(displayName, style: const TextStyle(fontSize: 20)),
          if (isFavorite) ...[
            const SizedBox(width: 5),
            Icon(Icons.check_circle, size: 16),
          ],
        ],
      ),
      trailing: onDetailsTap != null
          ? IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: onDetailsTap,
            )
          : null,
      subTitle: Wrap(
        runSpacing: 10,
        spacing: 10,
        children: [
          if (info != null)
            Text(info!, style: const TextStyle(color: Colors.grey))
          else if (progress != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: CustomProgressBar(progress: progress!),
            )
          else ...[
            if (device.ip != null)
              DeviceBadge(
                backgroundColor: badgeColor,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                label: device.https ? 'HTTPS' : 'HTTP',
              )
            else
              DeviceBadge(
                backgroundColor: badgeColor,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                label: 'WebRTC',
              ),
            if (device.deviceModel != null)
              DeviceBadge(
                backgroundColor: badgeColor,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                label: device.deviceModel!,
              ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }
}

class _PeerAvatarBesideIcon extends StatefulWidget {
  final Device device;
  final String displayName;

  const _PeerAvatarBesideIcon({
    required this.device,
    required this.displayName,
  });

  @override
  State<_PeerAvatarBesideIcon> createState() => _PeerAvatarBesideIconState();
}

class _PeerAvatarBesideIconState extends State<_PeerAvatarBesideIcon> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeFetchAvatar();
    });
  }

  @override
  void didUpdateWidget(covariant _PeerAvatarBesideIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.device.fingerprint != widget.device.fingerprint || oldWidget.device.ip != widget.device.ip) {
      _maybeFetchAvatar();
    }
  }

  void _maybeFetchAvatar() {
    final ip = widget.device.ip;
    if (ip == null || ip.isEmpty) return;
    unawaited(
      context.ref
          .notifier(avatarProvider)
          .fetchAndCachePeerAvatar(
            peerId: widget.device.fingerprint,
            peerIp: ip,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatarBytes = context.ref.watch(
      avatarProvider.select(
        (s) => s.avatarForPeer(widget.device.fingerprint, alias: widget.displayName),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(widget.device.deviceType.icon, size: 46),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SizeTransition(
              sizeFactor: animation,
              axis: Axis.horizontal,
              axisAlignment: -1.0,
              child: child,
            ),
          ),
          child: avatarBytes == null
              ? const SizedBox.shrink(key: ValueKey('no-avatar'))
              : Padding(
                  key: ValueKey('avatar-${widget.device.fingerprint}'),
                  padding: const EdgeInsetsDirectional.only(start: 10),
                  child: _OnlineAvatarCircle(
                    bytes: avatarBytes,
                    displayName: widget.displayName,
                    bgColor: peerAvatarColor(widget.device.fingerprint),
                  ),
                ),
        ),
      ],
    );
  }
}

class _OnlineAvatarCircle extends StatelessWidget {
  final Uint8List bytes;
  final String displayName;
  final Color bgColor;

  const _OnlineAvatarCircle({
    required this.bytes,
    required this.displayName,
    required this.bgColor,
  });

  static const double _size = 40.0;
  static const double _dotSize = 11.0;

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.secondaryContainerIfDark ?? Theme.of(context).colorScheme.surfaceContainerLow;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bgColor.withValues(alpha: 0.18),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
              width: 1,
            ),
          ),
          child: ClipOval(
            child: Image.memory(
              bytes,
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Center(
                child: Text(
                  peerInitials(displayName),
                  style: TextStyle(
                    color: bgColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          end: -1,
          bottom: -1,
          child: Container(
            width: _dotSize,
            height: _dotSize,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E),
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}
