import 'dart:io';

import 'package:localsend_app/provider/chat_provider.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Exports a chat thread (or selected subset of messages) into a single
/// clean, timestamped `.md` or `.txt` file saved inside `VeSec/Docs/`
/// (or `VeSec/` when auto-sort is disabled).
class ChatExportHelper {
  ChatExportHelper._();

  static Future<String> _resolveFallbackBasePath() async {
    if (Platform.isAndroid) {
      return '/storage/emulated/0/Download';
    }
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads.path;
    } catch (_) {}
    final docs = await getApplicationDocumentsDirectory();
    return docs.path;
  }

  static Future<String> saveMessagesToFile({
    required String peerAlias,
    required List<ChatMessage> messages,
    String extension = '.md',
    String? baseDownloadPath,
    bool autoSort = true,
  }) async {
    final ext = extension.startsWith('.') ? extension.toLowerCase() : '.$extension';
    final effectiveBase = (baseDownloadPath != null && baseDownloadPath.trim().isNotEmpty && !baseDownloadPath.startsWith('content://'))
        ? baseDownloadPath
        : await _resolveFallbackBasePath();

    final targetDirPath = await resolveVeSecSaveDirectory(
      basePath: effectiveBase,
      autoSort: autoSort,
      category: 'Docs',
    );
    final outDir = Directory(targetDirPath);
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final safeAlias = peerAlias.replaceAll(RegExp(r'[^\w\u0600-\u06FF\-]+'), '_').replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_|_$'), '');
    final deviceLabel = safeAlias.isEmpty ? 'Peer' : safeAlias;
    final now = DateTime.now();
    final datePart =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final file = File(p.join(outDir.path, 'VeSec_Chat_${deviceLabel}_$datePart$ext'));

    final buffer = StringBuffer();
    if (ext == '.md') {
      buffer.writeln('# Chat with $peerAlias');
      buffer.writeln();
    } else {
      buffer.writeln('Chat with $peerAlias');
      buffer.writeln('=' * (10 + peerAlias.length));
      buffer.writeln();
    }

    for (final m in messages) {
      if (m.isDeleted) continue;
      final dt = DateTime.fromMillisecondsSinceEpoch(m.timestampMs);
      final ts =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      final sender = m.isMe ? 'Me' : peerAlias;
      final body = m.text.isNotEmpty ? m.text : '[Attachment: ${m.attachmentName ?? 'file'}]';
      if (ext == '.md') {
        buffer.writeln('### $sender · `$ts`');
        buffer.writeln();
        buffer.writeln(body);
        buffer.writeln();
      } else {
        buffer.writeln('[$ts] $sender: $body');
        buffer.writeln();
      }
    }

    await file.writeAsString(buffer.toString());
    return file.path;
  }
}
