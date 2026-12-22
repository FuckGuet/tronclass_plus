import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/pages/bulletins_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/timetable_page.dart';
import 'package:tronclass/full/pages/todo_list_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/routes.dart';

class FullProfileTab extends StatelessWidget {
  const FullProfileTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Obx(() {
      final profile = controller.profile.value;
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(20, topPad + 24, 20, 26),
            decoration: const BoxDecoration(
              gradient: TronColors.primaryGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  backgroundImage: (profile?.avatarUrl.startsWith('http') ?? false)
                      ? NetworkImage(profile!.avatarUrl)
                      : null,
                  child: (profile?.avatarUrl.startsWith('http') ?? false)
                      ? null
                      : const Icon(Icons.person, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (profile?.userNo.isNotEmpty ?? false) profile!.userNo,
                          if (profile?.departmentName.isNotEmpty ?? false)
                            profile!.departmentName,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        controller.orgName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TronCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _MenuRow(
                        icon: Icons.calendar_month_outlined,
                        title: '我的课表',
                        onTap: () => Get.to(() => TimetablePage(api: controller.api)),
                      ),
                      const Divider(height: 1, indent: 52),
                      _MenuRow(
                        icon: Icons.check_circle_outline,
                        title: '我的待办',
                        onTap: () => Get.to(() => TodoListPage(api: controller.api)),
                      ),
                      const Divider(height: 1, indent: 52),
                      _MenuRow(
                        icon: Icons.campaign_outlined,
                        title: '学校公告',
                        onTap: () =>
                            Get.to(() => OrgBulletinsPage(api: controller.api)),
                      ),
                      const Divider(height: 1, indent: 52),
                      _MenuRow(
                        icon: Icons.person_outline,
                        title: '修改个人资料',
                        onTap: () => _showEditProfileDialog(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TronCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _MenuRow(
                        icon: Icons.switch_account_outlined,
                        title: '切换账号',
                        subtitle: '切换后自动同步完整版数据',
                        onTap: () async {
                          await Get.toNamed(AppRoute.accountManagerPage);
                          await controller.ensureSyncedWithCurrentAccount(
                            forceReload: true,
                          );
                        },
                      ),
                      const Divider(height: 1, indent: 52),
                      _MenuRow(
                        icon: Icons.widgets_outlined,
                        title: '打开内置畅课原版视图',
                        subtitle: '使用本地内置 JS 引擎渲染，不跳外网',
                        onTap: () => TronLocalEnginePage.open(
                          route: '/home',
                          title: '内置畅课引擎',
                        ),
                      ),
                      const Divider(height: 1, indent: 52),
                      _MenuRow(
                        icon: Icons.cleaning_services_outlined,
                        title: '重置本地引擎缓存',
                        onTap: () {
                          TronLocalAssetServer.instance.invalidateAccountSession();
                          toastSuccess0('已重置本地引擎会话缓存');
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TronCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: TronColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              FullModeConfig.buildVariantLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: TronTheme.titleColor(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              FullModeConfig.buildVariantDescription,
                              style: TextStyle(
                                fontSize: 12,
                                color: TronTheme.infoColor(context),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => Get.back(),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('返回 TronClass Plus 签到主页'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      backgroundColor: TronColors.primary.withValues(alpha: 0.12),
                      foregroundColor: TronColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Future<void> _showEditProfileDialog(BuildContext context) async {
    final p = controller.profile.value;
    final nameCtrl = TextEditingController(text: p?.name ?? '');
    final emailCtrl = TextEditingController(text: p?.email ?? '');
    final mobileCtrl = TextEditingController(text: p?.mobilePhone ?? '');

    final save = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('修改个人资料'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: '姓名'),
            ),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: '邮箱'),
            ),
            TextField(
              controller: mobileCtrl,
              decoration: const InputDecoration(labelText: '手机号'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TronColors.primary),
            onPressed: () => Get.back(result: true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (save != true) return;
    try {
      if (nameCtrl.text.trim() != (p?.name ?? '') && nameCtrl.text.trim().isNotEmpty) {
        await controller.api.updateProfileName(nameCtrl.text.trim());
      }
      if (emailCtrl.text.trim() != (p?.email ?? '')) {
        await controller.api.updateProfileEmail(emailCtrl.text.trim());
      }
      if (mobileCtrl.text.trim() != (p?.mobilePhone ?? '')) {
        await controller.api.updateProfileMobile(mobileCtrl.text.trim());
      }
      await controller.loadHome();
      toastSuccess0('资料已更新');
    } catch (e) {
      toastFailure0('更新失败：$e');
    }
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: TronColors.primary),
      title: Text(
        title,
        style: TextStyle(fontSize: 14, color: TronTheme.titleColor(context)),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(fontSize: 12, color: TronTheme.infoColor(context)),
            ),
      trailing: const Icon(Icons.chevron_right, color: TronColors.placeholder),
      onTap: onTap,
    );
  }
}
