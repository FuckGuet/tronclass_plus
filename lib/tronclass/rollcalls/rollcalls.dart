import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:tronclass/auth/account_manager_controller.dart';
import 'package:tronclass/auth/saved_account_storage.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/data/model/tron_class/rollcalls_response/rollcalls_response.dart'
    show Rollcalls;
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/routes.dart';
import 'package:tronclass/tronclass/number_rollcalls/number_rollcalls_page.dart';
import 'package:tronclass/tronclass/radar_rollcalls/radar_rollcalls_page.dart';

import 'rollcalls_controller.dart';

class RollcallListPage extends StatelessWidget {
  const RollcallListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final RollcallController controller = Get.put(RollcallController());

    return Scaffold(
      appBar: AppBar(
        title: const Text('选择签到课程'),
        actions: [
          Obx(
            () => IconButton(
              tooltip: controller.autoRefreshEnabled.value
                  ? '关闭自动刷新（每8秒）'
                  : '开启自动刷新（防漏签）',
              onPressed: controller.toggleAutoRefresh,
              icon: Icon(
                Icons.autorenew,
                color: controller.autoRefreshEnabled.value
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
            ),
          ),
          IconButton(
            tooltip: '快速切换账号',
            icon: const Icon(Icons.switch_account_outlined),
            onPressed: () => _showQuickSwitchAccountSheet(context, controller),
          ),
          IconButton(
            tooltip: '签到记录',
            icon: const Icon(Icons.history),
            onPressed: () => Get.toNamed(AppRoute.rollcallHistoryPage),
          ),
          HiddenClickButton(controller: controller),
        ],
      ),
      body: SafeArea(
        child: Obx(() => Column(
              children: [
                MockDataBanner(showMockData: controller.showMockData.value),
                if (controller.autoRefreshEnabled.value)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    color: Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: 0.6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.autorenew,
                          size: 14,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '自动刷新已开启（每 8 秒检测一次新签到）',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () =>
                        controller.fetchRollcalls(isPullRefresh: true),
                    child: RollcallContent(controller: controller),
                  ),
                ),
              ],
            )),
      ),
    );
  }

  Future<void> _showQuickSwitchAccountSheet(
    BuildContext context,
    RollcallController controller,
  ) async {
    final accounts = SavedAccountStorage.loadAccounts();
    final currentUsername =
        getStorage.read<String>(GetStorageKeys.lastLoginUsername) ?? '';
    final currentOrgKey = AppOrg.current.orgKey;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Text(
                    '快速切换账号',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Divider(height: 1),
                if (accounts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    child: Text(
                      '暂无已保存账号',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: accounts.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: 68,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (_, index) {
                        final account = accounts[index];
                        final isCurrent = account.username == currentUsername &&
                            account.org.orgKey == currentOrgKey;
                        final hasSession = ChangkeClient.hasStoredSession(
                          username: account.username,
                          org: account.org,
                        );
                        final statusText = isCurrent
                            ? '当前'
                            : hasSession
                            ? '登录态有效'
                            : '需重新登录';
                        final statusColor = isCurrent
                            ? scheme.primary
                            : hasSession
                            ? Colors.green
                            : scheme.outline;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isCurrent
                                ? scheme.primaryContainer
                                : scheme.surfaceContainerHighest,
                            child: Icon(
                              isCurrent
                                  ? Icons.check_rounded
                                  : Icons.person_outline_rounded,
                              color: isCurrent
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            account.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${account.org.orgName} · $statusText',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: statusColor, fontSize: 12),
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            if (isCurrent) return;
                            if (!hasSession) {
                              await Get.toNamed(AppRoute.accountManagerPage);
                              await controller.fetchRollcalls(
                                isPullRefresh: true,
                              );
                              return;
                            }
                            final ok = await AccountManagerController
                                .switchAccountSession(account);
                            if (ok) {
                              await controller.fetchRollcalls(
                                isPullRefresh: true,
                              );
                            }
                          },
                        );
                      },
                    ),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: TextButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await Get.toNamed(AppRoute.accountManagerPage);
                      await controller.fetchRollcalls(isPullRefresh: true);
                    },
                    icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                    label: const Text('管理全部账号'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class HiddenClickButton extends StatelessWidget {
  final RollcallController controller;

  const HiddenClickButton({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() => GestureDetector(
          onTap: controller.onHiddenButtonTap,
          child: Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(right: 16),
            color: Colors.transparent,
            child: controller.clickCount.value > 0
                ? Center(
                    child: Text(
                      '${controller.clickCount.value}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  )
                : null,
          ),
        ));
  }
}

class MockDataBanner extends StatelessWidget {
  final bool showMockData;

  const MockDataBanner({
    super.key,
    required this.showMockData,
  });

  @override
  Widget build(BuildContext context) {
    if (!showMockData) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      color: Colors.orange.withValues(alpha: 0.1),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.science, size: 16, color: Colors.orange),
          SizedBox(width: 8),
          Text(
            "Mock数据模式已激活",
            style: TextStyle(
              color: Colors.orange,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class RollcallContent extends StatelessWidget {
  final RollcallController controller;

  const RollcallContent({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.errorMessage.value.isNotEmpty) {
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        controller.isAuthExpired.value
                            ? Icons.lock_outline
                            : Icons.cloud_off_outlined,
                        size: 48,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        controller.errorMessage.value,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => controller.fetchRollcalls(),
                            icon: const Icon(Icons.refresh),
                            label: const Text('重新加载'),
                          ),
                          if (controller.isAuthExpired.value)
                            FilledButton.icon(
                              onPressed: () async {
                                final ok = await Get.toNamed(AppRoute.loginPage);
                                if (ok == true) {
                                  controller.fetchRollcalls();
                                }
                              },
                              icon: const Icon(Icons.login),
                              label: const Text('去登录'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }

      if (controller.rollcalls.isEmpty) {
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child:
                    RollcallsEmpty(showMockData: controller.showMockData.value),
              ),
            ),
          ),
        );
      }

      return ListView.separated(
        separatorBuilder: (context, _) => Divider(
          thickness: 0.5,
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        itemCount: controller.rollcalls.length,
        itemBuilder: (context, index) {
          return RollcallItem(rollcall: controller.rollcalls[index]);
        },
      );
    });
  }
}

class RollcallItem extends StatelessWidget {
  final Rollcalls rollcall;

  const RollcallItem({
    super.key,
    required this.rollcall,
  });

  @override
  Widget build(BuildContext context) {
    final rollcallInfo = _getRollcallInfo();

    return InkWell(
      onTap: () => _handleNavigation(rollcallInfo),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            RollcallImage(),
            const SizedBox(width: 16),
            Expanded(
              child: RollcallDetails(
                rollcall: rollcall,
                rollcallInfo: rollcallInfo,
              ),
            ),
          ],
        ),
      ),
    );
  }

  RollcallInfo _getRollcallInfo() {
    if (rollcall.isNumber && !rollcall.isRadar) {
      return RollcallInfo(
        buttonText: "数字点名",
        buttonIconPath: "assets/images/number_rollcalls.svg",
        buttonColor: const Color(0xFF5ABBC6),
        route: AppRoute.numberRollcallsPage,
      );
    } else if (rollcall.isRadar && !rollcall.isNumber) {
      return RollcallInfo(
        buttonText: "雷达点名",
        buttonIconPath: "assets/images/rollcalls_icon-radar.svg",
        buttonColor: const Color(0xFF5B90EF),
        route: AppRoute.radarRollcallsPage,
      );
    } else {
      return RollcallInfo(
        buttonText: "二维码点名",
        buttonIconPath: "assets/images/qr_rollcalls.svg",
        buttonColor: const Color(0xFF74BC49),
        route: AppRoute.qrRollcallsPage,
      );
    }
  }

  Future<void> _handleNavigation(RollcallInfo info) async {
    if (info.route == AppRoute.radarRollcallsPage) {
      await Get.toNamed(info.route,
          arguments: RadarRollcallsPageArgs(rollcallId: rollcall.rollcallId));
    } else if (info.route == AppRoute.numberRollcallsPage) {
      await Get.toNamed(info.route,
          arguments: NumberRollcallsPageArgs(rollcallId: rollcall.rollcallId));
    } else {
      await Get.toNamed(info.route);
    }
    if (Get.isRegistered<RollcallController>()) {
      await Get.find<RollcallController>().fetchRollcalls(isPullRefresh: true);
    }
  }
}

