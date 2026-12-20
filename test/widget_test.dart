import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/main.dart';
import 'package:tronclass/path.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_test_');
    applicationSupportDirectory = tempDir;
    getStorage = GetStorage('GetStorage', tempDir.path);
    networkCacheStorage = GetStorage('NetworkCache', tempDir.path);
    await getStorage.initStorage;
    await networkCacheStorage.initStorage;
    ChangkeClient.getInstance();
  });

  tearDownAll(() async {
    Get.reset();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('App renders root page', (tester) async {
    await tester.pumpWidget(const TronClassPlusApp());
    await tester.pumpAndSettle();

    expect(find.byType(TronClassPlusApp), findsOneWidget);
  });
}
