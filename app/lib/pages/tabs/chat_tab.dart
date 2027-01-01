import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:any_link_preview/any_link_preview.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/provider/avatar_provider.dart';
import 'package:localsend_app/provider/chat_provider.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/security_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';
import 'package:localsend_app/util/bidi_helper.dart';
import 'package:localsend_app/util/chat_export_helper.dart';
import 'package:localsend_app/util/chat_html_export_helper.dart';
import 'package:localsend_app/util/chat_media_storage.dart';
import 'package:localsend_app/util/chat_media_stream_server.dart';
import 'package:localsend_app/util/haptics_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/util/native/open_file.dart';
import 'package:localsend_app/util/translation_service.dart';
import 'package:localsend_app/widget/animations/staggered_entry.dart';
import 'package:localsend_app/widget/chat_phase22_widgets.dart';
import 'package:localsend_app/widget/chat_rich_widgets.dart';
import 'package:localsend_app/widget/dialogs/ai_assistant_dialog.dart';
import 'package:localsend_app/widget/dialogs/chat_attachment_sheet.dart';
import 'package:localsend_app/widget/dialogs/chat_peer_info_sheet.dart';
import 'package:localsend_app/widget/dialogs/chat_poll_dialog.dart';
import 'package:localsend_app/widget/dialogs/chat_quick_insert_dialog.dart';
import 'package:localsend_app/widget/dialogs/chat_shared_media_dialog.dart';
import 'package:localsend_app/widget/dialogs/chat_theme_sheet.dart';
import 'package:localsend_app/widget/dialogs/immersive_image_viewer.dart';
import 'package:localsend_app/widget/dialogs/pair_invite_dialog.dart';
import 'package:localsend_app/widget/dialogs/pdf_preview_dialog.dart';
import 'package:localsend_app/widget/dialogs/text_code_viewer_dialog.dart';
import 'package:localsend_app/widget/dialogs/url_preview_dialog.dart';
import 'package:localsend_app/widget/dialogs/vcard_share_dialog.dart';
import 'package:localsend_app/widget/dialogs/video_preview_dialog.dart';
import 'package:localsend_app/widget/dialogs/zip_preview_dialog.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_app/widget/vesec_avatar.dart';
import 'package:localsend_app/widget/waveform_audio_bubble.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart' as ls;
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;
import 'package:refena_flutter/refena_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:window_manager/window_manager.dart';

class _ChatPeer {
  final String id;
  final String alias;
  final Device? onlineDevice;
  final ChatMessage? lastMessage;

