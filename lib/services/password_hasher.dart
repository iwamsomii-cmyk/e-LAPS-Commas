import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Nywila haihifadhiwi wazi. Tunahifadhi salt + hash (SHA-256 mara 10,000).
class PasswordHasher {
  static String newSalt() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String hash(String password, String salt) {
    final saltBytes = utf8.encode(salt);
    List<int> bytes = utf8.encode('$salt:$password');
    for (var i = 0; i < 10000; i++) {
      bytes = sha256.convert([...bytes, ...saltBytes]).bytes;
    }
    return base64Url.encode(bytes);
  }

  static bool verify(String password, String salt, String expectedHash) =>
      hash(password, salt) == expectedHash;
}
