import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/full/pages/courses_tab.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/home_tab.dart';
import 'package:tronclass/full/pages/notifications_tab.dart';
import 'package:tronclass/full/pages/profile_tab.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/update/app_update_dialog.dart';
import 'package:tronclass/update/app_update_service.dart';

/// 仿原版畅课 2.17.0 的统一主外壳（4 Tab：首页 / 课程 / 通知 / 我的），
/// 并无缝集成 TronClass Plus 全部增强能力（扫码、雷达/数字签到、多账号、历史、备份）。
class TronFullShellPage extends StatefulWidget {
  const TronFullShellPage({super.key});

  @override
  State<TronFullShellPage> createState() => _TronFullShellPageState();
}

class _TronFullShellPageState extends State<TronFullShellPage> {
  late final FullShellController _controller;
  Timer? _autoUpdateTimer;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<FullShellController>()
        ? Get.find<FullShellController>()
        : Get.put(FullShellController());
    _controller.ensureSyncedWithCurrentAccount();
    if (AppUpdateService.shouldAutoCheckOnLaunch()) {
      _autoUpdateTimer = Timer(const Duration(milliseconds: 1200), () async {
        if (mounted && AppUpdateService.shouldAutoCheckOnLaunch()) {
          await AppUpdateDialog.checkAndPrompt(context);
        }
      });
    }
  }

  @override
  void dispose() {
    _autoUpdateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Obx(() {
        final currentIndex = _controller.tabIndex.value;
        final unread = _controller.unreadCount.value;
        return PopScope(
          canPop: currentIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && currentIndex != 0) {
              _controller.tabIndex.value = 0;
            }
          },
          child: Scaffold(
            body: IndexedStack(
              index: currentIndex,
              children: [
                FullHomeTab(controller: _controller),
                FullCoursesTab(controller: _controller),
                FullNotificationsTab(controller: _controller),
                FullProfileTab(controller: _controller),
              ],
            ),
            bottomNavigationBar: _TronBottomTabBar(
              currentIndex: currentIndex,
              unreadCount: unread,
              onTap: (i) {
                _controller.tabIndex.value = i;
                if (i == 2 &&
                    _controller.isLoggedIn.value &&
                    _controller.notifications.isEmpty) {
                  _controller.loadNotifications();
                }
              },
            ),
          ),
        );
      }),
    );
  }
}

/// 仿原版 `index__tab-bar-eTpFA` 底部导航栏（柔和上阴影、选中药丸背板、#00BBBD 选中态）。
class _TronBottomTabBar extends StatelessWidget {
  const _TronBottomTabBar({
    required this.currentIndex,
    required this.unreadCount,
    required this.onTap,
  });

  final int currentIndex;
  final int unreadCount;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: TronTheme.cardColor(context),
        border: isDark
            ? Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              )
            : null,
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 18,
                  offset: Offset(0, -4),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _TronTabItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: '首页',
                selected: currentIndex == 0,
                onTap: () => onTap(0),
              ),
              _TronTabItem(
                icon: Icons.menu_book_outlined,
                selectedIcon: Icons.menu_book_rounded,
                label: '课程',
                selected: currentIndex == 1,
                onTap: () => onTap(1),
              ),
              _TronTabItem(
                icon: Icons.notifications_outlined,
                selectedIcon: Icons.notifications_rounded,
                label: '通知',
                selected: currentIndex == 2,
                badgeCount: unreadCount,
                onTap: () => onTap(2),
              ),
              _TronTabItem(
                icon: Icons.person_outline,
                selectedIcon: Icons.person_rounded,
                label: '我的',
                selected: currentIndex == 3,
                onTap: () => onTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TronTabItem extends StatelessWidget {
  const _TronTabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = selected ? TronColors.primary : TronColors.placeholder;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: selected
                    ? TronColors.primary.withValues(alpha: isDark ? 0.18 : 0.11)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(selected ? selectedIcon : icon, size: 22, color: color),
                  if (badgeCount > 0)
                    Positioned(
                      top: -4,
                      right: -10,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: TronColors.danger,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
