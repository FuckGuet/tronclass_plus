import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/export.dart';
import 'package:tronclass/data/backup/backup_service.dart';

void main() {
  group('BackupService envelope encryption', () {
    final samplePayload = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'exportedAt': '2026-09-10T10:00:00.000Z',
          'storage': {'lastLoginUsername': '20230001'},
          'cookies': {'tronclass.com.cn#1/20230001/cookies': 'AQID'},
        }),
      ),
    );

    test('round-trips v2 encrypted backup', () {
      final encrypted = BackupService.encryptEnvelopeForTest(
        'correct-horse-battery-staple',
        samplePayload,
        iterations: 10000,
      );
      final envelope =
          jsonDecode(utf8.decode(encrypted)) as Map<String, dynamic>;
      expect(envelope['format'], BackupService.formatTag);
      expect(envelope['version'], BackupService.formatVersion);

      final decrypted = BackupService.decryptEnvelopeForTest(
        encrypted,
        'correct-horse-battery-staple',
      );
      expect(decrypted['storage']['lastLoginUsername'], '20230001');
      expect(
        decrypted['cookies']['tronclass.com.cn#1/20230001/cookies'],
        'AQID',
      );
    });

    test('rejects wrong password', () {
      final encrypted = BackupService.encryptEnvelopeForTest(
        'secret-1',
        samplePayload,
        iterations: 10000,
      );
      expect(
        () => BackupService.decryptEnvelopeForTest(encrypted, 'secret-2'),
        throwsA(isA<BackupException>()),
      );
    });

    test('detects tampering in payload, iv, or iterations', () {
      final encrypted = BackupService.encryptEnvelopeForTest(
        'secret-1',
        samplePayload,
        iterations: 10000,
      );
      final base = jsonDecode(utf8.decode(encrypted)) as Map<String, dynamic>;

      // Tamper payload
      final badPayload = Map<String, dynamic>.from(base);
      final cipherBytes = base64Decode('${base['payload']}');
      cipherBytes[0] ^= 0xff;
      badPayload['payload'] = base64Encode(cipherBytes);
      expect(
        () => BackupService.decryptEnvelopeForTest(
          Uint8List.fromList(utf8.encode(jsonEncode(badPayload))),
          'secret-1',
        ),
        throwsA(isA<BackupException>()),
      );

      // Tamper iv
      final badIv = Map<String, dynamic>.from(base);
      final ivBytes = base64Decode('${base['iv']}');
      ivBytes[0] ^= 0xff;
      badIv['iv'] = base64Encode(ivBytes);
      expect(
        () => BackupService.decryptEnvelopeForTest(
          Uint8List.fromList(utf8.encode(jsonEncode(badIv))),
          'secret-1',
        ),
        throwsA(isA<BackupException>()),
      );

      // Tamper iterations (outside allowed range & MAC mismatch)
      final badIter = Map<String, dynamic>.from(base);
      badIter['kdf'] = Map<String, dynamic>.from(base['kdf'] as Map)
        ..['iterations'] = 999999999;
      expect(
        () => BackupService.decryptEnvelopeForTest(
          Uint8List.fromList(utf8.encode(jsonEncode(badIter))),
          'secret-1',
        ),
        throwsA(isA<BackupException>()),
      );
    });

    test('rejects invalid JSON or unknown format', () {
      expect(
        () => BackupService.decryptEnvelopeForTest(
          Uint8List.fromList(utf8.encode('not-json')),
          'pw',
        ),
        throwsA(isA<BackupException>()),
      );

      final wrongFormat = Uint8List.fromList(
        utf8.encode(jsonEncode({'format': 'other', 'version': 1})),
      );
      expect(
        () => BackupService.decryptEnvelopeForTest(wrongFormat, 'pw'),
        throwsA(isA<BackupException>()),
      );
    });

    test('supports backward-compatible v1 backup envelopes', () {
      const password = 'legacy-password';
      const iterations = 10000;
      final salt = Uint8List.fromList(List.generate(16, (i) => i + 1));
      final iv = Uint8List.fromList(List.generate(16, (i) => i + 17));

      final derived = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
        ..init(Pbkdf2Parameters(salt, iterations, 64));
      final out = derived.process(Uint8List.fromList(utf8.encode(password)));
      final encKey = Uint8List.sublistView(out, 0, 32);
      final macKey = Uint8List.sublistView(out, 32);

      final cipher = PaddedBlockCipherImpl(
        PKCS7Padding(),
        CBCBlockCipher(AESEngine()),
      )..init(
        true,
        PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
          ParametersWithIV(KeyParameter(encKey), iv),
          null,
        ),
      );
      final cipherText = cipher.process(samplePayload);
      final hmac = HMac(SHA256Digest(), 64)..init(KeyParameter(macKey));
      final mac = hmac.process(cipherText);

      final v1Bytes = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'format': BackupService.formatTag,
            'version': 1,
            'kdf': {
              'algorithm': 'pbkdf2-hmac-sha256',
              'salt': base64Encode(salt),
              'iterations': iterations,
            },
            'cipher': 'aes-256-cbc',
            'iv': base64Encode(iv),
            'mac': base64Encode(mac),
            'payload': base64Encode(cipherText),
          }),
        ),
      );

      final decrypted = BackupService.decryptEnvelopeForTest(v1Bytes, password);
      expect(decrypted['storage']['lastLoginUsername'], '20230001');
    });
  });
}
