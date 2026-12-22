import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/home_tab.dart';
import 'package:tronclass/main.dart';
import 'package:tronclass/path.dart';

class _EmptyAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({
        'id': 1,
        'name': '测试同学',
        'courses': [],
        'visited_courses': [],
        'todo_list': [],
        'bulletins': [],
        'notifications': [],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_full_widget_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    applicationSupportDirectory = tempDir;
    getStorage = GetStorage('GetStorage', tempDir.path);
    networkCacheStorage = GetStorage('NetworkCache', tempDir.path);
    await getStorage.initStorage;
    await networkCacheStorage.initStorage;
    ChangkeClient.getInstance();
  });

  tearDown(() {
    FullModeConfig.setBehaviorForTest(null);
    Get.reset();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('home screen retains rollcall cards and shows full native button', (tester) async {
    await tester.pumpWidget(const TronClassPlusApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('扫码'), findsOneWidget);
    expect(find.text('签到'), findsOneWidget);
    expect(find.text('进入畅课完整功能'), findsOneWidget);
  });

  testWidgets('FullHomeTab hides rollcall shortcut in hide mode and shows in bridge mode', (tester) async {
    final dio = Dio()..httpClientAdapter = _EmptyAdapter();
    final api = TronFullApiService(dio: dio);

    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.hide);
    final hideCtrl = Get.put(FullShellController(api: api));
    await tester.pumpWidget(
      GetMaterialApp(home: Scaffold(body: FullHomeTab(controller: hideCtrl))),
    );
    await tester.pumpAndSettle();
    expect(find.text('我的课表'), findsOneWidget);
    expect(find.text('签到(Plus)'), findsNothing);

    Get.reset();
    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.bridge);
    final bridgeCtrl = Get.put(FullShellController(api: api));
    await tester.pumpWidget(
      GetMaterialApp(home: Scaffold(body: FullHomeTab(controller: bridgeCtrl))),
    );
    await tester.pumpAndSettle();
    expect(find.text('我的课表'), findsOneWidget);
    expect(find.text('签到(Plus)'), findsOneWidget);
  });
}
