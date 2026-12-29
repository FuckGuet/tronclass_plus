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
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/course_detail_page.dart';
import 'package:tronclass/full/pages/course_subpages.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/home_tab.dart';
import 'package:tronclass/full/pages/profile_edit_page.dart';
import 'package:tronclass/full/pages/profile_tab.dart';
import 'package:tronclass/main.dart';
import 'package:tronclass/path.dart';

class _RawResponseAdapter implements HttpClientAdapter {
  _RawResponseAdapter(this.handler);

  final Future<(int, Object?)> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final res = await handler(options);
    return ResponseBody.fromString(
      jsonEncode(res.$2),
      res.$1,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.handler);

  final Object? Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(handler(options)),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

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
        'rollcalls': [],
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
    await getStorage.save();
    await networkCacheStorage.save();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('root app renders unified TronClass-style home and 4 tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const TronClassPlusApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('扫码'), findsOneWidget);
    expect(find.text('签到'), findsOneWidget);
    expect(find.text('最近访问'), findsOneWidget);
    expect(find.text('待办事项'), findsOneWidget);
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('课程'), findsOneWidget);
    expect(find.text('通知'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });

  testWidgets('FullHomeTab renders TronClass actions and quick entries when logged in', (
    tester,
  ) async {
    final dio = Dio()..httpClientAdapter = _EmptyAdapter();
    final api = TronFullApiService(dio: dio);
    final ctrl = Get.put(
      FullShellController(api: api, isLoggedInProvider: () => true),
    );

    await tester.pumpWidget(
      GetMaterialApp(home: Scaffold(body: FullHomeTab(controller: ctrl))),
    );
    await tester.pumpAndSettle();

    expect(find.text('扫码'), findsOneWidget);
    expect(find.text('签到'), findsOneWidget);
    expect(find.text('我的课表'), findsOneWidget);
    expect(find.text('全部待办'), findsOneWidget);
    expect(find.text('加入课程'), findsOneWidget);
    expect(find.text('签到记录'), findsOneWidget);
  });

  testWidgets('FullProfileTab renders integrated Plus feature entries', (
    tester,
  ) async {
    final dio = Dio()..httpClientAdapter = _EmptyAdapter();
    final api = TronFullApiService(dio: dio);
    final ctrl = Get.put(
      FullShellController(api: api, isLoggedInProvider: () => false),
    );

    await tester.pumpWidget(
      GetMaterialApp(home: FullProfileTab(controller: ctrl)),
    );
    await tester.pumpAndSettle();

    expect(find.text('在线签到'), findsOneWidget);
    expect(find.text('扫码签到'), findsOneWidget);
    expect(find.text('本地签到记录'), findsOneWidget);
    expect(find.text('管理与切换账号'), findsOneWidget);
    expect(find.text('数据备份与恢复'), findsOneWidget);
  });

