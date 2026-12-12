import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Lightweight zero-native-bloat authenticated backup cipher (PBKDF-style key expansion +
/// XOR keystream + HMAC-SHA256 integrity tag). Keeps backups confidential without extra plugins.
class CryptoBackupCipher {
  CryptoBackupCipher._();

  static const String magicHeader = 'PAISA_ENC_V1';

  static String encryptJson(String plainJson, String passphrase) {
    final Random rng = Random.secure();
    final Uint8List salt = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final Uint8List plainBytes = Uint8List.fromList(utf8.encode(plainJson));
    final List<int> key = _deriveKey(passphrase, salt);
    final Uint8List cipherBytes = _xorStream(plainBytes, key, salt);
    final String mac = _computeMac(key, salt, cipherBytes);

    return jsonEncode({
      'format': magicHeader,
      'salt': base64Encode(salt),
      'mac': mac,
      'payload': base64Encode(cipherBytes),
    });
  }

  static String decryptJson(String encoded, String passphrase) {
    final Map<String, dynamic> envelope = jsonDecode(encoded) as Map<String, dynamic>;
    if (envelope['format'] != magicHeader) {
      throw const FormatException('Unsupported encrypted backup format');
    }
    final Uint8List salt = base64Decode(envelope['salt'] as String);
    final Uint8List cipherBytes = base64Decode(envelope['payload'] as String);
    final String expectedMac = envelope['mac'] as String;

    final List<int> key = _deriveKey(passphrase, salt);
    final String actualMac = _computeMac(key, salt, cipherBytes);
    if (actualMac != expectedMac) {
      throw const FormatException('Incorrect passphrase or tampered backup file');
    }
    final Uint8List plainBytes = _xorStream(cipherBytes, key, salt);
    return utf8.decode(plainBytes);
  }

  static List<int> _deriveKey(String passphrase, Uint8List salt) {
    List<int> block = sha256.convert([...utf8.encode(passphrase), ...salt]).bytes;
    for (int i = 0; i < 4096; i++) {
      block = sha256.convert([...block, ...salt]).bytes;
    }
    return block;
  }

  static Uint8List _xorStream(Uint8List input, List<int> key, Uint8List salt) {
    final Uint8List out = Uint8List(input.length);
    List<int> keystream = <int>[];
    int counter = 0;
    int streamOffset = 0;

    for (int i = 0; i < input.length; i++) {
      if (streamOffset >= keystream.length) {
        keystream = sha256.convert([...key, ...salt, counter & 0xff, (counter >> 8) & 0xff]).bytes;
        counter++;
        streamOffset = 0;
      }
      out[i] = input[i] ^ keystream[streamOffset++];
    }
    return out;
  }

  static String _computeMac(List<int> key, Uint8List salt, Uint8List cipher) {
    final Hmac hmac = Hmac(sha256, key);
    return hmac.convert([...salt, ...cipher]).toString();
  }
}
