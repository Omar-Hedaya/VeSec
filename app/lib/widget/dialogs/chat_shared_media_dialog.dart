import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/provider/chat_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/open_file.dart';
import 'package:localsend_isolates/model/file_type.dart' as ls;
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

/// Lightweight categorized browser for images, videos, files/code snippets,
/// and links exchanged inside a single chat conversation.
class ChatSharedMediaDialog extends StatelessWidget {
  final String peerAlias;
  final List<ChatMessage> messages;

  const ChatSharedMediaDialog({
    required this.peerAlias,
    required this.messages,
    super.key,
  });

  static Future<void> open(BuildContext context, {required String peerAlias, required List<ChatMessage> messages}) {
    return showDialog<void>(
      context: context,
      builder: (_) => ChatSharedMediaDialog(peerAlias: peerAlias, messages: messages),
    );
  }

  static final _imageExts = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.heic'};
  static final _videoExts = {'.mp4', '.mkv', '.mov', '.avi', '.webm', '.3gp', '.flv'};
  static final _urlRegex = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);
  static final _codeBlockRegex = RegExp(r'```([a-zA-Z0-9_+#.-]*)[ \t]*\n?([\s\S]*?)```');

  bool _isImage(ChatMessage m) {
    final name = (m.attachmentName ?? m.attachmentPath ?? '').toLowerCase();
    return _imageExts.contains(p.extension(name));
  }

  bool _isVideo(ChatMessage m) {
    final name = (m.attachmentName ?? m.attachmentPath ?? '').toLowerCase();
    return _videoExts.contains(p.extension(name));
  }

  @override
  Widget build(BuildContext context) {
    final activeMsgs = messages.where((m) => !m.isDeleted).toList().reversed.toList();
    final images = activeMsgs.where((m) => (m.attachmentName != null || m.attachmentPath != null) && _isImage(m)).toList();
    final videos = activeMsgs.where((m) => (m.attachmentName != null || m.attachmentPath != null) && _isVideo(m)).toList();
    final files = activeMsgs.where((m) => (m.attachmentName != null || m.attachmentPath != null) && !_isImage(m) && !_isVideo(m)).toList();

    final codeSnippets = <({String lang, String code})>[];
    final links = <String>[];
    final seenLinks = <String>{};

    for (final m in activeMsgs) {
      if (m.text.isEmpty) continue;
      for (final cm in _codeBlockRegex.allMatches(m.text)) {
        final code = (cm.group(2) ?? '').trim();
        if (code.isNotEmpty) {
          codeSnippets.add((lang: (cm.group(1) ?? '').trim(), code: code));
        }
      }
      for (final um in _urlRegex.allMatches(m.text)) {
        final url = um.group(0)!.replaceFirst(RegExp(r'[.,;!?\)\]]+$'), '');
        if (url.isNotEmpty && seenLinks.add(url)) {
          links.add(url);
        }
      }
    }

    final colors = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 4,
      child: AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(16, 14, 12, 4),
        contentPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        title: Row(
          children: [
            Icon(Icons.perm_media_outlined, color: colors.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'الوسائط والملفات المشتركة',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          height: 380,
          child: Column(
            children: [
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'الصور (${images.length})'),
                  Tab(text: 'الفيديو (${videos.length})'),
                  Tab(text: 'الملفات/الكود (${files.length + codeSnippets.length})'),
                  Tab(text: 'الروابط (${links.length})'),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildMediaList(context, images, ls.FileType.image, 'لا توجد صور مشتركة'),
                    _buildMediaList(context, videos, ls.FileType.video, 'لا توجد مقاطع فيديو مشتركة'),
                    _buildFilesAndCode(context, files, codeSnippets),
                    _buildLinksList(context, links),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(String label) => Center(
    child: Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
  );

  Widget _buildMediaList(BuildContext context, List<ChatMessage> items, ls.FileType type, String emptyLabel) {
    if (items.isEmpty) return _empty(emptyLabel);
    if (type == ls.FileType.image) {
      return GridView.builder(
        padding: const EdgeInsets.all(6),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
        ),
        itemCount: items.length,
        itemBuilder: (context, idx) {
          final m = items[idx];
          final path = m.attachmentPath;
          final exists = path != null && File(path).existsSync();
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: exists ? () => unawaited(openFile(context, ls.FileType.image, path)) : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: exists
                  ? Image.file(
                      File(path),
                      fit: BoxFit.cover,
                      cacheWidth: 240,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: Colors.black26,
                        child: Icon(Icons.broken_image_outlined, color: Colors.grey),
                      ),
                    )
                  : const ColoredBox(
                      color: Colors.black26,
                      child: Icon(Icons.image_outlined, color: Colors.grey),
                    ),
            ),
          );
        },
      );
    }

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final m = items[idx];
        final path = m.attachmentPath;
        final name = m.attachmentName ?? (path != null ? p.basename(path) : 'فيديو');
        return ListTile(
          dense: true,
          leading: const Icon(Icons.videocam_outlined),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: (path != null && File(path).existsSync()) ? () => unawaited(openFile(context, type, path)) : null,
        );
      },
    );
  }

  Widget _buildFilesAndCode(
    BuildContext context,
    List<ChatMessage> files,
    List<({String lang, String code})> snippets,
  ) {
    if (files.isEmpty && snippets.isEmpty) {
      return _empty('لا توجد ملفات أو مقاطع كود مشتركة');
    }
    return ListView(
      children: [
        for (final m in files)
          ListTile(
            dense: true,
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: Text(m.attachmentName ?? 'ملف', maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: (m.attachmentPath != null && File(m.attachmentPath!).existsSync())
                ? () => unawaited(openFile(context, ls.FileType.other, m.attachmentPath!))
                : null,
          ),
        for (final s in snippets)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.code_rounded, size: 20),
              title: Text(
                s.lang.isNotEmpty ? s.lang.toUpperCase() : 'CODE',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.w700),
              ),
              subtitle: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  s.code,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.copy_rounded, size: 16),
                tooltip: ModStrings.copy,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: s.code));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ModStrings.copied), duration: const Duration(seconds: 1)),
                    );
                  }
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLinksList(BuildContext context, List<String> links) {
    if (links.isEmpty) return _empty('لا توجد روابط مشتركة');
    return ListView.builder(
      itemCount: links.length,
      itemBuilder: (context, idx) {
        final url = links[idx];
        return ListTile(
          dense: true,
          leading: const Icon(Icons.link_rounded, size: 20),
          title: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              url,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12.5),
            ),
          ),
          trailing: IconButton(
            icon: const Icon(Icons.copy_rounded, size: 16),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ModStrings.copied), duration: const Duration(seconds: 1)),
                );
              }
            },
          ),
          onTap: () async {
            final uri = Uri.tryParse(url);
            if (uri != null) {
              try {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } catch (_) {}
            }
          },
        );
      },
    );
  }
}
