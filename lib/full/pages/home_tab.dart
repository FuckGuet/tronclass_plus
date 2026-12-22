import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/bulletins_page.dart';
import 'package:tronclass/full/pages/course_detail_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/timetable_page.dart';
import 'package:tronclass/full/pages/todo_list_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class FullHomeTab extends StatelessWidget {
  const FullHomeTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: () => controller.ensureSyncedWithCurrentAccount(forceReload: true),
      child: Obx(() {
        if (controller.authExpired.value) {
          return ListView(
            children: [
              const SizedBox(height: 80),
              TronErrorView(
                message: '当前账号登录态已过期，请返回 TronClass Plus 切换账号或重新登录。',
                retryLabel: '返回签到首页',
                onRetry: () => Get.back(),
              ),
            ],
          );
        }

        final todos = controller.todos.take(5).toList();
        final recent = controller.recentCourses.take(6).toList();
        final bulletins = controller.orgBulletins.take(3).toList();

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildQuickActions(context),
                  const SizedBox(height: 20),
                  TronSectionHeader(
                    title: '近期课程',
                    actionLabel: '全部课程',
                    onAction: () => controller.tabIndex.value = 1,
                  ),
                  const SizedBox(height: 10),
                  if (controller.isLoadingHome.value && recent.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(color: TronColors.primary),
                      ),
                    )
                  else if (recent.isEmpty)
                    const TronCard(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: Text(
                            '暂无最近访问课程，去「课程」页看看吧',
                            style: TextStyle(color: TronColors.info, fontSize: 13),
                          ),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 124,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: recent.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final course = recent[index];
                          return _RecentCourseCard(
                            course: course,
                            onTap: () {
                              controller.api.recordCourseVisit(course.id);
                              Get.to(() => CourseDetailPage(course: course));
                            },
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 22),
                  TronSectionHeader(
                    title: '待办事项',
                    actionLabel: '查看全部',
                    onAction: () => Get.to(
                      () => TodoListPage(api: controller.api),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (todos.isEmpty)
                    const TronCard(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Center(
                          child: Text(
                            '太棒了，当前没有待办事项',
                            style: TextStyle(color: TronColors.info, fontSize: 13),
                          ),
                        ),
                      ),
                    )
                  else
                    Column(
                      children: todos
                          .map((t) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: TodoCard(todo: t, api: controller.api),
                              ))
                          .toList(),
                    ),
                  if (bulletins.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    TronSectionHeader(
                      title: '学校公告',
                      actionLabel: '更多',
                      onAction: () => Get.to(
                        () => OrgBulletinsPage(api: controller.api),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...bulletins.map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TronCard(
                          onTap: () {
                            controller.api.markOrgBulletinRead(b.id);
                            Get.to(
                              () => BulletinDetailPage(bulletin: b),
                            );
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: TronColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.campaign_outlined,
                                  color: TronColors.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: TronTheme.titleColor(context),
                                      ),
                                    ),
                                    if (b.createdAt != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        TronFormat.date(b.createdAt),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: TronTheme.infoColor(context),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: TronColors.placeholder,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, topPad + 12, 12, 20),
      decoration: const BoxDecoration(
        gradient: TronColors.primaryGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  controller.orgName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => Get.back(),
                icon: const Icon(Icons.arrow_back_ios_new, size: 14, color: Colors.white),
                label: const Text(
                  '签到首页',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Obx(
            () => Row(
              children: [
                Text(
                  '你好，${controller.displayName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    FullModeConfig.isRollcallHidden ? '无签到完整版' : '签到桥接版',
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final actions = <Widget>[
      _QuickActionItem(
        icon: Icons.calendar_month_outlined,
        label: '我的课表',
        color: TronColors.primary,
        onTap: () => Get.to(() => TimetablePage(api: controller.api)),
      ),
      _QuickActionItem(
        icon: Icons.check_circle_outline,
        label: '全部待办',
        color: TronColors.warning,
        onTap: () => Get.to(() => TodoListPage(api: controller.api)),
      ),
      _QuickActionItem(
        icon: Icons.campaign_outlined,
        label: '学校公告',
        color: TronColors.sky,
        onTap: () => Get.to(() => OrgBulletinsPage(api: controller.api)),
      ),
      _QuickActionItem(
        icon: Icons.add_box_outlined,
        label: '加入课程',
        color: TronColors.purple,
        onTap: () => _showJoinCourseDialog(context),
      ),
      if (FullModeConfig.isRollcallBridged)
        _QuickActionItem(
          icon: Icons.how_to_reg_outlined,
          label: '签到(Plus)',
          color: TronColors.apple,
          onTap: () => FullModeConfig.openPlusRollcall(),
        ),
    ];

    return TronCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: actions.map((w) => Expanded(child: w)).toList(),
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
          TextButton(onPressed: () => Get.back(result: false), child: const Text('取消')),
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

class _QuickActionItem extends StatelessWidget {
  const _QuickActionItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 23),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: TronTheme.subtitleColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentCourseCard extends StatelessWidget {
  const _RecentCourseCard({required this.course, required this.onTap});

  final TronCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 172,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              gradient: TronColors.courseGradientFor(course.id),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const Spacer(),
                Text(
                  course.instructorsText.isNotEmpty
                      ? course.instructorsText
                      : (course.courseCode.isNotEmpty ? course.courseCode : '点击进入课程'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 12,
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
