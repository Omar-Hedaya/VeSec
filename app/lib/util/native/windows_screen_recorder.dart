import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

final _logger = Logger('WindowsScreenRecorder');

enum WindowsRecAudioMode { none, system, mic, both }

enum WindowsRecResolution { p720, p1080, native }

enum WindowsRecBitrate { normal, high }

enum WindowsRecPostAction { openVesec, openExternal, saveOnly }

/// Persisted settings for the Windows desktop screen recorder.
/// Stored in `SharedPreferences` and edited exclusively inside `WindowsRecordingDialog`
/// (`إعدادات التسجيل`), never in the main app Settings tab.
class WindowsRecordingSettings {
  final WindowsRecAudioMode audioMode;
  final WindowsRecResolution resolution;
  final int fps;
  final WindowsRecBitrate bitrate;
  final bool countdown;
  final WindowsRecPostAction postAction;
  final bool autoHideWindow;

  const WindowsRecordingSettings({
    this.audioMode = WindowsRecAudioMode.none,
    this.resolution = WindowsRecResolution.p1080,
    this.fps = 30,
    this.bitrate = WindowsRecBitrate.normal,
    this.countdown = true,
    this.postAction = WindowsRecPostAction.openVesec,
    this.autoHideWindow = true,
  });

  WindowsRecordingSettings copyWith({
    WindowsRecAudioMode? audioMode,
    WindowsRecResolution? resolution,
    int? fps,
    WindowsRecBitrate? bitrate,
    bool? countdown,
    WindowsRecPostAction? postAction,
    bool? autoHideWindow,
  }) => WindowsRecordingSettings(
    audioMode: audioMode ?? this.audioMode,
    resolution: resolution ?? this.resolution,
    fps: fps ?? this.fps,
    bitrate: bitrate ?? this.bitrate,
    countdown: countdown ?? this.countdown,
    postAction: postAction ?? this.postAction,
    autoHideWindow: autoHideWindow ?? this.autoHideWindow,
  );
}

class WindowsRecorderStartResult {
  final bool started;
  final String? error;
  final String? warning;
  final String? encoder;
  final String? outputPath;

  const WindowsRecorderStartResult({
    required this.started,
    this.error,
    this.warning,
    this.encoder,
    this.outputPath,
  });
}

class WindowsRecorderStopResult {
  final File? file;
  final String? error;
  final WindowsRecPostAction postAction;

  const WindowsRecorderStopResult({
    this.file,
    this.error,
    required this.postAction,
  });
}

/// Lightweight, low-RAM Windows desktop screen recorder backed by `ffmpeg`.
/// Detects a bundled `bin/ffmpeg.exe` next to the app executable first, falling
/// back to `ffmpeg` on system `PATH`. Streams frames directly from `gdigrab`
/// into H.264 encoders (`h264_nvenc` → `h264_qsv` → `h264_amf` → `libx264 -preset superfast -crf 18`)
/// with zero raw frame buffering inside Dart/RAM.
class WindowsScreenRecorder {
  WindowsScreenRecorder._();

  static final WindowsScreenRecorder instance = WindowsScreenRecorder._();

  static const _kAudio = 'vesec_win_rec_audio';
  static const _kResolution = 'vesec_win_rec_resolution';
  static const _kFps = 'vesec_win_rec_fps';
  static const _kBitrate = 'vesec_win_rec_bitrate';
  static const _kCountdown = 'vesec_win_rec_countdown';
  static const _kPostAction = 'vesec_win_rec_post_action';
  static const _kAutoHide = 'vesec_win_rec_auto_hide';

  final ValueNotifier<bool> isRecording = ValueNotifier<bool>(false);
  final ValueNotifier<String?> activeEncoder = ValueNotifier<String?>(null);

  /// Live elapsed time while recording (ticks every second).
  final ValueNotifier<Duration> elapsed = ValueNotifier<Duration>(Duration.zero);

  /// Set when FFmpeg crashes mid-recording (the bad file has already been deleted).
  final ValueNotifier<String?> failure = ValueNotifier<String?>(null);
  bool _captureExcluded = false;
  Timer? _ticker;
  DateTime? _startedAt;

  Process? _process;
  String? _currentOutputPath;
  WindowsRecordingSettings _activeSettings = const WindowsRecordingSettings();
  bool _didHideWindow = false;
  String? _cachedEncoder;
  String? _cachedFfmpegPath;
  bool _ffmpegChecked = false;
  final StringBuffer _lastStderr = StringBuffer();

