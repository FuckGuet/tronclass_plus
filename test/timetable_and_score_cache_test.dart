import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/data/score_snapshot_storage.dart';
import 'package:tronclass/full/data/timetable_cache_storage.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/path.dart';

void main() {
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_cache_test_');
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
    await networkCacheStorage.erase();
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

  group('TimetableCacheStorage', () {
    test('saves and isolates timetable cache by account and date', () async {
      final date1 = DateTime(2026, 9, 14);
      final date2 = DateTime(2026, 9, 15);
      await TimetableCacheStorage.save('org#1|u1', date1, [
        TronTimetableEntry(
          courseId: 10,
          courseName: '高等数学',
          startTime: '08:00',
          endTime: '09:40',
          location: '花江教一 101',
          weekDay: 1,
          date: date1,
        ),
      ]);

      final snap = TimetableCacheStorage.load('org#1|u1', date1);
      expect(snap, isNotNull);
      expect(snap!.entries.length, 1);
      expect(snap.entries.first.courseName, '高等数学');
      expect(snap.entries.first.location, '花江教一 101');

      expect(TimetableCacheStorage.load('org#1|u1', date2), isNull);
      expect(TimetableCacheStorage.load('org#2|u1', date1), isNull);
    });
  });

  group('ScoreSnapshotStorage', () {
    test('detects newly published and changed scores after baseline', () async {
      const initial = TronCourseScoreSummary(
        totalScore: 80.0,
        items: [
          TronScoreItem(title: '实验1', category: 'homework', score: 90.0),
          TronScoreItem(title: '期中', category: 'exam', score: null),
        ],
      );

      // 首次建立快照不应触发变动提示
      final first = await ScoreSnapshotStorage.compareAndSave(
        'org#1|u1',
        42,
        initial,
      );
      expect(first.changedCount, 0);

      // 无变动时返回 0
      final same = await ScoreSnapshotStorage.compareAndSave(
        'org#1|u1',
        42,
        initial,
      );
      expect(same.changedCount, 0);

      // 新增成绩与总评变动应被检出
      const updated = TronCourseScoreSummary(
        totalScore: 86.5,
        items: [
          TronScoreItem(title: '实验1', category: 'homework', score: 90.0),
          TronScoreItem(title: '期中', category: 'exam', score: 88.0),
        ],
      );
      final diff = await ScoreSnapshotStorage.compareAndSave(
        'org#1|u1',
        42,
        updated,
      );
      expect(diff.changedCount, 2);
      expect(diff.changedTitles, containsAll(['总评成绩', '期中']));
    });
  });
}
