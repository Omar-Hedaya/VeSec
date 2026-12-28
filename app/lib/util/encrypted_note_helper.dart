import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Lightweight password-protected note/message envelope using salted SHA-256 keystream
/// and HMAC-SHA256 integrity tag (zero extra dependencies).
const encryptedMessagePrefix = '[LSENC]';

class EncryptedNoteHelper {
  EncryptedNoteHelper._();

  static bool isEncrypted(String text) => text.startsWith(encryptedMessagePrefix);

  static String encryptText(String plaintext, String password) {
    final rng = Random.secure();
    final salt = Uint8List.fromList(List.generate(16, (_) => rng.nextInt(256)));
    final data = Uint8List.fromList(utf8.encode(plaintext));
    final keystream = _deriveKeystream(password, salt, data.length);
    final cipher = Uint8List(data.length);
    for (var i = 0; i < data.length; i++) {
      cipher[i] = data[i] ^ keystream[i];
    }
    final macKey = sha256.convert([...utf8.encode(password), ...salt, 0xFF]).bytes;
    final mac = Hmac(sha256, macKey).convert(cipher).bytes;
    final payload = jsonEncode({
      's': base64Encode(salt),
      'c': base64Encode(cipher),
      'm': base64Encode(mac),
    });
    return '$encryptedMessagePrefix$payload';
  }

  /// Returns decrypted text, or `null` if password is wrong or payload is tampered.
  static String? decryptText(String envelope, String password) {
    if (!isEncrypted(envelope)) return envelope;
    try {
      final rawJson = envelope.substring(encryptedMessagePrefix.length);
      final map = jsonDecode(rawJson) as Map<String, dynamic>;
      final salt = base64Decode(map['s'] as String);
      final cipher = base64Decode(map['c'] as String);
      final expectedMac = base64Decode(map['m'] as String);

      final macKey = sha256.convert([...utf8.encode(password), ...salt, 0xFF]).bytes;
      final actualMac = Hmac(sha256, macKey).convert(cipher).bytes;
      if (!_constantTimeEqual(expectedMac, actualMac)) return null;

      final keystream = _deriveKeystream(password, salt, cipher.length);
      final plain = Uint8List(cipher.length);
      for (var i = 0; i < cipher.length; i++) {
        plain[i] = cipher[i] ^ keystream[i];
      }
      return utf8.decode(plain);
    } catch (_) {
      return null;
    }
  }

  static Uint8List _deriveKeystream(String password, List<int> salt, int length) {
    final passBytes = utf8.encode(password);
    final out = Uint8List(length);
    var offset = 0;
    var counter = 0;
    while (offset < length) {
      final block = sha256.convert([
        ...passBytes,
        ...salt,
        (counter >> 24) & 0xFF,
        (counter >> 16) & 0xFF,
        (counter >> 8) & 0xFF,
        counter & 0xFF,
      ]).bytes;
      final take = min(block.length, length - offset);
      out.setRange(offset, offset + take, block);
      offset += take;
      counter++;
    }
    return out;
  }

  static bool _constantTimeEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
