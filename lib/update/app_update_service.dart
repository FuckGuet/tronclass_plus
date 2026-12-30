import 'dart:async';
import 'dart:convert';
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
    this.sha256 = '',
  });

  final String name;
  final String downloadUrl;
  final int size;
  final String sha256;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.releaseNotes,
    required this.htmlUrl,
    required this.asset,
    required this.matchedAbi,
    this.extraMirrorPrefixes = const [],
  });

  final String latestVersion;
  final String releaseNotes;
  final String htmlUrl;
  final ReleaseAsset asset;
  final String matchedAbi;
  final List<String> extraMirrorPrefixes;
}

class DownloadMirror {
  const DownloadMirror({
    required this.id,
    required this.label,
    required this.prefix,
  });

  final String id;
  final String label;
  final String prefix;

  bool get isDirect => prefix.isEmpty;
}

class BackgroundDownloadTask {
  const BackgroundDownloadTask({
    required this.downloadId,
    required this.version,
    required this.filePath,
    required this.expectedSize,
  });

  factory BackgroundDownloadTask.fromJson(Map<String, dynamic> json) {
    int readInt(Object? value) => value is num ? value.toInt() : 0;
    return BackgroundDownloadTask(
      downloadId: readInt(json['downloadId']),
      version: (json['version'] as String?) ?? '',
      filePath: (json['filePath'] as String?) ?? '',
      expectedSize: readInt(json['expectedSize']),
    );
  }

  final int downloadId;
  final String version;
  final String filePath;
  final int expectedSize;

  Map<String, dynamic> toJson() => {
    'downloadId': downloadId,
    'version': version,
    'filePath': filePath,
    'expectedSize': expectedSize,
  };
}

class BackgroundDownloadProgress {
  const BackgroundDownloadProgress({
    required this.status,
    required this.received,
    required this.total,
    required this.filePath,
    this.reason = 0,
    this.speedBytesPerSec = 0,
    this.sourceLabel = '',
    this.errorMessage = '',
  });

  factory BackgroundDownloadProgress.fromMap(Map<String, dynamic> map) {
    int readInt(Object? value) => value is num ? value.toInt() : 0;
    return BackgroundDownloadProgress(
      status: (map['status'] as String?)?.trim() ?? 'missing',
      received: readInt(map['received']),
      total: readInt(map['total']),
      filePath: (map['filePath'] as String?) ?? '',
      reason: readInt(map['reason']),
      speedBytesPerSec: readInt(map['speed']),
      sourceLabel: (map['sourceLabel'] as String?) ?? '',
      errorMessage: (map['errorMessage'] as String?) ?? '',
    );
  }

  final String status;
  final int received;
  final int total;
  final String filePath;
  final int reason;
  final int speedBytesPerSec;
  final String sourceLabel;
  final String errorMessage;

  bool get isSuccess => status == 'successful';
  bool get isFailed => status == 'failed' || status == 'missing';
  bool get isFinished => isSuccess || isFailed;
  bool get isRunning =>
      status == 'probing' ||
      status == 'pending' ||
      status == 'running' ||
      status == 'paused' ||
      status == 'verifying';
}

abstract final class AppUpdateService {
  static const _channel = MethodChannel('tronclass/app_update');
  static const _fallback = AppVersionInfo(
    versionName: '2.0.14',
    versionCode: 25,
    supportedAbis: [],
  );
  static const releasesUrl = 'https://github.com/FuckGuet/tronclass_plus/releases';
  static const _api =
      'https://api.github.com/repos/FuckGuet/tronclass_plus/releases/latest';
  static const _latestManifestUrl =
      'https://github.com/FuckGuet/tronclass_plus/releases/latest/download/latest.json';
  static const DownloadMirror directMirror = DownloadMirror(
    id: 'direct',
    label: 'GitHub 直连',
    prefix: '',
  );
  static const List<DownloadMirror> mirrors = [
    DownloadMirror(
      id: 'gh-proxy-org',
      label: 'gh-proxy.org',
      prefix: 'https://gh-proxy.org/',
    ),
    DownloadMirror(
      id: 'edgeone-gh-proxy',
      label: 'EdgeOne 加速',
      prefix: 'https://edgeone.gh-proxy.com/',
    ),
    DownloadMirror(
      id: 'wget-la',
      label: 'wget.la',
      prefix: 'https://wget.la/',
    ),
    DownloadMirror(
      id: 'gh-proxy-com',
      label: 'gh-proxy.com',
      prefix: 'https://gh-proxy.com/',
    ),
    DownloadMirror(
      id: 'ghfast',
      label: 'ghfast.top',
      prefix: 'https://ghfast.top/',
    ),
    directMirror,
  ];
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