  /// Returns the bundled `ffmpeg.exe` path if present next to the executable
  /// (`bin/ffmpeg.exe` or `ffmpeg.exe`), otherwise checks `where ffmpeg` on `PATH`.
  /// Returns `null` when FFmpeg is unavailable.
  Future<String?> resolveFfmpegPath({bool forceRefresh = false}) async {
    if (!Platform.isWindows) return null;
    if (!forceRefresh && _ffmpegChecked) {
      return _cachedFfmpegPath;
    }

    _ffmpegChecked = true;
    try {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      for (final rel in const ['bin/ffmpeg.exe', 'ffmpeg.exe']) {
        final candidate = p.normalize(p.join(exeDir, rel));
        if (await File(candidate).exists()) {
          _cachedFfmpegPath = candidate;
          _logger.info('Using bundled FFmpeg: $candidate');
          return candidate;
        }
      }
    } catch (e) {
      _logger.warning('Failed checking bundled FFmpeg path', e);
    }

    try {
      final res = await Process.run('where', ['ffmpeg'], runInShell: false);
      if (res.exitCode == 0) {
        final firstLine = res.stdout.toString().split(RegExp(r'\r?\n')).map((l) => l.trim()).firstWhere((l) => l.isNotEmpty, orElse: () => '');
        if (firstLine.isNotEmpty) {
          _cachedFfmpegPath = firstLine;
          _logger.info('Using system PATH FFmpeg: $firstLine');
          return firstLine;
        }
      }
    } catch (e) {
      _logger.warning('Failed searching PATH for FFmpeg', e);
    }

    _cachedFfmpegPath = null;
    return null;
  }

  /// Exposes the last captured stderr snippet for debugging failed recordings.
  String get lastErrorLog => _lastStderr.toString().trim();

  Future<WindowsRecordingSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final audioName = prefs.getString(_kAudio);
      final resName = prefs.getString(_kResolution);
      final fpsVal = prefs.getInt(_kFps) ?? 30;
      final bitrateName = prefs.getString(_kBitrate);
      final countdownVal = prefs.getBool(_kCountdown) ?? true;
      final postActionName = prefs.getString(_kPostAction);
      final autoHideVal = prefs.getBool(_kAutoHide) ?? true;

