import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/pages/course_subpages.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

/// 1:1 复刻原版畅课 `699.9418901d.js`（`NavGrid` + `NavItem`）的课程导航页：
/// 直接读取服务端 `GET /api/courses/:id/nav-setting`，保持与原版完全一致的分组顺序、
/// 按钮位置、中文名称与色值（无任何删减或强行重排）。
class CourseDetailPage extends StatefulWidget {
  const CourseDetailPage({super.key, required this.course, this.api});

  final TronCourse course;
  final TronFullApiService? api;

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  static const Map<String, List<String>> _defaultLayout = {
    'info': ['content', 'outline', 'bulletin', 'enrollments'],
    'material': [
      'courseware',
      'homework',
      'exam',
      'forum',
      'classroom',
      'rollcall',
      'questionnaire',
      'group',
      'liveActivities',
      'correctionBooks',
      'inclassReport',
    ],
    'result': ['score', 'stat', 'performance'],
  };

  static const Set<String> _supportedNavKeys = {
    'content',
    'outline',
    'knowledgeGraph',
    'bulletin',
    'enrollments',
    'courseware',
    'homework',
    'exam',
    'forum',
    'classroom',
    'rollcall',
    'questionnaire',
    'group',
    'liveActivities',
    'liveRecord',
    'correctionBooks',
    'inclassReport',
    'classroomReport',
    'lamsLesson',
    'performance',
    'score',
    'stat',
    'evaluation',
    'microReview',
    'ouyaReview',
  };

  static const Map<String, String> _groupTitles = {
    'info': '课程信息',
    'material': '课件活动',
    'result': '教学成果',
  };

