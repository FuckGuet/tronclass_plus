import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/data/model/tron_org.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  tearDown(() => FullModeConfig.setBehaviorForTest(null));

  test('serves bundled assets, injects bridge, proxies API, and guards rollcall', () async {
    final assets = <String, Uint8List>{
      'assets/tronclass_web/index.html': Uint8List.fromList(
        utf8.encode('<!doctype html><html><head></head><body>OK</body></html>'),
      ),
      'assets/tronclass_web/js/app.js': Uint8List.fromList(
        utf8.encode('console.log("ok");'),
      ),
    };

    String? rotated;
    final adapter = _MockAdapter((opts) {
      return ResponseBody.fromString(
        jsonEncode({'ok': true, 'path': opts.path}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
          'x-session-id': ['new-sid-999'],
        },
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;

    const org = TronOrg(
      id: 42,
      orgName: '示例理工学院',
      apiUrl: 'https://tc.example.edu.cn',
      ntfUrl: 'https://tc.example.edu.cn/ntf',
    );

    final server = TronLocalAssetServer(
      assetLoader: (path) async => assets[path],
      dioProvider: () => dio,
      orgProvider: () => org,
      sessionProvider: () => 'sid-abc-123',
      usernameProvider: () => '20260001',
      profileProvider: () => const TronUserProfile(
        id: 77,
        name: '张三',
        userNo: '20260001',
      ),
      onSessionRotated: (sid) => rotated = sid,
    );

    final baseUrl = await server.ensureStarted();
    final http = HttpClient();
    try {
      // 1. index.html injects bridge script
      final idxReq = await http.getUrl(Uri.parse('$baseUrl/course/1/content'));
      final idxResp = await idxReq.close();
      final idxBody = await utf8.decodeStream(idxResp);
      expect(idxResp.statusCode, 200);
      expect(idxBody, contains('tronclass-plus-bridge.js'));

      // 2. dynamic bridge script hydrates switched account
      FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.hide);
      final brReq = await http.getUrl(Uri.parse('$baseUrl/tronclass-plus-bridge.js'));
      final brResp = await brReq.close();
      final brBody = await utf8.decodeStream(brResp);
      expect(brBody, contains('sid-abc-123'));
      expect(brBody, contains('示例理工学院'));
      expect(brBody, contains('张三'));
      expect(brBody, contains('ROLLCALL_MODE = "hide"'));

      // 3. static js mime type
      final jsReq = await http.getUrl(Uri.parse('$baseUrl/js/app.js'));
      final jsResp = await jsReq.close();
      expect(jsResp.statusCode, 200);
      expect(jsResp.headers.contentType?.mimeType, 'application/javascript');
      await jsResp.drain<void>();

      // 4. API reverse proxy forwards through Dio and syncs rotated session
      final apiReq = await http.getUrl(Uri.parse('$baseUrl/__tc_api/api/profile'));
      final apiResp = await apiReq.close();
      final apiBody = await utf8.decodeStream(apiResp);
      expect(apiResp.statusCode, 200);
      expect(apiBody, contains('"ok":true'));
      expect(adapter.lastRequest?.uri.toString(), 'https://tc.example.edu.cn/api/profile');
      expect(rotated, 'new-sid-999');

      // 5. rollcall API guard in hide mode
      final rcReq = await http.getUrl(Uri.parse('$baseUrl/__tc_api/api/radar/rollcalls'));
      final rcResp = await rcReq.close();
      final rcBody = await utf8.decodeStream(rcResp);
      expect(rcResp.statusCode, 200);
      expect(rcBody, '{"rollcalls":[]}');

      final rcPostReq = await http.postUrl(
        Uri.parse('$baseUrl/__tc_api/api/rollcall/5/answer_qr_rollcall'),
      );
      final rcPostResp = await rcPostReq.close();
      expect(rcPostResp.statusCode, HttpStatus.forbidden);
      await rcPostResp.drain<void>();

      // 6. path traversal blocked
      final travReq = await http.getUrl(Uri.parse('$baseUrl/..%2fsecret.txt'));
      final travResp = await travReq.close();
      expect(travResp.statusCode, HttpStatus.forbidden);
      await travResp.drain<void>();
    } finally {
      http.close(force: true);
      await server.stop();
    }
  });

  test('blocks cross-origin requests and supports darkMode injection', () async {
    final assets = <String, Uint8List>{
      'assets/tronclass_web/index.html': Uint8List.fromList(
        utf8.encode('<!doctype html><html><head></head><body>OK</body></html>'),
      ),
    };
    const org = TronOrg(
      id: 42,
      orgName: '示例理工学院',
      apiUrl: 'https://tc.example.edu.cn',
      ntfUrl: 'https://tc.example.edu.cn/ntf',
    );
    final server = TronLocalAssetServer(
      assetLoader: (path) async => assets[path],
      dioProvider: () => Dio()
        ..httpClientAdapter = _MockAdapter(
          (_) => ResponseBody.fromString('{"ok":true}', 200),
        ),
      orgProvider: () => org,
      sessionProvider: () => 'sid-xyz',
      usernameProvider: () => '20260002',
    );

    final baseUrl = await server.ensureStarted();
    final http = HttpClient();
    try {
      // 1. cross-origin request to bridge script is rejected
      final evilBridgeReq = await http.getUrl(
        Uri.parse('$baseUrl/tronclass-plus-bridge.js'),
      );
      evilBridgeReq.headers.set('Origin', 'https://evil.example.com');
      final evilBridgeResp = await evilBridgeReq.close();
      expect(evilBridgeResp.statusCode, HttpStatus.forbidden);
      await evilBridgeResp.drain<void>();

      // 2. cross-origin request to API proxy is rejected
      final evilApiReq = await http.getUrl(
        Uri.parse('$baseUrl/__tc_api/api/profile'),
      );
      evilApiReq.headers.set('Origin', 'https://evil.example.com');
      final evilApiResp = await evilApiReq.close();
      expect(evilApiResp.statusCode, HttpStatus.forbidden);
      await evilApiResp.drain<void>();

      // 3. same-origin request echoes exact baseUrl and reflects darkMode
      server.setDarkMode(true);
      final okReq = await http.getUrl(
        Uri.parse('$baseUrl/tronclass-plus-bridge.js'),
      );
      okReq.headers.set('Origin', baseUrl);
      final okResp = await okReq.close();
      final okBody = await utf8.decodeStream(okResp);
      expect(okResp.statusCode, HttpStatus.ok);
      expect(
        okResp.headers.value('access-control-allow-origin'),
        baseUrl,
      );
      expect(okBody, contains('"darkMode":true'));
    } finally {
      http.close(force: true);
      await server.stop();
    }
  });

  test('stops automatically after idleTimeout', () async {
    const org = TronOrg(
      id: 42,
      orgName: '示例理工学院',
      apiUrl: 'https://tc.example.edu.cn',
    );
    final server = TronLocalAssetServer(
      assetLoader: (_) async => null,
      dioProvider: () => Dio(),
      orgProvider: () => org,
      sessionProvider: () => 'sid-idle',
      usernameProvider: () => '20260003',
      idleTimeout: const Duration(milliseconds: 120),
    );

    await server.ensureStarted();
    expect(server.isRunning, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(server.isRunning, isFalse);
  });
}
