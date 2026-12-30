import 'dart:io';

/// Guarded Windows Firewall helper adding inbound TCP & UDP rules for the main port (53317)
/// and inbound TCP rule for the chat/media stream port (53318).
class WindowsFirewallHelper {
  WindowsFirewallHelper._();

  static Future<bool> addPortRules({int port = 53317, int streamPort = 53318}) async {
    if (!Platform.isWindows) return false;
    try {
      final r1 = await Process.run('netsh', [
        'advfirewall',
        'firewall',
        'add',
        'rule',
        'name=VeSec TCP $port',
        'dir=in',
        'action=allow',
        'protocol=TCP',
        'localport=$port',
      ]);
      final r2 = await Process.run('netsh', [
        'advfirewall',
        'firewall',
        'add',
        'rule',
        'name=VeSec UDP $port',
        'dir=in',
        'action=allow',
        'protocol=UDP',
        'localport=$port',
      ]);
      final r3 = await Process.run('netsh', [
        'advfirewall',
        'firewall',
        'add',
        'rule',
        'name=VeSec Chat TCP $streamPort',
        'dir=in',
        'action=allow',
        'protocol=TCP',
        'localport=$streamPort',
      ]);
      return r1.exitCode == 0 && r2.exitCode == 0 && r3.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
