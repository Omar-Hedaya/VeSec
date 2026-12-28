import 'dart:io';
import 'dart:typed_data';

/// Sends a Wake-on-LAN Magic Packet (UDP port 9 broadcast) using pure Dart sockets.
class WolHelper {
  WolHelper._();

  static final _macRegex = RegExp(r'^([0-9A-Fa-f]{2}[:\-]?){5}[0-9A-Fa-f]{2}$');

  static bool isValidMac(String mac) => _macRegex.hasMatch(mac.trim());

  static Future<bool> sendMagicPacket(String mac, {String broadcastIp = '255.255.255.255', int port = 9}) async {
    final cleaned = mac.replaceAll(RegExp(r'[:\-]'), '').trim();
    if (cleaned.length != 12) return false;
    try {
      final macBytes = Uint8List(6);
      for (var i = 0; i < 6; i++) {
        macBytes[i] = int.parse(cleaned.substring(i * 2, i * 2 + 2), radix: 16);
      }

      final packet = Uint8List(6 + 16 * 6);
      for (var i = 0; i < 6; i++) {
        packet[i] = 0xFF;
      }
      for (var i = 0; i < 16; i++) {
        packet.setRange(6 + i * 6, 6 + (i + 1) * 6, macBytes);
      }

      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      socket.send(packet, InternetAddress(broadcastIp), port);
      socket.close();
      return true;
    } catch (_) {
      return false;
    }
  }
}
