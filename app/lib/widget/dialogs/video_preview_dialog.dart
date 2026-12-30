import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Plays a local or streamed video inside a modal dialog powered by `media_kit`.
class VideoPreviewDialog extends StatefulWidget {
  final String fileName;
  final String source;
  final VoidCallback? onOpenExternally;
  final VoidCallback? onSave;

  const VideoPreviewDialog({
    required this.fileName,
    required this.source,
    this.onOpenExternally,
    this.onSave,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String fileName,
    required String source,
    VoidCallback? onOpenExternally,
    VoidCallback? onSave,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => VideoPreviewDialog(
        fileName: fileName,
        source: source,
        onOpenExternally: onOpenExternally,
        onSave: onSave,
      ),
    );
  }

  @override
  State<VideoPreviewDialog> createState() => _VideoPreviewDialogState();
}

class _VideoPreviewDialogState extends State<VideoPreviewDialog> {
  late final Player _player;
  late final VideoController _controller;

  @override
  void initState() {
    super.initState();
    _player = Player();
    _controller = VideoController(_player);
    unawaited(_player.open(Media(widget.source)));
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      backgroundColor: Colors.black,
      child: SizedBox(
        width: (screen.width * 0.92).clamp(320.0, 960.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.videocam_rounded, size: 20, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white),
                    ),
                  ),
                  if (widget.onSave != null)
                    IconButton(
                      tooltip: ModStrings.chatDownloadMedia,
                      color: Colors.white,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onSave!();
                      },
                      icon: const Icon(Icons.download_rounded),
                    ),
                  if (widget.onOpenExternally != null)
                    IconButton(
                      tooltip: ModStrings.openExternally,
                      color: Colors.white,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenExternally!();
                      },
                      icon: const Icon(Icons.open_in_new),
                    ),
                  IconButton(
                    tooltip: t.general.close,
                    color: Colors.white,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Video(controller: _controller),
            ),
          ],
        ),
      ),
    );
  }
}
