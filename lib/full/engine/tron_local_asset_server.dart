import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/model/tron_org.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_models.dart';

typedef LocalAssetLoader = Future<Uint8List?> Function(String assetPath);

/// 本地回环资源服务器 + 已鉴权反向代理。
///
/// 作用：
/// 1. 在 `http://127.0.0.1:<port>` 下直接托管已授权内置的 `assets/tronclass_web/` 资产（JS/CSS/PDF.js/MathJax/字体/图片），
///    全程不跳外网浏览器、不依赖外部 CDN 加载畅课主体包。
/// 2. 动态生成 `/env.js` 与 `/tronclass-plus-bridge.js`，将当前在 `tronclass_plus` 中切换好的学校/账号/会话
///    直接注入本地 SPA 运行时状态（无需二次登录）。
/// 3. 将 `/__tc_api/*`、/__tc_ntf/*、/__tc_stat/* 请求经由 `ChangkeClient.instance.dio` 转发到当前学校真实接口，
///    自动携带 `x-session-id` / Cookie / 固定设备 UA，彻底规避 CORS 与多账号串号。
/// 4. 严格执行 `FullModeConfig.behavior`：`hide` 模式下拦截所有签到 API；`bridge` 模式下把签到跳转交回 Flutter 原生页。
class TronLocalAssetServer {
  TronLocalAssetServer({
    LocalAssetLoader? assetLoader,
    Dio Function()? dioProvider,
    TronOrg Function()? orgProvider,
    String? Function()? sessionProvider,
    String Function()? usernameProvider,
    TronUserProfile? Function()? profileProvider,
    void Function(String sessionId)? onSessionRotated,
    Duration idleTimeout = const Duration(minutes: 10),
  }) : _assetLoader = assetLoader ?? _defaultAssetLoader,
       _dioProvider = dioProvider ?? (() => ChangkeClient.instance.dio),
       _orgProvider = orgProvider ?? (() => AppOrg.current),
       _sessionProvider =
           sessionProvider ?? (() => ChangkeClient.instance.sessionId),
       _usernameProvider =
           usernameProvider ?? (() => ChangkeClient.instance.username),
       _profileProvider = profileProvider ?? (() => null),
       _onSessionRotated =
           onSessionRotated ??
           ((sessionId) => ChangkeClient.instance.adoptSession(sessionId)),
       _idleTimeout = idleTimeout;

  static final TronLocalAssetServer instance = TronLocalAssetServer();

  final LocalAssetLoader _assetLoader;
  final Dio Function() _dioProvider;
  final TronOrg Function() _orgProvider;
  final String? Function() _sessionProvider;
  final String Function() _usernameProvider;
  final TronUserProfile? Function() _profileProvider;
  final void Function(String sessionId) _onSessionRotated;
  final Duration _idleTimeout;

  HttpServer? _server;
  Timer? _idleTimer;
  TronUserProfile? _cachedProfile;
  String _hydratedAccountKey = '';
  int _sessionGeneration = 0;
  bool _darkMode = false;

  bool get isRunning => _server != null;
  int? get port => _server?.port;
  String get baseUrl => 'http://127.0.0.1:${_server?.port ?? 0}';
  String get hydratedAccountKey => _hydratedAccountKey;
  int get sessionGeneration => _sessionGeneration;

  String get currentAccountKey =>
      '${_orgProvider().orgKey}|${_usernameProvider()}';

  void setActiveProfile(TronUserProfile? profile) {
    _cachedProfile = profile;
  }

  void setDarkMode(bool value) {
    _darkMode = value;
  }

