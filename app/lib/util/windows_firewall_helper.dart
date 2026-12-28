import 'dart:io';

/// Guarded Windows Firewall helper adding inbound/outbound TCP & UDP rules for port 53317.
class WindowsFirewallHelper {
  WindowsFirewallHelper._();

  static Future<bool> addPortRules({int port = 53317}) async {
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
      return r1.exitCode == 0 && r2.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
