import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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
  bool _mirror = false;
  bool _permissionNeeded = false;
  bool _installing = false;
  String? _path;
  String? _error;
  CancelToken? _token;
  int _received = 0;
  int _total = 0;

  @override
  void dispose() {
    _token?.cancel();
    super.dispose();
  }

  Future<void> _download() async {
    if (_token != null) return;
    final token = CancelToken();
    setState(() {
      _token = token;
      _error = null;
      _received = 0;
      _total = widget.info.asset.size;
    });
    try {
      final path = await AppUpdateService.downloadApk(
        widget.info,
        useMirror: _mirror,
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
      if (!token.isCancelled) _error = '下载失败，请切换加速节点重试，或在浏览器中下载。';
      return;
    } finally {
      if (mounted) setState(() => _token = null);
    }
    if (mounted) await _install();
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

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final theme = Theme.of(context);
    final current = widget.currentVersion;
    final downloading = _token != null;
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0).toDouble() : null;
    final size = info.asset.size > 0 ? _size(info.asset.size) : '大小未知';
    return PopScope(
      canPop: !downloading,
      child: AlertDialog(
        scrollable: true,
        title: const Text('发现新版本'),
        content: SizedBox(
          width: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${current.isEmpty ? '' : 'v$current → '}v${info.latestVersion}',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              Text('${info.matchedAbi} · $size'),
              const Divider(height: 24),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: SingleChildScrollView(
                  primary: false,
                  child: Text(info.releaseNotes.isEmpty ? '暂无更新日志' : info.releaseNotes),
                ),
              ),
              const SizedBox(height: 16),
              if (downloading) ...[
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 8),
                Text(progress == null
                    ? '已下载 ${_size(_received)}'
                    : '${(progress * 100).floor()}% · ${_size(_received)} / ${_size(_total)}'),
              ] else if (_permissionNeeded) ...[
                const Text('请在系统设置中允许本应用安装未知应用，授权后返回继续。'),
                TextButton(onPressed: _settings, child: const Text('前往系统设置')),
              ] else if (_path == null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('使用国内加速节点下载'),
                  subtitle: const Text('直连缓慢时开启（第三方镜像）'),
                  value: _mirror,
                  onChanged: (value) => setState(() => _mirror = value),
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
          if (downloading)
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
              onPressed: _permissionNeeded ? _install : _download,
              child: Text(_permissionNeeded ? '已授权，继续安装' : '立即更新'),
            ),
          ],
        ],
      ),
    );
  }
}
