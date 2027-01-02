import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';
import 'package:localsend_app/util/chat_media_storage.dart';
import 'package:localsend_app/util/chat_media_stream_server.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/tinyasr_service.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Inline voice note bubble with Play/Pause toggle, interactive seek bar,
/// current/total duration, automatic reset on completion, optional remote stream caching,
/// explicit Save-to-Downloads action, single-active-player behavior, and
/// Hybrid Voice-to-Text (offline multi-language TinyASR WASM + optional Gemini BYOK AI).
class WaveformAudioBubble extends StatefulWidget {
  final String label;
  final String? filePath;
  final String? streamUrl;
  final VoidCallback? onPlay;
  final VoidCallback? onSave;
  final bool isSaving;

  const WaveformAudioBubble({
    required this.label,
    this.filePath,
    this.streamUrl,
    this.onPlay,
    this.onSave,
    this.isSaving = false,
    super.key,
  });

  @override
  State<WaveformAudioBubble> createState() => _WaveformAudioBubbleState();
}

class _WaveformAudioBubbleState extends State<WaveformAudioBubble> with Refena {
  static _WaveformAudioBubbleState? _activePlayer;

  static const _bars = [0.3, 0.7, 0.5, 0.95, 0.6, 0.4, 0.85, 1.0, 0.55, 0.35, 0.75, 0.45, 0.65, 0.3];
  static const _speeds = [1.0, 1.5, 2.0];

  Timer? _pollTimer;
  int _speedIndex = 0;
  bool _isPlaying = false;
  bool _isLoaded = false;
  bool _isCaching = false;
  String? _cachedPath;
  int _positionMs = 0;
  int _durationMs = 0;

  TinyAsrOfflineLang _selectedLang = TinyAsrOfflineLang.ar;
  bool _isTranscribing = false;
  bool _isAiBusy = false;
  String _busyLabel = '';
  double _transcribeProgress = 0.0;
  String? _transcriptText;
  String? _transcriptMode; // offline_ar | offline_en | offline_auto | ai_audio | ai_enhanced
  String? _translatedText;
  String? _transcribeError;
  bool _showFirstUseNote = false;
  AiRequestHandle? _activeAiHandle;

  String get _cacheId => widget.filePath ?? widget.streamUrl ?? widget.label;

  String _modeKeyFor(TinyAsrOfflineLang lang) => 'offline_${lang.code}';

  @override
  void initState() {
    super.initState();
    unawaited(_loadCachedTranscripts());
  }

  Future<void> _loadCachedTranscripts() async {
    final service = TinyAsrService.instance;
    final candidates = [
      'ai_audio',
      'ai_enhanced',
      _modeKeyFor(_selectedLang),
      'offline_ar',
      'offline_en',
      'offline_auto',
    ];
    for (final mode in candidates) {
      final cached = await service.getCachedTranscript(_cacheId, mode: mode);
      if (cached != null && cached.isNotEmpty) {
        final translated = await service.getCachedTranscript(_cacheId, mode: 'ai_translated');
        if (!mounted) return;
        setState(() {
          _transcriptText = cached;
          _transcriptMode = mode;
          _translatedText = translated;
        });
        return;
      }
    }
  }

