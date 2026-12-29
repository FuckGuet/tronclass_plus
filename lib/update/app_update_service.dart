import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:tronclass/data/get_storage.dart';

class AppVersionInfo {
  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
    required this.supportedAbis,
  });

  final String versionName;
  final int versionCode;
  final List<String> supportedAbis;
}

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
  });

  final String name;
  final String downloadUrl;
  final int size;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.releaseNotes,
    required this.htmlUrl,
    required this.asset,
    required this.matchedAbi,
  });

  final String latestVersion;
  final String releaseNotes;
  final String htmlUrl;
  final ReleaseAsset asset;
  final String matchedAbi;
}

class BackgroundDownloadTask {
  const BackgroundDownloadTask({
    required this.downloadId,
    required this.version,
    required this.filePath,
    required this.expectedSize,
  });

  final int downloadId;
  final String version;
  final String filePath;
  final int expectedSize;
}

class BackgroundDownloadProgress {
  const BackgroundDownloadProgress({
    required this.status,
    required this.received,
    required this.total,
    required this.filePath,
    this.reason = 0,
  });

  factory BackgroundDownloadProgress.fromMap(Map<String, dynamic> map) {
    int readInt(Object? value) => value is num ? value.toInt() : 0;
    return BackgroundDownloadProgress(
      status: (map['status'] as String?)?.trim() ?? 'missing',
      received: readInt(map['received']),
      total: readInt(map['total']),
      filePath: (map['filePath'] as String?) ?? '',
      reason: readInt(map['reason']),
    );
  }

  final String status;
  final int received;
  final int total;
  final String filePath;
  final int reason;

  bool get isSuccess => status == 'successful';
  bool get isFailed => status == 'failed' || status == 'missing';
  bool get isFinished => isSuccess || isFailed;
  bool get isRunning =>
      status == 'pending' || status == 'running' || status == 'paused';
}

abstract final class AppUpdateService {
  static const _channel = MethodChannel('tronclass/app_update');
  static const _fallback = AppVersionInfo(
    versionName: '2.0.7',
    versionCode: 18,
    supportedAbis: [],
  );
  static const releasesUrl = 'https://github.com/FuckGuet/tronclass_plus/releases';
  static const _api =
      'https://api.github.com/repos/FuckGuet/tronclass_plus/releases/latest';
  static const _timeout = Duration(seconds: 15);
  static final _dio = Dio(BaseOptions(
    connectTimeout: _timeout,
    receiveTimeout: _timeout,
  ));

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static String _normalize(String version) =>
      version.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.trim();

  static int compareVersions(String a, String b) {
    final left = _normalize(a).split('.');
    final right = _normalize(b).split('.');
    int part(List<String> parts, int i) =>
        i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0;
    for (var i = 0; i < left.length || i < right.length; i++) {
      final diff = part(left, i).compareTo(part(right, i));
      if (diff != 0) return diff;
    }
    return 0;
  }

  static (ReleaseAsset, String)? pickBestApkAsset(
    List<ReleaseAsset> assets,
    List<String> supportedAbis,
  ) {
    final apks = assets.where((a) => a.name.toLowerCase().endsWith('.apk'));
    for (final abi in [...supportedAbis, 'universal']) {
      if (abi.isEmpty) continue;
      for (final asset in apks) {
        final name = asset.name.toLowerCase();
        if (abi == 'x86' && name.contains('x86_64')) continue;
        if (name.contains(abi.toLowerCase())) return (asset, abi);
      }
    }
    return apks.isEmpty ? null : (apks.first, '未匹配架构');
  }

  static String buildDownloadUrl(String rawUrl, {bool useMirror = false}) =>
      useMirror ? 'https://ghfast.top/$rawUrl' : rawUrl;

