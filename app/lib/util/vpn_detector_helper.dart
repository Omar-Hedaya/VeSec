import 'dart:io';

/// Detects active VPN network interfaces that may interfere with LAN discovery.
class VpnDetectorHelper {
  VpnDetectorHelper._();

  static const _vpnPrefixes = ['tun', 'tap', 'ppp', 'wg', 'utun', 'tailscale', 'wireguard', 'ipsec'];

  static Future<bool> isVpnActive() async {
    try {
      final interfaces = await NetworkInterface.list(includeLoopback: false);
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (_vpnPrefixes.any((p) => name.contains(p))) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }
}
