import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

enum ChatAttachAction { gallery, camera, document, contact, poll, event, location }

/// WhatsApp-style modal bottom sheet grid with colorful circular icons triggered
/// from the chat composer paperclip button.
class ChatAttachmentSheet extends StatelessWidget {
  const ChatAttachmentSheet({super.key});

  static Future<ChatAttachAction?> open(BuildContext context) {
    return showModalBottomSheet<ChatAttachAction>(
      context: context,
      showDragHandle: true,
      builder: (_) => const ChatAttachmentSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = <({ChatAttachAction action, IconData icon, Color color, String label})>[
      (action: ChatAttachAction.gallery, icon: Icons.photo_library_outlined, color: const Color(0xFF9C27B0), label: ModStrings.attachGallery),
      if (Platform.isAndroid || Platform.isIOS)
        (action: ChatAttachAction.camera, icon: Icons.camera_alt_outlined, color: const Color(0xFFE91E63), label: ModStrings.attachCamera),
      (action: ChatAttachAction.document, icon: Icons.insert_drive_file_outlined, color: const Color(0xFF3F51B5), label: ModStrings.attachDocument),
      (action: ChatAttachAction.contact, icon: Icons.person_outline, color: const Color(0xFF03A9F4), label: ModStrings.attachContact),
      (action: ChatAttachAction.poll, icon: Icons.poll_outlined, color: const Color(0xFF009688), label: ModStrings.attachPoll),
      (action: ChatAttachAction.event, icon: Icons.event_outlined, color: const Color(0xFFFF9800), label: ModStrings.attachEvent),
      (action: ChatAttachAction.location, icon: Icons.location_on_outlined, color: const Color(0xFF4CAF50), label: ModStrings.attachLocation),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 22,
          runSpacing: 18,
          children: [
            for (final item in items)
              SizedBox(
                width: 74,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).pop(item.action),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: item.color.withValues(alpha: 0.55), width: 1.2),
                          ),
                          child: Icon(item.icon, color: item.color, size: 26),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
