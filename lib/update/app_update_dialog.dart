import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';
import 'package:tronclass/update/app_update_service.dart';
import 'package:url_launcher/url_launcher.dart';

class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog._(this.info, this.currentVersion);

  final AppUpdateInfo info;
  final String currentVersion;
  static bool _busy = false;

  static Future<void> show(
    BuildContext context,
    AppUpdateInfo info, {
    String currentVersion = '',
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AppUpdateDialog._(info, currentVersion),
    );
  }

  static void _notice(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static Future<void> _openBrowser(BuildContext context, String url) async {
    try {
      if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // 系统没有可处理此链接的应用。
    }
    if (context.mounted) _notice(context, '无法打开浏览器，请检查默认浏览器设置');
  }

  static Future<void> checkAndPrompt(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (!AppUpdateService.isAndroid) {
      if (manual) await _openBrowser(context, AppUpdateService.releasesUrl);
      return;
    }
    if (_busy) {
      if (manual) _notice(context, '正在检查更新，请稍后再试');
      return;
    }
    _busy = true;
    if (!manual) {
      AppUpdateService.markAutoCheckedThisLaunch();
    }
    try {
      if (manual) _notice(context, '正在检查更新…');
      final info = await AppUpdateService.checkLatestUpdate(
        respectIgnored: !manual,
      );
      if (!context.mounted) return;
      if (info == null) {
        if (manual) {
          _notice(context, '已是最新版本');
        } else {
          AppUpdateService.markAutoCheckedToday();
        }
        return;
      }
      final current = await AppUpdateService.getAppInfo();
      if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) return;
      AppUpdateService.markAutoCheckedToday();
      if (manual) ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await show(context, info, currentVersion: current.versionName);
    } catch (_) {
      if (!manual || !context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('无法获取更新，请稍后重试'),
          action: SnackBarAction(
            label: '打开发布页',
            onPressed: () {
              if (context.mounted) _openBrowser(context, AppUpdateService.releasesUrl);
            },
          ),
        ));
    } finally {
      _busy = false;
    }
  }

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  bool _useSmartMirror = true;
  bool _permissionNeeded = false;
  bool _installing = false;
  String? _path;
  String? _error;
  CancelToken? _token;
  BackgroundDownloadTask? _bgTask;
  Timer? _pollTimer;
  bool _polling = false;
  int _received = 0;
  int _total = 0;
  int _speedBytesPerSec = 0;
  String _bgStatus = 'running';
  String _sourceLabel = '';

  @override
  void initState() {
    super.initState();
    final existing = AppUpdateService.activeDownloadFor(widget.info.latestVersion);
    if (existing != null) {
      _bgTask = existing;
      _total = existing.expectedSize > 0
          ? existing.expectedSize
          : widget.info.asset.size;
      _startPolling(existing);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _token?.cancel();
    super.dispose();
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _startPolling(BackgroundDownloadTask task) {
    _stopPolling();
    _pollOnce(task);
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 400),
      (_) => _pollOnce(task),
    );
  }

  Future<void> _pollOnce(BackgroundDownloadTask task) async {
    if (_polling || !mounted || _bgTask?.downloadId != task.downloadId) return;
    _polling = true;
    try {
      final progress = await AppUpdateService.queryBackgroundDownload(task.downloadId);
      if (!mounted || _bgTask?.downloadId != task.downloadId) return;
      final expectedTotal = task.expectedSize > 0 ? task.expectedSize : progress.total;
      if (progress.isSuccess) {
        _stopPolling();
        final candidate = progress.filePath.isNotEmpty
            ? progress.filePath
            : task.filePath;
        final file = File(candidate);
        final valid = candidate.isNotEmpty &&
            await file.exists() &&
            await file.length() > 0;
        if (!mounted) return;
        AppUpdateService.clearActiveDownload();
        setState(() {
          _bgTask = null;
          if (valid) {
            _received = expectedTotal > 0 ? expectedTotal : progress.received;
            _total = expectedTotal;
            _path = candidate;
            _error = null;
          } else {
            _path = null;
            _error = '安装包校验失败，请重试下载或在浏览器打开 Releases。';
          }
        });
        if (valid) await _install();
        return;
      }
      if (progress.isFailed) {
        _stopPolling();
        AppUpdateService.clearActiveDownload();
        setState(() {
          _bgTask = null;
          _path = null;
          _speedBytesPerSec = 0;
          _bgStatus = 'failed';
          _error = progress.errorMessage.isNotEmpty
              ? '${progress.errorMessage}，点击重试或浏览器打开 Releases。'
              : '下载失败，请点击重试或在浏览器中下载。';
        });
        return;
      }
      setState(() {
        _bgStatus = progress.status;
        _received = progress.received;
        if (expectedTotal > 0) _total = expectedTotal;
        _speedBytesPerSec = progress.speedBytesPerSec;
        if (progress.sourceLabel.isNotEmpty) {
          _sourceLabel = progress.sourceLabel;
        }
      });
    } catch (_) {
      // 单次轮询异常不中断后台下载，等待下次轮询重试。
    } finally {
      _polling = false;
    }
  }

  Future<void> _download() async {
    if (_token != null || _bgTask != null) return;
    setState(() {
      _error = null;
      _received = 0;
      _total = widget.info.asset.size;
      _speedBytesPerSec = 0;
      _bgStatus = _useSmartMirror ? 'probing' : 'running';
      _sourceLabel = _useSmartMirror ? '正在测速优选最快线路…' : 'GitHub 直连';
    });
    if (AppUpdateService.isAndroid) {
      try {
        final task = await AppUpdateService.startBackgroundDownload(
          widget.info,
          useMirror: _useSmartMirror,
        );
        if (!mounted) return;
        setState(() => _bgTask = task);
        _startPolling(task);
        return;
      } on MissingPluginException {
        // 原生后台下载不可用时平滑回退到前台流式下载。
      } catch (_) {
        // 其他启动异常同样回退到前台流式下载兜底。
      }
    }
    await _downloadForeground(
      _useSmartMirror
          ? AppUpdateService.mirrors.first
          : AppUpdateService.directMirror,
    );
  }

  Future<void> _downloadForeground(DownloadMirror mirror) async {
    if (_token != null) return;
    final token = CancelToken();
    setState(() {
      _token = token;
      _error = null;
      _received = 0;
      _total = widget.info.asset.size;
      _bgStatus = 'running';
      _sourceLabel = mirror.label;
      _speedBytesPerSec = 0;
    });
    try {
      final path = await AppUpdateService.downloadApk(
        widget.info,
        useMirror: _useSmartMirror,
        mirror: mirror,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      if (!mounted || token.isCancelled) return;
      _path = path;
    } catch (_) {
      if (!token.isCancelled) {
        _error = '下载失败，请点击重试或在浏览器中下载。';
      }
      return;
    } finally {
      if (mounted) setState(() => _token = null);
    }
    if (mounted) await _install();
  }

  Future<void> _cancelBackgroundDownload() async {
    final task = _bgTask;
    if (task == null) return;
    _stopPolling();
    setState(() {
      _bgTask = null;
      _path = null;
      _received = 0;
      _total = 0;
      _speedBytesPerSec = 0;
      _sourceLabel = '';
      _error = null;
    });
    try {
      await AppUpdateService.cancelBackgroundDownload(task.downloadId);
    } catch (_) {
      // 取消异常时忽略，状态已重置。
    }
  }

  void _moveToBackground() {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('已转入后台下载，可在系统通知栏查看进度')),
      );
  }

  Future<void> _install() async {
    if (_installing) return;
    setState(() {
      _installing = true;
      _error = null;
    });
    try {
      final allowed = await AppUpdateService.canInstallPackages();
      if (!mounted) return;
      _permissionNeeded = !allowed;
      if (!allowed) return;
      await AppUpdateService.installApk(_path!);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      _path = null;
      _permissionNeeded = false;
      _error = '无法打开安装包，请重新下载或通过浏览器安装。';
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  Future<void> _settings() async {
    try {
      await AppUpdateService.openInstallPermissionSettings();
    } catch (_) {
      if (mounted) setState(() => _error = '请在系统设置中手动允许安装未知应用。');
    }
  }

  String _size(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} MB';

  String _speedLabel(int bytesPerSec) {
    if (bytesPerSec < 1024) return '$bytesPerSec B/s';
    if (bytesPerSec < 1048576) {
      return '${(bytesPerSec / 1024).toStringAsFixed(0)} KB/s';
    }
    return '${(bytesPerSec / 1048576).toStringAsFixed(1)} MB/s';
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final current = widget.currentVersion;
    final downloading = _token != null || _bgTask != null;
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0).toDouble() : null;
    final size = info.asset.size > 0 ? _size(info.asset.size) : '大小未知';
    return PopScope(
      canPop: _token == null,
      child: AlertDialog(
        scrollable: true,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: TronColors.primary.withValues(
                  alpha: isDark ? 0.2 : 0.12,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.system_update_rounded,
                size: 20,
                color: TronColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Text('发现新版本')),
          ],
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${current.isEmpty ? '' : 'v$current → '}v${info.latestVersion}',
                style: const TextStyle(
                  fontSize: TronFontSize.heading,
                  color: TronColors.primary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: TronFormat.tabular,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  TronTag(label: info.matchedAbi, color: TronColors.primary),
                  TronTag(label: size, color: TronColors.sky),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : TronColors.pageBgLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: SingleChildScrollView(
                    primary: false,
                    child: Text(
                      info.releaseNotes.isEmpty ? '暂无更新日志' : info.releaseNotes,
                      style: TextStyle(
                        fontSize: TronFontSize.body,
                        height: 1.5,
                        color: TronTheme.subtitleColor(context),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (downloading && _bgStatus == 'probing') ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                const Text(
                  '正在测速优选最快加速线路…',
                  style: TextStyle(fontSize: TronFontSize.caption),
                ),
              ] else if (downloading && _bgStatus == 'verifying') ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                const Text(
                  '正在校验安装包完整性（SHA-256）…',
                  style: TextStyle(fontSize: TronFontSize.caption),
                ),
              ] else if (downloading) ...[
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 8),
                Text(
                  [
                    if (progress == null)
                      '已下载 ${_size(_received)}'
                    else
                      '${(progress * 100).floor()}% · ${_size(_received)} / ${_size(_total)}',
                    if (_speedBytesPerSec > 0) _speedLabel(_speedBytesPerSec),
                  ].join(' · '),
                  style: const TextStyle(
                    fontSize: TronFontSize.caption,
                    fontFeatures: TronFormat.tabular,
                  ),
                ),
                if (_sourceLabel.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '线路：$_sourceLabel',
                    style: TextStyle(
                      fontSize: TronFontSize.caption,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ] else if (_permissionNeeded) ...[
                const Text('请在系统设置中允许本应用安装未知应用，授权后返回继续。'),
                TextButton(onPressed: _settings, child: const Text('前往系统设置')),
              ] else if (_path == null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('国内智能加速下载（默认开启）'),
                  subtitle: const Text('多线路并发测速优选 + 断点续传自动换源'),
                  value: _useSmartMirror,
                  onChanged: (value) => setState(() => _useSmartMirror = value),
                ),
              if (_error != null)
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              if (!downloading && !_installing)
                TextButton(
                  onPressed: () => AppUpdateDialog._openBrowser(context, info.htmlUrl),
                  child: const Text('浏览器打开 Releases'),
                ),
            ],
          ),
        ),
        actions: [
          if (_bgTask != null) ...[
            TextButton(
              onPressed: _cancelBackgroundDownload,
              child: const Text('取消下载'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TronColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: _moveToBackground,
              child: const Text('后台下载'),
            ),
          ] else if (_token != null)
            TextButton(
              onPressed: () => _token?.cancel(),
              child: const Text('取消下载'),
            )
          else if (_installing)
            const Text('正在准备安装…')
          else ...[
            TextButton(
              onPressed: () {
                AppUpdateService.ignoreVersion(info.latestVersion);
                Navigator.of(context).pop();
              },
              child: const Text('忽略此版本'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('稍后再说'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TronColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: _permissionNeeded ? _install : _download,
              child: Text(_permissionNeeded ? '已授权，继续安装' : '立即更新'),
            ),
          ],
        ],
      ),
    );
  }
}