      return WindowsRecordingSettings(
        audioMode: WindowsRecAudioMode.values.firstWhere(
          (e) => e.name == audioName,
          orElse: () => WindowsRecAudioMode.none,
        ),
        resolution: WindowsRecResolution.values.firstWhere(
          (e) => e.name == resName,
          orElse: () => WindowsRecResolution.p1080,
        ),
        fps: fpsVal == 60 ? 60 : 30,
        bitrate: WindowsRecBitrate.values.firstWhere(
          (e) => e.name == bitrateName,
          orElse: () => WindowsRecBitrate.normal,
        ),
        countdown: countdownVal,
        postAction: WindowsRecPostAction.values.firstWhere(
          (e) => e.name == postActionName,
          orElse: () => WindowsRecPostAction.openVesec,
        ),
        autoHideWindow: autoHideVal,
      );
    } catch (_) {
      return const WindowsRecordingSettings();
    }
  }

  Future<void> saveSettings(WindowsRecordingSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAudio, settings.audioMode.name);
      await prefs.setString(_kResolution, settings.resolution.name);
      await prefs.setInt(_kFps, settings.fps);
      await prefs.setString(_kBitrate, settings.bitrate.name);
      await prefs.setBool(_kCountdown, settings.countdown);
      await prefs.setString(_kPostAction, settings.postAction.name);
      await prefs.setBool(_kAutoHide, settings.autoHideWindow);
    } catch (_) {}
  }

  Future<bool> isFfmpegAvailable({bool forceRefresh = false}) async {
    return (await resolveFfmpegPath(forceRefresh: forceRefresh)) != null;
  }

  /// Picks the fastest available H.264 encoder in priority order:
  /// `h264_nvenc` → `h264_qsv` → `h264_amf` → `libx264`.
  Future<String> detectBestEncoder({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedEncoder != null) {
      return _cachedEncoder!;
    }
    final ffmpegPath = await resolveFfmpegPath(forceRefresh: forceRefresh);
    if (ffmpegPath == null) return 'libx264';
    try {
      final res = await Process.run(ffmpegPath, ['-hide_banner', '-encoders'], runInShell: false);
      final out = res.stdout.toString();
      for (final candidate in const ['h264_nvenc', 'h264_qsv', 'h264_amf']) {
        if (out.contains(' $candidate ') && await _probeEncoder(ffmpegPath, candidate)) {
          _cachedEncoder = candidate;
          return candidate;
        }
      }
    } catch (e) {
      _logger.warning('Failed probing FFmpeg encoders', e);
    }
    _cachedEncoder = 'libx264';
    return 'libx264';
  }

  String encoderDisplayName(String encoder) {
    switch (encoder) {
      case 'h264_nvenc':
        return 'NVIDIA NVENC';
      case 'h264_qsv':
        return 'Intel QSV';
      case 'h264_amf':
        return 'AMD AMF';
      default:
        return 'CPU (libx264 superfast)';
    }
  }

  Future<List<String>> _listDirectShowAudioDevices(String ffmpegPath) async {
    try {
      final res = await Process.run(
        ffmpegPath,
        ['-hide_banner', '-list_devices', 'true', '-f', 'dshow', '-i', 'dummy'],
        runInShell: false,
      );
      final stderrText = res.stderr.toString();
      final devices = <String>[];
      final regex = RegExp(r'"([^"]+)"\s*\(audio\)');
      for (final match in regex.allMatches(stderrText)) {
        final name = match.group(1)?.trim();
        if (name != null && name.isNotEmpty) {
          devices.add(name);
        }
      }
      return devices;
    } catch (e) {
      _logger.warning('Failed listing DirectShow audio devices', e);
      return const [];
    }
  }

  bool _isLoopbackDevice(String name) {
    final lower = name.toLowerCase();
    return lower.contains('stereo mix') ||
        lower.contains('what u hear') ||
        lower.contains('wave out') ||
        lower.contains('cable output') ||
        lower.contains('vb-audio') ||
        lower.contains('voicemeeter') ||
        lower.contains('loopback') ||
        lower.contains('خلاط ستريو');
  }

  String _videoBitrateArg(WindowsRecResolution res, WindowsRecBitrate quality) {
    final high = quality == WindowsRecBitrate.high;
    switch (res) {
      case WindowsRecResolution.p720:
        return high ? '8M' : '4M';
      case WindowsRecResolution.p1080:
        return high ? '12M' : '6M';
      case WindowsRecResolution.native:
        return high ? '18M' : '10M';
    }
  }

  String _scaleFilter(WindowsRecResolution res) {
    switch (res) {
      case WindowsRecResolution.p720:
        return "scale='min(1280,iw)':-2,scale=trunc(iw/2)*2:trunc(ih/2)*2";
      case WindowsRecResolution.p1080:
        return "scale='min(1920,iw)':-2,scale=trunc(iw/2)*2:trunc(ih/2)*2";
      case WindowsRecResolution.native:
        return 'scale=trunc(iw/2)*2:trunc(ih/2)*2';
    }
  }

  List<String> _encoderArgs(String encoder, String bitrate, int fps) {
    final maxRate = bitrate;
    final bufSize = '${(int.tryParse(bitrate.replaceAll('M', '')) ?? 6) * 2}M';
    switch (encoder) {
      case 'h264_nvenc':
        return ['-c:v', 'h264_nvenc', '-preset', 'p4', '-tune', 'll', '-b:v', bitrate, '-maxrate', maxRate, '-bufsize', bufSize];
      case 'h264_qsv':
        return ['-c:v', 'h264_qsv', '-preset', 'veryfast', '-b:v', bitrate, '-maxrate', maxRate, '-bufsize', bufSize];
      case 'h264_amf':
        return ['-c:v', 'h264_amf', '-quality', 'speed', '-b:v', bitrate, '-maxrate', maxRate, '-bufsize', bufSize];
      default:
        return [
          '-c:v',
          'libx264',
          '-preset',
          'superfast',
          '-crf',
          '18',
        ];
    }
  }

  String _timestampedFileName() {
    final now = DateTime.now();
    final d = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final t = '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    return 'VeSec_Record_${d}_$t.mp4';
  }

  /// Primary monitor size via PowerShell (gdigrab `desktop` otherwise spans all monitors).
  Future<({int w, int h})?> _primaryMonitorSize() async {
    try {
      final res = await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          'Add-Type -AssemblyName System.Windows.Forms; \$b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds; "\$(\$b.Width)x\$(\$b.Height)"',
        ],
        runInShell: false,
      ).timeout(const Duration(seconds: 4));
      final m = RegExp(r'(\d+)x(\d+)').firstMatch(res.stdout.toString());
      if (m == null) return null;
      final w = int.parse(m.group(1)!);
      final h = int.parse(m.group(2)!);
      if (w < 16 || h < 16) return null;
      return (w: w, h: h);
    } catch (e) {
      _logger.warning('Failed querying primary monitor size; capturing whole desktop', e);
      return null;
    }
  }

  /// Hides VeSec's own window from the recording while keeping it visible on screen.
  Future<void> _excludeWindowFromCapture() async {
    _captureExcluded = await setWindowExcludedFromCapture(true);
    if (!_captureExcluded) {
      _logger.info('WDA_EXCLUDEFROMCAPTURE unsupported; VeSec window may appear in the recording unless minimized.');
    }
  }

  /// Restores normal display affinity. Safe to call repeatedly.
  Future<void> _releaseCaptureExclusion() async {
    if (!_captureExcluded) return;
    _captureExcluded = false;
    await setWindowExcludedFromCapture(false);
  }

  Future<void> _deleteQuietly(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  void _startTicker() {
    _ticker?.cancel();
    _startedAt = DateTime.now();
    elapsed.value = Duration.zero;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = _startedAt;
      if (s != null) elapsed.value = DateTime.now().difference(s);
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
    _startedAt = null;
    elapsed.value = Duration.zero;
  }

  String _shortError() {
    final lines = lastErrorLog.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return '';
    return lines.skip(lines.length > 3 ? lines.length - 3 : 0).join('\n');
  }

  /// Real probe: encoder must be listed AND successfully encode a tiny test clip.
  Future<bool> _probeEncoder(String ffmpegPath, String encoder) async {
    try {
      final res = await Process.run(
        ffmpegPath,
        [
          '-hide_banner',
          '-loglevel',
          'error',
          '-f',
          'lavfi',
          '-i',
          'color=c=black:s=256x256:r=30',
          '-t',
          '0.4',
          '-pix_fmt',
          'yuv420p',
          '-c:v',
          encoder,
          '-f',
          'null',
          '-',
        ],
        runInShell: false,
      ).timeout(const Duration(seconds: 8));
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<WindowsRecorderStartResult> startRecording({
    required WindowsRecordingSettings settings,
    required String baseDestinationDir,
    required bool autoSort,
  }) async {
    if (!Platform.isWindows) {
      return const WindowsRecorderStartResult(started: false, error: 'هذا المسجّل مخصص لنظام Windows فقط.');
    }
    if (isRecording.value || _process != null) {
      return const WindowsRecorderStartResult(started: false, error: 'يوجد تسجيل قيد التشغيل بالفعل.');
    }
    final ffmpegPath = await resolveFfmpegPath(forceRefresh: true);
    if (ffmpegPath == null) {
      return const WindowsRecorderStartResult(
        started: false,
        error:
            'أداة ffmpeg.exe غير موجودة في مجلد bin\\ بجانب التطبيق ولا في متغير البيئة PATH. '
            'يرجى وضع ffmpeg.exe داخل مجلد bin\\ أو تثبيتها عبر winget install Gyan.FFmpeg.',
      );
    }

    await saveSettings(settings);
    _activeSettings = settings;
    failure.value = null;

    final targetDir = await resolveVeSecSaveDirectory(
      basePath: baseDestinationDir,
      autoSort: autoSort,
      category: 'Videos',
    );
    final outPath = p.join(targetDir, _timestampedFileName());
    var encoder = await detectBestEncoder();
    final fps = settings.fps == 60 ? 60 : 30;
    final bitrate = _videoBitrateArg(settings.resolution, settings.bitrate);

    String? warning;

    // Primary monitor only (gdigrab `desktop` spans every display).
    final monitor = await _primaryMonitorSize();

    // Audio devices (dshow), deduped.
    final audioInputs = <String>[];
    if (settings.audioMode != WindowsRecAudioMode.none) {
      final devices = (await _listDirectShowAudioDevices(ffmpegPath)).toSet().toList();
      final loopback = devices.where(_isLoopbackDevice).firstOrNull;
      final mic = devices.where((d) => !_isLoopbackDevice(d)).firstOrNull;

      final wantSystem = settings.audioMode == WindowsRecAudioMode.system || settings.audioMode == WindowsRecAudioMode.both;
      final wantMic = settings.audioMode == WindowsRecAudioMode.mic || settings.audioMode == WindowsRecAudioMode.both;

      if (wantSystem) {
        if (loopback != null) {
          audioInputs.add(loopback);
        } else {
          warning = 'لم يتم العثور على جهاز صوت النظام (Stereo Mix) — تم المتابعة بدون صوت داخلي.';
        }
      }
      if (wantMic) {
        if (mic != null) {
          audioInputs.add(mic);
        } else {
          warning = warning == null ? 'لم يتم العثور على ميكروفون متاح.' : '$warning لم يتم العثور على ميكروفون أيضاً.';
        }
      }
    }

    List<String> buildArgs(String enc) {
      final args = <String>[
        '-y',
        '-hide_banner',
        '-loglevel',
        'warning',
        '-thread_queue_size',
        '512',
        '-f',
        'gdigrab',
        '-framerate',
        '$fps',
        '-draw_mouse',
        '1',
        if (monitor != null) ...['-offset_x', '0', '-offset_y', '0', '-video_size', '${monitor.w}x${monitor.h}'],
        '-i',
        'desktop',
      ];
      for (final dev in audioInputs) {
        args.addAll(['-thread_queue_size', '1024', '-use_wallclock_as_timestamps', '1', '-f', 'dshow', '-i', 'audio=$dev']);
      }
      const resample = 'aresample=async=1:first_pts=0';
      if (audioInputs.length == 2) {
        args.addAll([
          '-filter_complex',
          '[1:a]$resample[a1];[2:a]$resample[a2];[a1][a2]amix=inputs=2:duration=longest:dropout_transition=0[aout]',
          '-map',
          '0:v',
          '-map',
          '[aout]',
        ]);
      } else if (audioInputs.length == 1) {
        args.addAll(['-map', '0:v', '-map', '1:a', '-af', resample]);
      }
      args.addAll(['-vf', _scaleFilter(settings.resolution), '-r', '$fps']);
      args.addAll(_encoderArgs(enc, bitrate, fps));
      args.addAll(['-pix_fmt', 'yuv420p']);
      if (audioInputs.isNotEmpty) {
        args.addAll(['-c:a', 'aac', '-b:a', '128k', '-ar', '44100']);
      }
      args.addAll(['-movflags', '+faststart', outPath]);
      return args;
    }

    await _excludeWindowFromCapture();
    if (!_captureExcluded && !settings.autoHideWindow) {
      warning = [warning, 'نظام Windows لديك لا يدعم إخفاء نافذة VeSec من التسجيل — فعّل «إخفاء النافذة تلقائياً».'].whereType<String>().join(' ');
    }

    // Auto-hide VeSec window right before capture begins (after countdown finished).
    _didHideWindow = false;
    if (settings.autoHideWindow) {
      try {
        await windowManager.minimize();
        _didHideWindow = true;
        await Future<void>.delayed(const Duration(milliseconds: 220));
      } catch (_) {}
    }

    Future<Process?> launch(String enc) async {
      _lastStderr.clear();
      final proc = await Process.start(ffmpegPath, buildArgs(enc), runInShell: false);
      unawaited(proc.stdout.drain<void>());
      unawaited(
        proc.stderr.transform(const Utf8Decoder(allowMalformed: true)).listen((chunk) {
          if (_lastStderr.length < 4096) _lastStderr.write(chunk);
        }).asFuture<void>(),
      );
      // Early-exit check: if FFmpeg dies within the first seconds the encoder/inputs are unusable.
      final early = await proc.exitCode.timeout(const Duration(milliseconds: 2500), onTimeout: () => -9999);
      if (early != -9999) {
        _logger.warning('FFmpeg ($enc) exited early with code $early. stderr: ${_lastStderr.toString().trim()}');
        await _deleteQuietly(outPath);
        return null;
      }
      return proc;
    }

    try {
      Process? proc = await launch(encoder);
      if (proc == null && encoder != 'libx264') {
        // Hardware encoder failed at runtime → fall back to software.
        _cachedEncoder = 'libx264';
        encoder = 'libx264';
        warning = 'فشل التشفير بالعتاد — تم التحويل تلقائياً إلى المعالج (libx264).';
        proc = await launch(encoder);
      }
      if (proc == null) {
        final detail = _shortError();
        await _releaseCaptureExclusion();
        if (_didHideWindow) {
          _didHideWindow = false;
          await _restoreWindow();
        }
        await _deleteQuietly(outPath);
        return WindowsRecorderStartResult(
          started: false,
          error: detail.isEmpty ? 'توقف ffmpeg فجأة عند بدء التسجيل.' : 'توقف ffmpeg فجأة عند بدء التسجيل:\n$detail',
        );
      }

      _process = proc;
      _currentOutputPath = outPath;
      activeEncoder.value = encoder;
      isRecording.value = true;
      _startTicker();

      unawaited(
        proc.exitCode.then((code) async {
          if (!identical(_process, proc)) return; // normal stop handled by stopRecording()
          _logger.warning('FFmpeg exited unexpectedly with code $code. stderr: ${_lastStderr.toString().trim()}');
          _process = null;
          _currentOutputPath = null;
          isRecording.value = false;
          activeEncoder.value = null;
          _stopTicker();
          await _releaseCaptureExclusion();
          if (_didHideWindow) {
            _didHideWindow = false;
            await _restoreWindow();
          }
          await _deleteQuietly(outPath);
          final detail = _shortError();
          failure.value = detail.isEmpty
              ? 'توقف التسجيل بشكل غير متوقع وتم حذف الملف التالف.'
              : 'توقف التسجيل بشكل غير متوقع وتم حذف الملف التالف:\n$detail';
        }),
      );

      return WindowsRecorderStartResult(
        started: true,
        warning: warning,
        encoder: encoder,
        outputPath: outPath,
      );
    } catch (e, st) {
      _logger.severe('Failed to start FFmpeg screen recording', e, st);
      if (_didHideWindow) {
        _didHideWindow = false;
        await _restoreWindow();
      }
      _process = null;
      _currentOutputPath = null;
      isRecording.value = false;
      activeEncoder.value = null;
      _stopTicker();
      await _releaseCaptureExclusion();
      await _deleteQuietly(outPath);
      return WindowsRecorderStartResult(
        started: false,
        error: 'تعذر بدء التسجيل عبر ffmpeg: $e',
      );
    }
  }

  /// Gracefully stops `ffmpeg` by writing `'q'` to stdin so the MP4 `moov` atom
  /// is finalized cleanly, falling back to `kill()` only if it does not exit within 5 seconds.
  Future<WindowsRecorderStopResult> stopRecording() async {
    final proc = _process;
    final outPath = _currentOutputPath;
    final postAction = _activeSettings.postAction;
    final shouldRestore = _didHideWindow;
    _process = null;
    _currentOutputPath = null;
    _didHideWindow = false;
    isRecording.value = false;
    activeEncoder.value = null;
    _stopTicker();

    int? exitCode;
    if (proc != null) {
      try {
        proc.stdin.writeln('q');
        await proc.stdin.flush();
      } catch (_) {}
      try {
        exitCode = await proc.exitCode.timeout(const Duration(seconds: 5));
      } on TimeoutException {
        _logger.warning('FFmpeg did not exit within 5s after sending q; forcing kill.');
        try {
          proc.kill();
        } catch (_) {}
      }
    }

    await _releaseCaptureExclusion();
    if (shouldRestore) {
      await _restoreWindow();
    }

    if (outPath == null) {
      final crash = failure.value;
      return WindowsRecorderStopResult(error: crash ?? 'لا يوجد تسجيل نشط.', postAction: postAction);
    }
    final file = File(outPath);
    final size = await file.exists() ? await file.length() : 0;
    // Tiny files (< 1KB) can't contain a valid moov atom + video; treat as corrupted.
    if (size < 1024 || (exitCode != null && exitCode != 0 && exitCode != 255)) {
      final errDetail = _shortError();
      if (errDetail.isNotEmpty) {
        _logger.warning('Recording produced empty/corrupted file. stderr: $errDetail');
      }
      await _deleteQuietly(outPath);
      return WindowsRecorderStopResult(
        error: errDetail.isNotEmpty ? 'فشل التسجيل وتم حذف الملف التالف.\n$errDetail' : 'فشل التسجيل وتم حذف الملف التالف (فارغ أو غير صالح).',
        postAction: postAction,
      );
    }
    return WindowsRecorderStopResult(file: file, postAction: postAction);
  }

  Future<void> _restoreWindow() async {
    try {
      await windowManager.restore();
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }
}