  static String buildDownloadUrl(
    String rawUrl, {
    bool useMirror = false,
    DownloadMirror? mirror,
  }) {
    if (mirror != null) return '${mirror.prefix}$rawUrl';
    return useMirror ? '${mirrors.first.prefix}$rawUrl' : rawUrl;
  }

  static List<(String url, String label)> buildCandidateDownloads(
    AppUpdateInfo info, {
    required bool useMirror,
  }) {
    final rawUrl = info.asset.downloadUrl;
    if (!useMirror) {
      return [(rawUrl, directMirror.label)];
    }
    final seen = <String>{};
    final result = <(String url, String label)>[];

    void addPrefix(String prefix, String label) {
      final trimmed = prefix.trim();
      if (trimmed.isEmpty) return;
      final normalized = trimmed.endsWith('/') ? trimmed : '$trimmed/';
      if (!normalized.startsWith('https://')) return;
      final fullUrl = '$normalized$rawUrl';
      if (seen.add(fullUrl)) {
        result.add((fullUrl, label));
      }
    }

    for (final prefix in info.extraMirrorPrefixes) {
      final host = Uri.tryParse(prefix.trim())?.host ?? '加速节点';
      addPrefix(prefix, host.isNotEmpty ? host : '加速节点');
    }
    for (final mirror in mirrors) {
      if (mirror.isDirect) continue;
      addPrefix(mirror.prefix, mirror.label);
    }
    if (seen.add(rawUrl)) {
      result.add((rawUrl, directMirror.label));
    }
    return result;
  }

  static AppUpdateInfo? parseLatestManifest(
    Map<String, dynamic> data,
    AppVersionInfo current, {
    bool respectIgnored = false,
  }) {
    final rawVersion = data['version'];
    if (rawVersion is! String) {
      throw const FormatException('无法识别发布版本号');
    }
    final version = _normalize(rawVersion);
    if (!RegExp(r'^\d+(\.\d+)*$').hasMatch(version)) {
      throw const FormatException('无法识别发布版本号');
    }
    if (compareVersions(version, current.versionName) <= 0) return null;
    if (respectIgnored) {
      final ignored = getStorage.read<String>(GetStorageKeys.ignoredUpdateVersion);
      if (ignored != null && compareVersions(version, ignored) == 0) return null;
    }
    final rawAssets = data['assets'];
    if (rawAssets is! List) {
      throw const FormatException('该版本未提供安装包');
    }
    final assets = <ReleaseAsset>[
      for (final item in rawAssets.whereType<Map<String, dynamic>>())
        if (item['name'] is String && item['downloadUrl'] is String)
          ReleaseAsset(
            name: item['name'] as String,
            downloadUrl: item['downloadUrl'] as String,
            size: item['size'] is num ? (item['size'] as num).toInt() : 0,
            sha256: (item['sha256'] as String?)?.trim() ?? '',
          ),
    ];
    final extraMirrors = <String>[
      if (data['mirrorPrefixes'] is List)
        for (final item in data['mirrorPrefixes'] as List)
          if (item is String && item.trim().startsWith('https://')) item.trim(),
    ];
    final match = pickBestApkAsset(assets, current.supportedAbis);
    if (match == null) throw const FormatException('该版本未提供安装包');
    return AppUpdateInfo(
      latestVersion: version,
      releaseNotes: (data['notes'] as String? ?? '').trim(),
      htmlUrl: data['htmlUrl'] as String? ?? releasesUrl,
      asset: match.$1,
      matchedAbi: match.$2,
      extraMirrorPrefixes: extraMirrors,
    );
  }

  static Future<Map<String, dynamic>?> _raceFetchManifest() async {
    final candidates = mirrors.where((m) => m.prefix.isNotEmpty).toList();
    if (candidates.isEmpty) return null;
    final completer = Completer<Map<String, dynamic>?>();
    final tokens = <CancelToken>[];
    var remaining = candidates.length;

    void finishFailure() {
      remaining--;
      if (remaining == 0 && !completer.isCompleted) {
        completer.complete(null);
      }
    }

    for (final mirror in candidates) {
      final token = CancelToken();
      tokens.add(token);
      final url = '${mirror.prefix}$_latestManifestUrl';
      _dio
          .get<dynamic>(
            url,
            cancelToken: token,
            options: Options(
              sendTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
              responseType: ResponseType.plain,
              validateStatus: (status) => status == 200,
            ),
          )
          .then((response) {
            if (completer.isCompleted) return;
            final raw = response.data;
            final decoded = raw is String ? jsonDecode(raw) : raw;
            if (decoded is Map<String, dynamic> &&
                decoded['version'] is String &&
                decoded['assets'] is List) {
              completer.complete(decoded);
              for (final other in tokens) {
                if (!identical(other, token) && !other.isCancelled) {
                  other.cancel('manifest_resolved');
                }
              }
            } else {
              finishFailure();
            }
          })
          .catchError((_) => finishFailure());
    }

    return completer.future;
  }

