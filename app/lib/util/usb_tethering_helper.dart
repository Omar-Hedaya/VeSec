import 'dart:io';

/// Detects active USB tethering or wired Ethernet interfaces for fast-path transfers.
class UsbTetheringHelper {
  UsbTetheringHelper._();

  static const _prefixes = ['rndis', 'usb', 'enx', 'eth', 'enp'];

  static Future<List<String>> detectFastInterfaces() async {
    final found = <String>[];
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (_prefixes.any((p) => name.contains(p))) {
          found.add('${iface.name} (${iface.addresses.map((a) => a.address).join(', ')})');
        }
      }
    } catch (_) {}
    return found;
  }
}
