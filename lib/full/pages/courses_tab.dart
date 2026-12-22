import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/course_detail_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

class FullCoursesTab extends StatelessWidget {
  const FullCoursesTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的课程'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: '加入课程',
            icon: const Icon(Icons.add_rounded),
            onPressed: () async {
              if (await controller.ensureLoggedIn()) {
                if (context.mounted) {
                  _showJoinCourseDialog(context);
                }
              }
            },
          ),
          IconButton(
            tooltip: '筛选',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _showFilterSheet(context),
          ),
        ],
      ),
      body: Obx(() {
        if (!controller.isLoggedIn.value) {
          return TronEmptyView(
            message: '登录后查看并管理你的全部课程',
            icon: Icons.school_outlined,
            actionLabel: '立即登录',
            onAction: controller.openLogin,
          );
        }

        return Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  TextField(
                    onChanged: (v) => controller.courseKeyword.value = v,
                    decoration: InputDecoration(
                      hintText: '搜索课程名称、编号或教师',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      filled: true,
                      fillColor: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.06)
                          : TronColors.pageBgLight,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Obx(() {
                    final status = controller.courseStatusFilter.value;
                    final options = const [
                      ('all', '全部'),
                      ('ongoing', '进行中'),
                      ('notStarted', '未开始'),
                      ('closed', '已结束'),
                      ('archived', '已归档'),
                    ];
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: options.map((opt) {
                          final selected = status == opt.$1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(opt.$2),
                              selected: selected,
                              selectedColor: TronColors.primary.withValues(
                                alpha: 0.16,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                color: selected
                                    ? TronColors.primary
                                    : TronTheme.subtitleColor(context),
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                              onSelected: (_) =>
                                  controller.courseStatusFilter.value = opt.$1,
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: TronColors.primary,
                onRefresh: () => controller.loadCourses(),
                child: Obx(() {
                  if (controller.isLoadingCourses.value &&
                      controller.allCourses.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    );
                  }
                  if (controller.coursesError.value.isNotEmpty &&
                      controller.allCourses.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 48),
                        TronErrorView(
                          message: controller.coursesError.value,
                          onRetry: () => controller.loadCourses(),
                        ),
                      ],
                    );
                  }
                  final list = controller.filteredCourses;
                  if (list.isEmpty) {
                    return ListView(
                      children: const [
                        SizedBox(height: 48),
                        TronEmptyView(
                          message: '没有符合条件的课程',
                          icon: Icons.school_outlined,
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => _CourseListCard(
                      course: list[index],
                      onTap: () {
                        final course = list[index];
                        controller.api.recordCourseVisit(course.id);
                        Get.to(() => CourseDetailPage(course: course));
                      },
                    ),
                  );
                }),
              ),
            ),
          ],
        );
      }),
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

  /// 仿原版 `my-course-filter` 筛选面板（学年 / 学期 / 状态）。
  Future<void> _showFilterSheet(BuildContext context) async {
    if (!await controller.ensureLoggedIn()) return;
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TronTheme.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Obx(() {
              final status = controller.courseStatusFilter.value;
              final yearId = controller.selectedAcademicYearId.value;
              final semId = controller.selectedSemesterId.value;
              final years = controller.academicYears;
              final sems = controller.semesters;

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '筛选课程',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: TronTheme.titleColor(ctx),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _FilterTitle(title: '课程状态'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: const [
                        ('all', '全部'),
                        ('ongoing', '进行中'),
                        ('notStarted', '未开始'),
                        ('closed', '已结束'),
                        ('archived', '已归档'),
                      ].map((opt) {
                        return _FilterPill(
                          label: opt.$2,
                          selected: status == opt.$1,
                          onTap: () =>
                              controller.courseStatusFilter.value = opt.$1,
                        );
                      }).toList(),
                    ),
                    if (years.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _FilterTitle(title: '学年'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _FilterPill(
                            label: '全部学年',
                            selected: yearId == null,
                            onTap: () =>
                                controller.selectedAcademicYearId.value = null,
                          ),
                          ...years.map(
                            (y) => _FilterPill(
                              label: y.name,
                              selected: yearId == y.id,
                              onTap: () =>
                                  controller.selectedAcademicYearId.value =
                                      y.id,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (sems.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _FilterTitle(title: '学期'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _FilterPill(
                            label: '全部学期',
                            selected: semId == null,
                            onTap: () =>
                                controller.selectedSemesterId.value = null,
                          ),
                          ...sems.map(
                            (s) => _FilterPill(
                              label: s.name,
                              selected: semId == s.id,
                              onTap: () =>
                                  controller.selectedSemesterId.value = s.id,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Divider(height: 1, color: TronTheme.borderColor(ctx)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              controller.courseStatusFilter.value = 'all';
                              controller.selectedAcademicYearId.value = null;
                              controller.selectedSemesterId.value = null;
                              controller.loadCourses();
                              Navigator.pop(ctx);
                            },
                            child: const Text('重置'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: TronColors.primary,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              controller.loadCourses();
                              Navigator.pop(ctx);
                            },
                            child: const Text('确定'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _FilterTitle extends StatelessWidget {
  const _FilterTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: TronTheme.titleColor(context),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? TronColors.primary.withValues(alpha: 0.16)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : TronColors.pageBgLight),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? TronColors.primary : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected
                ? TronColors.primary
                : TronTheme.titleColor(context),
          ),
        ),
      ),
    );
  }
}

class _CourseListCard extends StatelessWidget {
  const _CourseListCard({required this.course, required this.onTap});

  final TronCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = course.statusLabel;
    final statusColor = switch (status) {
      '进行中' => TronColors.success,
      '未开始' => TronColors.sky,
      '已归档' => TronColors.info,
      _ => TronColors.subtitle,
    };

    return TronCard(
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Row(
        children: [
          TronCourseCover(
            courseId: course.id,
            coverUrl: course.cover,
            width: 104,
            height: 86,
            borderRadius: BorderRadius.circular(8),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          course.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: TronTheme.titleColor(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TronTag(label: status, color: statusColor),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (course.instructorsText.isNotEmpty)
                    Text(
                      '教师：${course.instructorsText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: TronTheme.subtitleColor(context),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (course.courseCode.isNotEmpty)
                        Text(
                          course.courseCode,
                          style: TextStyle(
                            fontSize: 11,
                            color: TronTheme.infoColor(context),
                          ),
                        ),
                      if (course.semesterName.isNotEmpty)
                        Text(
                          course.semesterName,
                          style: TextStyle(
                            fontSize: 11,
                            color: TronTheme.infoColor(context),
                          ),
                        ),
                      if (course.departmentName.isNotEmpty)
                        Text(
                          course.departmentName,
                          style: TextStyle(
                            fontSize: 11,
                            color: TronTheme.infoColor(context),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