  const _ChatPeer({
    required this.id,
    required this.alias,
    required this.onlineDevice,
    required this.lastMessage,
  });
}

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> with Refena {
  String? _activePeerId;
  String? _activePeerAlias;
  bool _isRecording = false;
  bool _alwaysOnTop = false;
  String? _clipboardSuggestion;
  ChatMessage? _replyingTo;
  bool _searchActive = false;
  bool _showHiddenChats = false;
  bool _showJumpToLatest = false;
  String? _firstUnreadMsgId;
  int _unreadDividerCount = 0;
  int _newIncomingWhileScrolledUp = 0;
  String? _lastTrackedPeerId;
  int _lastTrackedMsgCount = 0;
  String? _lastTrackedLastMsgId;
  final GlobalKey _unreadDividerKey = GlobalKey();
  final Map<String, GlobalKey> _messageKeys = {};
  GlobalKey _keyForMessage(String id) => _messageKeys.putIfAbsent(id, GlobalKey.new);
  String _searchQuery = '';
  String _messageFilter = 'all'; // 'all' | 'files' | 'links' | 'voice'
  final _searchController = TextEditingController();
  final _composerController = TextEditingController();
  final _composerFocusNode = FocusNode();
  late final SmartTsvPasteFormatter _tsvPasteFormatter = SmartTsvPasteFormatter(
    onConverted: () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تحويل الجدول تلقائياً إلى Markdown'),
            duration: Duration(seconds: 2),
          ),
        );
      });
    },
  );

  void _insertQuickSnippet(QuickInsertResult result) {
    final current = _composerController.value;
    final start = current.selection.isValid ? current.selection.start.clamp(0, current.text.length) : current.text.length;
    final end = current.selection.isValid ? current.selection.end.clamp(start, current.text.length) : current.text.length;
    final prefix = (start > 0 && current.text[start - 1] != '\n' && result.text.contains('\n')) ? '\n' : '';
    final inserted = '$prefix${result.text}';
    final updated = current.text.replaceRange(start, end, inserted);
    final cursor = (start + prefix.length + result.cursorOffset).clamp(0, updated.length);
    _composerController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: cursor),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _composerFocusNode.requestFocus();
      }
    });
  }

  final _scrollController = ScrollController();
  final _flushingPeers = <String>{};
  bool _dragHovering = false;
  final Map<String, TranslationResult> _translationsByMsgId = {};
  final Set<String> _translatingMsgIds = {};
  static const String _savedMessagesPeerId = 'vesec_saved_messages';
  static const String _savedMessagesAlias = 'الرسائل المحفوظة';
  final Map<String, List<String>> _pinnedIdsByPeer = {};
  final Set<String> _loadedPinnedPeers = {};
  int _pinnedBannerIndex = 0;
  String? _highlightedMsgId;
  Timer? _highlightTimer;

  void _highlightMessage(String msgId) {
    _highlightTimer?.cancel();
    if (mounted) {
      setState(() => _highlightedMsgId = msgId);
    }
    _highlightTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted && _highlightedMsgId == msgId) {
        setState(() => _highlightedMsgId = null);
      }
    });
  }

  bool _isMessagePinned(String peerId, String msgId) => _pinnedIdsByPeer[peerId]?.contains(msgId) ?? false;

  void _ensurePinnedLoaded(String peerId) {
    if (!_loadedPinnedPeers.add(peerId)) return;
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('vesec_pinned_msgs_$peerId') ?? const <String>[];
        if (mounted && saved.isNotEmpty) {
          setState(() => _pinnedIdsByPeer[peerId] = List<String>.from(saved));
        }
      } catch (_) {}
    }());
  }

  Future<void> _togglePinMessage(String peerId, String msgId) async {
    final current = List<String>.from(_pinnedIdsByPeer[peerId] ?? const <String>[]);
    final wasPinned = current.remove(msgId);
    if (!wasPinned) {
      current.insert(0, msgId);
    }
    setState(() {
      _pinnedIdsByPeer[peerId] = current;
      _pinnedBannerIndex = 0;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('vesec_pinned_msgs_$peerId', current);
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasPinned ? 'تم إلغاء تثبيت الرسالة' : 'تم تثبيت الرسالة'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  String _activeFilterLabel() {
    switch (_messageFilter) {
      case 'files':
        return ModStrings.chatFilterFiles;
      case 'links':
        return ModStrings.chatFilterLinks;
      case 'voice':
        return ModStrings.chatFilterVoice;
      default:
        return ModStrings.chatFilterAll;
    }
  }

  Future<void> _showMessageFilterSheet() async {
    final options = [
      (key: 'all', label: ModStrings.chatFilterAll, icon: Icons.all_inclusive),
      (key: 'files', label: ModStrings.chatFilterFiles, icon: Icons.insert_drive_file_outlined),
      (key: 'links', label: ModStrings.chatFilterLinks, icon: Icons.link),
      (key: 'voice', label: ModStrings.chatFilterVoice, icon: Icons.mic_none),
    ];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final primary = Theme.of(sheetCtx).colorScheme.primary;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ModStrings.chatFilterTitle,
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final opt in options)
                  ListTile(
                    leading: Icon(opt.icon, color: _messageFilter == opt.key ? primary : null),
                    title: Text(
                      opt.label,
                      style: TextStyle(
                        fontWeight: _messageFilter == opt.key ? FontWeight.w700 : FontWeight.normal,
                        color: _messageFilter == opt.key ? primary : null,
                      ),
                    ),
                    trailing: _messageFilter == opt.key ? Icon(Icons.check, color: primary) : null,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      setState(() => _messageFilter = opt.key);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  final Set<String> _downloadingMediaIds = {};

  Future<bool> _sendStreamableMediaIfEnabled(
    _ChatPeer peer,
    Device target,
    CrossFile crossFile, {
    bool forceStream = false,
    bool skipLocalAdd = false,
  }) async {
    if (!forceStream && ref.read(persistenceProvider).getChatMediaAutoDownload()) return false;
    final path = crossFile.path;
    if (path == null || path.isEmpty || !ChatMediaStreamServer.isStreamableMediaName(crossFile.name)) {
      return false;
    }
    final file = File(path);
    if (!await file.exists()) return false;

    final meta = await ChatMediaStreamServer.instance.registerMedia(
      file: file,
      fileName: crossFile.name,
      peerIp: target.ip,
    );
    if (!skipLocalAdd) {
      await ref
          .notifier(chatProvider)
          .addMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            isMe: true,
            text: '',
            attachmentName: crossFile.name,
            attachmentPath: crossFile.path,
            attachmentSize: crossFile.size,
            mediaId: meta.mediaId,
            mediaMimeType: meta.mimeType,
            mediaThumbnailBase64: meta.thumbnailBase64,
          );
      _scrollToBottom();
    }

    final targetIp = target.ip;
    final myAlias = ref.read(settingsProvider).alias;
    final myId = ref.read(securityProvider).certificateHash;
    final jsonSent = (targetIp != null && targetIp.isNotEmpty)
        ? await ChatMediaStreamServer.sendJsonChatMessage(
            peerIp: targetIp,
            payload: {
              'id': meta.mediaId,
              'type': 'media',
              'timestamp': DateTime.now().millisecondsSinceEpoch,
              'senderId': myId,
              'senderAlias': myAlias,
              'senderAvatarBase64': ?ref.notifier(avatarProvider).getSelfAvatarBase64(),
              'media': meta.toJson(),
            },
          )
        : false;

    if (!jsonSent) {
      // Fallback metadata transport for peers behind strict firewall on 53318.
      final encoded = utf8.encode('$chatMediaMessagePrefix${jsonEncode(meta.toJson())}');
      final metaFile = CrossFile(
        name: 'media.json',
        fileType: ls.FileType.text,
        size: encoded.length,
        thumbnail: null,
        asset: null,
        path: null,
        bytes: encoded,
        lastModified: null,
        lastAccessed: null,
      );
      await ref.notifier(sendProvider).startSession(target: target, files: [metaFile], background: true);
    }
    return true;
  }

  Future<void> _downloadRemoteMedia(ChatMessage msg) async {
    final url = msg.mediaStreamUrl;
    final name = msg.attachmentName ?? 'media';
    if (url == null || url.isEmpty || _downloadingMediaIds.contains(msg.id)) return;
    setState(() => _downloadingMediaIds.add(msg.id));
    try {
      final saved = await ChatMediaStreamServer.downloadToDownloads(url, name);
      if (!mounted) return;
      if (saved == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatMediaDownloadFailed)));
        return;
      }
      await ref.notifier(chatProvider).updateMessageAttachmentPath(msg.peerId, msg.id, saved.path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatMediaSaved(saved.path))));
      }
    } finally {
      if (mounted) setState(() => _downloadingMediaIds.remove(msg.id));
    }
  }

  Future<void> _streamRemoteVideo(ChatMessage msg) async {
    final url = msg.mediaStreamUrl;
    if (url == null || url.isEmpty) return;
    final reachable = await ChatMediaStreamServer.isStreamReachable(url);
    if (!mounted) return;
    if (!reachable) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatMediaUnavailable)));
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatMediaUnavailable)));
      }
    }
  }

  Future<void> _openRemoteImageViewer(ChatMessage msg) async {
    final url = msg.mediaStreamUrl;
    if (url == null || url.isEmpty) return;
    if (!ref.read(persistenceProvider).getOpenImagesInApp()) {
      await _openChatAttachment(context, msg, fileType: ls.FileType.image, forceExternal: true);
      return;
    }
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dlgCtx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    loadingBuilder: (_, child, progress) {
                      if (progress == null) return child;
                      return const Center(child: CircularProgressIndicator(color: Colors.white));
                    },
                    errorBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off, color: Colors.white70, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            ModStrings.chatMediaUnavailable,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(dlgCtx).pop(),
                    ),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          msg.attachmentName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: ModStrings.openExternally,
                      icon: const Icon(Icons.open_in_new, color: Colors.white),
                      onPressed: () {
                        Navigator.of(dlgCtx).pop();
                        unawaited(_openChatAttachment(context, msg, fileType: ls.FileType.image, forceExternal: true));
                      },
                    ),
                    IconButton(
                      tooltip: ModStrings.chatDownloadMedia,
                      icon: const Icon(Icons.download_rounded, color: Colors.white),
                      onPressed: () {
                        Navigator.of(dlgCtx).pop();
                        unawaited(_downloadRemoteMedia(msg));
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendSingleCrossFile(_ChatPeer peer, CrossFile crossFile) async {
    final target = peer.onlineDevice;
    if (target == null) {
      final queued = await ref
          .notifier(chatProvider)
          .queueMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            text: '',
            attachmentName: crossFile.name,
            attachmentPath: crossFile.path,
            attachmentSize: crossFile.size,
          );
      _scrollToBottom();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(queued == null ? ModStrings.outboxLimitReached : ModStrings.msgQueuedWaitingPeer),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }
    if (await _sendStreamableMediaIfEnabled(peer, target, crossFile)) return;
    await ref
        .notifier(chatProvider)
        .addMessage(
          peerId: peer.id,
          peerAlias: peer.alias,
          isMe: true,
          text: '',
          attachmentName: crossFile.name,
          attachmentPath: crossFile.path,
          attachmentSize: crossFile.size,
        );
    _scrollToBottom();
    await ref.notifier(sendProvider).startSession(target: target, files: [crossFile], background: false);
  }

  Future<void> _translateChatMessage(ChatMessage msg, {TranslationMode? modeOverride, String? targetLangOverride}) async {
    if (msg.text.trim().isEmpty || _translatingMsgIds.contains(msg.id)) return;
    final persistence = ref.read(persistenceProvider);
    final mode = modeOverride ?? TranslationMode.fromId(persistence.getTranslationMode());
    if (mode == TranslationMode.ai) {
      final kind = AiProviderKind.fromId(persistence.getAiProvider());
      if (kind != AiProviderKind.local && persistence.getAiApiKey(kind.id).isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.translationNotConfigured)));
        }
        return;
      }
    }
    setState(() => _translatingMsgIds.add(msg.id));
    try {
      final targetLang = targetLangOverride ?? persistence.getTranslateTargetLang();
      final result = await TranslationService.translate(
        persistence,
        text: msg.text,
        targetLang: targetLang,
        modeOverride: mode,
      );
      if (!mounted) return;
      switch (result.status) {
        case TranslationStatus.translated:
          setState(() => _translationsByMsgId[msg.id] = result);
        case TranslationStatus.skippedCode:
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.translationSkippedCode)));
        case TranslationStatus.alreadyTargetLang:
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.translationAlreadyTargetLang)));
      }
    } on TranslationOfflineException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ModStrings.translationNoInternet),
            action: (Platform.isAndroid && mode != TranslationMode.offline)
                ? SnackBarAction(
                    label: ModStrings.translationTryOffline,
                    onPressed: () {
                      unawaited(persistence.setTranslationMode(TranslationMode.offline.id));
                      unawaited(_translateChatMessage(msg, modeOverride: TranslationMode.offline));
                    },
                  )
                : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.translationFailed(e))));
      }
    } finally {
      if (mounted) setState(() => _translatingMsgIds.remove(msg.id));
    }
  }

  Future<void> _openEventComposer(_ChatPeer peer) async {
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(ModStrings.attachEvent),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(labelText: ModStrings.eventTitleHint),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: dateCtrl,
              decoration: InputDecoration(labelText: ModStrings.eventDateHint),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(labelText: ModStrings.eventNoteHint),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dCtx).pop(), child: Text(t.general.cancel)),
          FilledButton(
            onPressed: () {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;
              final buf = StringBuffer('📅 $title');
              if (dateCtrl.text.trim().isNotEmpty) buf.write('\n🕒 ${dateCtrl.text.trim()}');
              if (noteCtrl.text.trim().isNotEmpty) buf.write('\n📝 ${noteCtrl.text.trim()}');
              Navigator.of(dCtx).pop(buf.toString());
            },
            child: Text(ModStrings.sendNow),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    dateCtrl.dispose();
    noteCtrl.dispose();
    if (result != null && mounted) {
      _composerController.text = result;
      await _sendTextMessage(peer);
    }
  }

  Future<void> _openLocationComposer(_ChatPeer peer) async {
    final labelCtrl = TextEditingController();
    final linkCtrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(ModStrings.attachLocation),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              decoration: InputDecoration(labelText: ModStrings.locationLabelHint),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: linkCtrl,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: ModStrings.locationLinkHint),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dCtx).pop(), child: Text(t.general.cancel)),
          FilledButton(
            onPressed: () {
              final loc = linkCtrl.text.trim();
              if (loc.isEmpty) return;
              final label = labelCtrl.text.trim();
              final url = loc.startsWith('http') ? loc : 'https://maps.google.com/?q=${Uri.encodeComponent(loc)}';
              Navigator.of(dCtx).pop(label.isNotEmpty ? '📍 $label\n$url' : '📍 $url');
            },
            child: Text(ModStrings.sendNow),
          ),
        ],
      ),
    );
    labelCtrl.dispose();
    linkCtrl.dispose();
    if (result != null && mounted) {
      _composerController.text = result;
      await _sendTextMessage(peer);
    }
  }

  Future<void> _openAttachmentSheet(_ChatPeer peer) async {
    final action = await ChatAttachmentSheet.open(context);
    if (action == null || !mounted) return;
    switch (action) {
      case ChatAttachAction.gallery:
        final picked = await ImagePicker().pickMedia();
        if (picked != null && mounted) {
          final cf = await CrossFileConverters.convertFile(File(picked.path));
          await _sendSingleCrossFile(peer, cf);
        }
      case ChatAttachAction.camera:
        final photo = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 90);
        if (photo != null && mounted) {
          final cf = await CrossFileConverters.convertFile(File(photo.path));
          await _sendSingleCrossFile(peer, cf);
        }
      case ChatAttachAction.document:
        await _sendAttachment(peer);
      case ChatAttachAction.contact:
        final vcf = await VcardShareDialog.open(context);
        if (vcf != null && mounted) {
          final cf = await CrossFileConverters.convertFile(vcf);
          await _sendSingleCrossFile(peer, cf);
        }
      case ChatAttachAction.poll:
        final pollText = await ChatPollDialog.open(context);
        if (pollText != null && mounted) {
          _composerController.text = pollText;
          await _sendTextMessage(peer);
        }
      case ChatAttachAction.event:
        await _openEventComposer(peer);
      case ChatAttachAction.location:
        await _openLocationComposer(peer);
    }
  }

  Future<void> _handleDroppedFiles(_ChatPeer peer, DropDoneDetails event) async {
    if (mounted) setState(() => _dragHovering = false);
    if (event.files.isEmpty) return;

    final filesToSend = <CrossFile>[];
    for (final dropped in event.files) {
      final path = dropped.path;
      if (path.isEmpty) continue;
      if (await Directory(path).exists()) {
        await for (final entity in Directory(path).list(recursive: true, followLinks: false)) {
          if (entity is File) {
            filesToSend.add(await CrossFileConverters.convertFile(entity));
          }
        }
      } else if (await File(path).exists()) {
        filesToSend.add(await CrossFileConverters.convertFile(File(path)));
      }
    }
    if (filesToSend.isEmpty) return;

    final target = peer.onlineDevice;
    var limitHit = false;
    final chatNotifier = ref.notifier(chatProvider);
    for (final cf in filesToSend) {
      if (target == null) {
        final queued = await chatNotifier.queueMessage(
          peerId: peer.id,
          peerAlias: peer.alias,
          text: '',
          attachmentName: cf.name,
          attachmentPath: cf.path,
          attachmentSize: cf.size,
        );
        if (queued == null) {
          limitHit = true;
          break;
        }
      } else {
        await chatNotifier.addMessage(
          peerId: peer.id,
          peerAlias: peer.alias,
          isMe: true,
          text: '',
          attachmentName: cf.name,
          attachmentPath: cf.path,
          attachmentSize: cf.size,
        );
      }
    }
    _scrollToBottom();
    if (mounted) {
      String text;
      if (limitHit) {
        text = ModStrings.outboxLimitReached;
      } else if (target == null) {
        text = ModStrings.msgQueuedWaitingPeer;
      } else {
        text = ModStrings.dropSentToChat(filesToSend.length);
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
    }
    if (target != null) {
      await ref.notifier(sendProvider).startSession(target: target, files: filesToSend, background: false);
    }
  }

  void _onScrollChanged() {
    if (!_scrollController.hasClients) return;
    final distFromBottom = _scrollController.position.maxScrollExtent - _scrollController.offset;
    final shouldShow = distFromBottom > 120;
    final atBottom = distFromBottom <= 80;
    final clearBadge = atBottom && _newIncomingWhileScrolledUp > 0;
    if ((shouldShow != _showJumpToLatest || clearBadge) && mounted) {
      setState(() {
        _showJumpToLatest = shouldShow;
        if (clearBadge) {
          _newIncomingWhileScrolledUp = 0;
        }
      });
    }
  }

  Future<void> _flushOutboxForPeer(String peerId, Device target) async {
    if (_flushingPeers.contains(peerId)) return;
    final chatNotifier = ref.notifier(chatProvider);
    final items = chatNotifier.getOutboxForPeer(peerId);
    if (items.isEmpty) return;

    _flushingPeers.add(peerId);
    try {
      for (final item in items) {
        if (!mounted) break;
        await chatNotifier.updateMessageStatus(peerId, item.messageId, 'sending');
        try {
          if (item.attachmentPath != null && item.attachmentPath!.isNotEmpty) {
            final f = File(item.attachmentPath!);
            if (!await f.exists()) {
              await chatNotifier.updateMessageStatus(peerId, item.messageId, 'failed');
              await chatNotifier.removeOutboxItem(item.messageId);
              continue;
            }
            final crossFile = await CrossFileConverters.convertFile(f);
            final peerObj = _ChatPeer(id: peerId, alias: item.peerAlias, onlineDevice: target, lastMessage: null);
            final streamed = await _sendStreamableMediaIfEnabled(
              peerObj,
              target,
              crossFile,
              forceStream: ChatMediaStreamServer.isAudioName(crossFile.name),
              skipLocalAdd: true,
            );
            if (!streamed) {
              await ref.notifier(sendProvider).startSession(target: target, files: [crossFile], background: false);
            }
          } else if (item.text.isNotEmpty) {
            final targetIp = target.ip;
            if (targetIp == null || targetIp.isEmpty) {
              throw StateError('Target peer IP missing');
            }
            final ok = await ChatMediaStreamServer.sendJsonChatMessage(
              peerIp: targetIp,
              payload: {
                'id': item.messageId,
                'type': 'text',
                'text': item.text,
                'timestamp': item.createdAtMs,
                'senderId': ref.read(securityProvider).certificateHash,
                'senderAlias': ref.read(settingsProvider).alias,
                'senderAvatarBase64': ?ref.notifier(avatarProvider).getSelfAvatarBase64(),
              },
            );
            if (!ok) {
              throw StateError('Peer chat endpoint unreachable');
            }
          }
          await chatNotifier.updateMessageStatus(peerId, item.messageId, 'sent');
          await chatNotifier.removeOutboxItem(item.messageId);
        } catch (_) {
          await chatNotifier.incrementOutboxRetry(item.messageId);
          await chatNotifier.updateMessageStatus(peerId, item.messageId, 'failed');
          break;
        }
      }
    } finally {
      _flushingPeers.remove(peerId);
    }
  }

  final Map<String, bool> _attachmentExistsCache = {};
  final Set<String> _attachmentCheckingPaths = {};

  bool _isAttachmentExistsCached(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) return false;
    final normalized = ChatMediaStorage.normalizePath(rawPath);
    final cached = _attachmentExistsCache[normalized];
    if (cached != null) return cached;
    if (_attachmentCheckingPaths.add(normalized)) {
      unawaited(
        File(normalized)
            .exists()
            .then((exists) {
              _attachmentCheckingPaths.remove(normalized);
              if (_attachmentExistsCache[normalized] != exists) {
                _attachmentExistsCache[normalized] = exists;
                if (mounted) {
                  setState(() {});
                }
              }
            })
            .catchError((_) {
              _attachmentCheckingPaths.remove(normalized);
              _attachmentExistsCache[normalized] = false;
            }),
      );
    }
    return false;
  }

  Future<void> _openChatAttachment(
    BuildContext context,
    ChatMessage msg, {
    ls.FileType fileType = ls.FileType.other,
    bool forceExternal = false,
  }) async {
    final dest = ref.read(settingsProvider).destination;
    final persistence = ref.read(persistenceProvider);
    final fileName = msg.attachmentName ?? 'file';
    var resolved = await ChatMediaStorage.resolveExistingPath(
      msg.attachmentPath,
      fileName: fileName,
      destinationDir: dest,
    );
    if (resolved == null && msg.mediaStreamUrl != null && msg.mediaStreamUrl!.isNotEmpty) {
      final cached = await ChatMediaStreamServer.downloadToCache(msg.mediaStreamUrl!, fileName);
      resolved = cached?.path;
    }
    if (!context.mounted) return;
    if (resolved == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg.mediaStreamUrl != null ? ModStrings.chatMediaUnavailable : ModStrings.chatAttachmentMissing)),
      );
      return;
    }

    final lowerName = fileName.toLowerCase();
    final isZip = lowerName.endsWith('.zip');
    final isCodeText = isTextOrCodeFile(fileName);
    final isImage = fileType == ls.FileType.image || ChatMediaStreamServer.isImageName(fileName);
    final isVideo = fileType == ls.FileType.video || ChatMediaStreamServer.isVideoName(fileName);
    final isPdf = lowerName.endsWith('.pdf');
    final onSave = msg.mediaStreamUrl != null ? () => unawaited(_downloadRemoteMedia(msg)) : null;

    if (!forceExternal) {
      if (isImage && persistence.getOpenImagesInApp()) {
        await ImmersiveImageViewer.open(
          context,
          filePath: resolved,
          title: msg.attachmentName ?? p.basename(resolved),
        );
        return;
      }
      if (isVideo && persistence.getOpenVideosInApp()) {
        await VideoPreviewDialog.open(
          context,
          fileName: fileName,
          source: resolved,
          onOpenExternally: () => unawaited(_openChatAttachment(context, msg, fileType: fileType, forceExternal: true)),
          onSave: onSave,
        );
        return;
      }
      if (isCodeText && persistence.getOpenCodeTextInApp()) {
        await TextCodeViewerDialog.open(
          context,
          fileName: fileName,
          filePath: resolved,
          onOpenExternally: () => unawaited(_openChatAttachment(context, msg, fileType: fileType, forceExternal: true)),
          onSave: onSave,
        );
        return;
      }
      if (isZip && persistence.getOpenZipInApp()) {
        await ZipPreviewDialog.open(
          context,
          fileName: fileName,
          filePath: resolved,
          onOpenExternally: () => unawaited(_openChatAttachment(context, msg, fileType: fileType, forceExternal: true)),
          onSave: onSave,
        );
        return;
      }
      if (isPdf && persistence.getOpenPdfInApp()) {
        await PdfPreviewDialog.open(
          context,
          fileName: fileName,
          filePath: resolved,
          onOpenExternally: () => unawaited(_openChatAttachment(context, msg, fileType: fileType, forceExternal: true)),
          onSave: onSave,
        );
        return;
      }
    }

    try {
      await openFile(context, fileType, resolved);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.chatAttachmentMissing)),
        );
      }
    }
  }

  Future<void> _toggleMiniChat() async {
    if (!Platform.isWindows) return;
    final next = !_alwaysOnTop;
    try {
      await windowManager.setAlwaysOnTop(next);
      if (mounted) {
        setState(() => _alwaysOnTop = next);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next ? ModStrings.alwaysOnTopEnabled : ModStrings.alwaysOnTopDisabled), duration: const Duration(seconds: 1)),
        );
      }
    } catch (_) {}
  }

  Future<void> _checkClipboardSuggestion() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) return;
      final isUrl = text.startsWith('http://') || text.startsWith('https://');
      final isCode = text.contains('{') && text.contains('}') || text.contains('\n');
      if ((isUrl || isCode) && mounted) {
        setState(() => _clipboardSuggestion = text);
      }
    } catch (_) {}
  }

  bool _isVoiceAttachment(String? name) {
    if (name == null) return false;
    const exts = {'.m4a', '.opus', '.ogg', '.wav', '.aac', '.mp3'};
    return exts.contains(p.extension(name).toLowerCase());
  }

  bool _isImageAttachment(String? name) {
    if (name == null) return false;
    const exts = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.heic'};
    return exts.contains(p.extension(name).toLowerCase());
  }

  bool _isDocumentAttachment(String? name) {
    if (name == null) return false;
    const exts = {'.pdf', '.doc', '.docx', '.xls', '.xlsx', '.csv', '.ppt', '.pptx', '.txt', '.md', '.html', '.htm'};
    return exts.contains(p.extension(name).toLowerCase());
  }

  bool _isVideoAttachment(String? name) {
    if (name == null) return false;
    const exts = {'.mp4', '.mkv', '.mov', '.webm', '.avi'};
    return exts.contains(p.extension(name).toLowerCase());
  }

  IconData _documentIcon(String name) {
    switch (p.extension(name).toLowerCase()) {
      case '.pdf':
        return Icons.picture_as_pdf_outlined;
      case '.doc':
      case '.docx':
        return Icons.description_outlined;
      case '.xls':
      case '.xlsx':
      case '.csv':
        return Icons.table_chart_outlined;
      case '.ppt':
      case '.pptx':
        return Icons.slideshow_outlined;
      case '.html':
      case '.htm':
        return Icons.language;
      default:
        return Icons.article_outlined;
    }
  }

  Future<void> _showEditMessageDialog(_ChatPeer peer, ChatMessage msg) async {
    final controller = TextEditingController(text: msg.text);
    final updated = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(ModStrings.editMessage),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 8,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(t.general.cancel),
          ),
          FilledButton(
            onPressed: () {
              final next = controller.text.trim();
              if (next.isEmpty) {
                Navigator.of(dlgCtx).pop();
                return;
              }
              Navigator.of(dlgCtx).pop(next);
            },
            child: Text(t.general.confirm),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated != null && updated != msg.text && mounted) {
      await ref.notifier(chatProvider).editMessage(peer.id, msg.id, updated);
    }
  }

  Future<void> _showReactionPicker(_ChatPeer peer, ChatMessage msg) async {
    const emojis = ['👍', '❤️', '😂', '😮', '😢', '🙏'];
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final emoji in emojis)
                    IconButton(
                      iconSize: 28,
                      tooltip: ModStrings.chatReactionPrompt,
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        ModHaptics.selection(ref);
                        await ref.notifier(chatProvider).toggleReaction(peer.id, msg.id, emoji);
                      },
                      icon: Text(emoji, style: const TextStyle(fontSize: 24)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      if (mounted) {
                        setState(() => _replyingTo = msg);
                      }
                    },
                    icon: const Icon(Icons.reply),
                    label: Text(ModStrings.chatReplyTo),
                  ),
                  if (msg.isMe && msg.text.isNotEmpty && !msg.isDeleted)
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await _showEditMessageDialog(peer, msg);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(ModStrings.editMessage),
                    ),
                  if (msg.text.isNotEmpty)
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await Clipboard.setData(ClipboardData(text: msg.text));
                        ModHaptics.selection(ref);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(ModStrings.messageCopied), duration: const Duration(seconds: 1)),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(ModStrings.copyMessage),
                    ),
                  if (msg.text.isNotEmpty && !msg.isDeleted)
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await _translateChatMessage(msg);
                      },
                      icon: const Icon(Icons.translate, size: 18),
                      label: Text(ModStrings.translateMessage),
                    ),
                  if (msg.deliveryStatus == 'queued' || msg.deliveryStatus == 'failed') ...[
                    if (peer.onlineDevice != null)
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.of(sheetCtx).pop();
                          await _flushOutboxForPeer(peer.id, peer.onlineDevice!);
                        },
                        icon: const Icon(Icons.send, size: 18),
                        label: Text(ModStrings.retryPendingNow),
                      ),
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await ref.notifier(chatProvider).removeOutboxItem(msg.id, deleteMessageFromThread: true, peerId: peer.id);
                      },
                      icon: const Icon(Icons.cancel_schedule_send_outlined, size: 18),
                      label: Text(ModStrings.cancelPending),
                    ),
                  ],
                  if (!msg.isDeleted)
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await _togglePinMessage(peer.id, msg.id);
                      },
                      icon: Icon(_isMessagePinned(peer.id, msg.id) ? Icons.push_pin_outlined : Icons.push_pin_rounded, size: 18),
                      label: Text(_isMessagePinned(peer.id, msg.id) ? 'إلغاء التثبيت' : 'تثبيت الرسالة'),
                    ),
                  if (!msg.isDeleted)
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await ref.notifier(chatProvider).markMessageDeleted(peer.id, msg.id);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(ModStrings.messageDeleted), duration: const Duration(seconds: 1)),
                          );
                        }
                      },
                      icon: const Icon(Icons.block, size: 18),
                      label: Text(ModStrings.deleteAsPlaceholder),
                    ),
                  if (msg.attachmentName != null || msg.mediaStreamUrl != null)
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        if (!context.mounted) return;
                        await _openChatAttachment(context, msg, forceExternal: true);
                      },
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text(ModStrings.openExternally),
                    ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.of(sheetCtx).pop();
                      await _deleteSingleMessagePermanently(peer, msg, messenger: messenger);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: Text(msg.attachmentName != null ? ModStrings.deletePermanently : ModStrings.deleteMessage),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDesktopMessageContextMenu(_ChatPeer peer, ChatMessage msg, Offset globalPosition) async {
    const emojis = ['👍', '❤️', '😂', '😮', '😢', '🙏'];
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
      Offset.zero & overlay.size,
    );
    final isPinned = _isMessagePinned(peer.id, msg.id);

    final selected = await showMenu<String>(
      context: context,
      position: position,
      items: [
        PopupMenuItem<String>(
          enabled: false,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final emoji in emojis)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).pop('react:$emoji'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                    child: Text(emoji, style: const TextStyle(fontSize: 19)),
                  ),
                ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 6),
        PopupMenuItem<String>(
          value: 'reply',
          child: Row(
            children: [
              const Icon(Icons.reply_rounded, size: 18),
              const SizedBox(width: 8),
              Text(ModStrings.chatReplyTo),
            ],
          ),
        ),
        if (msg.isMe && msg.text.isNotEmpty && !msg.isDeleted)
          PopupMenuItem<String>(
            value: 'edit',
            child: Row(
              children: [
                const Icon(Icons.edit_outlined, size: 18),
                const SizedBox(width: 8),
                Text(ModStrings.editMessage),
              ],
            ),
          ),
        if (!msg.isDeleted)
          PopupMenuItem<String>(
            value: 'pin',
            child: Row(
              children: [
                Icon(isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded, size: 18),
                const SizedBox(width: 8),
                Text(isPinned ? 'إلغاء التثبيت' : 'تثبيت الرسالة'),
              ],
            ),
          ),
        if (msg.text.isNotEmpty)
          PopupMenuItem<String>(
            value: 'copy',
            child: Row(
              children: [
                const Icon(Icons.copy_outlined, size: 18),
                const SizedBox(width: 8),
                Text(ModStrings.copyMessage),
              ],
            ),
          ),
        if (msg.text.isNotEmpty && !msg.isDeleted)
          PopupMenuItem<String>(
            value: 'translate',
            child: Row(
              children: [
                const Icon(Icons.translate_rounded, size: 18),
                const SizedBox(width: 8),
                Text(ModStrings.translateMessage),
              ],
            ),
          ),
        if (!msg.isDeleted)
          PopupMenuItem<String>(
            value: 'delete_notify',
            child: Row(
              children: [
                const Icon(Icons.block, size: 18),
                const SizedBox(width: 8),
                Text(ModStrings.deleteAsPlaceholder),
              ],
            ),
          ),
        PopupMenuItem<String>(
          value: 'delete_local',
          child: Row(
            children: [
              const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
              const SizedBox(width: 8),
              Text(
                msg.attachmentName != null ? ModStrings.deletePermanently : ModStrings.deleteMessage,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ],
          ),
        ),
      ],
    );

    if (selected == null || !mounted) return;
    if (selected.startsWith('react:')) {
      final emoji = selected.substring('react:'.length);
      await ref.notifier(chatProvider).toggleReaction(peer.id, msg.id, emoji);
    } else if (selected == 'reply') {
      setState(() => _replyingTo = msg);
    } else if (selected == 'edit') {
      await _showEditMessageDialog(peer, msg);
    } else if (selected == 'pin') {
      await _togglePinMessage(peer.id, msg.id);
    } else if (selected == 'copy') {
      await Clipboard.setData(ClipboardData(text: msg.text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.messageCopied), duration: const Duration(seconds: 1)),
        );
      }
    } else if (selected == 'translate') {
      await _translateChatMessage(msg);
    } else if (selected == 'delete_notify') {
      await ref.notifier(chatProvider).markMessageDeleted(peer.id, msg.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.messageDeleted), duration: const Duration(seconds: 1)),
        );
      }
    } else if (selected == 'delete_local') {
      await _deleteSingleMessagePermanently(peer, msg, messenger: ScaffoldMessenger.of(context));
    }
  }

  Future<bool> _confirmPermanentDelete({
    required String title,
    required String message,
    String? extraLine,
  }) async {
    final persistence = ref.read(persistenceProvider);
    if (!persistence.getConfirmBeforePermanentDelete()) {
      return true;
    }
    var dontAskAgain = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.amber),
              const SizedBox(width: 8),
              Expanded(child: Text(title)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              if (extraLine != null && extraLine.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  extraLine,
                  style: Theme.of(dlgCtx).textTheme.bodySmall?.copyWith(color: Colors.grey),
                ),
              ],
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: dontAskAgain,
                onChanged: (v) => setDlgState(() => dontAskAgain = v ?? false),
                title: Text(ModStrings.dontAskMeAgain, style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text(t.general.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: Text(ModStrings.deletePermanently),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && dontAskAgain) {
      await persistence.setConfirmBeforePermanentDelete(false);
    }
    return confirmed == true;
  }

  Future<void> _deleteSingleMessagePermanently(
    _ChatPeer peer,
    ChatMessage msg, {
    ScaffoldMessengerState? messenger,
  }) async {
    final activeMessenger = messenger ?? ScaffoldMessenger.of(context);
    final isMedia = msg.attachmentName != null || msg.mediaStreamUrl != null;
    if (isMedia) {
      final isVoice = _isVoiceAttachment(msg.attachmentName);
      final isAppOwned = await ChatMediaStreamServer.isAppOwnedChatFile(msg.attachmentPath);
      if (!context.mounted) return;
      final note = (!isVoice && msg.attachmentPath != null && !isAppOwned) ? ModStrings.deleteSinglePersonalFileNote : null;
      final ok = await _confirmPermanentDelete(
        title: ModStrings.deleteSingleMediaTitle,
        message: ModStrings.deleteSingleMediaWarning,
        extraLine: note,
      );
      if (!ok || !context.mounted) return;

      // Safely removes ONLY app-owned cache / voice recording files (never personal gallery/folder files).
      await ChatMediaStreamServer.deleteAppOwnedFileIfSafe(
        path: msg.attachmentPath,
        streamUrl: msg.mediaStreamUrl,
        fileName: msg.attachmentName,
      );
    }

    await ref.notifier(chatProvider).deleteMessage(peer.id, msg.id);
    if (mounted) {
      activeMessenger.showSnackBar(
        SnackBar(content: Text(ModStrings.messageDeleted), duration: const Duration(seconds: 1)),
      );
    }
  }

  Future<void> _confirmClearAllChatMedia() async {
    final messenger = ScaffoldMessenger.of(context);
    final bytes = await ChatMediaStreamServer.calculateAppOwnedChatCacheBytes();
    if (!context.mounted) return;
    final ok = await _confirmPermanentDelete(
      title: ModStrings.clearAllChatMediaMenu,
      message: ModStrings.clearAllChatMediaWarning,
      extraLine: ModStrings.clearAllChatMediaSize(bytes.asReadableFileSize),
    );
    if (!ok || !context.mounted) return;

    final result = await ChatMediaStreamServer.clearAllAppOwnedChatCache();
    if (mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ModStrings.clearAllChatMediaDone(result.deletedCount, result.freedBytes.asReadableFileSize)),
        ),
      );
    }
  }

  void _scrollToMessageById(String msgId, List<ChatMessage> visibleMessages, {int attempt = 0}) {
    if (!_scrollController.hasClients) return;
    final targetIdx = visibleMessages.indexWhere((m) => m.id == msgId);
    if (targetIdx < 0) return;

    final ctx = _messageKeys[msgId]?.currentContext;
    if (ctx != null) {
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.25,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        ),
      );
      _highlightMessage(msgId);
      return;
    }

    if (attempt >= 3) return;
    final total = visibleMessages.length;
    final ratio = total <= 1 ? 0.0 : (targetIdx / (total - 1)).clamp(0.0, 1.0);
    final maxExtent = _scrollController.position.maxScrollExtent;
    final estimated = (ratio * maxExtent).clamp(0.0, maxExtent);
    _scrollController.jumpTo(estimated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final retryCtx = _messageKeys[msgId]?.currentContext;
      if (retryCtx != null) {
        unawaited(
          Scrollable.ensureVisible(
            retryCtx,
            alignment: 0.25,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          ),
        );
        _highlightMessage(msgId);
      } else {
        _scrollToMessageById(msgId, visibleMessages, attempt: attempt + 1);
      }
    });
  }

  Future<void> _toggleAlwaysTrust(_ChatPeer peer) async {
    final persistence = ref.read(persistenceProvider);
    final next = !persistence.isPeerAlwaysTrusted(peer.id);
    await persistence.setPeerAlwaysTrusted(peer.id, next);
    if (next) {
      final target = peer.onlineDevice;
      final targetIp = target?.ip;
      final alreadyFav = ref.read(favoritesProvider).any((f) => f.fingerprint == peer.id);
      if (target != null && targetIp != null && !alreadyFav) {
        await ref
            .redux(favoritesProvider)
            .dispatchAsync(
              AddFavoriteAction(
                FavoriteDevice.fromValues(
                  fingerprint: target.fingerprint,
                  ip: targetIp,
                  port: target.port,
                  alias: target.alias,
                ),
              ),
            );
      }
    }
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(next ? ModStrings.alwaysTrustEnabled : ModStrings.alwaysTrustDisabled), duration: const Duration(seconds: 2)),
      );
    }
  }

  Future<void> _cancelVoiceNote() async {
    if (!_isRecording) return;
    await cancelVoiceRecording();
    unawaited(WakelockPlus.disable().catchError((_) {}));
    if (mounted) {
      setState(() => _isRecording = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.voiceRecordingCancelled), duration: const Duration(seconds: 1)),
      );
    }
  }

  Future<void> _toggleVoiceNote(_ChatPeer peer) async {
    if (!isVoiceRecordingSupported) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.voiceNoteUnavailable)));
      }
      return;
    }
    final target = peer.onlineDevice;
    try {
      if (!_isRecording) {
        final started = await startVoiceRecording();
        if (started && mounted) {
          unawaited(WakelockPlus.enable().catchError((_) {}));
          ModHaptics.selection(ref);
          setState(() => _isRecording = true);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.voiceNotePermissionDenied)));
        }
      } else {
        final recordedPath = await stopVoiceRecording();
        unawaited(WakelockPlus.disable().catchError((_) {}));
        if (mounted) setState(() => _isRecording = false);
        if (recordedPath != null && await File(recordedPath).exists()) {
          final crossFile = await CrossFileConverters.convertFile(File(recordedPath));
          ModHaptics.light(ref);
          if (target == null) {
            final queued = await ref
                .notifier(chatProvider)
                .queueMessage(
                  peerId: peer.id,
                  peerAlias: peer.alias,
                  text: '',
                  attachmentName: crossFile.name,
                  attachmentPath: crossFile.path,
                  attachmentSize: crossFile.size,
                );
            _scrollToBottom();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(queued == null ? ModStrings.outboxLimitReached : ModStrings.msgQueuedWaitingPeer),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
            return;
          }
          if (await _sendStreamableMediaIfEnabled(peer, target, crossFile, forceStream: true)) {
            return;
          }
          await ref
              .notifier(chatProvider)
              .addMessage(
                peerId: peer.id,
                peerAlias: peer.alias,
                isMe: true,
                text: '',
                attachmentName: crossFile.name,
                attachmentPath: crossFile.path,
                attachmentSize: crossFile.size,
              );
          _scrollToBottom();
          await ref.notifier(sendProvider).startSession(target: target, files: [crossFile], background: false);
        }
      }
    } on PlatformException catch (e) {
      unawaited(WakelockPlus.disable().catchError((_) {}));
      if (mounted) {
        setState(() => _isRecording = false);
        final msg = switch (e.code) {
          'NO_MIC_DEVICE' => ModStrings.voiceNoteNoMicrophone,
          'MIC_PERMISSION_DENIED' => ModStrings.voiceNotePermissionDenied,
          _ => (e.message != null && e.message!.isNotEmpty) ? ModStrings.voiceNoteRecordFailed(e.message!) : ModStrings.voiceNoteUnavailable,
        };
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      unawaited(WakelockPlus.disable().catchError((_) {}));
      if (mounted) {
        setState(() => _isRecording = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.voiceNoteRecordFailed(e.toString()))));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollChanged);
    unawaited(_checkClipboardSuggestion());
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    if (_isRecording) {
      unawaited(cancelVoiceRecording());
      unawaited(WakelockPlus.disable().catchError((_) {}));
    }
    _scrollController.removeListener(_onScrollChanged);
    _searchController.dispose();
    _composerController.dispose();
    _composerFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatTime(int timestampMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final fmt = ref.read(persistenceProvider).getTimestampFormat();
    if (fmt == 'relative') {
      final diff = DateTime.now().difference(dt);
      if (diff.inSeconds < 60) {
        return 'now';
      }
      if (diff.inMinutes < 60) {
        return '${diff.inMinutes}m ago';
      }
      if (diff.inHours < 24) {
        return '${diff.inHours}h ago';
      }
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    }
    if (fmt == 'exact12') {
      final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final period = dt.hour >= 12 ? 'PM' : 'AM';
      final m = dt.minute.toString().padLeft(2, '0');
      return '$hour12:$m $period';
    }
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animated) {
        // ignore: discarded_futures
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
      if (_newIncomingWhileScrolledUp > 0 && mounted) {
        setState(() => _newIncomingWhileScrolledUp = 0);
      }
    });
  }

  void _scrollToUnreadDivider(int unreadIndex) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final ctx = _unreadDividerKey.currentContext;
      if (ctx != null) {
        // ignore: discarded_futures
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.12,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
        return;
      }
      final estimated = (unreadIndex * 90.0).clamp(0.0, _scrollController.position.maxScrollExtent);
      _scrollController.jumpTo(estimated);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final retryCtx = _unreadDividerKey.currentContext;
        if (retryCtx != null && mounted) {
          // ignore: discarded_futures
          Scrollable.ensureVisible(
            retryCtx,
            alignment: 0.12,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  List<_ChatPeer> _buildPeerList(
    Map<String, List<ChatMessage>> threads,
    Iterable<Device> onlineDevices,
    List favoriteDevices,
  ) {
    final map = <String, _ChatPeer>{};

    for (final entry in threads.entries) {
      final msgs = entry.value;
      if (msgs.isEmpty) continue;
      map[entry.key] = _ChatPeer(
        id: entry.key,
        alias: msgs.last.peerAlias,
        onlineDevice: null,
        lastMessage: msgs.last,
      );
    }

    for (final fav in favoriteDevices) {
      final existing = map[fav.fingerprint];
      map[fav.fingerprint] = _ChatPeer(
        id: fav.fingerprint,
        alias: fav.alias,
        onlineDevice: existing?.onlineDevice,
        lastMessage: existing?.lastMessage,
      );
    }

    for (final device in onlineDevices) {
      final key = device.fingerprint.isNotEmpty ? device.fingerprint : device.alias;
      final existing = map[key];
      map[key] = _ChatPeer(
        id: key,
        alias: existing?.alias ?? device.alias,
        onlineDevice: device,
        lastMessage: existing?.lastMessage,
      );
    }

    final list = map.values.where((peer) => peer.id != _savedMessagesPeerId).toList();
    list.sort((a, b) {
      final ta = a.lastMessage?.timestampMs ?? 0;
      final tb = b.lastMessage?.timestampMs ?? 0;
      if (ta != tb) return tb.compareTo(ta);
      if ((a.onlineDevice != null) != (b.onlineDevice != null)) {
        return a.onlineDevice != null ? -1 : 1;
      }
      return a.alias.toLowerCase().compareTo(b.alias.toLowerCase());
    });
    final savedMsgs = threads[_savedMessagesPeerId];
    list.insert(
      0,
      _ChatPeer(
        id: _savedMessagesPeerId,
        alias: _savedMessagesAlias,
        onlineDevice: null,
        lastMessage: (savedMsgs != null && savedMsgs.isNotEmpty) ? savedMsgs.last : null,
      ),
    );
    return list;
  }

  Future<void> _sendTextMessage(_ChatPeer peer) async {
    final text = _composerController.text.trim();
    if (text.isEmpty) return;

    final target = peer.onlineDevice;
    final replyMsg = _replyingTo;
    final replySnippet = replyMsg == null ? null : (replyMsg.text.isNotEmpty ? replyMsg.text : (replyMsg.attachmentName ?? ''));
    _composerController.clear();
    if (mounted && _replyingTo != null) {
      setState(() => _replyingTo = null);
    }
    if (peer.id == _savedMessagesPeerId) {
      await ref
          .notifier(chatProvider)
          .addMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            isMe: true,
            text: text,
            replyToText: replySnippet,
            replyToId: replyMsg?.id,
          );
      _scrollToBottom();
      return;
    }

    ModHaptics.light(ref);

    if (target == null) {
      final queued = await ref
          .notifier(chatProvider)
          .queueMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            text: text,
            replyToText: replySnippet,
            replyToId: replyMsg?.id,
          );
      _scrollToBottom();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(queued == null ? ModStrings.outboxLimitReached : ModStrings.msgQueuedWaitingPeer),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final targetIp = target.ip;
    final ok = (targetIp != null && targetIp.isNotEmpty)
        ? await ChatMediaStreamServer.sendJsonChatMessage(
            peerIp: targetIp,
            payload: {
              'id': '$nowMs-${peer.id.hashCode.toUnsigned(20)}',
              'type': 'text',
              'text': text,
              'timestamp': nowMs,
              'senderId': ref.read(securityProvider).certificateHash,
              'senderAlias': ref.read(settingsProvider).alias,
              'senderAvatarBase64': ?ref.notifier(avatarProvider).getSelfAvatarBase64(),
              if (replySnippet != null && replySnippet.isNotEmpty) 'replyToText': replySnippet,
              if (replyMsg?.id != null) 'replyToId': replyMsg!.id,
            },
          )
        : false;
    if (!ok) {
      await ref
          .notifier(chatProvider)
          .queueMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            text: text,
            replyToText: replySnippet,
            replyToId: replyMsg?.id,
          );
      _scrollToBottom();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ModStrings.msgQueuedWaitingPeer),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    await ref
        .notifier(chatProvider)
        .addMessage(
          peerId: peer.id,
          peerAlias: peer.alias,
          isMe: true,
          text: text,
          replyToText: replySnippet,
          replyToId: replyMsg?.id,
        );
    _scrollToBottom();
  }

  Future<void> _sendAttachment(_ChatPeer peer) async {
    final target = peer.onlineDevice;
    final result = await FilePicker.pickFiles();
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.first;
    final filePath = picked.path;
    if (filePath == null) return;

    final crossFile = await CrossFileConverters.convertFile(File(filePath));
    if (peer.id == _savedMessagesPeerId) {
      await ref
          .notifier(chatProvider)
          .addMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            isMe: true,
            text: '',
            attachmentName: crossFile.name,
            attachmentPath: crossFile.path,
            attachmentSize: crossFile.size,
          );
      _scrollToBottom();
      return;
    }

    ModHaptics.light(ref);

    if (target == null) {
      final queued = await ref
          .notifier(chatProvider)
          .queueMessage(
            peerId: peer.id,
            peerAlias: peer.alias,
            text: '',
            attachmentName: crossFile.name,
            attachmentPath: crossFile.path,
            attachmentSize: crossFile.size,
          );
      _scrollToBottom();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(queued == null ? ModStrings.outboxLimitReached : ModStrings.msgQueuedWaitingPeer),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    if (await _sendStreamableMediaIfEnabled(peer, target, crossFile)) return;

    await ref
        .notifier(chatProvider)
        .addMessage(
          peerId: peer.id,
          peerAlias: peer.alias,
          isMe: true,
          text: '',
          attachmentName: crossFile.name,
          attachmentPath: crossFile.path,
          attachmentSize: crossFile.size,
        );
    _scrollToBottom();

    await ref.notifier(sendProvider).startSession(target: target, files: [crossFile], background: false);
  }

  Future<void> _confirmClearChat(_ChatPeer peer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ModStrings.clearChatTitle),
        content: Text(ModStrings.clearChatBody(peer.alias)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.general.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.general.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.notifier(chatProvider).clearThread(peer.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final threads = context.watch(chatProvider);
    final onlineDevices = context.watch(nearbyDevicesProvider).devices.values;
    final favorites = context.watch(favoritesProvider);
    final peers = _buildPeerList(threads, onlineDevices, favorites);

    final chatNotifier = ref.notifier(chatProvider);
    for (final peer in peers) {
      final dev = peer.onlineDevice;
      if (dev != null && !_flushingPeers.contains(peer.id) && chatNotifier.pendingCountForPeer(peer.id) > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_flushOutboxForPeer(peer.id, dev));
          }
        });
      }
    }

    final activePeer = _activePeerId == null
        ? null
        : peers.where((p) => p.id == _activePeerId).firstOrNull ??
              _ChatPeer(
                id: _activePeerId!,
                alias: _activePeerAlias ?? _activePeerId!,
                onlineDevice: null,
                lastMessage: null,
              );

    final isWide = MediaQuery.sizeOf(context).width >= 720;
    if (isWide) {
      final selectedPeer = activePeer ?? (peers.isNotEmpty ? peers.first : null);
      return Row(
        children: [
          SizedBox(
            width: 310,
            child: _buildPeerListView(context, peers, showBacklessSelection: true),
          ),
          VerticalDivider(width: 1, color: Theme.of(context).dividerColor.withValues(alpha: 0.2)),
          Expanded(
            child: selectedPeer == null
                ? Center(
                    child: Text(ModStrings.noChatDevices, style: const TextStyle(color: Colors.grey)),
                  )
                : _buildConversationView(context, selectedPeer, threads[selectedPeer.id] ?? const [], showBackButton: false),
          ),
        ],
      );
    }

    if (activePeer == null) {
      return _buildPeerListView(context, peers);
    }

    return _buildConversationView(context, activePeer, threads[activePeer.id] ?? const []);
  }

  Widget _buildPeerListView(BuildContext context, List<_ChatPeer> peers, {bool showBacklessSelection = false}) {
    final persistence = ref.read(persistenceProvider);
    final lockedPeers = persistence.getLockedChatPeers();
    final unreadCounts = persistence.getChatUnreadCounts();
    final hiddenCount = peers.where((p) => lockedPeers.contains(p.id)).length;
    final visiblePeers = _showHiddenChats ? peers : peers.where((p) => !lockedPeers.contains(p.id)).toList();

    return ResponsiveListView(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
      children: [
        Row(
          children: [
            Expanded(child: Text(ModStrings.chatTab, style: Theme.of(context).textTheme.titleLarge)),
            IconButton(
              tooltip: ModStrings.addPeerInvite,
              icon: const Icon(Icons.person_add_outlined),
              onPressed: () async => PairInviteDialog.open(context),
            ),
            if (hiddenCount > 0)
              FilterChip(
                avatar: Icon(_showHiddenChats ? Icons.lock_open : Icons.lock, size: 14),
                label: Text('${ModStrings.showHiddenChats} ($hiddenCount)', style: const TextStyle(fontSize: 11)),
                selected: _showHiddenChats,
                visualDensity: VisualDensity.compact,
                onSelected: (v) => setState(() => _showHiddenChats = v),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          ModStrings.chatTrustedOnlyNote,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
        ),
        const SizedBox(height: 16),
        if (visiblePeers.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Center(
              child: Text(ModStrings.noChatDevices, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey)),
            ),
          )
        else
          ...visiblePeers.asMap().entries.map((entry) {
            final index = entry.key;
            final peer = entry.value;
            final isOnline = peer.onlineDevice != null;
            final peerIp = peer.onlineDevice?.ip;
            if (isOnline && peerIp != null && peerIp.isNotEmpty) {
              unawaited(ref.notifier(avatarProvider).fetchAndCachePeerAvatar(peerId: peer.id, peerIp: peerIp));
            }
            final last = peer.lastMessage;
            final unread = unreadCounts[peer.id] ?? 0;
            final isLocked = lockedPeers.contains(peer.id);
            final hasAttachmentOnly = last != null && !last.isDeleted && last.attachmentName != null && last.text.isEmpty;
            final preview = last == null
                ? (isOnline ? ModStrings.onlineLabel : ModStrings.offlineLabel)
                : (last.isDeleted ? ModStrings.messageDeletedPlaceholder : last.text);
            return StaggeredEntry(
              key: ValueKey('chat-peer-${peer.id}'),
              index: index,
              child: Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: peer.id == _savedMessagesPeerId
                      ? CircleAvatar(
                          radius: 20,
                          backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
                          child: Icon(Icons.bookmark_rounded, color: Theme.of(context).colorScheme.primary, size: 22),
                        )
                      : VesecAvatar(
                          peerId: peer.id,
                          alias: peer.alias,
                          radius: 20,
                          showOnlineDot: true,
                          isOnline: isOnline,
                        ),
                  title: Row(
                    children: [
                      Expanded(child: Text(peer.alias, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      if (peer.id == _savedMessagesPeerId) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.push_pin_rounded, size: 13, color: Theme.of(context).colorScheme.primary),
                      ],
                      if (isLocked) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.lock, size: 13, color: Colors.grey),
                      ],
                    ],
                  ),
                  subtitle: hasAttachmentOnly
                      ? Row(
                          children: [
                            const Icon(Icons.attach_file, size: 14),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(last.attachmentName!, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                        )
                      : Directionality(
                          textDirection: detectLineDirection(preview),
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: last != null && last.isDeleted ? const TextStyle(fontStyle: FontStyle.italic, color: Colors.grey) : null,
                          ),
                        ),
                  trailing: last == null && unread == 0
                      ? null
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (last != null)
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(_formatTime(last.timestampMs), style: Theme.of(context).textTheme.bodySmall),
                              ),
                            if (unread > 0) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ],
                        ),
                  onTap: () {
                    ModHaptics.selection(ref);
                    final threadMsgs = ref.read(chatProvider)[peer.id] ?? const <ChatMessage>[];
                    final unreadCount = ref.read(persistenceProvider).getChatUnreadCounts()[peer.id] ?? 0;
                    String? firstUnreadId;
                    int firstUnreadIdx = -1;
                    if (unreadCount > 0 && threadMsgs.isNotEmpty) {
                      var remaining = unreadCount;
                      for (var i = threadMsgs.length - 1; i >= 0 && remaining > 0; i--) {
                        if (!threadMsgs[i].isMe) {
                          firstUnreadId = threadMsgs[i].id;
                          firstUnreadIdx = i;
                          remaining--;
                        }
                      }
                    }
                    unawaited(ref.notifier(chatProvider).markThreadRead(peer.id));
                    setState(() {
                      _activePeerId = peer.id;
                      _activePeerAlias = peer.alias;
                      _firstUnreadMsgId = firstUnreadId;
                      _unreadDividerCount = firstUnreadId != null ? unreadCount : 0;
                      _newIncomingWhileScrolledUp = 0;
                      _showJumpToLatest = false;
                      _lastTrackedPeerId = peer.id;
                      _lastTrackedMsgCount = threadMsgs.length;
                      _lastTrackedLastMsgId = threadMsgs.isNotEmpty ? threadMsgs.last.id : null;
                    });
                    if (firstUnreadId != null && firstUnreadIdx >= 0) {
                      _scrollToUnreadDivider(firstUnreadIdx);
                    } else {
                      _scrollToBottom(animated: false);
                    }
                  },
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildConversationView(BuildContext context, _ChatPeer peer, List<ChatMessage> messages, {bool showBackButton = true}) {
    final isOnline = peer.onlineDevice != null;
    final isAlwaysTrusted = ref.read(persistenceProvider).isPeerAlwaysTrusted(peer.id);
    final colors = Theme.of(context).colorScheme;
    final lastMsg = messages.isNotEmpty ? messages.last : null;
    if (_lastTrackedPeerId != peer.id) {
      _lastTrackedPeerId = peer.id;
      _lastTrackedMsgCount = messages.length;
      _lastTrackedLastMsgId = lastMsg?.id;
    } else if (lastMsg != null && messages.length > _lastTrackedMsgCount && lastMsg.id != _lastTrackedLastMsgId) {
      final delta = messages.length - _lastTrackedMsgCount;
      _lastTrackedMsgCount = messages.length;
      _lastTrackedLastMsgId = lastMsg.id;
      if (lastMsg.isMe) {
        _scrollToBottom(animated: true);
      } else if (!_showJumpToLatest) {
        _scrollToBottom(animated: true);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _newIncomingWhileScrolledUp += delta);
          }
        });
      }
    } else if (messages.length != _lastTrackedMsgCount) {
      _lastTrackedMsgCount = messages.length;
      _lastTrackedLastMsgId = lastMsg?.id;
    }
    final query = _searchQuery.trim().toLowerCase();
    final filteredMessages = messages.where((m) {
      if (_messageFilter == 'files' && (m.attachmentName == null || _isVoiceAttachment(m.attachmentName))) {
        return false;
      }
      if (_messageFilter == 'voice' && !_isVoiceAttachment(m.attachmentName)) {
        return false;
      }
      if (_messageFilter == 'links') {
        final lower = m.text.toLowerCase();
        if (!lower.contains('http://') && !lower.contains('https://') && !lower.contains('www.')) {
          return false;
        }
      }
      if (query.isNotEmpty) {
        final textMatch = m.text.toLowerCase().contains(query);
        final fileMatch = (m.attachmentName ?? '').toLowerCase().contains(query);
        if (!textMatch && !fileMatch) {
          return false;
        }
      }
      return true;
    }).toList();

    return DropTarget(
      onDragEntered: (_) {
        if (mounted) setState(() => _dragHovering = true);
      },
      onDragExited: (_) {
        if (mounted) setState(() => _dragHovering = false);
      },
      onDragDone: (event) async => _handleDroppedFiles(peer, event),
      child: Stack(
        children: [
          Builder(
            builder: (_) {
              final activeIp = peer.onlineDevice?.ip;
              if (activeIp != null && activeIp.isNotEmpty) {
                unawaited(ref.notifier(avatarProvider).fetchAndCachePeerAvatar(peerId: peer.id, peerIp: activeIp));
              }
              return const SizedBox.shrink();
            },
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Card(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (showBackButton)
                            IconButton(
                              icon: const BackButtonIcon(),
                              onPressed: () {
                                setState(() {
                                  _activePeerId = null;
                                  _activePeerAlias = null;
                                  _firstUnreadMsgId = null;
                                  _unreadDividerCount = 0;
                                  _newIncomingWhileScrolledUp = 0;
                                  _showJumpToLatest = false;
                                  _lastTrackedPeerId = null;
                                  _lastTrackedMsgCount = 0;
                                  _lastTrackedLastMsgId = null;
                                  _searchActive = false;
                                  _searchQuery = '';
                                  _searchController.clear();
                                  _messageFilter = 'all';
                                });
                              },
                            )
                          else
                            const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () async {
                                await ChatPeerInfoSheet.open(
                                  context,
                                  peerId: peer.id,
                                  peerAlias: peer.alias,
                                  onlineDevice: peer.onlineDevice,
                                  messages: messages,
                                  persistence: ref.read(persistenceProvider),
                                  onToggleTrust: () => unawaited(_toggleAlwaysTrust(peer)),
                                  onOpenAttachment: (msg) async {
                                    final ls.FileType type;
                                    if (_isImageAttachment(msg.attachmentName)) {
                                      type = ls.FileType.image;
                                    } else if (_isVideoAttachment(msg.attachmentName)) {
                                      type = ls.FileType.video;
                                    } else {
                                      type = ls.FileType.other;
                                    }
                                    await _openChatAttachment(context, msg, fileType: type);
                                  },
                                  onExportTxt: () async {
                                    final savedPath = await ChatExportHelper.saveMessagesToFile(
                                      peerAlias: peer.alias,
                                      messages: messages,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(ModStrings.chatExported(savedPath))),
                                      );
                                    }
                                  },
                                  onExportHtml: () async {
                                    final savedPath = await ChatHtmlExportHelper.exportToHtml(
                                      peerAlias: peer.alias,
                                      messages: messages,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(ModStrings.chatHtmlExported(savedPath))),
                                      );
                                    }
                                  },
                                  onClearChat: () => _confirmClearChat(peer),
                                );
                                if (mounted) setState(() {});
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                child: Row(
                                  children: [
                                    VesecAvatar(
                                      peerId: peer.id,
                                      alias: peer.alias,
                                      radius: 17,
                                      fontSize: 12,
                                      showOnlineDot: true,
                                      isOnline: isOnline,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Tooltip(
                                            message: peer.alias,
                                            child: Text(
                                              peer.alias,
                                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                isOnline ? ModStrings.onlineLabel : ModStrings.offlineLabel,
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: isOnline ? Colors.green : Colors.grey),
                                              ),
                                              if (ref.notifier(chatProvider).pendingCountForPeer(peer.id) > 0) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: Colors.amber.withValues(alpha: 0.2),
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
                                                  ),
                                                  child: Text(
                                                    ModStrings.pendingOutboxCount(ref.notifier(chatProvider).pendingCountForPeer(peer.id)),
                                                    style: const TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.w700),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: ModStrings.chatSearchTooltip,
                            icon: Icon(_searchActive ? Icons.search_off : Icons.search),
                            onPressed: () {
                              setState(() {
                                _searchActive = !_searchActive;
                                if (!_searchActive) {
                                  _searchQuery = '';
                                  _searchController.clear();
                                }
                              });
                            },
                          ),
                          PopupMenuButton<String>(
                            tooltip: ModStrings.moreActions,
                            icon: Badge(
                              isLabelVisible: _messageFilter != 'all',
                              smallSize: 8,
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              child: const Icon(Icons.more_vert),
                            ),
                            onSelected: (action) async {
                              switch (action) {
                                case 'shared_media':
                                  if (context.mounted) {
                                    await ChatSharedMediaDialog.open(
                                      context,
                                      peerAlias: peer.alias,
                                      messages: messages,
                                    );
                                  }
                                case 'filter':
                                  await _showMessageFilterSheet();
                                case 'theme':
                                  await ChatThemeSheet.open(context, ref.read(persistenceProvider));
                                case 'trust':
                                  await _toggleAlwaysTrust(peer);
                                case 'pin':
                                  await _toggleMiniChat();
                                case 'stats':
                                  if (context.mounted) {
                                    await showDialog<void>(
                                      context: context,
                                      builder: (_) => AnimatedChatStatsCard(messages: messages, topPeer: peer.alias),
                                    );
                                  }
                                case 'export_txt':
                                  if (!context.mounted) break;
                                  final selectedExt = await showDialog<String>(
                                    context: context,
                                    builder: (dlgCtx) => SimpleDialog(
                                      title: const Text('تصدير المحادثة'),
                                      children: [
                                        SimpleDialogOption(
                                          onPressed: () => Navigator.of(dlgCtx).pop('.md'),
                                          child: const ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            leading: Icon(Icons.description_outlined),
                                            title: Text('Markdown (.md)'),
                                            subtitle: Text('يحفظ الأكواد والمعادلات والجداول'),
                                          ),
                                        ),
                                        SimpleDialogOption(
                                          onPressed: () => Navigator.of(dlgCtx).pop('.txt'),
                                          child: const ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            leading: Icon(Icons.text_snippet_outlined),
                                            title: Text('Plain Text (.txt)'),
                                            subtitle: Text('نص عادي قابل للفتح بأي محرر'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (selectedExt == null) break;
                                  final persistence = ref.read(persistenceProvider);
                                  final savedPath = await ChatExportHelper.saveMessagesToFile(
                                    peerAlias: peer.alias,
                                    messages: messages,
                                    extension: selectedExt,
                                    baseDownloadPath: persistence.getDestination(),
                                    autoSort: persistence.isSortFilesByType(),
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(ModStrings.chatExported(savedPath)),
                                        action: SnackBarAction(
                                          label: 'فتح الملف',
                                          onPressed: () => unawaited(openFile(context, ls.FileType.other, savedPath)),
                                        ),
                                      ),
                                    );
                                  }
                                case 'export_html':
                                  final savedPath = await ChatHtmlExportHelper.exportToHtml(
                                    peerAlias: peer.alias,
                                    messages: messages,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(ModStrings.chatHtmlExported(savedPath))),
                                    );
                                  }
                                case 'clear_media':
                                  await _confirmClearAllChatMedia();
                                case 'toggle_confirm_delete':
                                  final p = ref.read(persistenceProvider);
                                  await p.setConfirmBeforePermanentDelete(!p.getConfirmBeforePermanentDelete());
                                  if (mounted) setState(() {});
                                case 'clear':
                                  await _confirmClearChat(peer);
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'shared_media',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(Icons.perm_media_outlined),
                                  title: Text('الوسائط والملفات المشتركة'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'filter',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.filter_list,
                                    color: _messageFilter != 'all' ? Theme.of(context).colorScheme.primary : null,
                                  ),
                                  title: Text(ModStrings.chatFilterMenuLabel(_activeFilterLabel())),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'theme',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.palette_outlined),
                                  title: Text(ModStrings.chatThemeTitle),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'trust',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    isAlwaysTrusted ? Icons.verified_user : Icons.shield_outlined,
                                    color: isAlwaysTrusted ? const Color(0xFF00E5FF) : null,
                                  ),
                                  title: Text(ModStrings.alwaysTrustDevice),
                                ),
                              ),
                              if (Platform.isWindows)
                                PopupMenuItem(
                                  value: 'pin',
                                  child: ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(_alwaysOnTop ? Icons.push_pin : Icons.push_pin_outlined),
                                    title: Text(ModStrings.miniChatToggle),
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'stats',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.bar_chart_outlined),
                                  title: Text(ModStrings.chatStatsTitle),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'export_txt',
                                enabled: messages.isNotEmpty,
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.save_alt),
                                  title: const Text('تصدير المحادثة'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'export_html',
                                enabled: messages.isNotEmpty,
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.html),
                                  title: Text(ModStrings.exportChatHtml),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'toggle_confirm_delete',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    ref.read(persistenceProvider).getConfirmBeforePermanentDelete() ? Icons.check_box : Icons.check_box_outline_blank,
                                    color: ref.read(persistenceProvider).getConfirmBeforePermanentDelete()
                                        ? Theme.of(context).colorScheme.primary
                                        : null,
                                  ),
                                  title: Text(ModStrings.askBeforePermanentDelete),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'clear_media',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.cleaning_services_outlined, color: Colors.orangeAccent),
                                  title: Text(
                                    ModStrings.clearAllChatMediaMenu,
                                    style: const TextStyle(color: Colors.orangeAccent),
                                  ),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'clear',
                                enabled: messages.isNotEmpty,
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                  title: Text(ModStrings.clearChat, style: const TextStyle(color: Colors.redAccent)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_searchActive)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                          child: TextField(
                            controller: _searchController,
                            autofocus: true,
                            onChanged: (v) => setState(() => _searchQuery = v),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: ModStrings.chatSearchHint,
                              prefixIcon: const Icon(Icons.search, size: 18),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () => setState(() {
                                        _searchQuery = '';
                                        _searchController.clear();
                                      }),
                                    )
                                  : null,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Builder(
                builder: (context) {
                  _ensurePinnedLoaded(peer.id);
                  final pinnedIds = _pinnedIdsByPeer[peer.id] ?? const <String>[];
                  final pinnedMsgs = [
                    for (final id in pinnedIds) ...messages.where((m) => m.id == id && !m.isDeleted),
                  ];
                  if (pinnedMsgs.isEmpty) return const SizedBox.shrink();
                  final idx = _pinnedBannerIndex % pinnedMsgs.length;
                  final currentPinned = pinnedMsgs[idx];
                  final previewText = currentPinned.text.isNotEmpty
                      ? currentPinned.text
                            .replaceAll(RegExp(r'```[a-zA-Z0-9_+#.-]*'), '')
                            .replaceAll(RegExp(r'\$\$|\$|`|\*\*|\*|_'), '')
                            .replaceAll(RegExp(r'\s+'), ' ')
                            .trim()
                      : (currentPinned.attachmentName ?? 'رسالة مثبتة');
                  return Material(
                    color: colors.primary.withValues(alpha: 0.08),
                    child: InkWell(
                      onTap: () {
                        final targetId = currentPinned.id;
                        _scrollToMessageById(targetId, filteredMessages);
                        if (pinnedMsgs.length > 1) {
                          setState(() => _pinnedBannerIndex = (idx + 1) % pinnedMsgs.length);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: colors.primary.withValues(alpha: 0.25)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.push_pin_rounded, size: 16, color: colors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    pinnedMsgs.length > 1 ? 'رسالة مثبتة (${idx + 1}/${pinnedMsgs.length})' : 'رسالة مثبتة',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: colors.primary),
                                  ),
                                  Text(
                                    previewText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 16,
                              tooltip: 'إلغاء التثبيت',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => unawaited(_togglePinMessage(peer.id, currentPinned.id)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: vesecChatAppearanceVersion,
                  builder: (context, _, _) {
                    final persistence = ref.read(persistenceProvider);
                    final bubbleStyle = persistence.getChatBubbleStyle();
                    final isCompact = persistence.getChatDensity() == 'compact';

                    final bubbleMarginV = isCompact ? 2.0 : 5.0;
                    final bubblePadH = isCompact ? 9.0 : 13.0;
                    final bubblePadV = isCompact ? 5.0 : 9.0;
                    final listPadV = isCompact ? 4.0 : 10.0;

                    final listWidget = filteredMessages.isEmpty
                        ? Center(
                            child: Text(
                              ModStrings.chatNoMatches,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: EdgeInsets.symmetric(horizontal: 14, vertical: listPadV),
                            itemCount: filteredMessages.length,
                            itemBuilder: (context, index) {
                              final msg = filteredMessages[index];
                              final parsedUri = Uri.tryParse(msg.text.trim());
                              final isUrl =
                                  parsedUri != null && (parsedUri.scheme == 'http' || parsedUri.scheme == 'https') && parsedUri.host.isNotEmpty;
                              final attachmentMetaStyle = Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: Colors.grey);
                              final deletedTimeStyle = attachmentMetaStyle?.copyWith(fontSize: 10);
                              final showInlineImage = _isImageAttachment(msg.attachmentName) && _isAttachmentExistsCached(msg.attachmentPath);
                              final attachmentLabel = msg.attachmentSize != null
                                  ? '${msg.attachmentName} (${msg.attachmentSize!.asReadableFileSize})'
                                  : (msg.attachmentName ?? '');
                              Future<void> openOther() => _openChatAttachment(context, msg, fileType: ls.FileType.other);
                              Future<void> openImage() => _openChatAttachment(context, msg, fileType: ls.FileType.image);

                              final bubbleRadius = chatBubbleBorderRadius(bubbleStyle, isMe: msg.isMe);
                              final bubbleDecoration = chatBubbleDecoration(context, persistence, isMe: msg.isMe);

                              final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
                              final msgWidget = Dismissible(
                                key: ValueKey('swipe-msg-${msg.id}'),
                                direction: DismissDirection.horizontal,
                                dismissThresholds: const {
                                  DismissDirection.startToEnd: 0.18,
                                  DismissDirection.endToStart: 0.18,
                                },
                                background: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(start: 16),
                                    child: Icon(Icons.reply_rounded, color: colors.primary),
                                  ),
                                ),
                                secondaryBackground: Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(end: 16),
                                    child: Icon(Icons.reply_rounded, color: colors.primary),
                                  ),
                                ),
                                confirmDismiss: (_) async {
                                  if (mounted) {
                                    setState(() => _replyingTo = msg);
                                  }
                                  return false;
                                },
                                child: Align(
                                  key: _keyForMessage(msg.id),
                                  alignment: msg.isMe ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (!msg.isMe) ...[
                                        Padding(
                                          padding: const EdgeInsetsDirectional.only(end: 6, bottom: 6),
                                          child: VesecAvatar(
                                            peerId: msg.peerId,
                                            alias: msg.peerAlias,
                                            radius: 13,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ],
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: MediaQuery.sizeOf(context).width >= 600
                                              ? math.min(MediaQuery.sizeOf(context).width * 0.68, 560)
                                              : MediaQuery.sizeOf(context).width * 0.78,
                                        ),
                                        child: GestureDetector(
                                          onDoubleTap: msg.isDeleted
                                              ? null
                                              : () async {
                                                  await ref.notifier(chatProvider).toggleReaction(peer.id, msg.id, '❤️');
                                                },
                                          onSecondaryTapUp: (isDesktop && !msg.isDeleted)
                                              ? (details) => unawaited(_showDesktopMessageContextMenu(peer, msg, details.globalPosition))
                                              : null,
                                          onLongPress: (!isDesktop && !msg.isDeleted) ? () async => _showReactionPicker(peer, msg) : null,
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 220),
                                            margin: EdgeInsets.symmetric(vertical: bubbleMarginV),
                                            decoration: _highlightedMsgId == msg.id
                                                ? bubbleDecoration.copyWith(
                                                    border: Border.all(
                                                      color: colors.primary,
                                                      width: 1.8,
                                                    ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: colors.primary.withValues(alpha: 0.28),
                                                        blurRadius: 10,
                                                      ),
                                                    ],
                                                  )
                                                : bubbleDecoration,
                                            clipBehavior: Clip.antiAlias,
                                            child: Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                borderRadius: bubbleRadius,
                                                onTap: msg.isDeleted
                                                    ? null
                                                    : () async {
                                                        if (isUrl) {
                                                          await UrlPreviewDialog.confirmAndOpen(context, msg.text.trim());
                                                        } else if (msg.text.isNotEmpty) {
                                                          await Clipboard.setData(ClipboardData(text: msg.text));
                                                          ModHaptics.selection(ref);
                                                          if (context.mounted) {
                                                            ScaffoldMessenger.of(context).showSnackBar(
                                                              SnackBar(content: Text(ModStrings.messageCopied), duration: const Duration(seconds: 1)),
                                                            );
                                                          }
                                                        }
                                                      },
                                                child: Padding(
                                                  padding: EdgeInsets.symmetric(horizontal: bubblePadH, vertical: bubblePadV),
                                                  child: msg.isDeleted
                                                      ? Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            const Icon(Icons.block, size: 15, color: Colors.grey),
                                                            const SizedBox(width: 6),
                                                            Flexible(
                                                              child: Text(
                                                                ModStrings.messageDeletedPlaceholder,
                                                                style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 13),
                                                              ),
                                                            ),
                                                            const SizedBox(width: 8),
                                                            Directionality(
                                                              textDirection: TextDirection.ltr,
                                                              child: Text(
                                                                _formatTime(msg.timestampMs),
                                                                style: deletedTimeStyle,
                                                              ),
                                                            ),
                                                          ],
                                                        )
                                                      : Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            if (!msg.isMe)
                                                              Padding(
                                                                padding: const EdgeInsets.only(bottom: 2),
                                                                child: Text(
                                                                  msg.peerAlias,
                                                                  maxLines: 1,
                                                                  overflow: TextOverflow.ellipsis,
                                                                  style: TextStyle(
                                                                    fontSize: 11,
                                                                    fontWeight: FontWeight.w700,
                                                                    color: peerAvatarColor(msg.peerId),
                                                                  ),
                                                                ),
                                                              ),
                                                            if (msg.replyToText != null && msg.replyToText!.isNotEmpty)
                                                              InkWell(
                                                                borderRadius: BorderRadius.circular(8),
                                                                onTap: msg.replyToId == null
                                                                    ? null
                                                                    : () => _scrollToMessageById(msg.replyToId!, filteredMessages),
                                                                child: Container(
                                                                  margin: const EdgeInsets.only(bottom: 6),
                                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                                                  decoration: BoxDecoration(
                                                                    color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.4),
                                                                    borderRadius: BorderRadius.circular(8),
                                                                    border: BorderDirectional(
                                                                      start: BorderSide(color: colors.primary, width: 3),
                                                                    ),
                                                                  ),
                                                                  child: Directionality(
                                                                    textDirection: detectLineDirection(msg.replyToText!),
                                                                    child: Text(
                                                                      msg.replyToText!,
                                                                      maxLines: 2,
                                                                      overflow: TextOverflow.ellipsis,
                                                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            if (msg.attachmentName != null)
                                                              _isVoiceAttachment(msg.attachmentName)
                                                                  ? Padding(
                                                                      padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                                                                      child: persistence.getOpenAudioInApp()
                                                                          ? WaveformAudioBubble(
                                                                              label: msg.attachmentName!,
                                                                              filePath: msg.attachmentPath,
                                                                              streamUrl: msg.mediaStreamUrl,
                                                                              onPlay: msg.attachmentPath == null ? null : openOther,
                                                                              onSave: (msg.attachmentPath == null && msg.mediaStreamUrl != null)
                                                                                  ? () => unawaited(_downloadRemoteMedia(msg))
                                                                                  : null,
                                                                              isSaving: _downloadingMediaIds.contains(msg.id),
                                                                            )
                                                                          : InkWell(
                                                                              borderRadius: BorderRadius.circular(10),
                                                                              onTap: () => unawaited(
                                                                                _openChatAttachment(
                                                                                  context,
                                                                                  msg,
                                                                                  forceExternal: true,
                                                                                ),
                                                                              ),
                                                                              child: Row(
                                                                                mainAxisSize: MainAxisSize.min,
                                                                                children: [
                                                                                  Icon(Icons.audiotrack_rounded, size: 20, color: colors.primary),
                                                                                  const SizedBox(width: 6),
                                                                                  Flexible(
                                                                                    child: Text(
                                                                                      msg.attachmentName!,
                                                                                      maxLines: 1,
                                                                                      overflow: TextOverflow.ellipsis,
                                                                                    ),
                                                                                  ),
                                                                                  const SizedBox(width: 6),
                                                                                  const Icon(Icons.open_in_new, size: 15),
                                                                                ],
                                                                              ),
                                                                            ),
                                                                    )
                                                                  : (msg.attachmentPath == null &&
                                                                        msg.mediaStreamUrl != null &&
                                                                        ChatMediaStreamServer.isImageName(msg.attachmentName))
                                                                  ? Padding(
                                                                      padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                                                                      child: Column(
                                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                                        mainAxisSize: MainAxisSize.min,
                                                                        children: [
                                                                          InkWell(
                                                                            borderRadius: BorderRadius.circular(10),
                                                                            onTap: () => unawaited(_openRemoteImageViewer(msg)),
                                                                            child: ClipRRect(
                                                                              borderRadius: BorderRadius.circular(10),
                                                                              child: ConstrainedBox(
                                                                                constraints: const BoxConstraints(maxHeight: 220, maxWidth: 260),
                                                                                child:
                                                                                    msg.mediaThumbnailBase64 != null &&
                                                                                        msg.mediaThumbnailBase64!.isNotEmpty
                                                                                    ? Image.memory(
                                                                                        base64Decode(msg.mediaThumbnailBase64!),
                                                                                        fit: BoxFit.cover,
                                                                                        errorBuilder: (_, _, _) => Container(
                                                                                          width: 180,
                                                                                          height: 120,
                                                                                          color: Colors.black26,
                                                                                          alignment: Alignment.center,
                                                                                          child: const Icon(Icons.image_outlined, size: 32),
                                                                                        ),
                                                                                      )
                                                                                    : Container(
                                                                                        width: 200,
                                                                                        height: 110,
                                                                                        color: Colors.black26,
                                                                                        alignment: Alignment.center,
                                                                                        child: const Icon(Icons.image_outlined, size: 34),
                                                                                      ),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                          const SizedBox(height: 6),
                                                                          Row(
                                                                            mainAxisSize: MainAxisSize.min,
                                                                            children: [
                                                                              Flexible(
                                                                                child: Directionality(
                                                                                  textDirection: TextDirection.ltr,
                                                                                  child: Text(
                                                                                    attachmentLabel,
                                                                                    maxLines: 1,
                                                                                    overflow: TextOverflow.ellipsis,
                                                                                    style: attachmentMetaStyle,
                                                                                  ),
                                                                                ),
                                                                              ),
                                                                              const SizedBox(width: 8),
                                                                              TextButton.icon(
                                                                                style: TextButton.styleFrom(
                                                                                  visualDensity: VisualDensity.compact,
                                                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                                                ),
                                                                                onPressed: _downloadingMediaIds.contains(msg.id)
                                                                                    ? null
                                                                                    : () => unawaited(_downloadRemoteMedia(msg)),
                                                                                icon: _downloadingMediaIds.contains(msg.id)
                                                                                    ? const SizedBox(
                                                                                        width: 12,
                                                                                        height: 12,
                                                                                        child: CircularProgressIndicator(strokeWidth: 2),
                                                                                      )
                                                                                    : const Icon(Icons.download_rounded, size: 15),
                                                                                label: Text(
                                                                                  _downloadingMediaIds.contains(msg.id)
                                                                                      ? ModStrings.chatDownloadingMedia
                                                                                      : ModStrings.chatDownloadMedia,
                                                                                  style: const TextStyle(fontSize: 12),
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    )
                                                                  : (msg.attachmentPath == null &&
                                                                        msg.mediaStreamUrl != null &&
                                                                        ChatMediaStreamServer.isVideoName(msg.attachmentName))
                                                                  ? Container(
                                                                      margin: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                                      decoration: BoxDecoration(
                                                                        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.45),
                                                                        borderRadius: BorderRadius.circular(10),
                                                                        border: Border.all(
                                                                          color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                                                                        ),
                                                                      ),
                                                                      child: Column(
                                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                                        mainAxisSize: MainAxisSize.min,
                                                                        children: [
                                                                          Row(
                                                                            mainAxisSize: MainAxisSize.min,
                                                                            children: [
                                                                              Icon(Icons.play_circle_fill, size: 28, color: colors.primary),
                                                                              const SizedBox(width: 8),
                                                                              Flexible(
                                                                                child: Column(
                                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                                  mainAxisSize: MainAxisSize.min,
                                                                                  children: [
                                                                                    Directionality(
                                                                                      textDirection: TextDirection.ltr,
                                                                                      child: Text(
                                                                                        msg.attachmentName!,
                                                                                        maxLines: 1,
                                                                                        overflow: TextOverflow.ellipsis,
                                                                                        style: const TextStyle(
                                                                                          fontWeight: FontWeight.w600,
                                                                                          fontSize: 13,
                                                                                        ),
                                                                                      ),
                                                                                    ),
                                                                                    if (msg.attachmentSize != null)
                                                                                      Directionality(
                                                                                        textDirection: TextDirection.ltr,
                                                                                        child: Text(
                                                                                          msg.attachmentSize!.asReadableFileSize,
                                                                                          maxLines: 1,
                                                                                          overflow: TextOverflow.ellipsis,
                                                                                          style: attachmentMetaStyle,
                                                                                        ),
                                                                                      ),
                                                                                  ],
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                          const SizedBox(height: 6),
                                                                          Wrap(
                                                                            spacing: 6,
                                                                            children: [
                                                                              FilledButton.tonalIcon(
                                                                                style: FilledButton.styleFrom(
                                                                                  visualDensity: VisualDensity.compact,
                                                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                                                ),
                                                                                onPressed: () => unawaited(_streamRemoteVideo(msg)),
                                                                                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                                                                label: Text(
                                                                                  ModStrings.chatStreamVideo,
                                                                                  style: const TextStyle(fontSize: 12),
                                                                                ),
                                                                              ),
                                                                              OutlinedButton.icon(
                                                                                style: OutlinedButton.styleFrom(
                                                                                  visualDensity: VisualDensity.compact,
                                                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                                                ),
                                                                                onPressed: _downloadingMediaIds.contains(msg.id)
                                                                                    ? null
                                                                                    : () => unawaited(_downloadRemoteMedia(msg)),
                                                                                icon: _downloadingMediaIds.contains(msg.id)
                                                                                    ? const SizedBox(
                                                                                        width: 12,
                                                                                        height: 12,
                                                                                        child: CircularProgressIndicator(strokeWidth: 2),
                                                                                      )
                                                                                    : const Icon(Icons.download_rounded, size: 15),
                                                                                label: Text(
                                                                                  _downloadingMediaIds.contains(msg.id)
                                                                                      ? ModStrings.chatDownloadingMedia
                                                                                      : ModStrings.chatDownloadMedia,
                                                                                  style: const TextStyle(fontSize: 12),
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    )
                                                                  : showInlineImage
                                                                  ? InkWell(
                                                                      borderRadius: BorderRadius.circular(10),
                                                                      onTap: openImage,
                                                                      child: Padding(
                                                                        padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                                                                        child: Column(
                                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                                          mainAxisSize: MainAxisSize.min,
                                                                          children: [
                                                                            ClipRRect(
                                                                              borderRadius: BorderRadius.circular(10),
                                                                              child: ConstrainedBox(
                                                                                constraints: const BoxConstraints(maxHeight: 220, maxWidth: 260),
                                                                                child: Image.file(
                                                                                  File(msg.attachmentPath!),
                                                                                  fit: BoxFit.cover,
                                                                                  cacheWidth: 520,
                                                                                  errorBuilder: (_, _, _) => Row(
                                                                                    mainAxisSize: MainAxisSize.min,
                                                                                    children: [
                                                                                      const Icon(Icons.broken_image_outlined, size: 16),
                                                                                      const SizedBox(width: 6),
                                                                                      Flexible(
                                                                                        child: Directionality(
                                                                                          textDirection: TextDirection.ltr,
                                                                                          child: Text(
                                                                                            msg.attachmentName!,
                                                                                            maxLines: 1,
                                                                                            overflow: TextOverflow.ellipsis,
                                                                                            style: const TextStyle(
                                                                                              fontWeight: FontWeight.w600,
                                                                                              fontSize: 13,
                                                                                            ),
                                                                                          ),
                                                                                        ),
                                                                                      ),
                                                                                    ],
                                                                                  ),
                                                                                ),
                                                                              ),
                                                                            ),
                                                                            const SizedBox(height: 4),
                                                                            Directionality(
                                                                              textDirection: TextDirection.ltr,
                                                                              child: Text(
                                                                                attachmentLabel,
                                                                                maxLines: 1,
                                                                                overflow: TextOverflow.ellipsis,
                                                                                style: attachmentMetaStyle,
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    )
                                                                  : (_isDocumentAttachment(msg.attachmentName) ||
                                                                        _isVideoAttachment(msg.attachmentName))
                                                                  ? InkWell(
                                                                      borderRadius: BorderRadius.circular(10),
                                                                      onTap: msg.attachmentPath == null
                                                                          ? null
                                                                          : () async {
                                                                              final isVideo = _isVideoAttachment(msg.attachmentName);
                                                                              final type = isVideo ? ls.FileType.video : ls.FileType.other;
                                                                              await _openChatAttachment(context, msg, fileType: type);
                                                                            },
                                                                      child: Container(
                                                                        margin: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                                                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                                        decoration: BoxDecoration(
                                                                          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.45),
                                                                          borderRadius: BorderRadius.circular(10),
                                                                          border: Border.all(
                                                                            color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                                                                          ),
                                                                        ),
                                                                        child: Row(
                                                                          mainAxisSize: MainAxisSize.min,
                                                                          children: [
                                                                            Icon(
                                                                              _isVideoAttachment(msg.attachmentName)
                                                                                  ? Icons.play_circle_outline
                                                                                  : _documentIcon(msg.attachmentName!),
                                                                              size: 24,
                                                                              color: colors.primary,
                                                                            ),
                                                                            const SizedBox(width: 8),
                                                                            Flexible(
                                                                              child: Column(
                                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                                mainAxisSize: MainAxisSize.min,
                                                                                children: [
                                                                                  Directionality(
                                                                                    textDirection: TextDirection.ltr,
                                                                                    child: Text(
                                                                                      msg.attachmentName!,
                                                                                      maxLines: 1,
                                                                                      overflow: TextOverflow.ellipsis,
                                                                                      style: const TextStyle(
                                                                                        fontWeight: FontWeight.w600,
                                                                                        fontSize: 13,
                                                                                      ),
                                                                                    ),
                                                                                  ),
                                                                                  if (msg.attachmentSize != null)
                                                                                    Directionality(
                                                                                      textDirection: TextDirection.ltr,
                                                                                      child: Text(
                                                                                        msg.attachmentSize!.asReadableFileSize,
                                                                                        maxLines: 1,
                                                                                        overflow: TextOverflow.ellipsis,
                                                                                        style: attachmentMetaStyle,
                                                                                      ),
                                                                                    ),
                                                                                ],
                                                                              ),
                                                                            ),
                                                                            if (msg.attachmentPath != null) ...[
                                                                              const SizedBox(width: 6),
                                                                              const Icon(Icons.open_in_new, size: 16),
                                                                            ],
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    )
                                                                  : InkWell(
                                                                      onTap: msg.attachmentPath == null ? null : openOther,
                                                                      child: Padding(
                                                                        padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                                                                        child: Row(
                                                                          mainAxisSize: MainAxisSize.min,
                                                                          children: [
                                                                            const Icon(Icons.attach_file, size: 16),
                                                                            const SizedBox(width: 6),
                                                                            Flexible(
                                                                              child: Directionality(
                                                                                textDirection: TextDirection.ltr,
                                                                                child: Text(
                                                                                  attachmentLabel,
                                                                                  maxLines: 1,
                                                                                  overflow: TextOverflow.ellipsis,
                                                                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                                                                ),
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    ),
                                                            if (msg.text.isNotEmpty)
                                                              Directionality(
                                                                textDirection: isUrl ? TextDirection.ltr : detectLineDirection(msg.text),
                                                                child: msg.isSpoiler
                                                                    ? SpoilerBlurText(
                                                                        child: (!hasChatRichFormatting(msg.text) && _hasInlineUrl(msg.text))
                                                                            ? _LinkifiedChatText(
                                                                                text: msg.text,
                                                                                linkColor: colors.primary,
                                                                                openInApp: persistence.getOpenLinksInApp(),
                                                                              )
                                                                            : LightweightMarkdownText(msg.text),
                                                                      )
                                                                    : ((!hasChatRichFormatting(msg.text) && _hasInlineUrl(msg.text))
                                                                          ? _LinkifiedChatText(
                                                                              text: msg.text,
                                                                              linkColor: colors.primary,
                                                                              openInApp: persistence.getOpenLinksInApp(),
                                                                            )
                                                                          : LightweightMarkdownText(msg.text)),
                                                              ),
                                                            if (_translatingMsgIds.contains(msg.id))
                                                              Padding(
                                                                padding: const EdgeInsets.only(top: 5),
                                                                child: Text(
                                                                  ModStrings.translatingLabel,
                                                                  style: attachmentMetaStyle?.copyWith(fontStyle: FontStyle.italic),
                                                                ),
                                                              ),
                                                            if (_translationsByMsgId[msg.id] != null)
                                                              Container(
                                                                margin: const EdgeInsets.only(top: 6),
                                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                                                decoration: BoxDecoration(
                                                                  color: colors.surface.withValues(alpha: 0.45),
                                                                  borderRadius: BorderRadius.circular(8),
                                                                  border: BorderDirectional(
                                                                    start: BorderSide(color: colors.primary, width: 2.5),
                                                                  ),
                                                                ),
                                                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                  children: [
                                                                    Row(
                                                                      mainAxisSize: MainAxisSize.min,
                                                                      children: [
                                                                        Directionality(
                                                                          textDirection: TextDirection.ltr,
                                                                          child: Container(
                                                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                                            decoration: BoxDecoration(
                                                                              color: colors.primary.withValues(alpha: 0.14),
                                                                              borderRadius: BorderRadius.circular(6),
                                                                            ),
                                                                            child: Text(
                                                                              _translationsByMsgId[msg.id]!.languagePairLabel,
                                                                              style: TextStyle(
                                                                                color: colors.primary,
                                                                                fontSize: 9.5,
                                                                                fontWeight: FontWeight.w700,
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        const SizedBox(width: 6),
                                                                        PopupMenuButton<String>(
                                                                          tooltip: ModStrings.aiTranslateLangLabel,
                                                                          padding: EdgeInsets.zero,
                                                                          initialValue: _translationsByMsgId[msg.id]!.targetLang.isNotEmpty
                                                                              ? _translationsByMsgId[msg.id]!.targetLang
                                                                              : persistence.getTranslateTargetLang(),
                                                                          onSelected: (newLang) async {
                                                                            await persistence.setTranslateTargetLang(newLang);
                                                                            if (mounted) {
                                                                              unawaited(_translateChatMessage(msg, targetLangOverride: newLang));
                                                                            }
                                                                          },
                                                                          itemBuilder: (_) => TranslationService.supportedLanguages
                                                                              .map(
                                                                                (e) => PopupMenuItem<String>(
                                                                                  value: e.$1,
                                                                                  child: Text('${e.$2} (${e.$1.toUpperCase()})'),
                                                                                ),
                                                                              )
                                                                              .toList(),
                                                                          child: Icon(Icons.translate_rounded, size: 13, color: colors.primary),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                    const SizedBox(height: 4),
                                                                    Directionality(
                                                                      textDirection: detectLineDirection(_translationsByMsgId[msg.id]!.text),
                                                                      child: Text(
                                                                        _translationsByMsgId[msg.id]!.text,
                                                                        style: const TextStyle(fontSize: 13),
                                                                      ),
                                                                    ),
                                                                    Align(
                                                                      alignment: AlignmentDirectional.centerEnd,
                                                                      child: InkWell(
                                                                        onTap: () => setState(() => _translationsByMsgId.remove(msg.id)),
                                                                        child: Text(
                                                                          ModStrings.hideTranslation,
                                                                          style: TextStyle(
                                                                            color: colors.primary,
                                                                            fontSize: 10,
                                                                            fontWeight: FontWeight.w700,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                            if (msg.reactions.isNotEmpty)
                                                              EmojiReactionPills(
                                                                reactions: msg.reactions,
                                                                onTapEmoji: (emoji) async {
                                                                  await ref.notifier(chatProvider).toggleReaction(peer.id, msg.id, emoji);
                                                                },
                                                              ),
                                                            const SizedBox(height: 3),
                                                            Directionality(
                                                              textDirection: TextDirection.ltr,
                                                              child: Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: [
                                                                  if (msg.isEdited) ...[
                                                                    Text(
                                                                      ModStrings.editedLabel,
                                                                      style: attachmentMetaStyle?.copyWith(fontSize: 10, fontStyle: FontStyle.italic),
                                                                    ),
                                                                    const SizedBox(width: 4),
                                                                  ],
                                                                  Text(
                                                                    _formatTime(msg.timestampMs),
                                                                    style: attachmentMetaStyle?.copyWith(fontSize: 10),
                                                                  ),
                                                                  if (msg.isMe) ...[
                                                                    const SizedBox(width: 4),
                                                                    if (msg.deliveryStatus == 'failed') ...[
                                                                      const Icon(Icons.error_outline, size: 12, color: Colors.redAccent),
                                                                      const SizedBox(width: 2),
                                                                      Text(
                                                                        ModStrings.sendFailedBadge,
                                                                        style: const TextStyle(color: Colors.redAccent, fontSize: 10),
                                                                      ),
                                                                    ] else if (msg.deliveryStatus == 'queued' || msg.deliveryStatus == 'sending') ...[
                                                                      const Icon(Icons.schedule, size: 12, color: Colors.amber),
                                                                      const SizedBox(width: 2),
                                                                      Text(
                                                                        ModStrings.queuedBadge,
                                                                        style: const TextStyle(color: Colors.amber, fontSize: 10),
                                                                      ),
                                                                    ] else if (isOnline)
                                                                      MessageStatusTicks(isDelivered: true, isRead: true)
                                                                    else
                                                                      const OfflineQueueIndicator(),
                                                                  ],
                                                                ],
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );

                              if (msg.id == _firstUnreadMsgId && _unreadDividerCount > 0) {
                                final isDark = Theme.of(context).brightness == Brightness.dark;
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Padding(
                                      key: _unreadDividerKey,
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Divider(
                                              color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                                              thickness: 1,
                                            ),
                                          ),
                                          Container(
                                            margin: const EdgeInsets.symmetric(horizontal: 10),
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: isDark ? const Color(0xFF0F2027) : colors.primaryContainer,
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(
                                                color: const Color(0xFF00E5FF).withValues(alpha: 0.45),
                                              ),
                                            ),
                                            child: Text(
                                              ModStrings.unreadMessagesDivider(_unreadDividerCount),
                                              style: TextStyle(
                                                color: isDark ? const Color(0xFF00E5FF) : colors.onPrimaryContainer,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Divider(
                                              color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                                              thickness: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    msgWidget,
                                  ],
                                );
                              }
                              return msgWidget;
                            },
                          );

                    final bgWidget = buildChatBackgroundLayer(context, persistence, child: listWidget);

                    return Stack(
                      children: [
                        Positioned.fill(child: bgWidget),
                        if (_showJumpToLatest || _newIncomingWhileScrolledUp > 0)
                          PositionedDirectional(
                            end: 14,
                            bottom: 12,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                FloatingActionButton.small(
                                  heroTag: 'chat_jump_latest',
                                  tooltip: ModStrings.jumpToLatest,
                                  onPressed: _scrollToBottom,
                                  child: const Icon(Icons.keyboard_arrow_down),
                                ),
                                if (_newIncomingWhileScrolledUp > 0)
                                  PositionedDirectional(
                                    top: -6,
                                    end: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF00E5FF),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      constraints: const BoxConstraints(minWidth: 20),
                                      child: Text(
                                        _newIncomingWhileScrolledUp > 99 ? '99+' : '$_newIncomingWhileScrolledUp',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              if (_replyingTo != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: BorderDirectional(
                        start: BorderSide(color: colors.primary, width: 3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.reply, size: 16, color: colors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                ModStrings.chatReplyTo,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              Directionality(
                                textDirection: detectLineDirection(
                                  _replyingTo!.text.isNotEmpty ? _replyingTo!.text : (_replyingTo!.attachmentName ?? ''),
                                ),
                                child: Text(
                                  _replyingTo!.text.isNotEmpty ? _replyingTo!.text : (_replyingTo!.attachmentName ?? ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: ModStrings.chatReplyCancel,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            if (mounted) {
                              setState(() => _replyingTo = null);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              if (_clipboardSuggestion != null)
                ClipboardSuggestionChip(
                  preview: _clipboardSuggestion!,
                  onSend: () async {
                    final text = _clipboardSuggestion!;
                    setState(() => _clipboardSuggestion = null);
                    _composerController.text = text;
                    await _sendTextMessage(peer);
                  },
                  onDismiss: () => setState(() => _clipboardSuggestion = null),
                ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _composerController,
                builder: (_, value, _) {
                  if (value.text.trim().isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: const TypingIndicatorDots(),
                    ),
                  );
                },
              ),
              if (_isRecording)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.fiber_manual_record, color: Colors.redAccent, size: 14),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ModStrings.recordingVoiceNote,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _cancelVoiceNote,
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                          label: Text(ModStrings.cancelRecording, style: const TextStyle(color: Colors.redAccent)),
                        ),
                      ],
                    ),
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _composerController,
                    builder: (context, value, _) {
                      final hasText = value.text.trim().isNotEmpty;
                      final showSend = hasText && !_isRecording;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.35)),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  IconButton(
                                    tooltip: 'إدراج سريع (كود / معادلة / جدول)',
                                    icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () async {
                                      final sel = _composerController.selection;
                                      final fullText = _composerController.text;
                                      final selectedText = (sel.isValid && !sel.isCollapsed)
                                          ? fullText.substring(sel.start.clamp(0, fullText.length), sel.end.clamp(0, fullText.length))
                                          : '';
                                      final result = await ChatQuickInsertDialog.open(context, selectedText: selectedText);
                                      if (result != null && mounted) {
                                        _insertQuickSnippet(result);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    tooltip: ModStrings.attachFile,
                                    icon: const Icon(Icons.attach_file, size: 22),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () async => _openAttachmentSheet(peer),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _composerController,
                                      focusNode: _composerFocusNode,
                                      inputFormatters: [_tsvPasteFormatter],
                                      minLines: 1,
                                      maxLines: 6,
                                      keyboardType: TextInputType.multiline,
                                      textInputAction: TextInputAction.newline,
                                      textDirection: detectLineDirection(value.text),
                                      decoration: InputDecoration(
                                        hintText: ModStrings.typeMessageHint,
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: ModStrings.aiAssistantTitle,
                                    icon: Icon(Icons.auto_awesome, size: 20, color: colors.primary),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () async => AiAssistantDialog.open(context),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filled(
                            tooltip: showSend ? ModStrings.sendNow : (_isRecording ? ModStrings.stopRecording : ModStrings.recordVoiceNote),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(46, 46),
                              backgroundColor: _isRecording ? Colors.redAccent : colors.primary,
                            ),
                            icon: Icon(
                              showSend ? Icons.send : (_isRecording ? Icons.stop : Icons.mic),
                              color: Colors.black,
                            ),
                            onPressed: () async {
                              if (showSend) {
                                await _sendTextMessage(peer);
                              } else {
                                await _toggleVoiceNote(peer);
                              }
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          if (_dragHovering)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.primary, width: 2),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.cloud_upload_outlined, size: 46, color: colors.primary),
                        const SizedBox(height: 10),
                        Text(
                          ModStrings.dropFilesInChatHint,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.primary, fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final RegExp _inlineUrlRegex = RegExp(r'https?://[^\s<>]+', caseSensitive: false);

bool _hasInlineUrl(String text) => _inlineUrlRegex.hasMatch(text);

/// Renders chat text with clickable `http://` / `https://` links while keeping selection & copy working.
class _LinkifiedChatText extends StatefulWidget {
  final String text;
  final Color linkColor;
  final bool openInApp;

  const _LinkifiedChatText({
    required this.text,
    required this.linkColor,
    this.openInApp = true,
  });

  @override
  State<_LinkifiedChatText> createState() => _LinkifiedChatTextState();
}

class _LinkifiedChatTextState extends State<_LinkifiedChatText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    super.dispose();
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    try {
      var launched = false;
      if (widget.openInApp && (Platform.isAndroid || Platform.isIOS)) {
        launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      }
      if (!launched) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatOpenLinkFailed)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatOpenLinkFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final baseStyle = DefaultTextStyle.of(context).style;
    final colors = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];
    String? firstUrl;
    var cursor = 0;

    for (final match in _inlineUrlRegex.allMatches(widget.text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: widget.text.substring(cursor, match.start), style: baseStyle));
      }
      var urlText = match.group(0)!;
      var trailing = '';
      while (urlText.isNotEmpty && '.,;:!?)]}'.contains(urlText[urlText.length - 1])) {
        trailing = '${urlText[urlText.length - 1]}$trailing';
        urlText = urlText.substring(0, urlText.length - 1);
      }

      if (urlText.isNotEmpty) {
        firstUrl ??= urlText;
        final recognizer = TapGestureRecognizer()..onTap = () => unawaited(_openUrl(urlText));
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: urlText,
            style: baseStyle.copyWith(
              color: widget.linkColor,
              decoration: TextDecoration.underline,
            ),
            recognizer: recognizer,
          ),
        );
      }
      if (trailing.isNotEmpty) {
        spans.add(TextSpan(text: trailing, style: baseStyle));
      }
      cursor = match.end;
    }

    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor), style: baseStyle));
    }

    final textWidget = SelectableText.rich(TextSpan(children: spans));
    if (firstUrl == null) {
      return textWidget;
    }

    final previewUrl = firstUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        textWidget,
        const SizedBox(height: 6),
        AnyLinkPreview.builder(
          link: previewUrl,
          cache: const Duration(hours: 6),
          placeholderWidget: const SizedBox.shrink(),
          errorWidget: const SizedBox.shrink(),
          itemBuilder: (context, metadata, imageProvider) {
            final title = (metadata.title?.trim().isNotEmpty == true) ? metadata.title!.trim() : (Uri.tryParse(previewUrl)?.host ?? previewUrl);
            final desc = metadata.desc?.trim();
            final imageUrl = metadata.image?.trim();
            final hasValidImage = imageUrl != null && (imageUrl.startsWith('http://') || imageUrl.startsWith('https://'));

            return Material(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => unawaited(_openUrl(previewUrl)),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: hasValidImage
                              ? Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => ColoredBox(
                                    color: colors.primary.withValues(alpha: 0.14),
                                    child: Icon(Icons.link_rounded, size: 22, color: colors.primary),
                                  ),
                                )
                              : ColoredBox(
                                  color: colors.primary.withValues(alpha: 0.14),
                                  child: Icon(Icons.link_rounded, size: 22, color: colors.primary),
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: colors.onSurface, fontWeight: FontWeight.w600, fontSize: 12.5),
                            ),
                            if (desc != null && desc.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                desc,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11.5),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
