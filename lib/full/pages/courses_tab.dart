import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: () => controller.loadCourses(),
          ),
        ],
      ),
      body: Column(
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
                            selectedColor: TronColors.primary.withValues(alpha: 0.16),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              color: selected
                                  ? TronColors.primary
                                  : TronTheme.subtitleColor(context),
                              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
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
                    child: CircularProgressIndicator(color: TronColors.primary),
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
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 84,
            height: 98,
            decoration: BoxDecoration(
              gradient: TronColors.courseGradientFor(course.id),
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(12),
              ),
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(8),
            child: course.cover.startsWith('http')
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      course.cover,
                      width: 84,
                      height: 98,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.menu_book_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  )
                : const Icon(
                    Icons.menu_book_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