  testWidgets('CourseDetailPage mirrors original TronClass 3 groups and zh-Hans nav items', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final dio = Dio()..httpClientAdapter = _EmptyAdapter();
    final api = TronFullApiService(dio: dio);
    const course = TronCourse(
      id: 101,
      name: '软件工程导论',
      courseCode: 'SE101',
    );

    await tester.pumpWidget(
      GetMaterialApp(
        home: CourseDetailPage(course: course, api: api),
      ),
    );
    await tester.pumpAndSettle();

    // 3 exact original TronClass groups
    expect(find.text('课程信息'), findsWidgets);
    expect(find.text('课件活动'), findsOneWidget);
    expect(find.text('教学成果'), findsOneWidget);

    for (final label in [
      '章节',
      '公告',
      '班级成员',
      '课件',
      '作业',
      '测试',
      '讨论',
      '互动',
      '点名记录',
      '问卷',
      '分组学习',
      '直播',
      '练习本',
      '课堂报告',
      '成绩',
      '学习分析',
      '课堂表现',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('CourseDetailPage filters unsupported extension_app nav-setting entry', (
    tester,
  ) async {
    final dio = Dio()
      ..httpClientAdapter = _JsonAdapter((options) {
        if (options.path.contains('/nav-setting')) {
          return [
            {'type': 'content', 'parent': 'info', 'disabled': false},
            {'type': 'extension_app', 'parent': 'info', 'disabled': false},
            {'type': 'bulletin', 'parent': 'info', 'disabled': false},
            {'type': 'classroom', 'parent': 'material', 'disabled': false},
          ];
        }
        return {
          'id': 1,
          'name': '测试同学',
          'bulletins': [],
          'homework_activities': [],
          'exams': [],
        };
      });
    final api = TronFullApiService(dio: dio);
    const course = TronCourse(
      id: 102,
      name: '操作系统',
      courseCode: 'OS101',
    );

    await tester.pumpWidget(
      GetMaterialApp(
        home: CourseDetailPage(course: course, api: api),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('章节'), findsOneWidget);
    expect(find.text('公告'), findsOneWidget);
    expect(find.text('互动'), findsOneWidget);
    expect(find.text('extension_app'), findsNothing);
  });

  testWidgets('CoursewarePage supports batch selection, skip, failure summary and retry', (
    tester,
  ) async {
    var fail203 = true;
    final postedPaths = <String>[];
    final postedPayloads = <String, dynamic>{};

    final dio = Dio()
      ..httpClientAdapter = _RawResponseAdapter((options) async {
        final path = options.path;
        if (path.contains('/courses/103/activities')) {
          return (
            200,
            {
              'activities': [
                {
                  'id': 201,
                  'title': '第一章课件',
                  'type': 'material',
                  'uploads': [
                    {'id': 9001, 'name': 'ch1.pdf', 'size': 1024},
                  ],
                },
                {
                  'id': 202,
                  'title': '已完成页面',
                  'type': 'page',
                },
                {
                  'id': 203,
                  'title': '参考外链',
                  'type': 'web_link',
                },
              ],
            },
          );
        }
        if (path.contains('/course/103/activity-reads-for-user')) {
          return (
            200,
            {
              'activity_reads': [
                {'activity_id': 202, 'completeness': 'full'},
              ],
            },
          );
        }
        if (path.contains('/api/course/activities-read/')) {
          postedPaths.add(path);
          postedPayloads[path] = options.data;
          if (path.endsWith('/203') && fail203) {
            fail203 = false;
            return (500, {'msg': '服务暂不可用'});
          }
          return (200, {'ok': true});
        }
        return (200, {});
      });

    final api = TronFullApiService(dio: dio);
    const course = TronCourse(
      id: 103,
      name: '计算机网络',
      courseCode: 'CN101',
    );

    await tester.pumpWidget(
      GetMaterialApp(
        home: CoursewarePage(api: api, course: course),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('批量上报'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全选本页'));
    await tester.pumpAndSettle();
    expect(find.text('上报已完成 (3)'), findsOneWidget);

    await tester.tap(find.text('上报已完成 (3)'));
    await tester.pumpAndSettle();

    expect(
      postedPaths.any((p) => p.endsWith('/activities-read/201')),
      isTrue,
    );
    expect(
      postedPaths.any((p) => p.endsWith('/activities-read/202')),
      isFalse,
    );
    expect(
      postedPaths.any((p) => p.endsWith('/activities-read/203')),
      isTrue,
    );
    final payload201 = postedPayloads.entries
        .firstWhere((e) => e.key.endsWith('/activities-read/201'))
        .value;
    expect(payload201, isA<Map>());
    expect((payload201 as Map)['upload_id'], 9001);

    expect(find.text('成功 1 / 跳过 1 / 失败 1'), findsOneWidget);
    expect(find.text('#203 参考外链：服务暂不可用'), findsOneWidget);
    expect(find.text('重试失败项'), findsOneWidget);

    await tester.tap(find.text('重试失败项'));
    await tester.pumpAndSettle();

    expect(find.text('成功 1 / 跳过 0 / 失败 0'), findsOneWidget);
    expect(find.text('重试失败项'), findsNothing);
  });

  testWidgets('ProfileEditPage renders avatar upload action', (tester) async {
    final dio = Dio()..httpClientAdapter = _EmptyAdapter();
    final api = TronFullApiService(dio: dio);
    final ctrl = Get.put(
      FullShellController(api: api, isLoggedInProvider: () => false),
    );

    await tester.pumpWidget(
      GetMaterialApp(home: ProfileEditPage(controller: ctrl)),
    );
    await tester.pumpAndSettle();

    expect(find.text('个人资料与头像'), findsOneWidget);
    expect(find.text('更换头像'), findsOneWidget);
    expect(find.text('姓名'), findsOneWidget);
    expect(find.text('邮箱'), findsOneWidget);
    expect(find.text('手机号'), findsOneWidget);
  });
}
