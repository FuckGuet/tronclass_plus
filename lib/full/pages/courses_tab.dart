import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/course_detail_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/join_course_dialog.dart';

class FullCoursesTab extends StatefulWidget {
  const FullCoursesTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  State<FullCoursesTab> createState() => _FullCoursesTabState();
}

class _FullCoursesTabState extends State<FullCoursesTab> {
  late final TextEditingController _searchController;

  FullShellController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: controller.courseKeyword.value,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      controller.courseStatusFilter.value != 'all' ||
      controller.selectedAcademicYearId.value != null ||
      controller.selectedSemesterId.value != null;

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
                  showJoinCourseDialog(context, controller);
                }
              }
            },
          ),
          Obx(() {
            final filtered = _hasActiveFilters;
            return IconButton(
              tooltip: '筛选',
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    color: filtered ? TronColors.primary : null,
                  ),
                  if (filtered)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: TronColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              onPressed: () => _showFilterSheet(context),
            );
          }),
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

        final keyword = controller.courseKeyword.value;
        return Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => controller.courseKeyword.value = v,
                    decoration: InputDecoration(
                      hintText: '搜索课程名称、编号或教师',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: keyword.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清空搜索',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                controller.courseKeyword.value = '';
                              },
                            ),
                      isDense: true,
                      filled: true,
                      fillColor: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.06)
                          : TronColors.pageBgLight,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Obx(() {
                    final status = controller.courseStatusFilter.value;
                    const options = [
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
                          final isDark =
                              Theme.of(context).brightness == Brightness.dark;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () =>
                                  controller.courseStatusFilter.value = opt.$1,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? TronColors.primary.withValues(
                                          alpha: 0.16,
                                        )
                                      : (isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.08,
                                              )
                                            : TronColors.pageBgLight),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: selected
                                        ? TronColors.primary
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Text(
                                  opt.$2,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: selected
                                        ? TronColors.primary
                                        : TronTheme.subtitleColor(context),
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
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

  /// 仿原版 `my-course-filter` 筛选面板（学年 / 学期 / 状态）。
  Future<void> _showFilterSheet(BuildContext context) async {
    if (!await controller.ensureLoggedIn()) return;
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TronTheme.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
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
                    const _FilterTitle(title: '课程状态'),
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
                      const _FilterTitle(title: '学年'),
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
                      const _FilterTitle(title: '学期'),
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
      '进行中' => TronColors.primary,
      '未开始' => TronColors.warning,
      '已归档' => TronColors.info,
      _ => TronColors.subtitle,
    };

    return TronCard(
      padding: const EdgeInsets.all(10),
      radius: 14,
      onTap: onTap,
      child: Row(
        children: [
          TronCourseCover(
            courseId: course.id,
            coverUrl: course.cover,
            width: 104,
            height: 86,
            borderRadius: BorderRadius.circular(10),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          course.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                            color: TronTheme.titleColor(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (course.instructorsText.isNotEmpty)
                    Text(
                      course.instructorsText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: TronTheme.subtitleColor(context),
                      ),
                    ),
                  if (course.courseCode.isNotEmpty ||
                      course.departmentName.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (course.courseCode.isNotEmpty) course.courseCode,
                        if (course.departmentName.isNotEmpty)
                          course.departmentName,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: TronTheme.infoColor(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
