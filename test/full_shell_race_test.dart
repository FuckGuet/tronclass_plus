import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/path.dart';

class _DelayedCoursesApi extends TronFullApiService {
  final Completer<List<TronCourse>> coursesCompleter =
      Completer<List<TronCourse>>();

  @override
  Future<List<TronCourse>> getMyCourses({
    List<int>? academicYearIds,
    List<int>? semesterIds,
    String? keyword,
  }) => coursesCompleter.future;

  @override
  Future<TronUserProfile> getProfile() async =>
      const TronUserProfile(id: 1, name: '测试用户', userNo: '20260001');

  @override
  Future<List<TronCourse>> getRecentlyVisitedCourses() async => const [];

  @override
  Future<List<TronTodoItem>> getTodos() async => const [];

  @override
  Future<List<TronBulletin>> getOrgBulletins() async => const [];

  @override
  Future<int> getOngoingRollcallCount() async => 0;

  @override
  Future<List<TronTermOption>> getAcademicYears() async => const [];

  @override
  Future<List<TronTermOption>> getSemesters() async => const [];

  @override
  Future<List<TronNotificationItem>> getNotifications({
    required int userId,
    int limit = 20,
    int offset = 0,
    List<String> types = const [],
  }) async => const [];

  @override
  Future<int> getUnreadNotificationCount(int userId) async => 0;
}

void main() {
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_race_test_');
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

  test('ignores stale course response after logout', () async {
    final api = _DelayedCoursesApi();
    final loggedIn = true.obs;
    final controller = FullShellController(
      api: api,
      isLoggedInProvider: () => loggedIn.value,
    );
    controller.isLoggedIn.value = true;

    final pendingLoad = controller.loadCourses();
    expect(controller.isLoadingCourses.value, isTrue);

    // 模拟在请求未返回时退出登录，触发代际递增与状态清空
    loggedIn.value = false;
    await controller.logoutCurrent();
    expect(controller.allCourses, isEmpty);
    expect(controller.isLoadingCourses.value, isFalse);

    // 旧账号请求延迟返回，不应污染已清空的状态
    api.coursesCompleter.complete([
      const TronCourse(id: 999, name: '旧账号课程'),
    ]);
    await pendingLoad;

    expect(controller.allCourses, isEmpty);
    expect(controller.isLoadingCourses.value, isFalse);
  });
}