class RollcallImage extends StatelessWidget {
  const RollcallImage({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.asset(
        "assets/images/rollcalls_item.png",
        fit: BoxFit.fitHeight,
        height: 80,
      ),
    );
  }
}

class RollcallDetails extends StatelessWidget {
  final Rollcalls rollcall;
  final RollcallInfo rollcallInfo;

  const RollcallDetails({
    super.key,
    required this.rollcall,
    required this.rollcallInfo,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rollcall.courseTitle,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          rollcall.createdByName,
          style: const TextStyle(color: Colors.grey),
        ),
        Text(
          rollcall.departmentName,
          style: const TextStyle(color: Colors.grey),
        ),
        if (rollcall.className.isNotEmpty)
          Text(
            rollcall.className,
            style: const TextStyle(color: Colors.grey),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            RollcallButton(
              text: rollcallInfo.buttonText,
              color: rollcallInfo.buttonColor,
              iconPath: rollcallInfo.buttonIconPath,
            ),
            RollcallStatusTag(status: rollcall.status),
          ],
        ),
      ],
    );
  }
}

class RollcallButton extends StatelessWidget {
  final String text;
  final Color color;
  final String iconPath;

  const RollcallButton({
    super.key,
    required this.text,
    required this.color,
    required this.iconPath,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            iconPath,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            width: 10,
            height: 10,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class RollcallStatusTag extends StatelessWidget {
  final String status;

  const RollcallStatusTag({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    if (status != "on_call_fine") return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        _getStatusText(status),
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  String _getStatusText(String status) {
    switch (status) {
      case "on_call_fine":
        return '已签到';
      case "present":
        return '出席';
      case "late":
        return '迟到';
      case "excused":
        return '请假';
      case "absent":
        return '缺席';
      default:
        return '未知';
    }
  }
}

class RollcallsEmpty extends StatelessWidget {
  final bool showMockData;

  const RollcallsEmpty({
    super.key,
    this.showMockData = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 64),
            child: Image.asset("assets/images/rollcalls_empty.png"),
          ),
          Text(
            "目前尚未开放签到",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          Text(
            showMockData ? "Mock数据已激活！下拉刷新查看模拟数据" : "老师说要签到？下拉刷新试试吧",
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

// 数据类
class RollcallInfo {
  final String buttonText;
  final String buttonIconPath;
  final Color buttonColor;
  final String route;

  const RollcallInfo({
    required this.buttonText,
    required this.buttonIconPath,
    required this.buttonColor,
    required this.route,
  });
}

// 保持向后兼容，移除旧的CustomButton
@Deprecated('Use RollcallButton instead')
class CustomButton extends StatelessWidget {
  final String text;
  final Color color;
  final Widget? prefixIcon;

  const CustomButton({
    super.key,
    required this.text,
    this.color = Colors.teal,
    this.prefixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (prefixIcon != null) ...[
            prefixIcon!,
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
