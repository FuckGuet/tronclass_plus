import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/auth/saved_account_storage.dart';
import 'package:tronclass/data/model/tron_org.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/tronclass.dart';

void main() {
  group('TronOrg', () {
    test('populates public cloud apiUrl and ntfUrl by area', () {
      final org = TronOrg.fromJson({
        'id': '1000000006',
        'orgName': '公有云测试学校',
        'area': 'cn',
        'isPublic': true,
      });

      expect(org, isNotNull);
      expect(org!.apiUrl, 'https://tronclass.com.cn');
      expect(org.ntfUrl, 'https://tronclass.com.cn/ntf');
      expect(org.orgKey, 'tronclass.com.cn#1000000006');
      expect(org.supportsPasswordLogin, isTrue);
      expect(org.requiresCaptcha, isTrue);
    });

    test('distinguishes two public cloud schools on the same host', () {
      final orgA = TronOrg.fromJson({
        'id': '1001',
        'orgName': '学校A',
        'area': 'cn',
        'isPublic': true,
      })!;
      final orgB = TronOrg.fromJson({
        'id': '1002',
        'orgName': '学校B',
        'area': 'cn',
        'isPublic': true,
      })!;

      expect(orgA.orgKey, isNot(equals(orgB.orgKey)));
      expect(orgA == orgB, isFalse);
    });

    test('strips trailing slash from independent apiUrl', () {
      final org = TronOrg.fromJson({
        'id': 1,
        'orgName': '独立部署学校',
        'apiUrl': 'https://courses.example.edu.cn/',
        'identityConfig': {
          'auth-server-url': 'https://id.example.edu.cn/auth/',
          'realm': 'example',
          'resource': 'TronClassApp',
        },
      })!;

      expect(org.apiUrl, 'https://courses.example.edu.cn');
      expect(org.supportsIdentityLogin, isTrue);
      expect(
        org.identityConfig!.tokenEndpoint,
        'https://id.example.edu.cn/auth/realms/example/protocol/openid-connect/token',
      );
    });
  });

  group('SavedAccount', () {
    test('matches only when both username and org match', () {
      final orgA = TronOrg.fromJson({
        'id': '1001',
        'orgName': '学校A',
        'area': 'cn',
        'isPublic': true,
      })!;
      final orgB = TronOrg.fromJson({
        'id': '1002',
        'orgName': '学校B',
        'area': 'cn',
        'isPublic': true,
      })!;

      final account = SavedAccount(
        username: '20230001',
        org: orgA,
        loginMethod: LoginMethod.password,
        updatedAt: DateTime(2026),
      );

      expect(account.matches('20230001', orgA), isTrue);
      expect(account.matches('20230001', orgB), isFalse);
      expect(account.matches('20230002', orgA), isFalse);
    });
  });

  group('TronClassService.loginTypeOf', () {
    test('resolves unified, email and user_no login types', () {
      final unifiedOrg = TronOrg(
        id: '10',
        orgName: 'Unified',
        apiUrl: 'https://tronclass.com.cn',
        accountType: 'unified',
      );
      expect(
        TronClassService.loginTypeOf(unifiedOrg, '20230001@example.com'),
        'unified',
      );

      expect(
        TronClassService.loginTypeOf(AppOrg.guet, 'stu@guet.edu.cn'),
        'email',
      );
      expect(
        TronClassService.loginTypeOf(AppOrg.guet, '20230001'),
        'user_no',
      );
    });
  });
}
