import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/bulletins_page.dart';
import 'package:tronclass/full/pages/course_detail_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/timetable_page.dart';
import 'package:tronclass/full/pages/todo_list_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/routes.dart';

/// 仿原版畅课 2.17.0 首页（`6175.*.css` / `6175.44453a9a.js`）+ 全量 Plus 功能原生接入。
class FullHomeTab extends StatelessWidget {
  const FullHomeTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        color: TronColors.primary,
        onRefresh: () =>
            controller.ensureSyncedWithCurrentAccount(forceReload: true),
        child: Obx(() {
          final loggedIn = controller.isLoggedIn.value;
          final authExpired = controller.authExpired.value;
          final ongoing = controller.ongoingRollcallCount.value;
          final todos = controller.todos.take(5).toList();
          final recent = controller.recentCourses.take(8).toList();
          final bulletins = controller.orgBulletins.take(3).toList();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              _buildTopBar(context, loggedIn),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: _buildActionsCard(context, ongoing, bulletins),
              ),
              _buildCircleActions(context),
              if (!loggedIn || authExpired)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: _buildAuthPromptCard(context, authExpired),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: TronSectionHeader(
                  title: '最近访问',
                  actionLabel: '全部课程',
                  onAction: () => controller.tabIndex.value = 1,
                ),
              ),
              if (controller.isLoadingHome.value && recent.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(color: TronColors.primary),
                  ),
                )
              else if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TronCard(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        loggedIn ? '暂无最近访问课程，去「课程」页看看吧' : '登录后展示最近访问的课程',
                        style: TextStyle(
                          color: TronTheme.infoColor(context),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 196,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                    scrollDirection: Axis.horizontal,
                    itemCount: recent.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final course = recent[index];
                      return _LastVisitedCourseCard(
                        course: course,
                        onTap: () {
                          controller.api.recordCourseVisit(course.id);
                          Get.to(() => CourseDetailPage(course: course));
                        },
                      );
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: TronSectionHeader(
                  title: '待办事项',
                  actionLabel: '查看全部',
                  onAction: () async {
                    if (await controller.ensureLoggedIn()) {
                      Get.to(() => TodoListPage(api: controller.api));
                    }
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: todos.isEmpty
                    ? TronCard(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Text(
                            loggedIn ? '太棒了，当前没有待办事项' : '登录后同步课程待办与提醒',
                            style: TextStyle(
                              color: TronTheme.infoColor(context),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                    : Column(
                        children: todos
                            .map(
                              (t) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: TodoCard(todo: t, api: controller.api),
                              ),
                            )
                            .toList(),
                      ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool loggedIn) {
    final topPad = MediaQuery.paddingOf(context).top;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: isDark ? TronColors.pageBgDark : TronColors.pageBgLight,
      padding: EdgeInsets.fromLTRB(16, topPad + 12, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  controller.orgName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: TronTheme.titleColor(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  controller.greeting.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: TronTheme.infoColor(context),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '签到记录',
            icon: Icon(
              Icons.history_rounded,
              color: TronTheme.subtitleColor(context),
            ),
            onPressed: () => Get.toNamed(AppRoute.rollcallHistoryPage),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: loggedIn
                ? controller.openAccountManager
                : controller.openLogin,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 118),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: TronTheme.cardColor(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: TronTheme.borderColor(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    loggedIn
                        ? Icons.switch_account_outlined
                        : Icons.login_rounded,
                    size: 15,
                    color: loggedIn ? TronColors.primary : TronColors.danger,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      loggedIn ? controller.displayName : '登录',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: TronTheme.titleColor(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsCard(
    BuildContext context,
    int ongoing,
    List<TronBulletin> bulletins,
  ) {
    return TronCard(
      padding: const EdgeInsets.all(14),
      radius: 12,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TronGradientActionTile(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00BBBD), Color(0xFF0EB0D4)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  icon: SvgPicture.asset(
                    'assets/images/scan_code.svg',
                    width: 24,
                    height: 24,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                  label: '扫码',
                  onTap: () async {
                    if (await controller.ensureLoggedIn()) {
                      Get.toNamed(AppRoute.qrRollcallsPage);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TronGradientActionTile(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF59BE30), Color(0xFF44BE30)],
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                  ),
                  icon: SvgPicture.asset(
                    'assets/images/sign.svg',
                    width: 24,
                    height: 24,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                  label: '签到',
                  badgeText: ongoing > 0 ? '$ongoing 进行中' : null,
                  onTap: () async {
                    if (await controller.ensureLoggedIn()) {
                      Get.toNamed(AppRoute.rollcallListPage);
                    }
                  },
                ),
              ),
            ],
          ),
          if (ongoing > 0) ...[
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Get.toNamed(AppRoute.rollcallListPage),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: TronColors.apple.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: TronColors.apple,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '当前有 $ongoing 个进行中签到 · 立即雷达/数字签到',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: TronColors.success,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: TronColors.success,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (bulletins.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: TronTheme.borderColor(context)),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () =>
                  Get.to(() => OrgBulletinsPage(api: controller.api)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    const Icon(
                      Icons.campaign_outlined,
                      size: 18,
                      color: TronColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bulletins.first.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: TronTheme.subtitleColor(context),
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: TronColors.placeholder,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCircleActions(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: TronCircleActionItem(
              icon: Icons.calendar_month_rounded,
              label: '我的课表',
              gradient: const LinearGradient(
                colors: [Color(0xFF00BBBD), Color(0xFF0EB0D4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              onTap: () async {
                if (await controller.ensureLoggedIn()) {
                  Get.to(() => TimetablePage(api: controller.api));
                }
              },
            ),
          ),
          Expanded(
            child: TronCircleActionItem(
              icon: Icons.check_circle_outline_rounded,
              label: '全部待办',
              gradient: const LinearGradient(
                colors: [Color(0xFFFFA700), Color(0xFFF46E52)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              onTap: () async {
                if (await controller.ensureLoggedIn()) {
                  Get.to(() => TodoListPage(api: controller.api));
                }
              },
            ),
          ),
          Expanded(
            child: TronCircleActionItem(
              icon: Icons.add_box_outlined,
              label: '加入课程',
              gradient: const LinearGradient(
                colors: [Color(0xFF7478F3), Color(0xFF5E68F5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              onTap: () async {
                if (await controller.ensureLoggedIn()) {
                  if (context.mounted) {
                    _showJoinCourseDialog(context);
                  }
                }
              },
            ),
          ),
          Expanded(
            child: TronCircleActionItem(
              icon: Icons.history_edu_rounded,
              label: '签到记录',
              gradient: const LinearGradient(
                colors: [Color(0xFF4892F6), Color(0xFF2563EB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              onTap: () => Get.toNamed(AppRoute.rollcallHistoryPage),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthPromptCard(BuildContext context, bool authExpired) {
    return TronCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (authExpired ? TronColors.warning : TronColors.primary)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              authExpired ? Icons.gpp_maybe_outlined : Icons.lock_outline,
              color: authExpired ? TronColors.warning : TronColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  authExpired ? '登录状态已过期' : '还没有登录畅课账号',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: TronTheme.titleColor(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  authExpired
                      ? '重新登录或切换其他已保存账号即可继续'
                      : '登录后解锁课程、课表、作业与 Enhanced 签到',
                  style: TextStyle(
                    fontSize: 12,
                    color: TronTheme.infoColor(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: TronColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: controller.openLogin,
                child: const Text('立即登录', style: TextStyle(fontSize: 12)),
              ),
              if (authExpired)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: controller.openAccountManager,
                  child: const Text('管理账号', style: TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showJoinCourseDialog(BuildContext context) async {
    final input = TextEditingController();
    final submitted = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('通过邀请码加入课程'),
        content: TextField(
          controller: input,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入课程邀请码',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TronColors.primary),
            onPressed: () => Get.back(result: true),
            child: const Text('加入'),
          ),
        ],
      ),
    );
    if (submitted != true) return;
    final code = input.text.trim();
    if (code.isEmpty) return;
    try {
      final ok = await controller.api.joinCourseByAccessCode(code);
      if (ok) {
        toastSuccess0('加入课程成功');
        controller.loadCourses();
      } else {
        toastFailure0('加入失败，请核对邀请码');
      }
    } catch (e) {
      toastFailure0('加入失败：$e');
    }
  }
}

/// 仿原版 `LastVisitedCourse__visitedCourse` 白底图文卡片（宽 164dp、顶部 90dp 封面、叠层圆角白底）。
class _LastVisitedCourseCard extends StatelessWidget {
  const _LastVisitedCourseCard({required this.course, required this.onTap});

  final TronCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 164,
      child: Container(
        decoration: BoxDecoration(
          color: TronTheme.cardColor(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: TronTheme.borderColor(context)),
          boxShadow: isDark
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x0D000000),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 90,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      TronCourseCover(
                        courseId: course.id,
                        coverUrl: course.cover,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(6),
                            ),
                          ),
                          child: Text(
                            course.statusLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Transform.translate(
                    offset: const Offset(0, -5),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                      decoration: BoxDecoration(
                        color: TronTheme.cardColor(context),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            course.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                              color: TronTheme.titleColor(context),
                            ),
                          ),
                          const Spacer(),
                          if (course.courseCode.isNotEmpty)
                            Text(
                              course.courseCode,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: TronTheme.infoColor(context),
                              ),
                            ),
                          if (course.instructorsText.isNotEmpty ||
                              course.departmentName.isNotEmpty)
                            Text(
                              course.instructorsText.isNotEmpty
                                  ? course.instructorsText
                                  : course.departmentName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: TronTheme.subtitleColor(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