  Future<void> _loadCachedForLang(TinyAsrOfflineLang lang) async {
    final mode = _modeKeyFor(lang);
    final cached = await TinyAsrService.instance.getCachedTranscript(_cacheId, mode: mode);
    if (!mounted) return;
    if (cached != null && cached.isNotEmpty) {
      setState(() {
        _transcriptText = cached;
        _transcriptMode = mode;
        _transcribeError = null;
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _activeAiHandle?.cancel();
    if (_isTranscribing) {
      unawaited(TinyAsrService.instance.cancelTranscription());
    }
    if (_activePlayer == this) {
      _activePlayer = null;
      unawaited(stopAudioFile());
    }
    super.dispose();
  }

  void _resetUi() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _isLoaded = false;
        _positionMs = 0;
      });
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 200), (_) async {
      if (!mounted || _activePlayer != this) {
        _pollTimer?.cancel();
        return;
      }
      final state = await getAudioPlaybackState();
      if (!mounted || _activePlayer != this) return;
      if (state.completed || (!state.playing && state.durationMs > 0 && state.positionMs >= state.durationMs)) {
        _activePlayer = null;
        unawaited(stopAudioFile());
        _resetUi();
        return;
      }
      setState(() {
        _isPlaying = state.playing;
        _positionMs = state.positionMs;
        if (state.durationMs > 0) {
          _durationMs = state.durationMs;
        }
      });
    });
  }

  Future<void> _togglePlayPause() async {
    if (!isAudioPlaybackSupported) {
      widget.onPlay?.call();
      return;
    }

    String? resolvedPath;
    final rawPath = widget.filePath ?? _cachedPath;
    if (rawPath != null) {
      resolvedPath = await ChatMediaStorage.resolveExistingPath(rawPath, fileName: widget.label);
    }

    // Streamed voice note not yet cached locally: fetch into private app cache (NEVER Downloads).
    if ((resolvedPath == null || !await File(resolvedPath).exists()) && widget.streamUrl != null && widget.streamUrl!.isNotEmpty) {
      if (_isCaching) return;
      setState(() => _isCaching = true);
      try {
        final cached = await ChatMediaStreamServer.downloadToCache(widget.streamUrl!, widget.label);
        if (!mounted) return;
        if (cached == null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.chatMediaUnavailable)));
          return;
        }
        _cachedPath = cached.path;
        resolvedPath = cached.path;
      } finally {
        if (mounted) setState(() => _isCaching = false);
      }
    }

    if (resolvedPath == null || !await File(resolvedPath).exists()) {
      widget.onPlay?.call();
      return;
    }

    if (_activePlayer == this && _isLoaded) {
      if (_isPlaying) {
        await pauseAudioFile();
        _pollTimer?.cancel();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        await resumeAudioFile();
        if (mounted) setState(() => _isPlaying = true);
        _startPolling();
      }
      return;
    }

    // Stop any previously active player before starting this one.
    if (_activePlayer != null && _activePlayer != this) {
      final previous = _activePlayer!;
      _activePlayer = null;
      await stopAudioFile();
      previous._resetUi();
    }

    try {
      final durationMs = await playAudioFile(resolvedPath);
      if (!mounted) {
        await stopAudioFile();
        return;
      }
      _activePlayer = this;
      setState(() {
        _isLoaded = true;
        _isPlaying = true;
        _positionMs = 0;
        if (durationMs > 0) {
          _durationMs = durationMs;
        }
      });
      _startPolling();
    } catch (_) {
      widget.onPlay?.call();
    }
  }

  Future<void> _seekToFraction(double fraction) async {
    final clamped = fraction.clamp(0.0, 1.0);
    if (_activePlayer == this && _isLoaded && _durationMs > 0) {
      final targetMs = (clamped * _durationMs).round();
      await seekAudioFile(targetMs);
      if (mounted) {
        setState(() => _positionMs = targetMs);
      }
    }
  }

  String _formatDuration(int ms) {
    final totalSeconds = (ms / 1000).floor().clamp(0, 35999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Future<String?> _resolveLocalAudioPath() async {
    String? resolvedPath;
    final rawPath = widget.filePath ?? _cachedPath;
    if (rawPath != null) {
      resolvedPath = await ChatMediaStorage.resolveExistingPath(rawPath, fileName: widget.label);
    }
    if ((resolvedPath == null || !await File(resolvedPath).exists()) && widget.streamUrl != null && widget.streamUrl!.isNotEmpty) {
      final cached = await ChatMediaStreamServer.downloadToCache(widget.streamUrl!, widget.label);
      if (cached != null) {
        _cachedPath = cached.path;
        resolvedPath = cached.path;
      }
    }
    if (resolvedPath != null && await File(resolvedPath).exists()) {
      return resolvedPath;
    }
    return null;
  }

  Future<bool> _ensureGeminiKeyConfigured() async {
    final persistence = ref.read(persistenceProvider);
    if (AiAssistantService.hasGeminiApiKey(persistence)) return true;
    if (!mounted) return false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('مفتاح Gemini API مطلوب'),
          content: const Text(
            'لاستخدام التفريغ الذكي أو تحسين النص أو الترجمة، أضف مفتاح Gemini API (BYOK) في الإعدادات أولاً.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.settings));
              },
              child: const Text('فتح الإعدادات'),
            ),
          ],
        ),
      ),
    );
    return false;
  }

  Future<bool> _confirmAiPrivacyIfNeeded() async {
    final service = TinyAsrService.instance;
    if (await service.hasSeenAiPrivacyNotice()) return true;
    if (!mounted) return false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تنبيه خصوصية التفريغ الذكي'),
          content: const Text(TinyAsrService.aiPrivacyNotice),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('موافق ومتابعة'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await service.markAiPrivacyNoticeSeen();
      return true;
    }
    return false;
  }

  Future<bool> _confirmAndDownloadModel(TinyAsrOfflineLang lang) async {
    final service = TinyAsrService.instance;
    if (await service.isModelReady(lang: lang)) return true;
    if (!mounted) return false;

    final sizeLabel = service.expectedSizeLabelFor(lang);
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        var downloading = false;
        var progress = 0.0;
        String? error;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: Text('تنزيل موديل «${lang.label}»'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('سيتم تنزيل حزمة «${lang.label}» لتعمل محلياً على جهازك بدون إنترنت. الحجم التقريبي: $sizeLabel.'),
                  const SizedBox(height: 8),
                  Text(
                    TinyAsrService.firstUseNote,
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  ),
                  if (downloading) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(value: progress > 0 ? progress : null),
                    const SizedBox(height: 6),
                    Text('${(progress * 100).round()}%'),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error, fontSize: 12)),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    if (downloading) service.cancelDownload();
                    Navigator.of(dialogCtx).pop(false);
                  },
                  child: const Text('إلغاء'),
                ),
                if (!downloading)
                  FilledButton(
                    onPressed: () async {
                      setDialogState(() {
                        downloading = true;
                        progress = 0.0;
                        error = null;
                      });
                      final ok = await service.downloadModel(
                        lang: lang,
                        onProgress: (p, _, _) {
                          if (!dialogCtx.mounted) return;
                          setDialogState(() => progress = p);
                        },
                      );
                      if (!dialogCtx.mounted) return;
                      if (ok) {
                        Navigator.of(dialogCtx).pop(true);
                      } else {
                        setDialogState(() {
                          downloading = false;
                          error = 'تعذر تنزيل الموديل. تحقق من الاتصال وحاول مرة أخرى.';
                        });
                      }
                    },
                    child: const Text('تنزيل وبدء'),
                  ),
              ],
            ),
          ),
        );
      },
    );
    return result == true;
  }

  Future<void> _startOfflineTranscription({bool force = false}) async {
    if (_isTranscribing || _isAiBusy) return;
    final service = TinyAsrService.instance;
    if (!service.isSupported) {
      if (mounted) {
        setState(() => _transcribeError = 'التفريغ الصوتي المحلي متاح حالياً على Android فقط.');
      }
      return;
    }

    final lang = _selectedLang;
    final mode = _modeKeyFor(lang);
    if (!force) {
      final cached = await service.getCachedTranscript(_cacheId, mode: mode);
      if (cached != null && cached.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          _transcriptText = cached;
          _transcriptMode = mode;
          _transcribeError = null;
        });
        return;
      }
    }

    final seenNote = await service.hasSeenFirstUseNote();
    final ready = await _confirmAndDownloadModel(lang);
    if (!ready || !mounted) return;

    setState(() {
      _isTranscribing = true;
      _busyLabel = 'تفريغ محلي (${lang.label})';
      _transcribeProgress = 0.0;
      _transcribeError = null;
      _showFirstUseNote = !seenNote;
    });
    if (!seenNote) {
      unawaited(service.markFirstUseNoteSeen());
    }

    try {
      final path = await _resolveLocalAudioPath();
      if (path == null) {
        throw StateError('تعذر الوصول إلى ملف الصوت.');
      }
      final text = await service.transcribeFile(
        audioPath: path,
        lang: lang,
        onProgress: (p, _) {
          if (!mounted) return;
          setState(() => _transcribeProgress = p);
        },
      );
      if (!mounted) return;
      final cleaned = text.trim();
      if (cleaned.isNotEmpty) {
        await service.saveCachedTranscript(_cacheId, cleaned, mode: mode);
      }
      setState(() {
        _transcriptText = cleaned.isEmpty ? 'لم يتم اكتشاف كلام واضح.' : cleaned;
        _transcriptMode = mode;
        _translatedText = null;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      if (msg.contains('CANCELLED')) {
        setState(() => _transcribeError = null);
      } else {
        setState(() => _transcribeError = 'تعذر تفريغ الصوت محلياً.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isTranscribing = false;
          _transcribeProgress = 0.0;
          _busyLabel = '';
        });
      }
    }
  }

  Future<void> _startAiAudioTranscription({bool force = false}) async {
    if (_isTranscribing || _isAiBusy) return;
    final service = TinyAsrService.instance;
    if (!force) {
      final cached = await service.getCachedTranscript(_cacheId, mode: 'ai_audio');
      if (cached != null && cached.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          _transcriptText = cached;
          _transcriptMode = 'ai_audio';
          _transcribeError = null;
        });
        return;
      }
    }

    if (!await _ensureGeminiKeyConfigured()) return;
    if (!await _confirmAiPrivacyIfNeeded()) return;
    if (!mounted) return;

    final handle = AiRequestHandle();
    _activeAiHandle = handle;
    setState(() {
      _isAiBusy = true;
      _busyLabel = 'تفريغ ذكي (Gemini)...';
      _transcribeProgress = 0.0;
      _transcribeError = null;
    });

    try {
      final path = await _resolveLocalAudioPath();
      if (path == null) {
        throw StateError('تعذر الوصول إلى ملف الصوت.');
      }
      final persistence = ref.read(persistenceProvider);
      final text = await AiAssistantService.transcribeAudioWithGemini(
        persistence: persistence,
        audioPath: path,
        handle: handle,
      );
      if (!mounted || handle.isCancelled) return;
      final cleaned = text.trim();
      if (cleaned.isNotEmpty) {
        await service.saveCachedTranscript(_cacheId, cleaned, mode: 'ai_audio');
      }
      setState(() {
        _transcriptText = cleaned.isEmpty ? 'لم يتم اكتشاف كلام واضح.' : cleaned;
        _transcriptMode = 'ai_audio';
        _translatedText = null;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      if (msg.contains('CANCELLED')) {
        setState(() => _transcribeError = null);
      } else if (msg.contains('MISSING_GEMINI_KEY')) {
        unawaited(_ensureGeminiKeyConfigured());
      } else {
        setState(() => _transcribeError = 'تعذر التفريغ الذكي عبر Gemini.');
      }
    } finally {
      if (identical(_activeAiHandle, handle)) _activeAiHandle = null;
      if (mounted) {
        setState(() {
          _isAiBusy = false;
          _busyLabel = '';
        });
      }
    }
  }

  Future<void> _enhanceWithAi() async {
    final source = _transcriptText?.trim() ?? '';
    if (source.isEmpty || _isAiBusy || _isTranscribing) return;
    final service = TinyAsrService.instance;
    final cached = await service.getCachedTranscript(_cacheId, mode: 'ai_enhanced');
    if (cached != null && cached.isNotEmpty) {
      if (!mounted) return;
      setState(() {
        _transcriptText = cached;
        _transcriptMode = 'ai_enhanced';
      });
      return;
    }
    if (!await _ensureGeminiKeyConfigured()) return;
    if (!mounted) return;

    final handle = AiRequestHandle();
    _activeAiHandle = handle;
    setState(() {
      _isAiBusy = true;
      _busyLabel = 'تحسين النص (AI)...';
      _transcribeError = null;
    });
    try {
      final improved = await AiAssistantService.cleanupTranscriptWithGemini(
        persistence: ref.read(persistenceProvider),
        text: source,
        handle: handle,
      );
      if (!mounted || handle.isCancelled) return;
      if (improved.isNotEmpty) {
        await service.saveCachedTranscript(_cacheId, improved, mode: 'ai_enhanced');
        setState(() {
          _transcriptText = improved;
          _transcriptMode = 'ai_enhanced';
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (!e.toString().contains('CANCELLED')) {
        setState(() => _transcribeError = 'تعذر تحسين النص عبر Gemini.');
      }
    } finally {
      if (identical(_activeAiHandle, handle)) _activeAiHandle = null;
      if (mounted) {
        setState(() {
          _isAiBusy = false;
          _busyLabel = '';
        });
      }
    }
  }

  Future<void> _translateToArabic() async {
    final source = _transcriptText?.trim() ?? '';
    if (source.isEmpty || _isAiBusy || _isTranscribing) return;
    final service = TinyAsrService.instance;
    final cached = await service.getCachedTranscript(_cacheId, mode: 'ai_translated');
    if (cached != null && cached.isNotEmpty) {
      if (!mounted) return;
      setState(() => _translatedText = cached);
      return;
    }
    if (!await _ensureGeminiKeyConfigured()) return;
    if (!mounted) return;

    final handle = AiRequestHandle();
    _activeAiHandle = handle;
    setState(() {
      _isAiBusy = true;
      _busyLabel = 'ترجمة للعربي...';
      _transcribeError = null;
    });
    try {
      final translated = await AiAssistantService.translateTranscriptToArabicWithGemini(
        persistence: ref.read(persistenceProvider),
        text: source,
        handle: handle,
      );
      if (!mounted || handle.isCancelled) return;
      if (translated.isNotEmpty) {
        await service.saveCachedTranscript(_cacheId, translated, mode: 'ai_translated');
        setState(() => _translatedText = translated);
      }
    } catch (e) {
      if (!mounted) return;
      if (!e.toString().contains('CANCELLED')) {
        setState(() => _transcribeError = 'تعذرت الترجمة عبر Gemini.');
      }
    } finally {
      if (identical(_activeAiHandle, handle)) _activeAiHandle = null;
      if (mounted) {
        setState(() {
          _isAiBusy = false;
          _busyLabel = '';
        });
      }
    }
  }

  Future<void> _cancelActiveWork() async {
    _activeAiHandle?.cancel();
    _activeAiHandle = null;
    if (_isTranscribing) {
      await TinyAsrService.instance.cancelTranscription();
    }
    if (mounted) {
      setState(() {
        _isTranscribing = false;
        _isAiBusy = false;
        _transcribeProgress = 0.0;
        _busyLabel = '';
      });
    }
  }

  String _modeBadgeLabel() {
    return switch (_transcriptMode) {
      'ai_audio' => 'AI (صوت)',
      'ai_enhanced' => 'AI (محسّن)',
      'offline_en' => 'محلي • EN',
      'offline_auto' => 'محلي • تلقائي',
      _ => 'محلي • عربي',
    };
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final speed = _speeds[_speedIndex];
    final speedLabel = speed == speed.roundToDouble() ? '${speed.toInt()}x' : '${speed}x';
    final progress = _durationMs > 0 ? (_positionMs / _durationMs).clamp(0.0, 1.0) : 0.0;
    final durationLabel = _durationMs > 0 ? '${_formatDuration(_positionMs)} / ${_formatDuration(_durationMs)}' : _formatDuration(_positionMs);
    final isBusy = _isTranscribing || _isAiBusy;
    final isOfflineTranscript = _transcriptMode != null && _transcriptMode!.startsWith('offline_');
    final showTranslateAction = _transcriptText != null && !TinyAsrService.isMostlyArabic(_transcriptText!);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: _isCaching
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 30),
              color: primary,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              tooltip: _isPlaying ? ModStrings.stopRecording : ModStrings.playVoiceNote,
              onPressed: _isCaching ? null : _togglePlayPause,
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTapDown: (d) => unawaited(_seekToFraction(d.localPosition.dx / 98.0)),
              onHorizontalDragUpdate: (d) => unawaited(_seekToFraction(d.localPosition.dx / 98.0)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(_bars.length, (i) {
                  final active = _durationMs > 0 && ((i + 0.5) / _bars.length) <= progress;
                  return Container(
                    width: 3,
                    height: 22 * _bars[i],
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      color: active ? primary : Colors.grey.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _speedIndex = (_speedIndex + 1) % _speeds.length),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(speedLabel, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ),
            if (widget.onSave != null) ...[
              const SizedBox(width: 2),
              IconButton(
                icon: widget.isSaving
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                tooltip: ModStrings.chatDownloadMedia,
                onPressed: widget.isSaving ? null : widget.onSave,
              ),
            ],
          ],
        ),
        if (_isLoaded || _durationMs > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 38, top: 2),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                durationLabel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.grey),
              ),
            ),
          ),
        if (isBusy)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  SizedBox(
                    width: 82,
                    child: LinearProgressIndicator(value: _isTranscribing && _transcribeProgress > 0 ? _transcribeProgress : null),
                  ),
                  Text(
                    _isTranscribing ? '${(_transcribeProgress * 100).round()}%' : _busyLabel,
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _cancelActiveWork,
                    child: const Text('إلغاء', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          )
        else if (_transcriptText == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: primary.withValues(alpha: 0.22)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<TinyAsrOfflineLang>(
                        value: _selectedLang,
                        isDense: true,
                        style: TextStyle(fontSize: 10.5, color: Theme.of(context).colorScheme.onSurface),
                        items: TinyAsrOfflineLang.values
                            .map((lang) => DropdownMenuItem(value: lang, child: Text(lang == TinyAsrOfflineLang.auto ? 'تلقائي' : lang.label)))
                            .toList(),
                        onChanged: (lang) {
                          if (lang == null) return;
                          setState(() => _selectedLang = lang);
                          unawaited(_loadCachedForLang(lang));
                        },
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => unawaited(_startOfflineTranscription()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.subtitles_outlined, size: 13.5, color: primary),
                          const SizedBox(width: 4),
                          Text(
                            'تحويل لنص',
                            style: TextStyle(fontSize: 11, color: primary, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => unawaited(_startAiAudioTranscription()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 13.5, color: primary),
                          const SizedBox(width: 4),
                          Text(
                            'تفريغ ذكي (AI)',
                            style: TextStyle(fontSize: 11, color: primary, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_showFirstUseNote && (_isTranscribing || _transcriptText != null))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                TinyAsrService.firstUseNote,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.grey),
              ),
            ),
          ),
        if (_transcribeError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                _transcribeError!,
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        if (_transcriptText != null && !isBusy)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            constraints: const BoxConstraints(maxWidth: 270),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: primary.withValues(alpha: 0.28)),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _modeBadgeLabel(),
                          style: TextStyle(fontSize: 9.5, color: primary, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  SelectableText(
                    _transcriptText!,
                    textAlign: TextAlign.start,
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                  if (_translatedText != null && _translatedText!.isNotEmpty) ...[
                    const Divider(height: 12),
                    Text('الترجمة العربية:', style: TextStyle(fontSize: 10, color: primary)),
                    const SizedBox(height: 2),
                    SelectableText(
                      _translatedText!,
                      textAlign: TextAlign.start,
                      style: const TextStyle(fontSize: 12, height: 1.45),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: _transcriptText!));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم نسخ النص')),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.copy_rounded, size: 13, color: primary),
                              const SizedBox(width: 3),
                              Text('نسخ', style: TextStyle(fontSize: 10.5, color: primary)),
                            ],
                          ),
                        ),
                      ),
                      if (isOfflineTranscript)
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => unawaited(_enhanceWithAi()),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.auto_fix_high_rounded, size: 13, color: primary),
                                const SizedBox(width: 3),
                                Text('تحسين النص (AI)', style: TextStyle(fontSize: 10.5, color: primary)),
                              ],
                            ),
                          ),
                        ),
                      if (showTranslateAction && _translatedText == null)
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => unawaited(_translateToArabic()),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.translate_rounded, size: 13, color: primary),
                                const SizedBox(width: 3),
                                Text('ترجمة للعربي', style: TextStyle(fontSize: 10.5, color: primary)),
                              ],
                            ),
                          ),
                        ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => unawaited(
                          _transcriptMode == 'ai_audio' ? _startAiAudioTranscription(force: true) : _startOfflineTranscription(force: true),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.refresh_rounded, size: 13, color: primary),
                              const SizedBox(width: 3),
                              Text('إعادة التفريغ', style: TextStyle(fontSize: 10.5, color: primary)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
