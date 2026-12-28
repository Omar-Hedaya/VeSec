import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/provider/chat_provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Exports a chat thread as a standalone AMOLED-styled HTML file with bubbles,
/// timestamps, auto-direction (`dir="auto"`), and clickable links.
class ChatHtmlExportHelper {
  ChatHtmlExportHelper._();

  static final _esc = const HtmlEscape();

  static Future<String> exportToHtml({
    required String peerAlias,
    required List<ChatMessage> messages,
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final outDir = Directory(p.join(docs.path, 'LocalSend_Exports'));
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final safeAlias = peerAlias.replaceAll(RegExp(r'[^\w\-]'), '_');
    final file = File(p.join(outDir.path, 'chat_${safeAlias}_${DateTime.now().millisecondsSinceEpoch}.html'));

    final buf = StringBuffer()
      ..writeln('<!DOCTYPE html><html lang="auto"><head><meta charset="utf-8">')
      ..writeln('<meta name="viewport" content="width=device-width,initial-scale=1">')
      ..writeln('<title>Chat — ${_esc.convert(peerAlias)}</title>')
      ..writeln('<style>')
      ..writeln('body{background:#000;color:#eee;font-family:system-ui,sans-serif;max-width:720px;margin:0 auto;padding:16px}')
      ..writeln('.msg{padding:10px 14px;border-radius:14px;margin:8px 0;max-width:82%;border:1px solid rgba(255,255,255,.08);white-space:pre-wrap}')
      ..writeln('.me{background:#004d40;margin-inline-start:auto}')
      ..writeln('.peer{background:#121212;margin-inline-end:auto}')
      ..writeln('.meta{font-size:11px;color:#999;margin-top:4px}')
      ..writeln('a{color:#4fc3f7}')
      ..writeln('</style></head><body><h2>${_esc.convert(peerAlias)}</h2>');

    for (final m in messages) {
      final dt = DateTime.fromMillisecondsSinceEpoch(m.timestampMs);
      final ts =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      final cls = m.isMe ? 'msg me' : 'msg peer';
      final rawBody = m.text.isNotEmpty ? m.text : '📎 ${m.attachmentName ?? 'file'}';
      final trimmed = rawBody.trim();
      final isUrl = Uri.tryParse(trimmed)?.hasAbsolutePath == true && (trimmed.startsWith('http://') || trimmed.startsWith('https://'));
      final bodyHtml = isUrl ? '<a href="${_esc.convert(trimmed)}" target="_blank">${_esc.convert(trimmed)}</a>' : _esc.convert(rawBody);
      buf.writeln('<div class="$cls" dir="auto">$bodyHtml<div class="meta">$ts</div></div>');
    }

    buf.writeln('</body></html>');
    await file.writeAsString(buf.toString());
    return file.path;
  }
}
