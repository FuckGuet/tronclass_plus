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

class _FakeNotificationApi extends TronFullApiService {
  List<TronNotificationItem> serverNotifications = const [];
  int serverUnreadCount = 0;

  @override
  Future<TronUserProfile> getProfile() async =>
      const TronUserProfile(id: 101, name: '测试同学', userNo: '20260001');

  @override
  Future<List<TronNotificationItem>> getNotifications({
    required int userId,
    int limit = 20,
    int offset = 0,
    List<String> types = const [],
  }) async => serverNotifications;

  @override
  Future<int> getUnreadNotificationCount(int userId) async => serverUnreadCount;

  @override
  Future<bool> markNotificationItemRead(
    int userId,
    String notificationId,
  ) async => false;

  @override
  Future<bool> markNotificationsRead(
    int userId, {
    List<String> types = const [],
  }) async => false;
}

void main() {
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_notif_read_');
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

  setUp(() async {
    await networkCacheStorage.erase();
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

  test('单条已读立即减 1，重新拉取不反弹', () async {
    final api = _FakeNotificationApi();
    final t1 = DateTime.now().subtract(const Duration(minutes: 10));
    final t2 = DateTime.now().subtract(const Duration(minutes: 5));
    api.serverNotifications = [
      TronNotificationItem(
        id: 'n1',
        type: 'bulletin',
        title: '公告一',
        createdAt: t1,
        isRead: false,
      ),
      TronNotificationItem(
        id: 'n2',
        type: 'homework',
        title: '作业二',
        createdAt: t2,
        isRead: false,
      ),
    ];
    api.serverUnreadCount = 2;

    final controller = FullShellController(
      api: api,
      isLoggedInProvider: () => true,
    );
    controller.isLoggedIn.value = true;
    await controller.loadNotifications();
    expect(controller.unreadCount.value, 2);

    await controller.markNotificationRead(controller.notifications.first);
    expect(controller.notifications.first.isRead, isTrue);
    expect(controller.unreadCount.value, 1);

    // 模拟服务端未同步，重新拉取仍不反弹
    await controller.loadNotifications();
    expect(controller.notifications.first.isRead, isTrue);
    expect(controller.notifications.last.isRead, isFalse);
    expect(controller.unreadCount.value, 1);
  });

  test('全部已读立即归零，即便服务端仍返回旧未读数也不反弹', () async {
    final api = _FakeNotificationApi();
    final now = DateTime.now();
    api.serverNotifications = [
      TronNotificationItem(
        id: 'a1',
        type: 'bulletin',
        title: '旧公告',
        createdAt: now.subtract(const Duration(hours: 2)),
        isRead: false,
      ),
      TronNotificationItem(
        id: 'a2',
        type: 'exam',
        title: '旧测验',
        createdAt: now.subtract(const Duration(hours: 1)),
        isRead: false,
      ),
    ];
    api.serverUnreadCount = 5;

    final controller = FullShellController(
      api: api,
      isLoggedInProvider: () => true,
    );
    controller.isLoggedIn.value = true;
    await controller.loadNotifications();
    expect(controller.unreadCount.value, 5);

    await controller.markAllNotificationsRead();
    expect(controller.unreadCount.value, 0);
    expect(controller.notifications.every((n) => n.isRead), isTrue);

    await controller.loadNotifications();
    expect(controller.unreadCount.value, 0);
    expect(controller.notifications.every((n) => n.isRead), isTrue);
  });

  test('全部已读水位线之后的新通知会重新亮起红点', () async {
    final api = _FakeNotificationApi();
    final oldTime = DateTime.now().subtract(const Duration(minutes: 30));
    api.serverNotifications = [
      TronNotificationItem(
        id: 'old1',
        type: 'bulletin',
        title: '历史公告',
        createdAt: oldTime,
        isRead: false,
      ),
    ];
    api.serverUnreadCount = 1;

    final controller = FullShellController(
      api: api,
      isLoggedInProvider: () => true,
    );
    controller.isLoggedIn.value = true;
    await controller.loadNotifications();
    await controller.markAllNotificationsRead();
    expect(controller.unreadCount.value, 0);

    // 晚于水位线的新通知到达
    api.serverNotifications = [
      TronNotificationItem(
        id: 'new1',
        type: 'rollcall',
        title: '新签到通知',
        createdAt: DateTime.now().add(const Duration(seconds: 5)),
        isRead: false,
      ),
      TronNotificationItem(
        id: 'old1',
        type: 'bulletin',
        title: '历史公告',
        createdAt: oldTime,
        isRead: false,
      ),
    ];
    api.serverUnreadCount = 2;

    await controller.loadNotifications();
    expect(controller.unreadCount.value, 1);
    expect(controller.notifications.first.isRead, isFalse);
    expect(controller.notifications.last.isRead, isTrue);
  });
}