  /// 切换账号或退出后调用，使下一次进入本地引擎时强制刷新注入态与缓存。
  void invalidateAccountSession() {
    _cachedProfile = null;
    _hydratedAccountKey = '';
    _sessionGeneration++;
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_idleTimeout <= Duration.zero) return;
    _idleTimer = Timer(_idleTimeout, () {
      unawaited(stop());
    });
  }

  Future<String> ensureStarted() async {
    if (_server == null) {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _server!.listen(
        (req) {
          unawaited(_handleRequest(req));
        },
        onError: (_) {},
      );
    }
    _hydratedAccountKey = currentAccountKey;
    _resetIdleTimer();
    return baseUrl;
  }

  Future<void> stop() async {
    _idleTimer?.cancel();
    _idleTimer = null;
    final s = _server;
    _server = null;
    if (s != null) {
      await s.close(force: true);
    }
  }

  static Future<Uint8List?> _defaultAssetLoader(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    _resetIdleTimer();
    final response = request.response;
    try {
      final origin = request.headers.value('origin');
      if (origin != null && origin.isNotEmpty && origin != baseUrl) {
        response.statusCode = HttpStatus.forbidden;
        response.write('Forbidden Origin');
        await response.close();
        return;
      }
      _setCorsHeaders(response, origin);
      if (request.method == 'OPTIONS') {
        response.statusCode = HttpStatus.noContent;
        await response.close();
        return;
      }

      final path = request.uri.path;

      if (path == '/tronclass-plus-bridge.js') {
        final js = _buildBridgeScript();
        response.statusCode = HttpStatus.ok;
        response.headers.contentType = ContentType(
          'application',
          'javascript',
          charset: 'utf-8',
        );
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        response.add(utf8.encode(js));
        await response.close();
        return;
      }

      if (path == '/env.js') {
        final js = _buildEnvScript();
        response.statusCode = HttpStatus.ok;
        response.headers.contentType = ContentType(
          'application',
          'javascript',
          charset: 'utf-8',
        );
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        response.add(utf8.encode(js));
        await response.close();
        return;
      }

      if (path.startsWith('/__tc_api/') ||
          path.startsWith('/__tc_ntf/') ||
          path.startsWith('/__tc_stat/') ||
          path.startsWith('/api/') ||
          path.startsWith('/statistics/api/')) {
        await _handleProxy(request);
        return;
      }

      await _handleStaticAsset(request);
    } catch (e) {
      try {
        response.statusCode = HttpStatus.internalServerError;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode({'message': 'local engine error: $e'}));
        await response.close();
      } catch (_) {}
    }
  }

  void _setCorsHeaders(HttpResponse response, String? origin) {
    if (origin != null && origin == baseUrl) {
      response.headers.set('Access-Control-Allow-Origin', baseUrl);
      response.headers.set('Vary', 'Origin');
    }
    response.headers.set(
      'Access-Control-Allow-Methods',
      'GET, POST, PUT, PATCH, DELETE, OPTIONS, HEAD',
    );
    response.headers.set(
      'Access-Control-Allow-Headers',
      'Content-Type, Authorization, X-Requested-With, x-session-id, Accept-Language, SESSION',
    );
    response.headers.set('Access-Control-Expose-Headers', 'x-session-id');
  }

  Future<void> _handleProxy(HttpRequest request) async {
    final response = request.response;
    final org = _orgProvider();
    final apiBase = org.apiUrl.endsWith('/')
        ? org.apiUrl.substring(0, org.apiUrl.length - 1)
        : org.apiUrl;
    final ntfBase = (org.ntfUrl != null && org.ntfUrl!.isNotEmpty)
        ? (org.ntfUrl!.endsWith('/')
              ? org.ntfUrl!.substring(0, org.ntfUrl!.length - 1)
              : org.ntfUrl!)
        : '$apiBase/ntf';

    final reqPath = request.uri.path;
    final query = request.uri.hasQuery ? '?${request.uri.query}' : '';

    String upstreamUrl;
    String logicalPath;
    if (reqPath.startsWith('/__tc_ntf/')) {
      final sub = reqPath.substring('/__tc_ntf'.length);
      logicalPath = sub;
      upstreamUrl = '$ntfBase$sub$query';
    } else if (reqPath.startsWith('/__tc_api/')) {
      final sub = reqPath.substring('/__tc_api'.length);
      logicalPath = sub;
      upstreamUrl = '$apiBase$sub$query';
    } else if (reqPath.startsWith('/__tc_stat/')) {
      final sub = reqPath.substring('/__tc_stat'.length);
      logicalPath = sub;
      upstreamUrl = '$apiBase$sub$query';
    } else {
      logicalPath = reqPath;
      upstreamUrl = '$apiBase$reqPath$query';
    }

    // 隐藏模式下严禁通过本地引擎调用任何签到 API，避免与 TronClass Plus 冲突。
    if (FullModeConfig.isRollcallHidden &&
        FullModeConfig.isRollcallUrlOrRoute(logicalPath)) {
      response.headers.contentType = ContentType.json;
      if (request.method == 'GET') {
        response.statusCode = HttpStatus.ok;
        response.write(jsonEncode({'rollcalls': []}));
      } else {
        response.statusCode = HttpStatus.forbidden;
        response.write(
          jsonEncode({'message': 'rollcall disabled in full mode'}),
        );
      }
      await response.close();
      return;
    }

    final bodyBytes = await _readRequestBody(request);
    final headers = <String, dynamic>{};
    final contentType = request.headers.value(HttpHeaders.contentTypeHeader);
    if (contentType != null && contentType.isNotEmpty) {
      headers['Content-Type'] = contentType;
    }
    final acceptLang = request.headers.value(HttpHeaders.acceptLanguageHeader);
    if (acceptLang != null && acceptLang.isNotEmpty) {
      headers['Accept-Language'] = acceptLang;
    }
    final accept = request.headers.value(HttpHeaders.acceptHeader);
    if (accept != null && accept.isNotEmpty) {
      headers['Accept'] = accept;
    }

    final expectedKey = currentAccountKey;
    final dio = _dioProvider();
    final resp = await dio.request<List<int>>(
      upstreamUrl,
      data: bodyBytes.isEmpty ? null : bodyBytes,
      options: Options(
        method: request.method,
        headers: headers,
        responseType: ResponseType.bytes,
        followRedirects: true,
        validateStatus: (status) => status != null,
      ),
    );

    final rotatedSession = resp.headers.value('x-session-id');
    if (rotatedSession != null &&
        rotatedSession.isNotEmpty &&
        !logicalPath.contains('/api/logout') &&
        currentAccountKey == expectedKey) {
      _onSessionRotated(rotatedSession);
      response.headers.set('x-session-id', rotatedSession);
    }

    response.statusCode = resp.statusCode ?? HttpStatus.badGateway;
    final upstreamContentType = resp.headers.value(
      HttpHeaders.contentTypeHeader,
    );
    if (upstreamContentType != null && upstreamContentType.isNotEmpty) {
      response.headers.set(HttpHeaders.contentTypeHeader, upstreamContentType);
    }
    final data = resp.data;
    if (data != null && data.isNotEmpty) {
      response.add(data);
    }
    await response.close();
  }

  Future<Uint8List> _readRequestBody(HttpRequest request) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  Future<void> _handleStaticAsset(HttpRequest request) async {
    final response = request.response;
    final rawPath = Uri.decodeComponent(request.uri.path);

    if (_containsTraversal(rawPath)) {
      response.statusCode = HttpStatus.forbidden;
      response.write('Forbidden');
      await response.close();
      return;
    }

    String rel = rawPath.startsWith('/') ? rawPath.substring(1) : rawPath;
    if (rel.isEmpty) rel = 'index.html';

    Uint8List? bytes = await _assetLoader('assets/tronclass_web/$rel');
    var servedPath = rel;

    if (bytes == null && !_looksLikeStaticFile(rel)) {
      // Vue Router history 模式 SPA 回退至 index.html
      bytes = await _assetLoader('assets/tronclass_web/index.html');
      servedPath = 'index.html';
    }

    if (bytes == null) {
      response.statusCode = HttpStatus.notFound;
      response.write('Not Found: $rel');
      await response.close();
      return;
    }

    if (servedPath == 'index.html') {
      final html = _injectBridgeIntoIndex(utf8.decode(bytes, allowMalformed: true));
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.html;
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      response.add(utf8.encode(html));
      await response.close();
      return;
    }

    response.statusCode = HttpStatus.ok;
    response.headers.set(HttpHeaders.contentTypeHeader, _mimeTypeFor(servedPath));
    response.add(bytes);
    await response.close();
  }

  String _injectBridgeIntoIndex(String html) {
    final tag =
        '<script src="/tronclass-plus-bridge.js?g=$_sessionGeneration"></script>';
    if (html.contains('tronclass-plus-bridge.js')) return html;
    final headClose = html.indexOf('</head>');
    if (headClose != -1) {
      return '${html.substring(0, headClose)}$tag${html.substring(headClose)}';
    }
    return '$tag$html';
  }

  bool _containsTraversal(String path) {
    if (path.contains('\x00') || path.contains('\\')) return true;
    final segments = path.split('/');
    for (final s in segments) {
      if (s == '..') return true;
    }
    return false;
  }

  bool _looksLikeStaticFile(String relPath) {
    final last = relPath.split('/').last;
    return last.contains('.') && !last.endsWith('.');
  }

  String _buildEnvScript() {
    final org = _orgProvider();
    final orgNameJson = jsonEncode(org.orgName);
    final areaJson = jsonEncode(org.area);
    return '''
window.APPRuntime = window.APPRuntime || {};
window.APPRuntime.ENVIRONMENT = "prod";
window.APPRuntime.PLATFORM = "";
window.APPRuntime.ORG_NAME = $orgNameJson;
window.APPRuntime.SHOW_VCONSOLE = false;
window.APPRuntime.MIN_CLICK_INTERVAL = 500;
window.APPRuntime.LIFF_ID = "";
window.APPRuntime.TARGET_PLATFORM_MAPPER = {};
window.APPRuntime.AREA = $areaJson;
window.APPRuntime.DEFAULT_LOGIN_METHOD = "normal";
window.APPRuntime.OFFLINE_MODE = false;
window.APPRuntime.ORG_INFO = null;
window.APPRuntime.TC_HOST = "";
window.APPRuntime.H5_HOST = "";
window.APPRuntime.AUTO_LOGIN = false;
window.APPRuntime.FORCE_CLEAR_CACHE_VERSION = "";
window.APPRuntime.LOGIN_HIDDEN_AREA = true;
window.APPRuntime.APP_DISPLAY_NAME = "TronClass Plus";
window.APPRuntime.SUPER_APP_PLATFORM = "web";
''';
  }

  String _buildBridgeScript() {
    final org = _orgProvider();
    final profile = _cachedProfile ?? _profileProvider();
    final username = _usernameProvider();
    final sessionId = _sessionProvider() ?? '';
    final origin = baseUrl;

    final orgPayload = <String, dynamic>{
      'id': org.id,
      'orgName': org.orgName,
      'code': org.id?.toString() ?? org.apiHost,
      'area': org.area,
      'apiUrl': '$origin/__tc_api',
      'ntfUrl': '$origin/__tc_ntf',
      'apiPrefix': {
        'api': '$origin/__tc_api',
        'ntf': '$origin/__tc_ntf',
        'lrp': '$origin/__tc_api',
        'yeeke': '$origin/__tc_api',
      },
      'isPublic': org.isPublic,
    };

    final userPayload = profile?.toBridgeJson() ??
        {
          'id': 0,
          'name': username,
          'user_no': username,
          'userNo': username,
        };

    final globalState = <String, dynamic>{
      'area': org.area,
      'org': orgPayload,
      'isLogin': sessionId.isNotEmpty,
      'account': username,
      'sessionID': sessionId,
      'identityRefreshToken': '',
      'loginType': 'normal',
      'deliveryOrg': '',
      'userID': profile?.id ?? 0,
      'user': userPayload,
      'platform': 'web',
      'targetPlatform': 'web',
      'language': 'zh-Hans',
      'apiPrefix': {
        'api': '$origin/__tc_api',
        'ntf': '$origin/__tc_ntf',
        'lrp': '$origin/__tc_api',
        'yeeke': '$origin/__tc_api',
      },
      'settings': {
        'darkMode': _darkMode,
        'readLaunchSlides': ['done'],
        'dragablePositions': {},
        'preferredLanguage': 'zh-Hans',
        'supportedLangs': null,
      },
      'lmsVersion': '2.17.0',
    };

    final mode = FullModeConfig.buildVariantKey;
    final stateJson = jsonEncode(globalState);

    return '''
(function() {
  var GLOBAL_STATE = $stateJson;
  var ROLLCALL_MODE = "$mode";
  var ACCOUNT_KEY = ${jsonEncode(currentAccountKey)};

  // 1. 切换账号后清理旧账号本地缓存，确保串号不可能发生
  try {
    var prevKey = localStorage.getItem("__tc_plus_account_key");
    if (prevKey !== ACCOUNT_KEY) {
      localStorage.clear();
      localStorage.setItem("__tc_plus_account_key", ACCOUNT_KEY);
    }
    localStorage.setItem("_cap_global", JSON.stringify(GLOBAL_STATE));
    localStorage.setItem("global", JSON.stringify(GLOBAL_STATE));
  } catch (e) {}

  // 2. 最小 Capacitor/Cordova 兼容桩，避免原包调用原生桥报错
  window.Capacitor = window.Capacitor || {
    isNative: false,
    platform: "web",
    Plugins: {},
    convertFileSrc: function(u) { return u; }
  };

  // 3. 屏蔽第三方日志上报与调试域（不含任何硬编码上报凭据）
  var BLOCKED_HOSTS = [
    "mobile-log-agent.tronclass.com.cn",
    "pagespy.tronclass.com.cn"
  ];
  function isBlockedUrl(url) {
    if (!url || typeof url !== "string") return false;
    for (var i = 0; i < BLOCKED_HOSTS.length; i++) {
      if (url.indexOf(BLOCKED_HOSTS[i]) !== -1) return true;
    }
    return false;
  }

  function isRollcallPath(val) {
    if (!val || typeof val !== "string") return false;
    var lower = val.toLowerCase();
    return lower.indexOf("ongoing-rollcall") !== -1 ||
           lower.indexOf("qrcode-rollcall") !== -1 ||
           lower.indexOf("number-rollcall") !== -1 ||
           lower.indexOf("radar-rollcall") !== -1 ||
           lower.indexOf("self-registration-rollcall") !== -1 ||
           lower.indexOf("group-rollcall") !== -1 ||
           lower.indexOf("/rollcall/") !== -1 ||
           lower.indexOf("/rollcalls") !== -1;
  }

  function postToFlutter(msg) {
    try {
      if (window.TronClassPlusBridge && window.TronClassPlusBridge.postMessage) {
        window.TronClassPlusBridge.postMessage(JSON.stringify(msg));
      }
    } catch (e) {}
  }

  function handleRollcallIntercept(path) {
    if (ROLLCALL_MODE === "bridge") {
      var isQr = (path || "").toLowerCase().indexOf("qrcode") !== -1;
      postToFlutter({ action: "open_plus_rollcall", qr: isQr, path: path || "" });
    }
    return true;
  }

  // 拦截 fetch
  if (window.fetch) {
    var origFetch = window.fetch;
    window.fetch = function(input, init) {
      var url = typeof input === "string" ? input : (input && input.url ? input.url : "");
      if (isBlockedUrl(url)) {
        return Promise.resolve(new Response("{}", { status: 204 }));
      }
      if (ROLLCALL_MODE === "hide" && isRollcallPath(url)) {
        return Promise.resolve(new Response('{"rollcalls":[]}', {
          status: 200,
          headers: { "Content-Type": "application/json" }
        }));
      }
      return origFetch.apply(this, arguments);
    };
  }

  // 拦截 XMLHttpRequest
  var origOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function(method, url) {
    this.__tc_url = String(url || "");
    if (isBlockedUrl(this.__tc_url)) {
      return origOpen.call(this, method, "data:application/json,{}", true);
    }
    return origOpen.apply(this, arguments);
  };

  // 拦截 history 路由跳转中的签到页
  ["pushState", "replaceState"].forEach(function(fnName) {
    var orig = history[fnName];
    if (!orig) return;
    history[fnName] = function(state, title, url) {
      if (url && isRollcallPath(String(url))) {
        handleRollcallIntercept(String(url));
        return;
      }
      return orig.apply(this, arguments);
    };
  });

  // hide 模式下自动隐藏含签到路由的 DOM 节点
  if (ROLLCALL_MODE === "hide") {
    function pruneRollcallDom() {
      try {
        var nodes = document.querySelectorAll('a[href*="rollcall"], [data-route*="rollcall"]');
        for (var i = 0; i < nodes.length; i++) {
          nodes[i].style.display = "none";
        }
      } catch (e) {}
    }
    if (document.readyState === "loading") {
      document.addEventListener("DOMContentLoaded", pruneRollcallDom);
    } else {
      pruneRollcallDom();
    }
    try {
      var observer = new MutationObserver(pruneRollcallDom);
      observer.observe(document.documentElement, { childList: true, subtree: true });
    } catch (e) {}
  }

  // bridge 模式下拦截点击含签到路由的元素
  if (ROLLCALL_MODE === "bridge") {
    document.addEventListener("click", function(e) {
      var el = e.target;
      while (el && el !== document.body) {
        var href = el.getAttribute && (el.getAttribute("href") || el.getAttribute("data-route") || "");
        if (href && isRollcallPath(href)) {
          e.preventDefault();
          e.stopPropagation();
          handleRollcallIntercept(href);
          return;
        }
        el = el.parentElement;
      }
    }, true);
  }
})();
''';
  }

  String _mimeTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.html') || lower.endsWith('.htm')) {
      return 'text/html; charset=utf-8';
    }
    if (lower.endsWith('.js') || lower.endsWith('.mjs')) {
      return 'application/javascript; charset=utf-8';
    }
    if (lower.endsWith('.css')) return 'text/css; charset=utf-8';
    if (lower.endsWith('.json')) return 'application/json; charset=utf-8';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.ico')) return 'image/x-icon';
    if (lower.endsWith('.woff2')) return 'font/woff2';
    if (lower.endsWith('.woff')) return 'font/woff';
    if (lower.endsWith('.ttf')) return 'font/ttf';
    if (lower.endsWith('.otf')) return 'font/otf';
    if (lower.endsWith('.wasm')) return 'application/wasm';
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.bcmap')) return 'application/octet-stream';
    if (lower.endsWith('.properties')) return 'text/plain; charset=utf-8';
    return 'application/octet-stream';
  }
}
