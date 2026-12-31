import 'dart:async';
import 'dart:io';

import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:localsend_app/util/native/open_folder.dart';
import 'package:open_file/open_file.dart';

/// Coordinates Android native transfer progress bar notifications with
/// throttled updates (max every 400ms or per % change), a Cancel action,
/// and a completion notification with an Open File/Folder button.
class TransferProgressNotifier {
  TransferProgressNotifier._();

  static const _minInterval = Duration(milliseconds: 400);
  static DateTime? _lastUpdateAt;
  static int? _lastPercent;
  static String? _lastSessionId;
  static final Map<String, void Function()> _cancelCallbacks = {};
  static bool _handlerRegistered = false;

  static void _ensureHandler() {
    if (_handlerRegistered || !Platform.isAndroid) return;
    _handlerRegistered = true;
    setTransferNotificationActionHandler((action, data) {
      if (action == 'cancel') {
        final sessionId = data['sessionId'] as String?;
        if (sessionId != null) {
          _cancelCallbacks.remove(sessionId)?.call();
        }
      } else if (action == 'open') {
        final path = data['path'] as String?;
        final isFolder = (data['isFolder'] as bool?) ?? false;
        if (path == null || path.isEmpty) return;
        if (isFolder) {
          unawaited(openFolder(folderPath: path));
        } else if (path.startsWith('content://')) {
          unawaited(android_channel.openContentUri(uri: path));
        } else {
          unawaited(OpenFile.open(path));
        }
      }
    });
  }

  /// Registers a cancel callback for [sessionId].
  static void registerSession(String sessionId, void Function() onCancel) {
    if (!Platform.isAndroid) return;
    _ensureHandler();
    _cancelCallbacks[sessionId] = onCancel;
  }

  /// Removes the cancel callback for [sessionId].
  static void unregisterSession(String sessionId) {
    _cancelCallbacks.remove(sessionId);
  }

  /// Updates the silent native progress notification, throttled to [_minInterval] or per % change.
  static void updateProgress({
    required String sessionId,
    required bool receiving,
    required int currentBytes,
    required int totalBytes,
  }) {
    if (!Platform.isAndroid) return;
    _ensureHandler();

    final percent = totalBytes <= 0 ? 0 : ((100 * currentBytes) / totalBytes).floor().clamp(0, 100);
    final now = DateTime.now();
    if (_lastSessionId == sessionId && _lastPercent == percent) {
      return;
    }
    if (_lastSessionId == sessionId && _lastUpdateAt != null && now.difference(_lastUpdateAt!) < _minInterval) {
      return;
    }
    _lastSessionId = sessionId;
    _lastPercent = percent;
    _lastUpdateAt = now;

    final title = receiving ? 'جاري استقبال الملفات' : 'جاري إرسال الملفات';
    final body = '$percent%';
    unawaited(
      showTransferProgressNotification(
        sessionId: sessionId,
        title: title,
        body: body,
        progress: percent,
        cancelLabel: 'إلغاء',
      ),
    );
  }

  /// Shows a completion notification with an Open File/Folder button.
  static void showComplete({
    required String sessionId,
    required bool receiving,
    required String targetPath,
    required bool isFolder,
    required String summary,
  }) {
    _cancelCallbacks.remove(sessionId);
    _resetThrottleIfSame(sessionId);
    if (!Platform.isAndroid) return;
    _ensureHandler();

    final title = receiving ? 'اكتمل الاستقبال' : 'اكتمل الإرسال';
    final openLabel = isFolder ? 'فتح المجلد' : 'فتح الملف';
    unawaited(
      showTransferCompleteNotification(
        title: title,
        body: summary,
        openLabel: openLabel,
        path: targetPath,
        isFolder: isFolder,
      ),
    );
  }

  /// Dismisses the progress notification (used on cancel/failure when no file should be opened).
  static void cancel(String sessionId) {
    _cancelCallbacks.remove(sessionId);
    _resetThrottleIfSame(sessionId);
    if (!Platform.isAndroid) return;
    unawaited(cancelTransferNotification());
  }

  static void _resetThrottleIfSame(String sessionId) {
    if (_lastSessionId == sessionId) {
      _lastSessionId = null;
      _lastPercent = null;
      _lastUpdateAt = null;
    }
  }
}