  late final TronFullApiService _api;
  TronCourse? _detail;
  int _userId = 0;
  List<TronNavSettingItem> _navSetting = const [];
  int _bulletinCount = 0;
  int _pendingHomeworkCount = 0;
  int _examCount = 0;
  int _ongoingInteractionCount = 0;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? TronFullApiService();
    _detail = widget.course;
    _recordVisit();
    _loadSummary();
  }

  void _recordVisit() {
    if (widget.course.id <= 0) return;
    if (Get.isRegistered<FullShellController>()) {
      Get.find<FullShellController>().recordCourseVisit(widget.course);
    } else {
      _api.recordCourseVisit(widget.course.id);
    }
  }

  Future<void> _loadSummary() async {
    try {
      final p = await _api.getProfile();
      if (mounted) setState(() => _userId = p.id);
    } catch (_) {}

    try {
      final results = await Future.wait<dynamic>([
        _api
            .getCourseDetail(widget.course.id)
            .then<TronCourse?>((v) => v)
            .catchError((_) => null),
        _api
            .getCourseNavSetting(widget.course.id)
            .catchError((_) => <TronNavSettingItem>[]),
        _api
            .getCourseBulletins(widget.course.id)
            .catchError((_) => <TronBulletin>[]),
        _api
            .getHomeworkList(widget.course.id)
            .catchError((_) => <TronActivity>[]),
        _api.getExamList(widget.course.id).catchError((_) => <TronExam>[]),
        _api
            .getOngoingInteractions(widget.course.id)
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      final detail = results[0] as TronCourse?;
      final nav = results[1] as List<TronNavSettingItem>;
      final bulletins = results[2] as List<TronBulletin>;
      final homeworks = results[3] as List<TronActivity>;
      final exams = results[4] as List<TronExam>;
      final ongoingInteractions = results[5] as List<Map<String, dynamic>>;
      setState(() {
        if (detail != null) _detail = detail;
        _navSetting = nav;
        _bulletinCount = bulletins.length;
        _pendingHomeworkCount = homeworks.where((h) => !h.submitted).length;
        _examCount = exams.length;
        _ongoingInteractionCount = ongoingInteractions.length;
      });
    } catch (_) {}
  }

  /// 按 `699.9418901d.js` 的 `getNavMenus` 算法动态生成分组与顺序。
  Map<String, List<String>> _buildGroupedKeys() {
    if (_navSetting.isEmpty) return _defaultLayout;

    final grouped = <String, List<String>>{
      'info': [],
      'material': [],
      'result': [],
    };
    final seen = <String>{};

    for (final raw in _navSetting) {
      if (raw.disabled) continue;
      final parent = raw.type == 'correction-books' ? 'material' : raw.parent;
      if (parent != 'info' && parent != 'material' && parent != 'result') {
        continue;
      }
      final key = raw.normalizedKey;
      if (key.isEmpty ||
          !_supportedNavKeys.contains(key) ||
          seen.contains('$parent:$key')) {
        continue;
      }
      seen.add('$parent:$key');
      grouped[parent]!.add(key);
    }

    if (grouped.values.every((list) => list.isEmpty)) {
      return _defaultLayout;
    }
    if (!grouped['material']!.contains('classroom')) {
      grouped['material']!.add('classroom');
    }
    return grouped;
  }

  _NavGridItem _buildItem(String key, TronCourse c) {
    switch (key) {
      case 'content':
        return _NavGridItem(
          label: '章节',
          icon: Icons.menu_book_rounded,
          color: const Color(0xFFFBBB3C),
          onTap: () => Get.to(
            () => CourseContentPage(api: _api, course: c, userId: _userId),
          ),
        );
      case 'outline':
        return _NavGridItem(
          label: '课程信息',
          icon: Icons.info_outline_rounded,
          color: const Color(0xFF00BBBD),
          onTap: () => Get.to(() => CourseOutlinePage(api: _api, course: c)),
        );
      case 'bulletin':
        return _NavGridItem(
          label: '公告',
          icon: Icons.campaign_rounded,
          color: const Color(0xFF4892F6),
          showDot: _bulletinCount > 0,
          onTap: () => Get.to(() => CourseBulletinsPage(api: _api, course: c)),
        );
      case 'enrollments':
        return _NavGridItem(
          label: '班级成员',
          icon: Icons.people_alt_rounded,
          color: const Color(0xFFF46E52),
          onTap: () => Get.to(
            () => CourseEnrollmentsPage(api: _api, course: c),
          ),
        );
      case 'courseware':
        return _NavGridItem(
          label: '课件',
          icon: Icons.folder_copy_rounded,
          color: const Color(0xFF59BE30),
          onTap: () => Get.to(() => CoursewarePage(api: _api, course: c)),
        );
      case 'homework':
        return _NavGridItem(
          label: '作业',
          icon: Icons.assignment_rounded,
          color: const Color(0xFF59BE30),
          badgeCount: _pendingHomeworkCount,
          onTap: () => Get.to(
            () => CourseHomeworksPage(api: _api, course: c, userId: _userId),
          )?.then((_) => _loadSummary()),
        );
      case 'exam':
        return _NavGridItem(
          label: '测试',
          icon: Icons.quiz_rounded,
          color: const Color(0xFFF46E52),
          showDot: _examCount > 0,
          onTap: () => Get.to(() => CourseExamsPage(api: _api, course: c)),
        );
      case 'forum':
        return _NavGridItem(
          label: '讨论',
          icon: Icons.forum_rounded,
          color: const Color(0xFF4892F6),
          onTap: () => Get.to(() => CourseForumPage(api: _api, course: c)),
        );
      case 'classroom':
        return _NavGridItem(
          label: '互动',
          icon: Icons.co_present_rounded,
          color: const Color(0xFF20BEC8),
          showDot: _ongoingInteractionCount > 0,
          onTap: () => Get.to(
            () => CourseClassroomsPage(
              api: _api,
              course: c,
              userId: _userId,
            ),
          )?.then((_) => _loadSummary()),
        );
      case 'rollcall':
        return _NavGridItem(
          label: '点名记录',
          icon: Icons.how_to_reg_rounded,
          color: const Color(0xFF4892F6),
          onTap: () => Get.to(
            () => CourseRollcallHistoryPage(
              api: _api,
              course: c,
              userId: _userId,
            ),
          ),
        );
      case 'questionnaire':
        return _NavGridItem(
          label: '问卷',
          icon: Icons.poll_rounded,
          color: const Color(0xFF4892F6),
          onTap: () => Get.to(
            () => CourseQuestionnairesPage(api: _api, course: c),
          ),
        );
      case 'group':
        return _NavGridItem(
          label: '分组学习',
          icon: Icons.groups_rounded,
          color: const Color(0xFF20BEC8),
          onTap: () => Get.to(() => CourseGroupsPage(api: _api, course: c)),
        );
      case 'liveActivities':
        return _NavGridItem(
          label: '直播',
          icon: Icons.live_tv_rounded,
          color: const Color(0xFFF46E52),
          onTap: () => Get.to(
            () => CourseLivePage(api: _api, course: c, title: '直播'),
          ),
        );
      case 'liveRecord':
        return _NavGridItem(
          label: '直录播',
          icon: Icons.video_library_rounded,
          color: const Color(0xFFF46E52),
          onTap: () => Get.to(
            () => CourseLivePage(api: _api, course: c, title: '直录播'),
          ),
        );
      case 'correctionBooks':
        return _NavGridItem(
          label: '练习本',
          icon: Icons.edit_note_rounded,
          color: const Color(0xFF20BEC8),
          onTap: () => Get.to(
            () => CourseCorrectionBooksPage(api: _api, course: c),
          ),
        );
      case 'inclassReport':
        return _NavGridItem(
          label: '课堂报告',
          icon: Icons.summarize_rounded,
          color: const Color(0xFF00BBBD),
          onTap: () => Get.to(
            () => CourseInclassReportsPage(api: _api, course: c),
          ),
        );
      case 'classroomReport':
        return _NavGridItem(
          label: '课堂报告',
          icon: Icons.summarize_rounded,
          color: const Color(0xFFFBBB3C),
          onTap: () => Get.to(
            () => CourseInclassReportsPage(api: _api, course: c),
          ),
        );
      case 'knowledgeGraph':
        return _NavGridItem(
          label: '知识图谱',
          icon: Icons.hub_rounded,
          color: const Color(0xFF00BBBD),
          onTap: () => TronLocalEnginePage.open(
            route: '/course/${c.id}/knowledge-graph',
            title: '知识图谱',
          ),
        );
      case 'lamsLesson':
        return _NavGridItem(
          label: '虚拟实验',
          icon: Icons.science_rounded,
          color: const Color(0xFF4892F6),
          onTap: () => TronLocalEnginePage.open(
            route: '/course/${c.id}/lams-lesson',
            title: '虚拟实验',
          ),
        );
      case 'performance':
        return _NavGridItem(
          label: '课堂表现',
          icon: Icons.star_rounded,
          color: const Color(0xFFFBBB3C),
          onTap: () => Get.to(
            () => CoursePerformancePage(api: _api, course: c),
          ),
        );
      case 'score':
        return _NavGridItem(
          label: '成绩',
          icon: Icons.emoji_events_rounded,
          color: const Color(0xFFF46E52),
          onTap: () => Get.to(() => CourseScorePage(api: _api, course: c)),
        );
      case 'stat':
        return _NavGridItem(
          label: '学习分析',
          icon: Icons.analytics_rounded,
          color: const Color(0xFF4892F6),
          onTap: () => Get.to(
            () => CourseAnalyticsPage(
              api: _api,
              course: c,
              userId: _userId,
            ),
          ),
        );
      case 'evaluation':
      case 'microReview':
      case 'ouyaReview':
        return _NavGridItem(
          label: '考核评价',
          icon: Icons.rate_review_rounded,
          color: const Color(0xFFF46E52),
          onTap: () => TronLocalEnginePage.open(
            route: '/course/${c.id}/navigation',
            title: '考核评价',
          ),
        );
      default:
        return _NavGridItem(
          label: key,
          icon: Icons.extension_rounded,
          color: TronColors.primary,
          onTap: () => TronLocalEnginePage.open(
            route: '/course/${c.id}/navigation',
            title: c.name,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _detail ?? widget.course;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gapColor = isDark ? TronColors.pageBgDark : TronColors.pageBgLight;
    final grouped = _buildGroupedKeys();

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        backgroundColor: gapColor,
        appBar: AppBar(
          title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: (v) {
                if (v == 'refresh') {
                  _loadSummary();
                } else if (v == 'webview') {
                  TronLocalEnginePage.open(
                    route: '/course/${c.id}/navigation',
                    title: c.name,
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'refresh',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.refresh, size: 20),
                    title: Text('刷新课程导航'),
                  ),
                ),
                PopupMenuItem(
                  value: 'webview',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.open_in_browser, size: 20),
                    title: Text('原版网页视图兜底'),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: RefreshIndicator(
          color: TronColors.primary,
          onRefresh: _loadSummary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _CourseHeroHeader(course: c),
              for (final groupKey in const ['info', 'material', 'result'])
                if ((grouped[groupKey] ?? const []).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _NavGridSection(
                    title: _groupTitles[groupKey] ?? groupKey,
                    items: grouped[groupKey]!
                        .map((k) => _buildItem(k, c))
                        .toList(),
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseHeroHeader extends StatelessWidget {
  const _CourseHeroHeader({required this.course});

  final TronCourse course;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 172,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TronCourseCover(courseId: course.id, coverUrl: course.cover),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x55000000), Color(0xC8000000)],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        course.statusLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (course.semesterName.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        course.semesterName,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  course.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          if (course.courseCode.isNotEmpty) course.courseCode,
                          if (course.instructorsText.isNotEmpty)
                            course.instructorsText,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (FullModeConfig.isRollcallBridged) ...[
                      _HeaderActionPill(
                        icon: Icons.how_to_reg_rounded,
                        label: 'Plus 签到',
                        onTap: () => FullModeConfig.openPlusRollcall(),
                      ),
                      const SizedBox(width: 6),
                      _HeaderActionPill(
                        icon: Icons.qr_code_scanner_rounded,
                        label: '扫码签到',
                        onTap: () => FullModeConfig.openPlusRollcall(qr: true),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderActionPill extends StatelessWidget {
  const _HeaderActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 13),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavGridSection extends StatelessWidget {
  const _NavGridSection({required this.title, required this.items});

  final String title;
  final List<_NavGridItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: TronTheme.cardColor(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: TronTheme.borderColor(context)),
              ),
            ),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: TronTheme.infoColor(context),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 14),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 16,
                crossAxisSpacing: 4,
                childAspectRatio: 0.96,
              ),
              itemBuilder: (_, idx) => items[idx],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavGridItem extends StatelessWidget {
  const _NavGridItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.badgeCount = 0,
    this.showDot = false,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final int badgeCount;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              if (badgeCount > 0)
                Positioned(
                  top: -3,
                  right: -4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: TronColors.danger,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              else if (showDot)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: TronColors.danger,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.8),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: TronTheme.subtitleColor(context),
            ),
          ),
        ],
      ),
    );
  }
}
