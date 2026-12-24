import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/routes.dart';

/// 完整功能内遇到「签到/点名」相关入口时的行为策略。
///
/// 通过编译期参数 `--dart-define=FULL_MODE_ROLLCALL_BEHAVIOR=hide|bridge` 控制：
/// - `bridge`（默认）：保留入口，但点击后强制路由至 TronClass Plus 原生签到页，绝不调用原版签到逻辑。
/// - `hide`：彻底隐藏/过滤/拦截所有签到与点名入口，签到统一留在 TronClass Plus 首页。
enum FullModeRollcallBehavior {
  hide,
  bridge,
}

class FullModeConfig {
  FullModeConfig._();

  static const String _envValue = String.fromEnvironment(
    'FULL_MODE_ROLLCALL_BEHAVIOR',
    defaultValue: 'bridge',
  );

  static FullModeRollcallBehavior? _overrideForTest;

  static FullModeRollcallBehavior get behavior {
    final override = _overrideForTest;
    if (override != null) return override;
    return _envValue.toLowerCase() == 'bridge'
        ? FullModeRollcallBehavior.bridge
        : FullModeRollcallBehavior.hide;
  }

  @visibleForTesting
  static void setBehaviorForTest(FullModeRollcallBehavior? value) {
    _overrideForTest = value;
  }

  static bool get isRollcallHidden => behavior == FullModeRollcallBehavior.hide;

  static bool get isRollcallBridged =>
      behavior == FullModeRollcallBehavior.bridge;

  static String get buildVariantKey => isRollcallHidden ? 'hide' : 'bridge';

  static String get buildVariantLabel =>
      isRollcallHidden ? '完整功能 · 纯净无签到版' : 'TronClass Plus · 原生全功能版';

  static String get buildVariantDescription => isRollcallHidden
      ? '完整功能内已彻底移除与屏蔽所有签到/点名入口，请返回 TronClass Plus 首页使用原生签到。'
      : '完整畅课原生界面已无缝接入 Plus 扫码、雷达自选定位、数字签到、多账号管理与备份。';

  /// 判断活动/待办/通知类型是否属于签到或点名。
  static bool isRollcallType(String? type) {
    if (type == null || type.isEmpty) return false;
    final lower = type.toLowerCase();
    return lower.contains('rollcall') ||
        lower.contains('roll_call') ||
        lower.contains('roll-call') ||
        lower.contains('attendance_check');
  }

  /// 判断路由或 API 路径是否属于签到/点名。
  static bool isRollcallUrlOrRoute(String path) {
    if (path.isEmpty) return false;
    final lower = path.toLowerCase();
    const patterns = <String>[
      'ongoing-rollcall-list',
      'qrcode-rollcall',
      'number-rollcall',
      'radar-rollcall',
      'self-registration-rollcall',
      'group-rollcall',
      '/api/rollcall',
      '/api/radar/rollcalls',
      'student-onprogress-rollcalls',
      '/students_rollcalls',
      '/rollcall/list',
      '/rollcall/new',
      '/rollcall/student-history',
      '/rollcall-score',
      '/rollcall/scores',
      '/rollcall/setting',
    ];
    for (final p in patterns) {
      if (lower.contains(p)) return true;
    }
    return RegExp(r'/rollcalls?(?:/|\?|$)').hasMatch(lower);
  }

  /// 判断通知标题/内容/类型是否属于签到通知。
  static bool isRollcallNotification({
    String? type,
    String? category,
    String? payloadPath,
  }) {
    if (isRollcallType(type) || isRollcallType(category)) return true;
    if (payloadPath != null && isRollcallUrlOrRoute(payloadPath)) return true;
    return false;
  }

  /// 在桥接模式下跳转至 TronClass Plus 原生签到页（未登录时先拉起登录页）；隐藏模式下不执行任何操作。
  static Future<void> openPlusRollcall({bool qr = false}) async {
    if (isRollcallHidden) return;
    if (!ChangkeClient.instance.isLoggedIn) {
      final loggedIn = await Get.toNamed(AppRoute.loginPage);
      if (loggedIn != true || !ChangkeClient.instance.isLoggedIn) return;
    }
    await Get.toNamed(qr ? AppRoute.qrRollcallsPage : AppRoute.rollcallListPage);
  }
}
