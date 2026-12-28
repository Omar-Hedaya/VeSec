import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('org.localsend.localsend_app/localsend');

/// Payload extracted from an Android `org.localsend.omar_mod.DIRECT_SEND` intent.
class DirectSendPayload {
  final String? filePath;
  final String? text;
  final String? targetAlias;
  final String? targetIp;

  const DirectSendPayload({
    this.filePath,
    this.text,
    this.targetAlias,
    this.targetIp,
  });
}

/// Returns `true` when Android battery optimization is already disabled for this app.
/// Always returns `true` on non-Android platforms.
Future<bool> isIgnoringBatteryOptimizations() async {
  if (!Platform.isAndroid) return true;
  try {
    return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? false;
  } catch (_) {
    return false;
  }
}

/// Opens the Android system prompt/settings to exclude the app from battery optimization.
Future<void> requestIgnoreBatteryOptimizations() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
  } catch (_) {}
}

/// Reads and clears any pending `org.localsend.omar_mod.DIRECT_SEND` intent payload.
Future<DirectSendPayload?> consumeDirectSendIntent() async {
  if (!Platform.isAndroid) return null;
  try {
    final map = await _channel.invokeMapMethod<String, dynamic>('consumeDirectSendIntent');
    if (map == null) return null;
    return DirectSendPayload(
      filePath: map['file_path'] as String?,
      text: map['text'] as String?,
      targetAlias: map['target_alias'] as String?,
      targetIp: map['target_ip'] as String?,
    );
  } catch (_) {
    return null;
  }
}

/// Acquires an Android WifiLock (reference-counted on the native side) for stable
/// high-throughput transfers. No-op on non-Android platforms.
Future<void> acquireWifiLock() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('acquireWifiLock');
  } catch (_) {}
}

/// Releases one reference to the Android WifiLock. No-op on non-Android platforms.
Future<void> releaseWifiLock() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('releaseWifiLock');
  } catch (_) {}
}

/// Returns available free storage bytes for [directoryPath] on Android, or `null`
/// if unavailable (including on non-Android platforms).
Future<int?> getFreeDiskSpaceBytes(String directoryPath) async {
  if (!Platform.isAndroid) return null;
  try {
    return await _channel.invokeMethod<int>('getFreeDiskSpace', {'path': directoryPath});
  } catch (_) {
    return null;
  }
}
