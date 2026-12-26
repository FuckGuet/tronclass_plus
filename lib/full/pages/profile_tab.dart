import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/backup/backup_actions.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/downloaded_files_storage.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/pages/bulletins_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/profile_edit_page.dart';
import 'package:tronclass/full/pages/timetable_page.dart';
import 'package:tronclass/full/pages/todo_list_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/routes.dart';
import 'package:tronclass/update/app_update_dialog.dart';
import 'package:tronclass/update/app_update_service.dart';

/// 仿原版畅课 `474.*.css` 个人中心，无边框分组列表，集中承载 Plus 全功能入口。
class FullProfileTab extends StatefulWidget {
  const FullProfileTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  State<FullProfileTab> createState() => _FullProfileTabState();
}

class _FullProfileTabState extends State<FullProfileTab> {
  FullShellController get controller => widget.controller;
  String _version = '2.0.3';

  @override
  void initState() {
    super.initState();
    AppUpdateService.getAppInfo().then((info) {
      if (mounted) setState(() => _version = info.versionName);
    });
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gapColor = isDark ? TronColors.pageBgDark : TronColors.pageBgLight;

    return Scaffold(
      backgroundColor: gapColor,
      body: Obx(() {
        final loggedIn = controller.isLoggedIn.value;
        final profile = controller.profile.value;
        final avatarVer = controller.avatarVersion.value;
        final rawAvatar = profile?.avatarUrl ?? '';
        final avatarUrl = rawAvatar.startsWith('http')
            ? (rawAvatar.contains('?')
                  ? '$rawAvatar&_v=$avatarVer'
                  : '$rawAvatar?_v=$avatarVer')
            : '';
        final meta = [
          if (profile?.userNo.isNotEmpty ?? false) profile!.userNo,
          if (profile?.departmentName.isNotEmpty ?? false)
            profile!.departmentName,
        ].join(' · ');

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            // 原版风格渐变头部：左大字姓名 + 学号/院系/学校，右白边圆头像（点击进入资料与头像页）
            GestureDetector(
              onTap: loggedIn
                  ? () => Get.to(() => ProfileEditPage(controller: controller))
                  : controller.openLogin,
              child: Container(
                padding: EdgeInsets.fromLTRB(22, topPad + 28, 22, 44),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF00BBBD), Color(0xFF0EB0D4)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loggedIn ? controller.displayName : '点击登录畅课',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (meta.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              controller.orgName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white,
                        backgroundImage: avatarUrl.isNotEmpty
                            ? NetworkImage(avatarUrl)
                            : null,
                        child: avatarUrl.isNotEmpty
                            ? null
                            : const Icon(
                                Icons.person_rounded,
                                color: TronColors.primary,
                                size: 32,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 叠层圆角分组列表（与原版 profile__list-content 一致）
            Transform.translate(
              offset: const Offset(0, -18),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: Column(
                  children: [
                    // Group 1 — TronClass Plus 核心增强功能
                    _ProfileGroup(
                      children: [
                        _ProfileRow(
                          icon: Icons.how_to_reg_outlined,
                          iconColor: TronColors.apple,
                          title: '在线签到',
                          subtitle: '雷达地图选点 · 数字签到',
                          onTap: () => FullModeConfig.openPlusRollcall(),
                        ),
                        _ProfileRow(
                          icon: Icons.qr_code_scanner_rounded,
                          iconColor: TronColors.primary,
                          title: '扫码签到',
                          subtitle: '相机 / 相册二维码秒签',
                          onTap: () =>
                              FullModeConfig.openPlusRollcall(qr: true),
                        ),
                        _ProfileRow(
                          icon: Icons.history_rounded,
                          iconColor: TronColors.sky,
                          title: '本地签到记录',
                          onTap: () =>
                              Get.toNamed(AppRoute.rollcallHistoryPage),
                        ),
                        _ProfileRow(
                          icon: Icons.switch_account_outlined,
                          iconColor: TronColors.purple,
                          title: '管理与切换账号',
                          trailingText: loggedIn
                              ? controller.loginMethodLabel
                              : '未登录',
                          onTap: controller.openAccountManager,
                        ),
                        _ProfileRow(
                          icon: Icons.backup_outlined,
                          iconColor: TronColors.warning,
                          title: '数据备份与恢复',
                          onTap: () => _showBackupSheet(context),
                        ),
                      ],
                    ),
                    Container(height: 10, color: gapColor),
                    // Group 2 — 学习与个人
                    _ProfileGroup(
                      children: [
                        _ProfileRow(
                          icon: Icons.download_for_offline_outlined,
                          iconColor: TronColors.primary,
                          title: '我的下载',
                          subtitle: '已下载课件 · 一键转发给 QQ 等',
                          trailingText: '${DownloadedFilesStorage.cachedCount()} 个文件',
                          onTap: () => Get.toNamed(AppRoute.downloadsPage),
                        ),
                        _ProfileRow(
                          icon: Icons.calendar_month_outlined,
                          title: '我的课表',
                          onTap: () async {
                            if (await controller.ensureLoggedIn()) {
                              Get.to(() => TimetablePage(api: controller.api));
                            }
                          },
                        ),
                        _ProfileRow(
                          icon: Icons.check_circle_outline,
                          title: '我的待办',
                          onTap: () async {
                            if (await controller.ensureLoggedIn()) {
                              Get.to(() => TodoListPage(api: controller.api));
                            }
                          },
                        ),
                        _ProfileRow(
                          icon: Icons.campaign_outlined,
                          title: '学校公告',
                          onTap: () async {
                            if (await controller.ensureLoggedIn()) {
                              Get.to(
                                () => OrgBulletinsPage(api: controller.api),
                              );
                            }
                          },
                        ),
                        _ProfileRow(
                          icon: Icons.badge_outlined,
                          title: '个人资料与头像',
                          subtitle: '更换头像、姓名、邮箱、手机号',
                          onTap: () async {
                            if (await controller.ensureLoggedIn()) {
                              Get.to(
                                () => ProfileEditPage(controller: controller),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    Container(height: 10, color: gapColor),
                    // Group 3 — 账号与兜底视图
                    _ProfileGroup(
                      children: [
                        _ProfileRow(
                          icon: Icons.system_update_outlined,
                          title: '检查更新',
                          trailingText: 'v$_version',
                          onTap: () => AppUpdateDialog.checkAndPrompt(
                            context,
                            manual: true,
                          ),
                        ),
                        _ProfileRow(
                          icon: Icons.widgets_outlined,
                          title: '原版网页视图兜底',
                          subtitle: '仅在特殊互动页需要时使用',
                          onTap: () async {
                            if (await controller.ensureLoggedIn()) {
                              TronLocalEnginePage.open(
                                route: '/home',
                                title: '原版网页视图',
                              );
                            }
                          },
                        ),
                        _ProfileRow(
                          icon: Icons.cleaning_services_outlined,
                          title: '重置本地引擎缓存',
                          onTap: () {
                            TronLocalAssetServer.instance
                                .invalidateAccountSession();
                            toastSuccess0('已重置本地引擎会话缓存');
                          },
                        ),
                        if (loggedIn)
                          _ProfileRow(
                            icon: Icons.logout_rounded,
                            iconColor: TronColors.danger,
                            title: '退出当前账号',
                            titleColor: TronColors.danger,
                            onTap: () => _confirmLogout(context),
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'TronClass Plus $_version',
                      style: const TextStyle(
                        fontSize: 13,
                        color: TronColors.placeholder,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _showBackupSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: TronTheme.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.upload_file_outlined,
                  color: TronColors.primary,
                ),
                title: const Text('导出加密备份'),
                subtitle: const Text('打包所有账号、登录态与本地记录'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await BackupActions.export();
                },
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(
                  Icons.download_outlined,
                  color: TronColors.sky,
                ),
                title: const Text('导入加密备份'),
                subtitle: const Text('恢复后自动刷新账号与课程数据'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await BackupActions.import();
                  await controller.ensureSyncedWithCurrentAccount(
                    forceReload: true,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('退出当前账号'),
        content: const Text('只会清除当前会话，账号本身仍保留在「管理与切换账号」列表中。'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TronColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Get.back(result: true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await controller.logoutCurrent();
    toastSuccess0('已退出当前账号');
  }
}

class _ProfileGroup extends StatelessWidget {
  const _ProfileGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i != children.length - 1) {
        items.add(
          Divider(
            height: 1,
            indent: 54,
            color: TronTheme.borderColor(context),
          ),
        );
      }
    }
    return Container(
      color: TronTheme.cardColor(context),
      child: Column(children: items),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.iconColor,
    this.titleColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Color? iconColor;
  final Color? titleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: iconColor ?? TronTheme.titleColor(context),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: titleColor ?? TronTheme.titleColor(context),
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TronTheme.infoColor(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingText != null && trailingText!.isNotEmpty) ...[
                Text(
                  trailingText!,
                  style: TextStyle(
                    fontSize: 12,
                    color: TronTheme.infoColor(context),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: TronColors.placeholder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
