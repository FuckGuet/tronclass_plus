import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/data/service/login.dart';

void main() {
  test('CAS 以零 IV 解密 100 次，首块为 ASCII，整段为合法 UTF-8', () {
    const salt = '0123456789abcdef';
    const passwords = ['EnglishOnly', r'!@#$%^&*()_+-=', '中文密码123'];
    final cipher = encrypt.Encrypter(
      encrypt.AES(
        encrypt.Key.fromUtf8(salt),
        mode: encrypt.AESMode.cbc,
        padding: 'PKCS7',
      ),
    );
    final zeroIv = encrypt.IV(Uint8List(16));
    for (var i = 0; i < 100; i++) {
      final pw = passwords[i % passwords.length];
      final encoded = encryptPassword(pw, utf8.encode(salt));
      final bytes = cipher.decryptBytes(
        encrypt.Encrypted.fromBase64(encoded),
        iv: zeroIv,
      );
      expect(bytes.take(16), everyElement(lessThan(128)));
      final plaintext = utf8.decode(bytes, allowMalformed: false);
      expect(plaintext.substring(64), pw);
    }
  });
}
