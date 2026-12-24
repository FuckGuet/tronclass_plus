import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 本地内置畅课引擎容器页面。
///
/// 仅加载 `http://127.0.0.1:<port>/...` 下已授权内置的畅课原版 web/JS 资产，
/// 适用于考试作答、PDF.js 文档渲染、MathJax 公式富文本及 SCORM/LAMS 等复杂活动。
/// 全程不跳外网网页版，并按当前切换的账号与 `FullModeConfig.behavior` 自动隔离与拦截。
class TronLocalEnginePage extends StatefulWidget {
  const TronLocalEnginePage({
    super.key,
    required this.initialRoute,
    this.title = '内置畅课视图',
  });

  final String initialRoute;
  final String title;

  static Future<void> open({
    required String route,
    String title = '内置畅课视图',
  }) async {
    await Get.to(() => TronLocalEnginePage(initialRoute: route, title: title));
  }

  @override
  State<TronLocalEnginePage> createState() => _TronLocalEnginePageState();
}

class _TronLocalEnginePageState extends State<TronLocalEnginePage> {
  WebViewController? _controller;
  bool _ready = false;
  double _progress = 0;
  String? _error;

  static String? _lastLoadedAccountKey;
  static int? _lastLoadedSessionGeneration;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final server = TronLocalAssetServer.instance;
      final isDark =
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
      server.setDarkMode(isDark);
      final baseUrl = await server.ensureStarted();
      final currentAccountKey = server.currentAccountKey;
      final currentGeneration = server.sessionGeneration;
      final sessionChanged =
          (_lastLoadedAccountKey != null &&
              _lastLoadedAccountKey != currentAccountKey) ||
          (_lastLoadedSessionGeneration != null &&
              _lastLoadedSessionGeneration != currentGeneration);

      final normalizedRoute = widget.initialRoute.startsWith('/')
          ? widget.initialRoute
          : '/${widget.initialRoute}';
      final targetUri = Uri.parse('$baseUrl$normalizedRoute');

      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(isDark ? TronColors.pageBgDark : Colors.white)
        ..addJavaScriptChannel(
          'TronClassPlusBridge',
          onMessageReceived: _handleBridgeMessage,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (p) {
              if (!mounted) return;
              setState(() => _progress = p / 100);
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame == true && mounted) {
                setState(() => _error = '内置页面加载失败：${error.description}');
              }
            },
            onNavigationRequest: (request) async {
              final uri = Uri.tryParse(request.url);
              if (uri == null) return NavigationDecision.prevent;

              // 始终允许本地回环引擎内部路由
              if (uri.host == '127.0.0.1' || uri.host == 'localhost') {
                if (FullModeConfig.isRollcallUrlOrRoute(uri.path)) {
                  if (FullModeConfig.isRollcallBridged) {
                    FullModeConfig.openPlusRollcall(
                      qr: uri.path.toLowerCase().contains('qrcode'),
                    );
                  }
                  return NavigationDecision.prevent;
                }
                return NavigationDecision.navigate;
              }

              // 拦截外部网页跳转，仅允许显式外链在系统浏览器中打开，绝不劫持跳回原版 Web
              if (uri.scheme == 'http' || uri.scheme == 'https') {
                if (uri.path.toLowerCase().contains('login') ||
                    uri.host.contains('tronclass.com')) {
                  return NavigationDecision.prevent;
                }
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              }
              return NavigationDecision.prevent;
            },
          ),
        );

      if (sessionChanged) {
        await controller.clearCache();
        await controller.clearLocalStorage();
        await WebViewCookieManager().clearCookies();
      }
      _lastLoadedAccountKey = currentAccountKey;
      _lastLoadedSessionGeneration = currentGeneration;

      await controller.loadRequest(targetUri);

      if (!mounted) return;
      setState(() {
        _controller = controller;
        _ready = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '内置引擎启动失败：$e');
    }
  }

  void _handleBridgeMessage(JavaScriptMessage message) {
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map) return;
      final action = decoded['action'];
      if (action == 'open_plus_rollcall') {
        if (FullModeConfig.isRollcallBridged) {
          final qr = decoded['qr'] == true;
          FullModeConfig.openPlusRollcall(qr: qr);
        }
      } else if (action == 'close') {
        if (mounted) Get.back();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final c = _controller;
          if (c != null && await c.canGoBack()) {
            await c.goBack();
            return;
          }
          if (mounted) Get.back();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.title),
            actions: [
              IconButton(
                tooltip: '刷新',
                icon: const Icon(Icons.refresh),
                onPressed: _ready ? () => _controller?.reload() : null,
              ),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close),
                onPressed: () => Get.back(),
              ),
            ],
          ),
          body: _error != null
              ? TronErrorView(
                  message: _error!,
                  onRetry: () {
                    setState(() {
                      _error = null;
                      _ready = false;
                    });
                    _bootstrap();
                  },
                )
              : Stack(
                  children: [
                    if (_ready && _controller != null)
                      WebViewWidget(controller: _controller!)
                    else
                      const Center(
                        child: CircularProgressIndicator(
                          color: TronColors.primary,
                        ),
                      ),
                    if (_ready && _progress < 1.0)
                      LinearProgressIndicator(
                        value: _progress,
                        color: TronColors.primary,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
