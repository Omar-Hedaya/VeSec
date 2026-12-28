import 'dart:io';

/// Guarded Windows post-receive hook runner executing a configured local command.
class WindowsPostReceiveHookHelper {
  WindowsPostReceiveHookHelper._();

  static Future<void> runIfConfigured({required String commandTemplate, required String receivedFilePath}) async {
    if (!Platform.isWindows || commandTemplate.trim().isEmpty) return;
    try {
      final cmd = commandTemplate.replaceAll('{file}', receivedFilePath);
      await Process.run('cmd', ['/c', cmd]);
    } catch (_) {}
  }
}
