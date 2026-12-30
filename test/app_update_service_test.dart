import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/update/app_update_service.dart';

void main() {
  group('版本比较', () {
    final compare = AppUpdateService.compareVersions;
    test('按数字逐段比较，优先比较高位', () {
      expect(compare('2.0.10', '2.0.3'), greaterThan(0));
      expect(compare('2.1.0', '2.0.9'), greaterThan(0));
      expect(compare('2.99.9', '3.0.0'), lessThan(0));
      expect(compare('2.0', '2.0.1'), lessThan(0));
    });
    test('忽略空白、版本前缀、构建号和末尾零段', () {
      expect(compare('v2.0.4', '2.0.4'), 0);
      expect(compare(' V2.0.4+15 ', 'v2.0.4+16'), 0);
      expect(compare('2.1', '2.1.0'), 0);
    });
  });

  group('选择安装包', () {
    ReleaseAsset asset(String name) => ReleaseAsset(
      name: name,
      downloadUrl: 'https://github.com/$name',
      size: 100,
    );
    final pick = AppUpdateService.pickBestApkAsset;
    final checksum = asset('app-arm64-v8a.apk.sha256');
    final arm = asset('app-armeabi-v7a.apk');
    final arm64 = asset('app-arm64-v8a.apk');
    final universal = asset('app-universal.apk');
    final x64 = asset('app-x86_64.apk');
    final assets = [checksum, universal, arm, arm64, x64];

    test('按设备架构顺序匹配，而非发布顺序', () {
      expect(pick(assets, ['arm64-v8a', 'armeabi-v7a']), (arm64, 'arm64-v8a'));
      expect(pick(assets, ['armeabi-v7a']), (arm, 'armeabi-v7a'));
      expect(pick(assets, ['x86_64']), (x64, 'x86_64'));
    });
    test('无匹配时优先通用包，否则取首个安装包', () {
      expect(pick([arm, universal], ['x86_64']), (universal, 'universal'));
      expect(pick([checksum, arm], ['x86_64'])?.$1, arm);
      expect(pick(assets, []), (universal, 'universal'));
    });
    test('忽略非安装包和空列表', () {
      expect(pick([checksum], ['arm64-v8a']), isNull);
      expect(pick([], []), isNull);
    });
  });

  test('直连保留原始地址，镜像只添加前缀', () {
    const url = 'https://github.com/FuckGuet/tronclass_plus/releases/download/v2/app.apk';
    expect(AppUpdateService.buildDownloadUrl(url), url);
    expect(
      AppUpdateService.buildDownloadUrl(url, useMirror: true),
      'https://gh-proxy.org/$url',
    );
  });

  group('后台下载进度解析', () {
    test('解析 running 状态与字节数', () {
      final p = BackgroundDownloadProgress.fromMap({
        'status': 'running',
        'received': 1024,
        'total': 4096,
        'filePath': '',
        'reason': 0,
      });
      expect(p.status, 'running');
      expect(p.received, 1024);
      expect(p.total, 4096);
      expect(p.isRunning, isTrue);
      expect(p.isFinished, isFalse);
      expect(p.isSuccess, isFalse);
      expect(p.isFailed, isFalse);
    });

    test('解析 probing / verifying 状态与网速/线路信息', () {
      final probing = BackgroundDownloadProgress.fromMap({
        'status': 'probing',
        'received': 0,
        'total': 4096,
        'sourceLabel': '正在测速优选最快线路…',
      });
      expect(probing.isRunning, isTrue);
      expect(probing.isFinished, isFalse);
      expect(probing.sourceLabel, '正在测速优选最快线路…');

      final verifying = BackgroundDownloadProgress.fromMap({
        'status': 'verifying',
        'received': 4096,
        'total': 4096,
        'speed': 3984588,
        'sourceLabel': 'EdgeOne 加速',
      });
      expect(verifying.isRunning, isTrue);
      expect(verifying.isFinished, isFalse);
      expect(verifying.speedBytesPerSec, 3984588);
      expect(verifying.sourceLabel, 'EdgeOne 加速');
    });

    test('解析 successful 状态与文件路径', () {
      final p = BackgroundDownloadProgress.fromMap({
        'status': 'successful',
        'received': 4096,
        'total': 4096,
        'filePath': '/storage/emulated/0/Android/data/pkg/files/Download/updates/app.apk',
        'reason': 0,
      });
      expect(p.isSuccess, isTrue);
      expect(p.isFinished, isTrue);
      expect(p.isRunning, isFalse);
      expect(p.filePath, endsWith('app.apk'));
    });

    test('解析 failed 与 missing 状态', () {
      final failed = BackgroundDownloadProgress.fromMap({
        'status': 'failed',
        'received': 512,
        'total': 4096,
        'filePath': '',
        'reason': 1006,
      });
      expect(failed.isFailed, isTrue);
      expect(failed.isFinished, isTrue);
      expect(failed.reason, 1006);

      final missing = BackgroundDownloadProgress.fromMap({});
      expect(missing.status, 'missing');
      expect(missing.isFailed, isTrue);
      expect(missing.received, 0);
      expect(missing.total, 0);
    });

    test('BackgroundDownloadTask.toJson / fromJson 往返一致', () {
      const original = BackgroundDownloadTask(
        downloadId: 42,
        version: '2.0.10',
        filePath: '/storage/emulated/0/Android/data/pkg/files/Download/updates/app.apk',
        expectedSize: 12345678,
      );
      final restored = BackgroundDownloadTask.fromJson(original.toJson());
      expect(restored.downloadId, original.downloadId);
      expect(restored.version, original.version);
      expect(restored.filePath, original.filePath);
      expect(restored.expectedSize, original.expectedSize);
    });
  });

  group('latest.json 清单与多节点加速', () {
    const current = AppVersionInfo(
      versionName: '2.0.8',
      versionCode: 19,
      supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
    );
    final manifest = <String, dynamic>{
      'version': '2.0.9',
      'versionCode': 20,
      'htmlUrl': 'https://github.com/FuckGuet/tronclass_plus/releases/tag/2.0.9',
      'notes': '- 新增多节点加速',
      'mirrorPrefixes': [
        'https://gh-proxy.org/',
        'https://edgeone.gh-proxy.com/',
        'http://insecure.example.com/',
      ],
      'assets': [
        {
          'name': 'tronclass-android-v2.0.9-armeabi-v7a.apk',
          'size': 2000,
          'sha256': 'aaa',
          'downloadUrl':
              'https://github.com/FuckGuet/tronclass_plus/releases/download/2.0.9/tronclass-android-v2.0.9-armeabi-v7a.apk',
        },
        {
          'name': 'tronclass-android-v2.0.9-arm64-v8a.apk',
          'size': 3000,
          'sha256': '0123456789abcdef',
          'downloadUrl':
              'https://github.com/FuckGuet/tronclass_plus/releases/download/2.0.9/tronclass-android-v2.0.9-arm64-v8a.apk',
        },
      ],
    };

    test('parseLatestManifest 正常解析新版本、sha256、mirrorPrefixes 并匹配 ABI', () {
      final info = AppUpdateService.parseLatestManifest(manifest, current);
      expect(info, isNotNull);
      expect(info!.latestVersion, '2.0.9');
      expect(info.matchedAbi, 'arm64-v8a');
      expect(info.asset.size, 3000);
      expect(info.asset.sha256, '0123456789abcdef');
      expect(info.extraMirrorPrefixes, [
        'https://gh-proxy.org/',
        'https://edgeone.gh-proxy.com/',
      ]);
      expect(info.releaseNotes, '- 新增多节点加速');
    });

    test('buildCandidateDownloads 合并去重并支持直连模式', () {
      final info = AppUpdateService.parseLatestManifest(manifest, current)!;
      final candidates = AppUpdateService.buildCandidateDownloads(
        info,
        useMirror: true,
      );
      expect(candidates.first.$1, 'https://gh-proxy.org/${info.asset.downloadUrl}');
      expect(candidates.last.$1, info.asset.downloadUrl);
      expect(candidates.last.$2, AppUpdateService.directMirror.label);
      expect(candidates.map((e) => e.$1).toSet().length, candidates.length);

      final directOnly = AppUpdateService.buildCandidateDownloads(
        info,
        useMirror: false,
      );
      expect(directOnly.length, 1);
      expect(directOnly.first.$1, info.asset.downloadUrl);
    });

    test('parseLatestManifest 旧版本或同版本返回 null', () {
      final same = Map<String, dynamic>.from(manifest)..['version'] = '2.0.8';
      final older = Map<String, dynamic>.from(manifest)..['version'] = '2.0.7';
      expect(AppUpdateService.parseLatestManifest(same, current), isNull);
      expect(AppUpdateService.parseLatestManifest(older, current), isNull);
    });

    test('parseLatestManifest 缺少有效 APK 抛 FormatException', () {
      final emptyAssets = Map<String, dynamic>.from(manifest)..['assets'] = [];
      expect(
        () => AppUpdateService.parseLatestManifest(emptyAssets, current),
        throwsFormatException,
      );
    });

    test('buildDownloadUrl 支持指定 DownloadMirror', () {
      const raw =
          'https://github.com/FuckGuet/tronclass_plus/releases/download/2.0.9/app.apk';
      const ghProxy = DownloadMirror(
        id: 'gh-proxy',
        label: 'gh-proxy.com',
        prefix: 'https://gh-proxy.com/',
      );
      expect(
        AppUpdateService.buildDownloadUrl(raw, mirror: ghProxy),
        'https://gh-proxy.com/$raw',
      );
      expect(
        AppUpdateService.buildDownloadUrl(
          raw,
          useMirror: true,
          mirror: AppUpdateService.directMirror,
        ),
        raw,
      );
    });

    test('selectFastestMirror 当 allowMirrors 为 false 时直接返回 direct', () async {
      const raw =
          'https://github.com/FuckGuet/tronclass_plus/releases/download/2.0.9/app.apk';
      final selected = await AppUpdateService.selectFastestMirror(
        raw,
        allowMirrors: false,
      );
      expect(selected.id, 'direct');
      expect(selected.isDirect, isTrue);
    });
  });
}
