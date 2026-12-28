import 'dart:io';

/// Guarded Windows post-transfer power actions (None, Play Sound, Sleep, Shutdown 60s).
class WindowsPowerHelper {
  WindowsPowerHelper._();

  static Future<void> runAction(String action) async {
    if (!Platform.isWindows) return;
    try {
      switch (action) {
        case 'sound':
          await Process.run('powershell', ['-c', '[console]::beep(880,300)']);
          break;
        case 'sleep':
          await Process.run('rundll32.exe', ['powrprof.dll,SetSuspendState', '0,1,0']);
          break;
        case 'shutdown':
          await Process.run('shutdown', ['/s', '/t', '60']);
          break;
        default:
          break;
      }
    } catch (_) {}
  }
}
