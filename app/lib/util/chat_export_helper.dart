import 'dart:io';

import 'package:localsend_app/provider/chat_provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Exports a chat thread (or selected subset of messages) into a single
/// clean, timestamped `.md` or `.txt` file saved locally.
class ChatExportHelper {
  ChatExportHelper._();

  static Future<String> saveMessagesToFile({
    required String peerAlias,
    required List<ChatMessage> messages,
    String extension = '.md',
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final outDir = Directory(p.join(docs.path, 'LocalSend_Exports'));
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final safeAlias = peerAlias.replaceAll(RegExp(r'[^\w\-]'), '_');
    final file = File(p.join(outDir.path, 'chat_${safeAlias}_${DateTime.now().millisecondsSinceEpoch}$extension'));

    final buffer = StringBuffer();
    if (extension == '.md') {
      buffer.writeln('# Chat with $peerAlias');
      buffer.writeln();
    }
    for (final m in messages) {
      final dt = DateTime.fromMillisecondsSinceEpoch(m.timestampMs);
      final ts =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      final sender = m.isMe ? 'Me' : peerAlias;
      final body = m.text.isNotEmpty ? m.text : '[Attachment: ${m.attachmentName ?? 'file'}]';
      buffer.writeln(extension == '.md' ? '**[$ts] $sender:**\n$body\n' : '[$ts] $sender: $body\n');
    }

    await file.writeAsString(buffer.toString());
    return file.path;
  }
}
