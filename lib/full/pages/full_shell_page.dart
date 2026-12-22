import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/full/pages/courses_tab.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/home_tab.dart';
import 'package:tronclass/full/pages/notifications_tab.dart';
import 'package:tronclass/full/pages/profile_tab.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

/// 畅课完整功能外壳页（4 Tab：首页 / 课程 / 通知 / 我的）。
class TronFullShellPage extends StatefulWidget {
  const TronFullShellPage({super.key});

  @override
  State<TronFullShellPage> createState() => _TronFullShellPageState();
}

class _TronFullShellPageState extends State<TronFullShellPage> {
  late final FullShellController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<FullShellController>()
        ? Get.find<FullShellController>()
        : Get.put(FullShellController());
    _controller.ensureSyncedWithCurrentAccount();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        body: Obx(
          () => IndexedStack(
            index: _controller.tabIndex.value,
            children: [
              FullHomeTab(controller: _controller),
              FullCoursesTab(controller: _controller),
              FullNotificationsTab(controller: _controller),
              FullProfileTab(controller: _controller),
            ],
          ),
        ),
        bottomNavigationBar: Obx(() {
          final unread = _controller.unreadCount.value;
          return NavigationBar(
            selectedIndex: _controller.tabIndex.value,
            indicatorColor: TronColors.primary.withValues(alpha: 0.14),
            onDestinationSelected: (i) {
              _controller.tabIndex.value = i;
              if (i == 2 && _controller.notifications.isEmpty) {
                _controller.loadNotifications();
              }
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: TronColors.primary),
                label: '首页',
              ),
              const NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book, color: TronColors.primary),
                label: '课程',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 99 ? '99+' : '$unread'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 99 ? '99+' : '$unread'),
                  child: const Icon(Icons.notifications, color: TronColors.primary),
                ),
                label: '通知',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: TronColors.primary),
                label: '我的',
              ),
            ],
          );
        }),
      ),
    );
  }
}