  static Future<AppVersionInfo> getAppInfo() async {
    if (!isAndroid) return _fallback;
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
      if (data == null) return _fallback;
      final name = (data['versionName'] as String).trim();
      return AppVersionInfo(
        versionName: name.isEmpty ? _fallback.versionName : name,
        versionCode: data['versionCode'] as int,
        supportedAbis: List<String>.from(data['supportedAbis'] as List),
      );
    } catch (_) {
      return _fallback;
    }
  }

  static Future<AppUpdateInfo?> checkLatestUpdate({
    bool respectIgnored = false,
  }) async {
    final current = await getAppInfo();
    final response = await _dio.get<Map<String, dynamic>>(
      _api,
      options: Options(headers: {'Accept': 'application/vnd.github+json'}),
    );
    final data = response.data!;
    final version = _normalize(data['tag_name'] as String);
    if (!RegExp(r'^\d+(\.\d+)*$').hasMatch(version)) {
      throw const FormatException('无法识别发布版本号');
    }
    if (compareVersions(version, current.versionName) <= 0) return null;
    if (respectIgnored) {
      final ignored = getStorage.read<String>(GetStorageKeys.ignoredUpdateVersion);
      if (ignored != null && compareVersions(version, ignored) == 0) return null;
    }
    final assets = <ReleaseAsset>[
      for (final item in (data['assets'] as List).whereType<Map<String, dynamic>>())
        ReleaseAsset(
          name: item['name'] as String,
          downloadUrl: item['browser_download_url'] as String,
          size: item['size'] as int? ?? 0,
        ),
    ];
    final match = pickBestApkAsset(assets, current.supportedAbis);
    if (match == null) throw const FormatException('该版本未提供安装包');
    return AppUpdateInfo(
      latestVersion: version,
      releaseNotes: (data['body'] as String? ?? '').trim(),
      htmlUrl: data['html_url'] as String? ?? releasesUrl,
      asset: match.$1,
      matchedAbi: match.$2,
    );
  }

  static BackgroundDownloadTask? _activeTask;

  static BackgroundDownloadTask? activeDownloadFor(String version) =>
      _activeTask?.version == version ? _activeTask : null;

  static void clearActiveDownload() {
    _activeTask = null;
  }

  static Future<BackgroundDownloadTask> startBackgroundDownload(
    AppUpdateInfo info, {
    bool useMirror = false,
  }) async {
    final asset = info.asset;
    if (asset.name.contains(RegExp(r'[/\\]')) ||
        !asset.name.toLowerCase().endsWith('.apk') ||
        !asset.downloadUrl.startsWith('https://github.com/')) {
      throw const FormatException('安装包名称或地址无效');
    }
    final data = await _channel.invokeMapMethod<String, dynamic>(
      'startBackgroundDownload',
      {
        'url': buildDownloadUrl(asset.downloadUrl, useMirror: useMirror),
        'fileName': asset.name,
        'title': 'TronClass Plus v${info.latestVersion}',
      },
    );
    if (data == null || data['downloadId'] == null) {
      throw const FormatException('无法启动后台下载');
    }
    final task = BackgroundDownloadTask(
      downloadId: (data['downloadId'] as num).toInt(),
      version: info.latestVersion,
      filePath: (data['filePath'] as String?) ?? '',
      expectedSize: asset.size,
    );
    _activeTask = task;
    return task;
  }

  static Future<BackgroundDownloadProgress> queryBackgroundDownload(
    int downloadId,
  ) async {
    final data = await _channel.invokeMapMethod<String, dynamic>(
      'queryDownloadStatus',
      {'downloadId': downloadId},
    );
    if (data == null) {
      return const BackgroundDownloadProgress(
        status: 'missing',
        received: 0,
        total: 0,
        filePath: '',
      );
    }
    return BackgroundDownloadProgress.fromMap(data);
  }

  static Future<void> cancelBackgroundDownload(int downloadId) async {
    try {
      await _channel.invokeMethod<bool>(
        'cancelBackgroundDownload',
        {'downloadId': downloadId},
      );
    } finally {
      if (_activeTask?.downloadId == downloadId) {
        _activeTask = null;
      }
    }
  }

  static Future<String> downloadApk(
    AppUpdateInfo info, {
    bool useMirror = false,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final asset = info.asset;
    if (asset.name.contains(RegExp(r'[/\\]')) ||
        !asset.name.toLowerCase().endsWith('.apk') ||
        !asset.downloadUrl.startsWith('https://github.com/')) {
      throw const FormatException('安装包名称或地址无效');
    }
    final temp = await getTemporaryDirectory();
    final dir = await Directory(p.join(temp.path, 'updates')).create(recursive: true);
    await for (final file in dir.list(followLinks: false)) {
      if (file is File && file.path.toLowerCase().endsWith('.apk')) {
        await file.delete();
      }
    }
    final file = File(p.join(dir.path, asset.name));
    // 由 Dio 流式写入临时文件，校验大小后才交给安装器。
    final partial = File('${file.path}.part');
    try {
      await _dio.download(
        buildDownloadUrl(asset.downloadUrl, useMirror: useMirror),
        partial.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) =>
            onProgress?.call(received, asset.size > 0 ? asset.size : total),
      );
      final length = await partial.length();
      if (length == 0 || (asset.size > 0 && length != asset.size)) {
        throw const FormatException('安装包大小不符');
      }
      return (await partial.rename(file.path)).path;
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }

  static Future<bool> canInstallPackages() async =>
      await _channel.invokeMethod<bool>('canInstallPackages') ?? false;

  static Future<void> openInstallPermissionSettings() async {
    await _channel.invokeMethod<bool>('openInstallPermissionSettings');
  }

  static Future<void> installApk(String filePath) async {
    await _channel.invokeMethod<bool>('installApk', {'path': filePath});
  }

  static bool _autoCheckedThisLaunch = false;

  static bool shouldAutoCheckOnLaunch() =>
      isAndroid && !_autoCheckedThisLaunch;

  static void markAutoCheckedThisLaunch() {
    _autoCheckedThisLaunch = true;
  }

  static String get _today => DateTime.now().toIso8601String().split('T').first;

  static bool shouldAutoCheckToday() =>
      isAndroid && getStorage.read<String>(GetStorageKeys.lastUpdateCheckDay) != _today;

  static void markAutoCheckedToday() {
    getStorage.write(GetStorageKeys.lastUpdateCheckDay, _today);
  }

  static void ignoreVersion(String version) {
    getStorage.write(GetStorageKeys.ignoredUpdateVersion, _normalize(version));
  }
}
