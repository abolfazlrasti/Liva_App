// Liva encrypted backup format (.liv), v2.
//
//   magic(4) "LIV2" | salt(16) | nonce(12) | ciphertext | tag(16)
//
// Payload: gzip(text), encrypted with AES-256-GCM. The key comes from the
// user's password (Argon2id). The 32-byte header is authenticated too.

import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

enum BackupError {
  wrongExtension,
  notLivaFile,
  oldVersion,
  wrongPassword,
  invalidData,
  tooLarge,
}

class BackupException implements Exception {
  const BackupException(this.error);
  final BackupError error;

  @override
  String toString() => 'BackupException(${error.name})';
}

abstract final class LivCrypto {
  static const int minPasswordLength = 8;
  static const int maxFileBytes = 20 * 1024 * 1024;

  static const List<int> _magic = [0x4C, 0x49, 0x56, 0x32]; // LIV2
  static const int _headerLength = 32;
  static const int _tagLength = 16;

  /// Cheap checks that run before the password is asked.
  static void checkHeader(Uint8List b) {
    if (b.length > maxFileBytes) {
      throw const BackupException(BackupError.tooLarge);
    }
    // "LIV1" is the old, unencrypted format.
    if (b.length >= 4 &&
        b[0] == 0x4C &&
        b[1] == 0x49 &&
        b[2] == 0x56 &&
        b[3] == 0x31) {
      throw const BackupException(BackupError.oldVersion);
    }
    if (b.length < _headerLength + _tagLength) {
      throw const BackupException(BackupError.notLivaFile);
    }
    for (var i = 0; i < _magic.length; i++) {
      if (b[i] != _magic[i]) {
        throw const BackupException(BackupError.notLivaFile);
      }
    }
  }

  // The heavy work runs in another isolate so the UI does not freeze.
  static Future<Uint8List> seal(String text, String password) {
    final secret = _normalize(password);
    return Isolate.run(() => _seal(text, secret));
  }

  static Future<String> open(Uint8List bytes, String password) async {
    checkHeader(bytes);
    final secret = _normalize(password);
    try {
      return await Isolate.run(() => _open(bytes, secret));
    } catch (_) {
      // A wrong password and a modified file look the same on purpose.
      throw const BackupException(BackupError.wrongPassword);
    }
  }

  static Future<SecretKey> _key(String password, List<int> salt) {
    return Argon2id(
      memory: 19456, // KiB
      iterations: 2,
      parallelism: 1,
      hashLength: 32,
    ).deriveKeyFromPassword(password: password, nonce: salt);
  }

  static Future<Uint8List> _seal(String text, String password) async {
    final random = Random.secure();
    final header = Uint8List(_headerLength)..setAll(0, _magic);
    for (var i = 4; i < _headerLength; i++) {
      header[i] = random.nextInt(256);
    }

    final box = await AesGcm.with256bits().encrypt(
      gzip.encode(utf8.encode(text)),
      secretKey: await _key(password, header.sublist(4, 20)),
      nonce: header.sublist(20, 32),
      aad: header,
    );

    return Uint8List.fromList([...header, ...box.cipherText, ...box.mac.bytes]);
  }

  static Future<String> _open(Uint8List bytes, String password) async {
    final header = bytes.sublist(0, _headerLength);
    final box = SecretBox(
      bytes.sublist(_headerLength, bytes.length - _tagLength),
      nonce: header.sublist(20, 32),
      mac: Mac(bytes.sublist(bytes.length - _tagLength)),
    );
    final clear = await AesGcm.with256bits().decrypt(
      box,
      secretKey: await _key(password, header.sublist(4, 20)),
      aad: header,
    );
    return utf8.decode(gzip.decode(clear));
  }

  // Persian and Arabic keyboards send different codes for the same letters and
  // digits, so they are unified before the key is made.
  static String _normalize(String s) {
    return String.fromCharCodes(
      s.runes.map((c) {
        if (c == 0x064A) return 0x06CC; // Arabic yeh
        if (c == 0x0643) return 0x06A9; // Arabic kaf
        if (c >= 0x06F0 && c <= 0x06F9) return c - 0x06F0 + 0x30;
        if (c >= 0x0660 && c <= 0x0669) return c - 0x0660 + 0x30;
        return c;
      }),
    );
  }
}