  static Future<DownloadMirror> selectFastestMirror(
    String rawUrl, {
    Set<String> excludeIds = const {},
    bool allowMirrors = true,
  }) async {
    if (!allowMirrors) return directMirror;
    final candidates =
        mirrors.where((m) => !excludeIds.contains(m.id)).toList();
    if (candidates.isEmpty) return directMirror;
    final completer = Completer<DownloadMirror>();
    final tokens = <CancelToken>[];
    var remaining = candidates.length;

    void finishFailure() {
      remaining--;
      if (remaining == 0 && !completer.isCompleted) {
        completer.complete(candidates.first);
      }
    }

    for (final mirror in candidates) {
      final token = CancelToken();
      tokens.add(token);
      final url = buildDownloadUrl(rawUrl, mirror: mirror);
      _dio
          .get<ResponseBody>(
            url,
            cancelToken: token,
            options: Options(
              headers: const {'Range': 'bytes=0-0'},
              sendTimeout: const Duration(milliseconds: 2500),
              receiveTimeout: const Duration(milliseconds: 2500),
              responseType: ResponseType.stream,
              validateStatus: (status) =>
                  status != null && (status == 200 || status == 206),
            ),
          )
          .then((_) {
            if (!completer.isCompleted) {
              completer.complete(mirror);
              for (final other in tokens) {
                if (!other.isCancelled) other.cancel('mirror_selected');
              }
            } else if (!token.isCancelled) {
              token.cancel('mirror_selected');
            }
          })
          .catchError((_) => finishFailure());
    }

    return completer.future;
  }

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
    final manifest = await _raceFetchManifest();
    if (manifest != null) {
      try {
        return parseLatestManifest(
          manifest,
          current,
          respectIgnored: respectIgnored,
        );
      } catch (_) {
        // 清单结构异常时继续回退到 GitHub API。
      }
    }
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

  static BackgroundDownloadTask? activeDownloadFor(String version) {
    if (_activeTask == null) {
      try {
        final raw = getStorage.read<Map>(GetStorageKeys.activeUpdateDownload);
        if (raw != null) {
          final restored = BackgroundDownloadTask.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (restored.downloadId > 0 && restored.version.isNotEmpty) {
            _activeTask = restored;
          }
        }
      } catch (_) {
        // 测试环境或存储未初始化时安全忽略。
      }
    }
    final task = _activeTask;
    if (task != null && compareVersions(task.version, version) == 0) {
      return task;
    }
    return null;
  }

  static void clearActiveDownload() {
    _activeTask = null;
    try {
      getStorage.remove(GetStorageKeys.activeUpdateDownload);
    } catch (_) {
      // 测试环境或存储未初始化时安全忽略。
    }
  }

  static Future<BackgroundDownloadTask> startBackgroundDownload(
    AppUpdateInfo info, {
    bool useMirror = true,
    DownloadMirror? mirror,
  }) async {
    final asset = info.asset;
    if (asset.name.contains(RegExp(r'[/\\]')) ||
        !asset.name.toLowerCase().endsWith('.apk') ||
        !asset.downloadUrl.startsWith('https://github.com/')) {
      throw const FormatException('安装包名称或地址无效');
    }
    final candidates = buildCandidateDownloads(info, useMirror: useMirror);
    final ordered = <(String url, String label)>[];
    final seenUrls = <String>{};
    if (mirror != null) {
      final preferredUrl = buildDownloadUrl(asset.downloadUrl, mirror: mirror);
      if (seenUrls.add(preferredUrl)) {
        ordered.add((preferredUrl, mirror.label));
      }
    }
    for (final entry in candidates) {
      if (seenUrls.add(entry.$1)) {
        ordered.add(entry);
      }
    }

    final data = await _channel.invokeMapMethod<String, dynamic>(
      'startBackgroundDownload',
      {
        'url': ordered.first.$1,
        'urls': ordered.map((e) => e.$1).toList(),
        'labels': ordered.map((e) => e.$2).toList(),
        'fileName': asset.name,
        'version': info.latestVersion,
        'expectedSize': asset.size,
        'expectedSha256': asset.sha256,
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
    try {
      getStorage.write(GetStorageKeys.activeUpdateDownload, task.toJson());
    } catch (_) {
      // 存储未初始化时不阻断后台下载流程。
    }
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
        clearActiveDownload();
      }
    }
  }

  static Future<String> downloadApk(
    AppUpdateInfo info, {
    bool useMirror = true,
    DownloadMirror? mirror,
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
        buildDownloadUrl(
          asset.downloadUrl,
          useMirror: useMirror,
          mirror: mirror,
        ),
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
