import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/data/downloaded_files_storage.dart';
import 'package:tronclass/path.dart';

void main() {
  late Directory tempDir;
  late Directory downloadsDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('tronclass_downloads_test_');
    downloadsDir = Directory('${tempDir.path}/tronclass_downloads');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    applicationSupportDirectory = tempDir;
    getStorage = GetStorage('GetStorage', tempDir.path);
    networkCacheStorage = GetStorage('NetworkCache', tempDir.path);
    await getStorage.initStorage;
    await networkCacheStorage.initStorage;
    DownloadedFilesStorage.downloadsDirOverride = downloadsDir;
  });

  tearDown(() async {
    await DownloadedFilesStorage.clearAll();
  });

  tearDownAll(() async {
    DownloadedFilesStorage.downloadsDirOverride = null;
    await getStorage.save();
    await networkCacheStorage.save();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DownloadedFilesStorage', () {
    test('inferMimeType maps common extensions accurately', () {
      expect(
        DownloadedFilesStorage.inferMimeType('report.docx'),
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      );
      expect(
        DownloadedFilesStorage.inferMimeType('slides.PPTX'),
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      );
      expect(
        DownloadedFilesStorage.inferMimeType('paper.pdf'),
        'application/pdf',
      );
      expect(
        DownloadedFilesStorage.inferMimeType('archive.zip'),
        'application/zip',
      );
      expect(
        DownloadedFilesStorage.inferMimeType('unknown.xyz'),
        'application/octet-stream',
      );
    });

    test('sanitizeFileName removes path traversal and illegal characters', () {
      expect(
        DownloadedFilesStorage.sanitizeFileName('../../evil:name*?.pdf'),
        'evil_name__.pdf',
      );
      expect(
        DownloadedFilesStorage.sanitizeFileName('a/b\\c"d<e>f|g.docx'),
        'a_b_c_d_e_f_g.docx',
      );
      expect(
        DownloadedFilesStorage.sanitizeFileName('   ...   '),
        'download_file',
      );
    });

    test('saveBytes writes file and auto-numbers duplicate names', () async {
      final first = await DownloadedFilesStorage.saveBytes(
        fileName: 'lecture.pdf',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        courseTitle: '数据结构',
        sourceLabel: '课件',
      );
      final second = await DownloadedFilesStorage.saveBytes(
        fileName: 'lecture.pdf',
        bytes: Uint8List.fromList([5, 6, 7, 8, 9]),
        courseTitle: '数据结构',
        sourceLabel: '课件',
      );

      expect(first.fileName, 'lecture.pdf');
      expect(second.fileName, 'lecture (1).pdf');
      expect(first.category, 'pdf');
      expect(File(first.localPath).existsSync(), isTrue);
      expect(File(second.localPath).existsSync(), isTrue);
      expect(File(first.localPath).readAsBytesSync(), [1, 2, 3, 4]);
      expect(File(second.localPath).readAsBytesSync(), [5, 6, 7, 8, 9]);
      expect(DownloadedFilesStorage.cachedCount(), 2);
    });

    test('listExisting returns newest first and prunes missing files', () async {
      final older = await DownloadedFilesStorage.saveBytes(
        fileName: 'a.doc',
        bytes: Uint8List.fromList([1]),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final newer = await DownloadedFilesStorage.saveBytes(
        fileName: 'b.pptx',
        bytes: Uint8List.fromList([2]),
      );

      final initial = await DownloadedFilesStorage.listExisting();
      expect(initial.map((e) => e.id).toList(), [newer.id, older.id]);

      // 模拟外部删掉本地文件
      await File(older.localPath).delete();
      final pruned = await DownloadedFilesStorage.listExisting();
      expect(pruned.length, 1);
      expect(pruned.first.id, newer.id);
      expect(DownloadedFilesStorage.cachedCount(), 1);
    });

    test('deleteRecord removes both local file and metadata', () async {
      final record = await DownloadedFilesStorage.saveBytes(
        fileName: 'note.txt',
        bytes: Uint8List.fromList([10, 20, 30]),
      );
      expect(File(record.localPath).existsSync(), isTrue);
      expect(DownloadedFilesStorage.cachedCount(), 1);

      await DownloadedFilesStorage.deleteRecord(record);
      expect(File(record.localPath).existsSync(), isFalse);
      expect(DownloadedFilesStorage.cachedCount(), 0);
      expect(await DownloadedFilesStorage.listExisting(), isEmpty);
    });

    test('clearAll removes all files and metadata records', () async {
      final r1 = await DownloadedFilesStorage.saveBytes(
        fileName: 'one.pdf',
        bytes: Uint8List.fromList([1]),
      );
      final r2 = await DownloadedFilesStorage.saveBytes(
        fileName: 'two.zip',
        bytes: Uint8List.fromList([2]),
      );

      await DownloadedFilesStorage.clearAll();
      expect(File(r1.localPath).existsSync(), isFalse);
      expect(File(r2.localPath).existsSync(), isFalse);
      expect(DownloadedFilesStorage.cachedCount(), 0);
      expect(await DownloadedFilesStorage.listExisting(), isEmpty);
    });
  });
}
