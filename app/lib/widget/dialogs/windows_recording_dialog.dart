import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:localsend_app/util/native/windows_screen_recorder.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Windows-only Recording Settings dialog (`إعدادات التسجيل`).
/// Hosts all recording preferences — including Auto-Hide VeSec Window — exclusively
/// inside this dialog (never inside the main app Settings tab).
class WindowsRecordingDialog extends StatefulWidget {
  const WindowsRecordingDialog({super.key});

  static Future<WindowsRecorderStartResult?> open(BuildContext context) {
    return showDialog<WindowsRecorderStartResult>(
      context: context,
      builder: (_) => const WindowsRecordingDialog(),
    );
  }

  @override
  State<WindowsRecordingDialog> createState() => _WindowsRecordingDialogState();
}

class _WindowsRecordingDialogState extends State<WindowsRecordingDialog> {
  final _recorder = WindowsScreenRecorder.instance;

  WindowsRecordingSettings _settings = const WindowsRecordingSettings();
  bool _loading = true;
  bool _ffmpegAvailable = false;
  String? _detectedEncoder;
  int _countdownRemaining = 0;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    final loaded = await _recorder.loadSettings();
    final hasFfmpeg = await _recorder.isFfmpegAvailable();
    final encoder = hasFfmpeg ? await _recorder.detectBestEncoder() : null;
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _ffmpegAvailable = hasFfmpeg;
      _detectedEncoder = encoder;
      _loading = false;
    });
  }

  void _update(WindowsRecordingSettings next) {
    setState(() => _settings = next);
    unawaited(_recorder.saveSettings(next));
  }

  Future<void> _startWithCountdown() async {
    if (_starting || !_ffmpegAvailable) return;
    final appSettings = context.ref.read(settingsProvider);
    final baseDir = appSettings.destination ?? await getDefaultDestinationDirectory();
    if (!mounted) return;

    setState(() => _starting = true);
    if (_settings.countdown) {
      for (var i = 3; i >= 1; i--) {
        if (!mounted) return;
        setState(() => _countdownRemaining = i);
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
      if (!mounted) return;
      setState(() => _countdownRemaining = 0);
    }

    final result = await _recorder.startRecording(
      settings: _settings,
      baseDestinationDir: baseDir,
      autoSort: appSettings.sortFilesByType,
    );

    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disabled = _loading || _starting;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.videocam_rounded, color: colors.primary, size: 22),
          const SizedBox(width: 8),
          const Expanded(child: Text('إعدادات التسجيل')),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            : _countdownRemaining > 0
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.primary.withValues(alpha: 0.14),
                        border: Border.all(color: colors.primary, width: 3),
                      ),
                      child: Text(
                        '$_countdownRemaining',
                        style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: colors.primary),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('سيبدأ تسجيل الشاشة الآن...'),
                  ],
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_ffmpegAvailable)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          'أداة ffmpeg.exe غير موجودة في مجلد bin\\ بجانب التطبيق ولا في PATH.\n'
                          'للتفعيل: ضع ffmpeg.exe داخل مجلد bin\\ أو نفّذ الأمر: winget install Gyan.FFmpeg',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.redAccent, height: 1.4),
                        ),
                      )
                    else if (_detectedEncoder != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.memory_rounded, size: 16, color: colors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'المشفّر: ${_recorder.encoderDisplayName(_detectedEncoder!)}',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    _sectionLabel(context, 'مصدر الصوت'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in <(String, WindowsRecAudioMode)>[
                          ('بدون صوت', WindowsRecAudioMode.none),
                          ('صوت النظام', WindowsRecAudioMode.system),
                          ('مايك', WindowsRecAudioMode.mic),
                          ('صوت النظام + مايك', WindowsRecAudioMode.both),
                        ])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(item.$1, style: const TextStyle(fontSize: 12)),
                            selected: _settings.audioMode == item.$2,
                            onSelected: disabled ? null : (_) => _update(_settings.copyWith(audioMode: item.$2)),
                          ),
                      ],
                    ),
                    _sectionLabel(context, 'الدقة'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in <(String, WindowsRecResolution)>[
                          ('720p', WindowsRecResolution.p720),
                          ('1080p', WindowsRecResolution.p1080),
                          ('أصلي / 2K', WindowsRecResolution.native),
                        ])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(item.$1, style: const TextStyle(fontSize: 12)),
                            selected: _settings.resolution == item.$2,
                            onSelected: disabled ? null : (_) => _update(_settings.copyWith(resolution: item.$2)),
                          ),
                      ],
                    ),
                    _sectionLabel(context, 'معدل الإطارات (FPS)'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final fps in [30, 60])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text('$fps fps', style: const TextStyle(fontSize: 12)),
                            selected: _settings.fps == fps,
                            onSelected: disabled ? null : (_) => _update(_settings.copyWith(fps: fps)),
                          ),
                      ],
                    ),
                    _sectionLabel(context, 'جودة الفيديو (Bitrate)'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in <(String, WindowsRecBitrate)>[
                          ('عادي', WindowsRecBitrate.normal),
                          ('عالي', WindowsRecBitrate.high),
                        ])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(item.$1, style: const TextStyle(fontSize: 12)),
                            selected: _settings.bitrate == item.$2,
                            onSelected: disabled ? null : (_) => _update(_settings.copyWith(bitrate: item.$2)),
                          ),
                      ],
                    ),
                    _sectionLabel(context, 'العد التنازلي قبل التسجيل'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('3 ثوانٍ', style: TextStyle(fontSize: 12)),
                          selected: _settings.countdown,
                          onSelected: disabled ? null : (_) => _update(_settings.copyWith(countdown: true)),
                        ),
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('بدون', style: TextStyle(fontSize: 12)),
                          selected: !_settings.countdown,
                          onSelected: disabled ? null : (_) => _update(_settings.copyWith(countdown: false)),
                        ),
                      ],
                    ),
                    _sectionLabel(context, 'سلوك ما بعد التسجيل'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in <(String, WindowsRecPostAction)>[
                          ('فتح داخل VeSec', WindowsRecPostAction.openVesec),
                          ('فتح بمشغّل خارجي', WindowsRecPostAction.openExternal),
                          ('حفظ فقط', WindowsRecPostAction.saveOnly),
                        ])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(item.$1, style: const TextStyle(fontSize: 12)),
                            selected: _settings.postAction == item.$2,
                            onSelected: disabled ? null : (_) => _update(_settings.copyWith(postAction: item.$2)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('إخفاء نافذة VeSec تلقائياً أثناء التسجيل', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                        'يتم تصغير النافذة بعد انتهاء العد التنازلي واستعادتها عند الإيقاف',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _settings.autoHideWindow,
                      onChanged: disabled ? null : (val) => _update(_settings.copyWith(autoHideWindow: val)),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _starting ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton.icon(
          onPressed: (disabled || !_ffmpegAvailable) ? null : () => unawaited(_startWithCountdown()),
          icon: _starting
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.fiber_manual_record_rounded, size: 16),
          label: const Text('بدء التسجيل'),
        ),
      ],
    );
  }
}
