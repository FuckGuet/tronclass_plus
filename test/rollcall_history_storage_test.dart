import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/data/rollcall_history_storage.dart';
import 'package:tronclass/path.dart';

void main() {
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_history_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    applicationSupportDirectory = tempDir;
    getStorage = GetStorage('GetStorage', tempDir.path);
    networkCacheStorage = GetStorage('NetworkCache', tempDir.path);
    await getStorage.initStorage;
    await networkCacheStorage.initStorage;
  });

  tearDown(() async {
    await RollcallHistoryStorage.clear();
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

  group('RollcallHistoryStorage', () {
    test('records entries in reverse chronological order', () async {
      await RollcallHistoryStorage.record(
        type: RollcallHistoryType.qr,
        rollcallId: '101',
        success: true,
        message: '签到成功',
        username: '20230001',
        orgName: '测试学校',
        createdAt: DateTime(2026, 9, 10, 8, 0),
      );
      await RollcallHistoryStorage.record(
        type: RollcallHistoryType.number,
        rollcallId: '102',
        success: true,
        message: '签到成功',
        detail: '签到码 1234',
        username: '20230001',
        orgName: '测试学校',
        createdAt: DateTime(2026, 9, 10, 9, 0),
      );

      final all = RollcallHistoryStorage.loadAll();
      expect(all.length, 2);
      expect(all.first.rollcallId, '102');
      expect(all.first.detail, '签到码 1234');
      expect(all.first.typeLabel, '数字签到');
      expect(all.last.rollcallId, '101');
    });

    test('caps stored entries at maxEntries (100)', () async {
      final base = DateTime(2026, 9, 10, 8, 0);
      for (var i = 0; i < 105; i++) {
        await RollcallHistoryStorage.record(
          type: RollcallHistoryType.radar,
          rollcallId: '$i',
          success: true,
          message: '签到成功',
          username: '20230001',
          orgName: '测试学校',
          createdAt: base.add(Duration(minutes: i)),
        );
      }

      final all = RollcallHistoryStorage.loadAll();
      expect(all.length, RollcallHistoryStorage.maxEntries);
      expect(all.first.rollcallId, '104');
      expect(all.last.rollcallId, '5');
    });

    test('supports removeById and clear', () async {
      await RollcallHistoryStorage.record(
        type: RollcallHistoryType.qr,
        rollcallId: '201',
        success: false,
        message: '二维码已过期',
        username: '20230001',
        orgName: '测试学校',
        createdAt: DateTime(2026, 9, 10, 10, 0),
      );

      final initial = RollcallHistoryStorage.loadAll();
      expect(initial.length, 1);

      await RollcallHistoryStorage.removeById(initial.first.id);
      expect(RollcallHistoryStorage.loadAll(), isEmpty);
    });
  });
}
