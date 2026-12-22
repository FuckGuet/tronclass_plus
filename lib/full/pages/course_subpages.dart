import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/backup/storage_access.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/pages/activity_detail_page.dart';
import 'package:tronclass/full/pages/bulletins_page.dart';
import 'package:tronclass/full/pages/course_extra_tabs.dart';
import 'package:tronclass/full/pages/exam_detail_page.dart';
import 'package:tronclass/full/pages/forum_pages.dart';
import 'package:tronclass/full/pages/homework_detail_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';
import 'package:url_launcher/url_launcher.dart';

// ==================== 1. 章节（章 → 节 → 活动 + 完成态 + 搜索筛选） ====================
class CourseContentPage extends StatefulWidget {
  const CourseContentPage({
    super.key,
    required this.api,
    required this.course,
    required this.userId,
  });

  final TronFullApiService api;
  final TronCourse course;
  final int userId;

  @override
  State<CourseContentPage> createState() => _CourseContentPageState();
}

class _CourseContentPageState extends State<CourseContentPage> {
  bool _loading = false;
  List<TronModule> _modules = const [];
  List<TronActivity> _activities = const [];
  Map<int, TronActivityRead> _reads = const {};
  String _keyword = '';
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.api
            .getCourseModulesWithSyllabuses(widget.course.id)
            .catchError((_) => <TronModule>[]),
        widget.api
            .getCourseActivities(widget.course.id)
            .catchError((_) => <TronActivity>[]),
        widget.api
            .getActivityReadsForUser(widget.course.id)
            .catchError((_) => <int, TronActivityRead>{}),
      ]);
      if (mounted) {
        setState(() {
          _modules = results[0] as List<TronModule>;
          _activities = results[1] as List<TronActivity>;
          _reads = results[2] as Map<int, TronActivityRead>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isDone(TronActivity a) {
    final read = _reads[a.id];
    return (read?.isFull ?? false) || a.submitted || a.isRead;
  }

  bool _isPartial(TronActivity a) => _reads[a.id]?.isPartial ?? false;

  bool _matches(TronActivity a) {
    final kw = _keyword.trim().toLowerCase();
    if (kw.isNotEmpty &&
        !a.title.toLowerCase().contains(kw) &&
        !a.typeLabel.toLowerCase().contains(kw)) {
      return false;
    }
    if (_filter == 'done') return _isDone(a);
    if (_filter == 'todo') return !_isDone(a);
    return true;
  }

  void _openActivity(TronActivity a) {
    if (FullModeConfig.isRollcallType(a.type)) {
      if (FullModeConfig.isRollcallBridged) {
        FullModeConfig.openPlusRollcall(
          qr: a.type.toLowerCase().contains('qr'),
        );
      }
      return;
    }
    final lower = a.type.toLowerCase();
    if (lower == 'homework') {
      Get.to(
        () => HomeworkDetailPage(
          api: widget.api,
          activity: a,
          userId: widget.userId,
        ),
      )?.then((_) => _load());
      return;
    }
    if (lower == 'exam' || lower == 'classroom') {
      Get.to(
        () => ExamDetailPage(
          api: widget.api,
          courseId: widget.course.id,
          exam: TronExam(id: a.id, title: a.title, endTime: a.endTime),
        ),
      );
      return;
    }
    Get.to(() => ActivityDetailPage(api: widget.api, activity: a))
        ?.then((_) => _load());
  }

  Widget _activityTile(TronActivity a) {
    final done = _isDone(a);
    final partial = _isPartial(a);
    final color = switch (a.type.toLowerCase()) {
      'homework' => TronColors.warning,
      'exam' => TronColors.danger,
      'online_video' => TronColors.sky,
      'forum' => TronColors.purple,
      'material' => TronColors.primary,
      _ => TronColors.info,
    };

    return ListTile(
      leading: Icon(
        done
            ? Icons.check_circle_rounded
            : (partial
                  ? Icons.timelapse_rounded
                  : Icons.radio_button_unchecked_rounded),
        size: 20,
        color: done
            ? TronColors.success
            : (partial ? TronColors.warning : TronColors.placeholder),
      ),
      title: Row(
        children: [
          TronTag(label: a.typeLabel, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              a.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                color: TronTheme.titleColor(context),
              ),
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(
          [
            done ? '已完成' : (partial ? '进行中' : '未完成'),
            if (a.endTime != null) TronFormat.relativeDeadline(a.endTime),
          ].join(' · '),
          style: TextStyle(
            fontSize: 11,
            color: done
                ? TronColors.success
                : (a.endTime != null
                      ? TronFormat.deadlineColor(a.endTime)
                      : TronTheme.infoColor(context)),
          ),
        ),
      ),
      trailing: const Icon(Icons.chevron_right, color: TronColors.placeholder),
      onTap: () => _openActivity(a),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _activities.where(_matches).toList();
    final doneCount = _activities.where(_isDone).length;
    final byModule = <int, List<TronActivity>>{};
    final ungrouped = <TronActivity>[];
    for (final a in filtered) {
      if (a.moduleId != null && _modules.any((m) => m.id == a.moduleId)) {
        byModule.putIfAbsent(a.moduleId!, () => []).add(a);
      } else {
        ungrouped.add(a);
      }
    }

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('章节')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(
                children: [
                  TextField(
                    onChanged: (v) => setState(() => _keyword = v),
                    decoration: InputDecoration(
                      hintText: '搜索章节活动名称或类型',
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
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _MiniFilterChip(
                        label: '全部 ${_activities.length}',
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _MiniFilterChip(
                        label: '未完成 ${_activities.length - doneCount}',
                        selected: _filter == 'todo',
                        onTap: () => setState(() => _filter = 'todo'),
                      ),
                      const SizedBox(width: 8),
                      _MiniFilterChip(
                        label: '已完成 $doneCount',
                        selected: _filter == 'done',
                        onTap: () => setState(() => _filter = 'done'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading && _activities.isEmpty && _modules.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : (filtered.isEmpty && _modules.isEmpty)
                  ? const TronEmptyView(
                      message: '暂无章节与学习活动',
                      icon: Icons.folder_open_outlined,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          ..._modules.map((m) {
                            final items = byModule[m.id] ?? const [];
                            if (items.isEmpty &&
                                (_keyword.isNotEmpty || _filter != 'all')) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TronCard(
                                padding: EdgeInsets.zero,
                                child: ExpansionTile(
                                  initiallyExpanded: true,
                                  title: Text(
                                    m.name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: TronTheme.titleColor(context),
                                    ),
                                  ),
                                  children: _buildModuleChildren(m, items),
                                ),
                              ),
                            );
                          }),
                          if (ungrouped.isNotEmpty)
                            TronCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                                    child: TronSectionHeader(title: '其他活动'),
                                  ),
                                  ...ungrouped.map(_activityTile),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildModuleChildren(TronModule m, List<TronActivity> items) {
    if (items.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            '本章节暂无学习活动',
            style: TextStyle(fontSize: 12, color: TronColors.info),
          ),
        ),
      ];
    }
    if (m.syllabuses.isEmpty) {
      return items.map(_activityTile).toList();
    }

    final widgets = <Widget>[];
    final bySyllabus = <int, List<TronActivity>>{};
    final direct = <TronActivity>[];
    for (final a in items) {
      if (a.syllabusId != null &&
          m.syllabuses.any((s) => s.id == a.syllabusId)) {
        bySyllabus.putIfAbsent(a.syllabusId!, () => []).add(a);
      } else {
        direct.add(a);
      }
    }
    widgets.addAll(direct.map(_activityTile));
    for (final s in m.syllabuses) {
      final subItems = bySyllabus[s.id] ?? const [];
      if (subItems.isEmpty) continue;
      widgets.add(
        Container(
          width: double.infinity,
          color: TronColors.primary.withValues(alpha: 0.05),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Text(
            s.summary.isNotEmpty ? s.summary : '小节',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: TronTheme.subtitleColor(context),
            ),
          ),
        ),
      );
      widgets.addAll(subItems.map(_activityTile));
    }
    return widgets;
  }
}

class _MiniFilterChip extends StatelessWidget {
  const _MiniFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      visualDensity: VisualDensity.compact,
      selectedColor: TronColors.primary.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        fontSize: 11.5,
        color: selected ? TronColors.primary : TronTheme.subtitleColor(context),
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

// ==================== 2. 公告 ====================
class CourseBulletinsPage extends StatefulWidget {
  const CourseBulletinsPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseBulletinsPage> createState() => _CourseBulletinsPageState();
}

class _CourseBulletinsPageState extends State<CourseBulletinsPage> {
  bool _loading = false;
  List<TronBulletin> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getCourseBulletins(widget.course.id);
      if (mounted) setState(() => _items = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('公告')),
        body: _loading && _items.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : _items.isEmpty
            ? const TronEmptyView(
                message: '暂无课程公告',
                icon: Icons.campaign_outlined,
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final b = _items[index];
                    return TronCard(
                      onTap: () {
                        widget.api.markCourseBulletinRead(b.id);
                        Get.to(
                          () => BulletinDetailPage(
                            bulletin: b,
                            api: widget.api,
                          ),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (b.isTop) ...[
                                const TronTag(
                                  label: '置顶',
                                  color: TronColors.danger,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  b.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (b.content.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              TronFormat.stripHtml(b.content),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: TronTheme.subtitleColor(context),
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            [
                              if (b.authorName.isNotEmpty) b.authorName,
                              TronFormat.dateTime(b.createdAt),
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 11,
                              color: TronTheme.infoColor(context),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

// ==================== 3. 课程信息 / 大纲 ====================
class CourseOutlinePage extends StatefulWidget {
  const CourseOutlinePage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseOutlinePage> createState() => _CourseOutlinePageState();
}

class _CourseOutlinePageState extends State<CourseOutlinePage> {
  late TronCourse _detail;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _detail = widget.course;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await widget.api.getCourseOutline(widget.course.id);
      if (mounted) setState(() => _detail = d);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _detail;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('课程信息')),
        body: RefreshIndicator(
          color: TronColors.primary,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TronCard(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TronCourseCover(
                      courseId: c.id,
                      coverUrl: c.cover,
                      width: double.infinity,
                      height: 150,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.name,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                              ),
                              TronTag(
                                label: c.statusLabel,
                                color: TronColors.primary,
                              ),
                            ],
                          ),
                          if (_loading) ...[
                            const SizedBox(height: 10),
                            const LinearProgressIndicator(
                              color: TronColors.primary,
                            ),
                          ],
                          const Divider(height: 24),
                          if (c.courseCode.isNotEmpty)
                            _OutlineRow(label: '课程编号', value: c.courseCode),
                          if (c.semesterName.isNotEmpty ||
                              c.academicYearName.isNotEmpty)
                            _OutlineRow(
                              label: '开课学期',
                              value: [
                                if (c.academicYearName.isNotEmpty)
                                  c.academicYearName,
                                if (c.semesterName.isNotEmpty) c.semesterName,
                              ].join(' · '),
                            ),
                          if (c.departmentName.isNotEmpty)
                            _OutlineRow(label: '开课院系', value: c.departmentName),
                          if (c.teachingClassName.isNotEmpty)
                            _OutlineRow(
                              label: '教学班级',
                              value: c.teachingClassName,
                            ),
                          if (c.credit != null)
                            _OutlineRow(
                              label: '课程学分',
                              value: '${c.credit} 学分',
                            ),
                          if (c.compulsory != null)
                            _OutlineRow(
                              label: '课程性质',
                              value: c.compulsory! ? '必修' : '选修',
                            ),
                          if (c.startDate != null || c.endDate != null)
                            _OutlineRow(
                              label: '起止时间',
                              value:
                                  '${TronFormat.date(c.startDate)} 至 ${TronFormat.date(c.endDate)}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (c.instructors.isNotEmpty) ...[
                const SizedBox(height: 14),
                TronCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TronSectionHeader(title: '授课教师'),
                      const SizedBox(height: 10),
                      ...c.instructors.map(
                        (ins) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: TronColors.primary.withValues(
                              alpha: 0.12,
                            ),
                            backgroundImage: ins.avatarUrl.startsWith('http')
                                ? NetworkImage(ins.avatarUrl)
                                : null,
                            child: ins.avatarUrl.startsWith('http')
                                ? null
                                : const Icon(
                                    Icons.person_rounded,
                                    color: TronColors.primary,
                                  ),
                          ),
                          title: Text(ins.name),
                          subtitle: ins.email.isNotEmpty
                              ? Text(ins.email)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TronCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TronSectionHeader(title: '课程简介 / 大纲说明'),
                    const SizedBox(height: 10),
                    c.description.isNotEmpty
                        ? TronHtmlText(html: c.description)
                        : Text(
                            '教师暂未发布课程简介或教学大纲。',
                            style: TextStyle(
                              fontSize: 13,
                              color: TronTheme.infoColor(context),
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutlineRow extends StatelessWidget {
  const _OutlineRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: TronTheme.infoColor(context),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: TronTheme.titleColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== 4. 班级成员 ====================
class CourseEnrollmentsPage extends StatefulWidget {
  const CourseEnrollmentsPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseEnrollmentsPage> createState() => _CourseEnrollmentsPageState();
}

class _CourseEnrollmentsPageState extends State<CourseEnrollmentsPage> {
  bool _loading = false;
  List<TronCourseEnrollment> _members = const [];
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getCourseEnrollments(widget.course.id);
      if (mounted) setState(() => _members = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kw = _keyword.trim().toLowerCase();
    final filtered = kw.isEmpty
        ? _members
        : _members.where((m) {
            return m.name.toLowerCase().contains(kw) ||
                m.userNo.toLowerCase().contains(kw) ||
                m.departmentName.toLowerCase().contains(kw);
          }).toList();

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: Text('班级成员（${_members.length}）')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: TextField(
                onChanged: (v) => setState(() => _keyword = v),
                decoration: InputDecoration(
                  hintText: '搜索姓名、学号或院系',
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
            ),
            Expanded(
              child: _loading && _members.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : filtered.isEmpty
                  ? const TronEmptyView(
                      message: '暂无匹配的成员信息',
                      icon: Icons.people_outline,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final m = filtered[idx];
                          final tagColor = m.isInstructor
                              ? TronColors.primary
                              : (m.roleLabel == '助教'
                                    ? TronColors.purple
                                    : TronColors.info);
                          return TronCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: TronColors.primary
                                      .withValues(alpha: 0.12),
                                  backgroundImage:
                                      m.avatarUrl.startsWith('http')
                                      ? NetworkImage(m.avatarUrl)
                                      : null,
                                  child: m.avatarUrl.startsWith('http')
                                      ? null
                                      : const Icon(
                                          Icons.person_rounded,
                                          color: TronColors.primary,
                                          size: 20,
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.name,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: TronTheme.titleColor(context),
                                        ),
                                      ),
                                      if (m.userNo.isNotEmpty ||
                                          m.departmentName.isNotEmpty)
                                        Text(
                                          [
                                            if (m.userNo.isNotEmpty) m.userNo,
                                            if (m.departmentName.isNotEmpty)
                                              m.departmentName,
                                          ].join(' · '),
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
                                TronTag(label: m.roleLabel, color: tagColor),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 5. 课件（文件类型图标 + 阅读态 + 分类筛选 + 本地测试批量上报） ====================
class _BatchReadFailure {
  const _BatchReadFailure({required this.activity, required this.reason});

  final TronActivity activity;
  final String reason;
}

class _BatchReadSummary {
  const _BatchReadSummary({
    required this.successCount,
    required this.skippedCount,
    required this.failures,
  });

  final int successCount;
  final int skippedCount;
  final List<_BatchReadFailure> failures;
}

class CoursewarePage extends StatefulWidget {
  const CoursewarePage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CoursewarePage> createState() => _CoursewarePageState();
}

class _CoursewarePageState extends State<CoursewarePage> {
  bool _loading = false;
  List<TronActivity> _items = const [];
  Map<int, TronActivityRead> _reads = const {};
  String _typeFilter = 'all';

  bool _selectionMode = false;
  final Set<int> _selectedIds = <int>{};
  bool _batchRunning = false;
  int _batchDone = 0;
  int _batchTotal = 0;
  String _batchCurrentTitle = '';
  _BatchReadSummary? _lastSummary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.api
            .getCourseActivities(widget.course.id)
            .catchError((_) => <TronActivity>[]),
        widget.api
            .getActivityReadsForUser(widget.course.id)
            .catchError((_) => <int, TronActivityRead>{}),
      ]);
      const types = {'material', 'online_video', 'page', 'web_link', 'scorm'};
      final list = (results[0] as List<TronActivity>)
          .where(
            (a) => types.contains(a.type.toLowerCase()) || a.uploads.isNotEmpty,
          )
          .toList();
      if (mounted) {
        setState(() {
          _items = list;
          _reads = results[1] as Map<int, TronActivityRead>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download(TronActivity activity, TronUploadItem u) async {
    try {
      final url = u.downloadUrl.isNotEmpty
          ? u.downloadUrl
          : await widget.api.getUploadDownloadUrl(u.id);
      if (url == null) {
        toastFailure0('暂时无法获取下载地址');
        return;
      }
      final bytes = await widget.api.downloadBytes(url);
      final saved = await StorageAccess.createDocument(
        name: u.name,
        bytes: bytes,
      );
      if (saved != null) {
        await widget.api.markActivityRead(activity.id, uploadId: u.id);
        toastSuccess0('已保存：$saved');
        await _load();
      }
    } catch (e) {
      toastFailure0('下载失败：$e');
    }
  }

  (IconData, Color) _fileIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return (Icons.picture_as_pdf_rounded, TronColors.danger);
    }
    if (lower.endsWith('.ppt') || lower.endsWith('.pptx')) {
      return (Icons.slideshow_rounded, TronColors.score);
    }
    if (lower.endsWith('.doc') || lower.endsWith('.docx')) {
      return (Icons.description_rounded, TronColors.sky);
    }
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv')) {
      return (Icons.video_file_rounded, TronColors.purple);
    }
    if (lower.endsWith('.zip') || lower.endsWith('.rar')) {
      return (Icons.folder_zip_rounded, TronColors.warning);
    }
    return (Icons.insert_drive_file_rounded, TronColors.primary);
  }

  bool _isCompleted(TronActivity a) =>
      (_reads[a.id]?.isFull ?? false) || a.isRead;

  Map<String, dynamic>? _extraDataForActivity(TronActivity a) {
    if (a.type.toLowerCase() == 'online_video') {
      final raw = a.data['duration'] ?? a.data['video_duration'];
      final d = raw is num ? raw.toDouble() : double.tryParse('$raw');
      if (d != null && d > 0) {
        return {'start': 0, 'end': d.round()};
      }
    }
    return null;
  }

  String _formatBatchError(Object e) {
    final s = e.toString().trim();
    if (s.startsWith('Exception: ')) return s.substring('Exception: '.length);
    return s.isEmpty ? '未知错误' : s;
  }

  Future<void> _runBatchReport(List<TronActivity> targets) async {
    if (_batchRunning || targets.isEmpty) return;
    setState(() {
      _batchRunning = true;
      _batchDone = 0;
      _batchTotal = targets.length;
      _batchCurrentTitle = '';
      _lastSummary = null;
    });

    var success = 0;
    var skipped = 0;
    final succeededIds = <int>{};
    final failures = <_BatchReadFailure>[];

    for (final a in targets) {
      if (!mounted) break;
      setState(() => _batchCurrentTitle = a.title);

      if (_isCompleted(a)) {
        skipped++;
      } else {
        try {
          final extra = _extraDataForActivity(a);
          if (a.uploads.isNotEmpty) {
            for (final u in a.uploads) {
              await widget.api.markActivityRead(
                a.id,
                uploadId: u.id,
                extraData: extra,
                throwOnError: true,
              );
            }
          } else {
            await widget.api.markActivityRead(
              a.id,
              extraData: extra,
              throwOnError: true,
            );
          }
          success++;
          succeededIds.add(a.id);
        } catch (e) {
          failures.add(
            _BatchReadFailure(activity: a, reason: _formatBatchError(e)),
          );
        }
      }

      if (mounted) {
        setState(() => _batchDone++);
      }
    }

    if (!mounted) return;
    setState(() {
      _batchRunning = false;
      _batchCurrentTitle = '';
      _selectedIds.removeAll(succeededIds);
      _lastSummary = _BatchReadSummary(
        successCount: success,
        skippedCount: skipped,
        failures: failures,
      );
    });
    await _load();
    final summaryText = '成功 $success / 跳过 $skipped / 失败 ${failures.length}';
    if (failures.isEmpty) {
      toastSuccess0(summaryText);
    } else {
      toastFailure0(summaryText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _typeFilter == 'all'
        ? _items
        : _items
              .where((a) => a.type.toLowerCase() == _typeFilter)
              .toList();
    final selectedTargets = _items
        .where((a) => _selectedIds.contains(a.id))
        .toList();
    final summary = _lastSummary;

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('课件'),
          actions: [
            if (!_selectionMode)
              TextButton.icon(
                onPressed: _items.isEmpty
                    ? null
                    : () => setState(() => _selectionMode = true),
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: const Text('批量上报'),
              )
            else
              TextButton(
                onPressed: _batchRunning
                    ? null
                    : () => setState(() {
                        _selectionMode = false;
                        _selectedIds.clear();
                      }),
                child: const Text('取消'),
              ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final opt in const [
                      ('all', '全部'),
                      ('material', '资料'),
                      ('online_video', '视频'),
                      ('page', '页面'),
                      ('web_link', '外链'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _MiniFilterChip(
                          label: opt.$2,
                          selected: _typeFilter == opt.$1,
                          onTap: () => setState(() => _typeFilter = opt.$1),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_selectionMode && !_batchRunning)
              Container(
                width: double.infinity,
                color: TronTheme.cardColor(context),
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: filtered.isEmpty
                          ? null
                          : () => setState(() {
                              _selectedIds.addAll(
                                filtered
                                    .where((a) => !_isCompleted(a))
                                    .map((a) => a.id),
                              );
                            }),
                      child: const Text('全选可上报'),
                    ),
                    OutlinedButton(
                      onPressed: filtered.isEmpty
                          ? null
                          : () => setState(() {
                              _selectedIds.addAll(filtered.map((a) => a.id));
                            }),
                      child: const Text('全选本页'),
                    ),
                    TextButton(
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () => setState(() => _selectedIds.clear()),
                      child: const Text('清空'),
                    ),
                    FilledButton(
                      onPressed: selectedTargets.isEmpty
                          ? null
                          : () => _runBatchReport(selectedTargets),
                      style: FilledButton.styleFrom(
                        backgroundColor: TronColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: Text('上报已完成 (${_selectedIds.length})'),
                    ),
                  ],
                ),
              ),
            if (_batchRunning)
              Container(
                width: double.infinity,
                color: TronTheme.cardColor(context),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: _batchTotal > 0 ? _batchDone / _batchTotal : null,
                      color: TronColors.primary,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '正在上报 $_batchDone / $_batchTotal：$_batchCurrentTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: TronTheme.subtitleColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            if (!_batchRunning && summary != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TronCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            summary.failures.isEmpty
                                ? Icons.check_circle_outline_rounded
                                : Icons.error_outline_rounded,
                            size: 18,
                            color: summary.failures.isEmpty
                                ? TronColors.success
                                : TronColors.danger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '成功 ${summary.successCount} / 跳过 ${summary.skippedCount} / 失败 ${summary.failures.length}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: TronTheme.titleColor(context),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '关闭',
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () =>
                                setState(() => _lastSummary = null),
                          ),
                        ],
                      ),
                      if (summary.failures.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final f in summary.failures)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '#${f.activity.id} ${f.activity.title}：${f.reason}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TronColors.danger,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _runBatchReport(
                              summary.failures.map((f) => f.activity).toList(),
                            ),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('重试失败项'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            Expanded(
              child: _loading && _items.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : filtered.isEmpty
                  ? const TronEmptyView(
                      message: '暂无课件或学习资料',
                      icon: Icons.folder_copy_outlined,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final a = filtered[idx];
                          final done = _isCompleted(a);
                          final selected = _selectedIds.contains(a.id);
                          return TronCard(
                            onTap: _selectionMode
                                ? (_batchRunning
                                      ? null
                                      : () => setState(() {
                                          if (selected) {
                                            _selectedIds.remove(a.id);
                                          } else {
                                            _selectedIds.add(a.id);
                                          }
                                        }))
                                : () => Get.to(
                                    () => ActivityDetailPage(
                                      api: widget.api,
                                      activity: a,
                                    ),
                                  )?.then((_) => _load()),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (_selectionMode) ...[
                                      Checkbox(
                                        value: selected,
                                        activeColor: TronColors.primary,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        visualDensity: VisualDensity.compact,
                                        onChanged: _batchRunning
                                            ? null
                                            : (v) => setState(() {
                                                if (v == true) {
                                                  _selectedIds.add(a.id);
                                                } else {
                                                  _selectedIds.remove(a.id);
                                                }
                                              }),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    TronTag(
                                      label: a.typeLabel,
                                      color: TronColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    TronTag(
                                      label: done ? '已学完' : '未完成',
                                      color: done
                                          ? TronColors.success
                                          : TronColors.info,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        a.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: TronTheme.titleColor(context),
                                        ),
                                      ),
                                    ),
                                    if (!_selectionMode)
                                      const Icon(
                                        Icons.chevron_right,
                                        color: TronColors.placeholder,
                                      ),
                                  ],
                                ),
                                if (a.uploads.isNotEmpty) ...[
                                  const Divider(height: 16),
                                  ...a.uploads.map((u) {
                                    final fi = _fileIcon(u.name);
                                    return Row(
                                      children: [
                                        Icon(fi.$1, size: 18, color: fi.$2),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            u.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: TronTheme.subtitleColor(
                                                context,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (u.sizeLabel.isNotEmpty)
                                          Text(
                                            u.sizeLabel,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: TronTheme.infoColor(
                                                context,
                                              ),
                                            ),
                                          ),
                                        IconButton(
                                          tooltip: '保存',
                                          icon: const Icon(
                                            Icons.download_outlined,
                                            size: 20,
                                            color: TronColors.primary,
                                          ),
                                          onPressed: () => _download(a, u),
                                        ),
                                      ],
                                    );
                                  }),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 6. 作业（提交状态合并 + 分类筛选） ====================
class CourseHomeworksPage extends StatefulWidget {
  const CourseHomeworksPage({
    super.key,
    required this.api,
    required this.course,
    required this.userId,
  });

  final TronFullApiService api;
  final TronCourse course;
  final int userId;

  @override
  State<CourseHomeworksPage> createState() => _CourseHomeworksPageState();
}

class _CourseHomeworksPageState extends State<CourseHomeworksPage> {
  bool _loading = false;
  List<TronActivity> _items = const [];
  Map<int, Map<String, dynamic>> _statusMap = const {};
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.api
            .getHomeworkList(widget.course.id)
            .catchError((_) => <TronActivity>[]),
        widget.api
            .getHomeworkSubmissionStatus(widget.course.id)
            .catchError((_) => <int, Map<String, dynamic>>{}),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0] as List<TronActivity>;
          _statusMap = results[1] as Map<int, Map<String, dynamic>>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isSubmitted(TronActivity h) {
    if (h.submitted) return true;
    final st = _statusMap[h.id];
    if (st == null) return false;
    return st['submitted'] == true ||
        st['is_submitted'] == true ||
        st['status'] == 'submitted' ||
        st['status'] == 'scored';
  }

  double? _scoreOf(TronActivity h) {
    if (h.score != null) return h.score;
    final st = _statusMap[h.id];
    if (st == null) return null;
    final raw = st['final_score'] ?? st['score'];
    if (raw is num) return raw.toDouble();
    return double.tryParse('$raw');
  }

  @override
  Widget build(BuildContext context) {
    final pending = _items.where((h) => !_isSubmitted(h)).toList();
    final submitted = _items.where((h) => _isSubmitted(h)).toList();
    final scored = _items.where((h) => _scoreOf(h) != null).toList();

    final list = switch (_filter) {
      'pending' => pending,
      'submitted' => submitted,
      'scored' => scored,
      _ => _items,
    };

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('作业')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _MiniFilterChip(
                      label: '全部 ${_items.length}',
                      selected: _filter == 'all',
                      onTap: () => setState(() => _filter = 'all'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '待提交 ${pending.length}',
                      selected: _filter == 'pending',
                      onTap: () => setState(() => _filter = 'pending'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '已提交 ${submitted.length}',
                      selected: _filter == 'submitted',
                      onTap: () => setState(() => _filter = 'submitted'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '已批改 ${scored.length}',
                      selected: _filter == 'scored',
                      onTap: () => setState(() => _filter = 'scored'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading && _items.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : list.isEmpty
                  ? const TronEmptyView(
                      message: '暂无该分类的作业',
                      icon: Icons.assignment_outlined,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final h = list[index];
                          final sub = _isSubmitted(h);
                          final score = _scoreOf(h);
                          return TronCard(
                            onTap: () => Get.to(
                              () => HomeworkDetailPage(
                                api: widget.api,
                                activity: h,
                                userId: widget.userId,
                              ),
                            )?.then((_) => _load()),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    TronTag(
                                      label: sub ? '已提交' : '待提交',
                                      color: sub
                                          ? TronColors.success
                                          : TronColors.warning,
                                    ),
                                    if (score != null) ...[
                                      const SizedBox(width: 8),
                                      TronTag(
                                        label: '${score.toStringAsFixed(1)} 分',
                                        color: TronColors.score,
                                      ),
                                    ],
                                    if (h.scorePercentage != null &&
                                        h.scorePercentage! > 0) ...[
                                      const SizedBox(width: 8),
                                      TronTag(
                                        label:
                                            '占比 ${h.scorePercentage!.toStringAsFixed(0)}%',
                                        color: TronColors.sky,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  h.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  TronFormat.relativeDeadline(h.endTime),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: TronFormat.deadlineColor(h.endTime),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 7. 测试（筛选 + 详情） ====================
class CourseExamsPage extends StatefulWidget {
  const CourseExamsPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseExamsPage> createState() => _CourseExamsPageState();
}

class _CourseExamsPageState extends State<CourseExamsPage> {
  bool _loading = false;
  List<TronExam> _items = const [];
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getExamList(widget.course.id);
      if (mounted) setState(() => _items = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ongoing = _items.where((e) => !e.isClosed && !e.submitted).toList();
    final submitted = _items.where((e) => e.submitted).toList();
    final closed = _items.where((e) => e.isClosed).toList();
    final list = switch (_filter) {
      'ongoing' => ongoing,
      'submitted' => submitted,
      'closed' => closed,
      _ => _items,
    };

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('测试')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _MiniFilterChip(
                      label: '全部 ${_items.length}',
                      selected: _filter == 'all',
                      onTap: () => setState(() => _filter = 'all'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '进行中 ${ongoing.length}',
                      selected: _filter == 'ongoing',
                      onTap: () => setState(() => _filter = 'ongoing'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '已交卷 ${submitted.length}',
                      selected: _filter == 'submitted',
                      onTap: () => setState(() => _filter = 'submitted'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '已结束 ${closed.length}',
                      selected: _filter == 'closed',
                      onTap: () => setState(() => _filter = 'closed'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading && _items.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : list.isEmpty
                  ? const TronEmptyView(
                      message: '暂无测验或考试',
                      icon: Icons.quiz_outlined,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final e = list[index];
                          return TronCard(
                            onTap: () => Get.to(
                              () => ExamDetailPage(
                                api: widget.api,
                                courseId: widget.course.id,
                                exam: e,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    TronTag(
                                      label: e.submitted
                                          ? '已交卷'
                                          : (e.isClosed ? '已结束' : '进行中'),
                                      color: e.submitted
                                          ? TronColors.success
                                          : (e.isClosed
                                                ? TronColors.info
                                                : TronColors.danger),
                                    ),
                                    if (e.score != null) ...[
                                      const SizedBox(width: 8),
                                      TronTag(
                                        label:
                                            '${e.score!.toStringAsFixed(1)}${e.totalScore != null ? ' / ${e.totalScore!.toStringAsFixed(0)}' : ''} 分',
                                        color: TronColors.score,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  e.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    if (e.timeLimit != null && e.timeLimit! > 0)
                                      '限时 ${e.timeLimit} 分钟',
                                    if (e.submitTimes != null)
                                      '允许 ${e.submitTimes} 次',
                                    if (e.endTime != null)
                                      TronFormat.relativeDeadline(e.endTime),
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: e.endTime != null
                                        ? TronFormat.deadlineColor(e.endTime)
                                        : TronTheme.infoColor(context),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 8. 讨论 ====================
class CourseForumPage extends StatefulWidget {
  const CourseForumPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseForumPage> createState() => _CourseForumPageState();
}

class _CourseForumPageState extends State<CourseForumPage> {
  bool _loading = false;
  List<TronTopicCategory> _categories = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getTopicCategories(widget.course.id);
      if (mounted) setState(() => _categories = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('讨论')),
        body: _loading && _categories.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : _categories.isEmpty
            ? const TronEmptyView(
                message: '暂无讨论版块',
                icon: Icons.forum_outlined,
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    return TronCard(
                      onTap: () => Get.to(
                        () => ForumTopicListPage(
                          api: widget.api,
                          category: cat,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: TronColors.purple.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.forum_outlined,
                              color: TronColors.purple,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${cat.topicCount} 条帖子${cat.unreadCount > 0 ? ' · ${cat.unreadCount} 未读' : ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: TronTheme.infoColor(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: TronColors.placeholder,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

// ==================== 9. 互动（统一时间线 + 状态筛选 + 原生投票/反馈/详情） ====================
class _UnifiedInteractionEntry {
  const _UnifiedInteractionEntry.interaction(TronInteractionItem item)
    : interaction = item,
      classroom = null;

  const _UnifiedInteractionEntry.classroom(TronClassroomItem item)
    : interaction = null,
      classroom = item;

  final TronInteractionItem? interaction;
  final TronClassroomItem? classroom;

  String get effectiveStatus =>
      interaction?.effectiveStatus ?? classroom!.effectiveStatus;

  DateTime? get createdAt => interaction?.createdAt ?? classroom!.startTime;

  int get id => interaction?.id ?? classroom!.id;
}

class CourseClassroomsPage extends StatefulWidget {
  const CourseClassroomsPage({
    super.key,
    required this.api,
    required this.course,
    this.userId = 0,
  });

  final TronFullApiService api;
  final TronCourse course;
  final int userId;

  @override
  State<CourseClassroomsPage> createState() => _CourseClassroomsPageState();
}

class _CourseClassroomsPageState extends State<CourseClassroomsPage> {
  bool _loading = false;
  List<TronInteractionItem> _interactions = const [];
  List<TronClassroomItem> _classrooms = const [];
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.api
            .getCourseInteractions(widget.course.id)
            .catchError((_) => <TronInteractionItem>[]),
        widget.api
            .getClassroomList(widget.course.id)
            .catchError((_) => <TronClassroomItem>[]),
      ]);
      if (mounted) {
        setState(() {
          _interactions = results[0] as List<TronInteractionItem>;
          _classrooms = results[1] as List<TronClassroomItem>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<_UnifiedInteractionEntry> _mergedEntries() {
    final entries = <_UnifiedInteractionEntry>[
      ..._interactions.map(_UnifiedInteractionEntry.interaction),
      ..._classrooms.map(_UnifiedInteractionEntry.classroom),
    ];
    entries.sort((a, b) {
      final da = a.createdAt;
      final db = b.createdAt;
      if (da != null && db != null) {
        final cmp = db.compareTo(da);
        if (cmp != 0) return cmp;
      } else if (db != null) {
        return 1;
      } else if (da != null) {
        return -1;
      }
      return b.id.compareTo(a.id);
    });
    if (_statusFilter == 'all') return entries;
    return entries.where((e) => e.effectiveStatus == _statusFilter).toList();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'start':
        return TronColors.primary;
      case 'none':
        return TronColors.warning;
      default:
        return TronColors.info;
    }
  }

  Color _typeColor(String type) {
    switch (type.toLowerCase()) {
      case 'vote':
        return TronColors.primary;
      case 'race_answer':
        return TronColors.score;
      case 'feedback':
        return TronColors.purple;
      case 'classroom':
        return TronColors.sky;
      case 'danmu':
        return TronColors.warning;
      default:
        return TronColors.primaryAccent;
    }
  }

  Future<void> _openInteraction(TronInteractionItem item) async {
    final lower = item.type.toLowerCase();
    if (lower == 'vote') {
      await Get.to(
        () => CourseVotePage(
          api: widget.api,
          course: widget.course,
          interaction: item,
          userId: widget.userId,
        ),
      );
    } else if (lower == 'feedback') {
      await Get.to(
        () => CourseFeedbackPage(
          api: widget.api,
          course: widget.course,
          interaction: item,
        ),
      );
    } else {
      await Get.to(
        () => CourseInteractionDetailPage(
          api: widget.api,
          course: widget.course,
          interaction: item,
          userId: widget.userId,
        ),
      );
    }
    if (mounted) _load();
  }

  Future<void> _openClassroom(TronClassroomItem item) async {
    await Get.to(
      () => ExamDetailPage(
        api: widget.api,
        courseId: widget.course.id,
        exam: TronExam(
          id: item.id,
          title: item.title,
          startTime: item.startTime,
          endTime: item.endTime,
          score: item.score,
          submitted: item.submitted,
          status: item.status,
          type: 'classroom',
        ),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final allCount = _interactions.length + _classrooms.length;
    final ongoingCount =
        _interactions.where((e) => e.isOngoing).length +
        _classrooms.where((e) => e.isOngoing).length;
    final endedCount =
        _interactions.where((e) => e.isEnded).length +
        _classrooms.where((e) => e.isEnded).length;
    final entries = _mergedEntries();

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('互动')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _MiniFilterChip(
                      label: '全部 $allCount',
                      selected: _statusFilter == 'all',
                      onTap: () => setState(() => _statusFilter = 'all'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '进行中 $ongoingCount',
                      selected: _statusFilter == 'start',
                      onTap: () => setState(() => _statusFilter = 'start'),
                    ),
                    const SizedBox(width: 8),
                    _MiniFilterChip(
                      label: '已结束 $endedCount',
                      selected: _statusFilter == 'finish',
                      onTap: () => setState(() => _statusFilter = 'finish'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading && _interactions.isEmpty && _classrooms.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: entries.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 48),
                                TronEmptyView(
                                  message: '暂无匹配的互动记录',
                                  icon: Icons.co_present_outlined,
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: entries.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, idx) {
                                final entry = entries[idx];
                                return entry.interaction != null
                                    ? _buildInteractionCard(
                                        context,
                                        entry.interaction!,
                                      )
                                    : _buildClassroomCard(
                                        context,
                                        entry.classroom!,
                                      );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractionCard(
    BuildContext context,
    TronInteractionItem item,
  ) {
    final participated = item.hasParticipated(widget.userId);
    final statusCol = _statusColor(item.effectiveStatus);
    return TronCard(
      onTap: () => _openInteraction(item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TronTag(
                      label: item.typeLabel,
                      color: _typeColor(item.type),
                    ),
                    TronTag(label: item.statusLabel, color: statusCol),
                    if (participated)
                      const TronTag(
                        label: '已参与',
                        color: TronColors.success,
                      ),
                    if (item.score != null)
                      TronTag(
                        label: '${item.score!.toStringAsFixed(1)} 分',
                        color: TronColors.score,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.displayTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: TronTheme.titleColor(context),
                  ),
                ),
                if (item.createdAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    TronFormat.dateTime(item.createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: TronTheme.infoColor(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Icon(Icons.chevron_right, color: TronColors.placeholder),
          ),
        ],
      ),
    );
  }

  Widget _buildClassroomCard(BuildContext context, TronClassroomItem item) {
    final statusCol = item.submitted
        ? TronColors.success
        : _statusColor(item.effectiveStatus);
    return TronCard(
      onTap: () => _openClassroom(item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const TronTag(label: '随堂测试', color: TronColors.sky),
                    TronTag(label: item.statusLabel, color: statusCol),
                    if (item.score != null)
                      TronTag(
                        label: '${item.score!.toStringAsFixed(1)} 分',
                        color: TronColors.score,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: TronTheme.titleColor(context),
                  ),
                ),
                if (item.startTime != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    TronFormat.dateTime(item.startTime),
                    style: TextStyle(
                      fontSize: 12,
                      color: TronTheme.infoColor(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Icon(Icons.chevron_right, color: TronColors.placeholder),
          ),
        ],
      ),
    );
  }
}

// ==================== 9a. 原生投票页（module 24650 协议） ====================
class CourseVotePage extends StatefulWidget {
  const CourseVotePage({
    super.key,
    required this.api,
    required this.course,
    required this.interaction,
    this.userId = 0,
  });

  final TronFullApiService api;
  final TronCourse course;
  final TronInteractionItem interaction;
  final int userId;

  @override
  State<CourseVotePage> createState() => _CourseVotePageState();
}

class _CourseVotePageState extends State<CourseVotePage> {
  bool _loading = false;
  bool _submitting = false;
  TronVoteDetail? _vote;
  final Set<String> _selected = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await widget.api.getVoteInfo(widget.interaction.id);
      if (mounted) {
        setState(() {
          _vote = detail;
          if (detail != null &&
              (detail.hasVoted(widget.userId) || detail.isEnded)) {
            _selected.clear();
          }
        });
      }
    } catch (e) {
      toastFailure0('获取投票详情失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleOption(TronVoteDetail vote, TronVoteOption option) {
    setState(() {
      if (vote.isMultiSelect) {
        if (_selected.contains(option.label)) {
          _selected.remove(option.label);
        } else {
          _selected.add(option.label);
        }
      } else {
        _selected
          ..clear()
          ..add(option.label);
      }
    });
  }

  Future<void> _submit(TronVoteDetail vote) async {
    if (_selected.isEmpty) {
      toastFailure0('请至少选择一个选项');
      return;
    }
    setState(() => _submitting = true);
    try {
      final err = await widget.api.submitVote(vote.id, _selected.toList());
      if (err == null) {
        toastSuccess0('投票成功');
        await _load();
      } else {
        toastFailure0(err);
      }
    } catch (e) {
      toastFailure0('提交投票失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vote = _vote;
    final ended = vote?.isEnded ?? widget.interaction.isEnded;
    final voted =
        (vote?.hasVoted(widget.userId) ?? false) ||
        widget.interaction.hasParticipated(widget.userId);
    final canVote = vote != null && !ended && !voted;

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('课堂投票'),
          actions: [
            PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: (v) {
                if (v == 'refresh') {
                  _load();
                } else if (v == 'webview') {
                  TronLocalEnginePage.open(
                    route:
                        '/course/${widget.course.id}/vote/${widget.interaction.id}',
                    title: vote?.displayTitle ?? widget.interaction.displayTitle,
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
                    title: Text('刷新投票'),
                  ),
                ),
                PopupMenuItem(
                  value: 'webview',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.open_in_browser, size: 20),
                    title: Text('网页视图兜底'),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: _loading && vote == null
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : vote == null
            ? const TronEmptyView(
                message: '暂时无法获取投票详情',
                icon: Icons.how_to_vote_outlined,
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TronCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              TronTag(
                                label: vote.voteTypeLabel,
                                color: TronColors.primary,
                              ),
                              if (vote.isAnonymous)
                                const TronTag(
                                  label: '匿名投票',
                                  color: TronColors.warning,
                                ),
                              TronTag(
                                label: ended
                                    ? '已结束'
                                    : voted
                                    ? '已投票'
                                    : '进行中',
                                color: ended
                                    ? TronColors.info
                                    : voted
                                    ? TronColors.success
                                    : TronColors.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            vote.displayTitle,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: TronTheme.titleColor(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '已参与 ${vote.totalParticipants} 人'
                            '${vote.createdAt != null ? ' · ${TronFormat.dateTime(vote.createdAt)}' : ''}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: TronTheme.infoColor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final opt in vote.options) ...[
                      _buildOptionCard(context, vote, opt, canVote, voted),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
        bottomNavigationBar: canVote
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      onPressed: _submitting ? null : () => _submit(vote),
                      style: FilledButton.styleFrom(
                        backgroundColor: TronColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              '提交投票',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildOptionCard(
    BuildContext context,
    TronVoteDetail vote,
    TronVoteOption opt,
    bool canVote,
    bool voted,
  ) {
    final isPicked = canVote
        ? _selected.contains(opt.label)
        : (voted && opt.selectedBy(widget.userId));
    final total = vote.totalParticipants > 0 ? vote.totalParticipants : 1;
    final ratio = (opt.count / total).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();

    return TronCard(
      onTap: canVote ? () => _toggleOption(vote, opt) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: vote.isMultiSelect
                      ? BoxShape.rectangle
                      : BoxShape.circle,
                  borderRadius: vote.isMultiSelect
                      ? BorderRadius.circular(6)
                      : null,
                  color: isPicked
                      ? TronColors.primary
                      : TronColors.placeholder.withValues(alpha: 0.2),
                ),
                child: Text(
                  opt.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isPicked
                        ? Colors.white
                        : TronTheme.subtitleColor(context),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  opt.text.isNotEmpty ? opt.text : '选项 ${opt.label}',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: isPicked ? FontWeight.w600 : FontWeight.normal,
                    color: TronTheme.titleColor(context),
                  ),
                ),
              ),
              if (isPicked)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: TronColors.primary,
                ),
            ],
          ),
          if (!canVote) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: TronColors.placeholder.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isPicked ? TronColors.primary : TronColors.sky,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$percent%（${opt.count} 票）',
              style: TextStyle(
                fontSize: 12,
                color: TronTheme.infoColor(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ==================== 9b. 原生课堂反馈页 ====================
class CourseFeedbackPage extends StatefulWidget {
  const CourseFeedbackPage({
    super.key,
    required this.api,
    required this.course,
    required this.interaction,
  });

  final TronFullApiService api;
  final TronCourse course;
  final TronInteractionItem interaction;

  @override
  State<CourseFeedbackPage> createState() => _CourseFeedbackPageState();
}

class _CourseFeedbackPageState extends State<CourseFeedbackPage> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  bool _sending = false;
  List<Map<String, dynamic>> _feedbacks = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getFeedbackList(widget.interaction.id);
      if (mounted) setState(() => _feedbacks = list);
    } catch (e) {
      toastFailure0('加载反馈失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      toastFailure0('请输入反馈内容');
      return;
    }
    setState(() => _sending = true);
    try {
      final ok = await widget.api.submitFeedback(widget.interaction.id, text);
      if (ok) {
        _controller.clear();
        toastSuccess0('已提交反馈');
        await _load();
      } else {
        toastFailure0('提交失败，请稍后重试');
      }
    } catch (e) {
      toastFailure0('提交失败：$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ended = widget.interaction.isEnded;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('课堂反馈')),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TronTag(
                        label: widget.interaction.statusLabel,
                        color: ended ? TronColors.info : TronColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.interaction.displayTitle,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: TronTheme.titleColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading && _feedbacks.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : _feedbacks.isEmpty
                  ? const TronEmptyView(
                      message: '暂无反馈内容',
                      icon: Icons.feedback_outlined,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _feedbacks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final row = _feedbacks[idx];
                          final content =
                              (row['content'] ?? row['text'] ?? '')
                                  .toString()
                                  .trim();
                          final author =
                              (row['user_name'] ??
                                      (row['created_by'] is Map
                                          ? row['created_by']['name']
                                          : null) ??
                                      '同学')
                                  .toString();
                          final created = DateTime.tryParse(
                            (row['created_at'] ?? '').toString(),
                          )?.toLocal();
                          return TronCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      author,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: TronTheme.subtitleColor(context),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (created != null)
                                      Text(
                                        TronFormat.dateTime(created),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: TronTheme.infoColor(context),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  content.isNotEmpty ? content : '（空内容）',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
            if (!ended)
              SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: TronTheme.cardColor(context),
                    border: Border(
                      top: BorderSide(
                        color: TronColors.placeholder.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: '输入你的课堂反馈…',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _sending ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(_sending ? '发送中' : '发送'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ==================== 9c. 通用课堂互动详情页 ====================
class CourseInteractionDetailPage extends StatefulWidget {
  const CourseInteractionDetailPage({
    super.key,
    required this.api,
    required this.course,
    required this.interaction,
    this.userId = 0,
  });

  final TronFullApiService api;
  final TronCourse course;
  final TronInteractionItem interaction;
  final int userId;

  @override
  State<CourseInteractionDetailPage> createState() =>
      _CourseInteractionDetailPageState();
}

class _CourseInteractionDetailPageState
    extends State<CourseInteractionDetailPage> {
  bool _loading = false;
  Map<String, dynamic> _result = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.getInteractionResult(widget.interaction.id);
      if (mounted) setState(() => _result = res);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _engineRouteFor(TronInteractionItem item) {
    final cid = widget.course.id;
    final lower = item.type.toLowerCase();
    if (lower == 'danmu') {
      return item.isOngoing
          ? '/course/$cid/danmu'
          : '/course/$cid/danmu/${item.id}';
    }
    if (lower == 'race_answer') {
      return '/course/$cid/race-answer/${item.id}';
    }
    return '/course/$cid/interactions';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.interaction;
    final lower = item.type.toLowerCase();
    final needsRealtimeFallback =
        lower == 'group_rollcall' ||
        (lower == 'race_answer' && item.isOngoing) ||
        (lower == 'danmu' && item.isOngoing);
    final rawRecords = _result['student_interactions'] ?? _result['students'];
    final records = rawRecords is List
        ? rawRecords.whereType<Map>().toList()
        : const <Map>[];

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: Text(item.typeLabel)),
        body: RefreshIndicator(
          color: TronColors.primary,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TronCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        TronTag(
                          label: item.typeLabel,
                          color: TronColors.primary,
                        ),
                        TronTag(
                          label: item.statusLabel,
                          color: item.isOngoing
                              ? TronColors.primary
                              : item.isNotStart
                              ? TronColors.warning
                              : TronColors.info,
                        ),
                        if (item.hasParticipated(widget.userId))
                          const TronTag(
                            label: '已参与',
                            color: TronColors.success,
                          ),
                        if (item.score != null)
                          TronTag(
                            label: '${item.score!.toStringAsFixed(1)} 分',
                            color: TronColors.score,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.displayTitle,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: TronTheme.titleColor(context),
                      ),
                    ),
                    if (item.createdAt != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '开始时间：${TronFormat.dateTime(item.createdAt)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: TronTheme.infoColor(context),
                        ),
                      ),
                    ],
                    if (item.endTime != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '结束时间：${TronFormat.dateTime(item.endTime)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: TronTheme.infoColor(context),
                        ),
                      ),
                    ],
                    if (_loading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(color: TronColors.primary),
                    ],
                  ],
                ),
              ),
              if (needsRealtimeFallback) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: () => TronLocalEnginePage.open(
                      route: _engineRouteFor(item),
                      title: item.displayTitle,
                    ),
                    icon: const Icon(Icons.bolt_rounded),
                    label: Text(
                      lower == 'race_answer'
                          ? '进入实时抢答'
                          : lower == 'danmu'
                          ? '进入实时弹幕'
                          : '打开分组签到',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: TronColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TronCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TronSectionHeader(title: '参与记录（${records.length}）'),
                    const SizedBox(height: 8),
                    if (records.isEmpty)
                      Text(
                        '暂无参与明细',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: TronTheme.infoColor(context),
                        ),
                      )
                    else
                      ...records.map((row) {
                        final name =
                            (row['name'] ??
                                    row['student_name'] ??
                                    (row['student_id'] != null
                                        ? '学生 #${row['student_id']}'
                                        : '学生'))
                                .toString();
                        final score = row['score'];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 18,
                                color: TronColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                              ),
                              if (score != null)
                                TronTag(
                                  label: '$score 分',
                                  color: TronColors.score,
                                ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== 10. 点名记录（出勤统计 + 历史记录 + Plus 一键签到） ====================
class CourseRollcallHistoryPage extends StatefulWidget {
  const CourseRollcallHistoryPage({
    super.key,
    required this.api,
    required this.course,
    required this.userId,
  });

  final TronFullApiService api;
  final TronCourse course;
  final int userId;

  @override
  State<CourseRollcallHistoryPage> createState() =>
      _CourseRollcallHistoryPageState();
}

class _CourseRollcallHistoryPageState extends State<CourseRollcallHistoryPage> {
  bool _loading = false;
  List<TronCourseRollcallRecord> _records = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      var uid = widget.userId;
      if (uid <= 0) {
        try {
          final p = await widget.api.getProfile();
          uid = p.id;
        } catch (_) {}
      }
      final list = await widget.api.getCourseRollcallHistory(
        widget.course.id,
        uid,
      );
      if (mounted) setState(() => _records = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _statusColor(TronCourseRollcallRecord r) {
    switch (r.normalizedStatus) {
      case 'on_call':
      case 'on_call_fine':
      case 'present':
        return TronColors.success;
      case 'late':
      case 'leave_early':
        return TronColors.warning;
      case 'absent':
        return TronColors.danger;
      case 'leave':
      case 'sick_leave':
      case 'personal_leave':
        return TronColors.sky;
      default:
        return TronColors.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _records.length;
    final present = _records.where((r) => r.isPresent).length;
    final late = _records.where((r) => r.normalizedStatus == 'late').length;
    final early =
        _records.where((r) => r.normalizedStatus == 'leave_early').length;
    final absent = _records.where((r) => r.normalizedStatus == 'absent').length;
    final leave = _records
        .where((r) => r.normalizedStatus.contains('leave') && r.normalizedStatus != 'leave_early')
        .length;
    final rate = total == 0 ? null : (present * 100.0 / total);

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('点名记录')),
        body: RefreshIndicator(
          color: TronColors.primary,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (FullModeConfig.isRollcallBridged) ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.apple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => FullModeConfig.openPlusRollcall(),
                        icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                        label: const Text('立即签到 (雷达/数字)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () =>
                            FullModeConfig.openPlusRollcall(qr: true),
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 18,
                        ),
                        label: const Text('扫码签到'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              TronCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: TronSectionHeader(title: '出勤统计'),
                        ),
                        if (rate != null)
                          TronTag(
                            label: '出勤率 ${rate.toStringAsFixed(0)}%',
                            color: rate >= 80
                                ? TronColors.success
                                : TronColors.warning,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TronTag(label: '出勤 $present', color: TronColors.success),
                        TronTag(label: '迟到 $late', color: TronColors.warning),
                        TronTag(label: '早退 $early', color: TronColors.orangeTag),
                        TronTag(label: '旷课 $absent', color: TronColors.danger),
                        TronTag(label: '请假 $leave', color: TronColors.sky),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const TronSectionHeader(title: '点名明细'),
              const SizedBox(height: 10),
              if (_loading && _records.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(color: TronColors.primary),
                  ),
                )
              else if (_records.isEmpty)
                const TronCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        '目前尚未有本课程的点名记录',
                        style: TextStyle(fontSize: 13, color: TronColors.info),
                      ),
                    ),
                  ),
                )
              else
                ..._records.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TronCard(
                      child: Row(
                        children: [
                          TronTag(
                            label: r.statusLabel,
                            color: _statusColor(r),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    r.typeLabel,
                                    if (r.createdAt != null)
                                      TronFormat.dateTime(r.createdAt),
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: TronTheme.infoColor(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (r.score != null)
                            TronTag(
                              label: '${r.score!.toStringAsFixed(1)} 分',
                              color: TronColors.score,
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
    );
  }
}

// ==================== 11. 问卷 ====================
class CourseQuestionnairesPage extends StatefulWidget {
  const CourseQuestionnairesPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseQuestionnairesPage> createState() =>
      _CourseQuestionnairesPageState();
}

class _CourseQuestionnairesPageState extends State<CourseQuestionnairesPage> {
  bool _loading = false;
  List<TronActivity> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getQuestionnaires(widget.course.id);
      if (mounted) setState(() => _items = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDetail(TronActivity q) async {
    Map<String, dynamic> detail = const {};
    try {
      detail = await widget.api.getQuestionnaireDetail(q.id);
    } catch (_) {}
    if (!mounted) return;
    final desc = (detail['description'] ?? q.description).toString();
    final subjects = detail['subjects'];
    final subjectCount = subjects is List ? subjects.length : 0;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: TronTheme.cardColor(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                q.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: TronTheme.titleColor(ctx),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TronTag(
                    label: q.submitted ? '已填写' : '待填写',
                    color: q.submitted
                        ? TronColors.success
                        : TronColors.purple,
                  ),
                  if (subjectCount > 0)
                    TronTag(label: '$subjectCount 道题目', color: TronColors.info),
                ],
              ),
              if (q.endTime != null) ...[
                const SizedBox(height: 8),
                Text(
                  '截止：${TronFormat.dateTime(q.endTime)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: TronFormat.deadlineColor(q.endTime),
                  ),
                ),
              ],
              if (desc.isNotEmpty) ...[
                const Divider(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: SingleChildScrollView(
                    child: TronHtmlText(html: desc),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        TronLocalEnginePage.open(
                          route:
                              '/course/${widget.course.id}/questionnaire/${q.id}/info',
                          title: q.title,
                        );
                      },
                      child: const Text('网页视图作答'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TronColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('知道了'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('问卷')),
        body: _loading && _items.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : _items.isEmpty
            ? const TronEmptyView(
                message: '暂无问卷调查',
                icon: Icons.poll_outlined,
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final q = _items[idx];
                    return TronCard(
                      onTap: () => _openDetail(q),
                      child: Row(
                        children: [
                          TronTag(
                            label: q.submitted ? '已填写' : '问卷',
                            color: q.submitted
                                ? TronColors.success
                                : TronColors.purple,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  q.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                if (q.endTime != null)
                                  Text(
                                    TronFormat.relativeDeadline(q.endTime),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TronFormat.deadlineColor(
                                        q.endTime,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: TronColors.placeholder,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

// ==================== 12. 直播 / 直录播 ====================
class CourseLivePage extends StatefulWidget {
  const CourseLivePage({
    super.key,
    required this.api,
    required this.course,
    this.title = '直播',
  });

  final TronFullApiService api;
  final TronCourse course;
  final String title;

  @override
  State<CourseLivePage> createState() => _CourseLivePageState();
}

class _CourseLivePageState extends State<CourseLivePage> {
  bool _loading = false;
  List<TronLiveActivity> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getLiveActivities(widget.course.id);
      if (mounted) setState(() => _items = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showLiveDialog(TronLiveActivity live) async {
    await Get.dialog<void>(
      AlertDialog(
        title: Text(live.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (live.status.isNotEmpty) Text('状态：${live.status}'),
            if (live.startTime != null)
              Text('开始：${TronFormat.dateTime(live.startTime)}'),
            if (live.endTime != null)
              Text('结束：${TronFormat.dateTime(live.endTime)}'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('关闭')),
          if (live.url.startsWith('http'))
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TronColors.primary,
              ),
              onPressed: () async {
                Get.back();
                final uri = Uri.tryParse(live.url);
                if (uri != null && await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: const Text('进入直播'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: _loading && _items.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : _items.isEmpty
            ? TronEmptyView(
                message: '暂无${widget.title}活动',
                icon: Icons.live_tv_outlined,
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final live = _items[idx];
                    return TronCard(
                      onTap: () => _showLiveDialog(live),
                      child: Row(
                        children: [
                          TronTag(
                            label: widget.title,
                            color: TronColors.danger,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  live.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                if (live.startTime != null)
                                  Text(
                                    TronFormat.dateTime(live.startTime),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: TronColors.placeholder,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

// ==================== 13. 练习本 ====================
class CourseCorrectionBooksPage extends StatefulWidget {
  const CourseCorrectionBooksPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseCorrectionBooksPage> createState() =>
      _CourseCorrectionBooksPageState();
}

class _CourseCorrectionBooksPageState extends State<CourseCorrectionBooksPage> {
  bool _loading = false;
  List<TronCorrectionItem> _items = const [];
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getCourseCorrectionBooks(widget.course.id);
      if (mounted) setState(() => _items = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kw = _keyword.trim().toLowerCase();
    final filtered = kw.isEmpty
        ? _items
        : _items.where((i) {
            return i.title.toLowerCase().contains(kw) ||
                i.content.toLowerCase().contains(kw);
          }).toList();

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('练习本')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: TextField(
                onChanged: (v) => setState(() => _keyword = v),
                decoration: InputDecoration(
                  hintText: '搜索错题或练习内容',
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
            ),
            Expanded(
              child: _loading && _items.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : filtered.isEmpty
                  ? const TronEmptyView(
                      message: '暂无练习本 / 错题记录',
                      icon: Icons.edit_note_rounded,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final item = filtered[idx];
                          return TronCard(
                            padding: EdgeInsets.zero,
                            child: ExpansionTile(
                              title: Row(
                                children: [
                                  if (item.subjectType.isNotEmpty) ...[
                                    TronTag(
                                      label: item.subjectType,
                                      color: TronColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: TronTheme.titleColor(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              childrenPadding: const EdgeInsets.fromLTRB(
                                16,
                                0,
                                16,
                                14,
                              ),
                              expandedCrossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                if (item.content.isNotEmpty) ...[
                                  TronHtmlText(html: item.content),
                                  const SizedBox(height: 8),
                                ],
                                if (item.answer.isNotEmpty)
                                  Text(
                                    '参考答案：${TronFormat.stripHtml(item.answer)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: TronColors.success,
                                    ),
                                  ),
                                if (item.analysis.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '解析：${TronFormat.stripHtml(item.analysis)}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: TronTheme.subtitleColor(context),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 14. 课堂报告 ====================
class CourseInclassReportsPage extends StatefulWidget {
  const CourseInclassReportsPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CourseInclassReportsPage> createState() =>
      _CourseInclassReportsPageState();
}

class _CourseInclassReportsPageState extends State<CourseInclassReportsPage> {
  bool _loading = false;
  List<TronInclassReportItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getInclassReports(widget.course.id);
      if (mounted) setState(() => _items = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openReport(TronInclassReportItem r) async {
    Map<String, dynamic> overview = const {};
    try {
      overview = await widget.api.getInclassReportOverview(r.id);
    } catch (_) {}
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: TronTheme.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: TronTheme.titleColor(ctx),
                ),
              ),
              if (r.createdAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  TronFormat.dateTime(r.createdAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: TronTheme.infoColor(ctx),
                  ),
                ),
              ],
              const Divider(height: 20),
              if (r.summary.isNotEmpty)
                Text(
                  TronFormat.stripHtml(r.summary),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: TronTheme.subtitleColor(ctx),
                  ),
                )
              else if (overview.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: overview.entries
                      .where((e) => e.value is num || e.value is String)
                      .take(8)
                      .map(
                        (e) => TronTag(
                          label: '${e.key}: ${e.value}',
                          color: TronColors.primary,
                        ),
                      )
                      .toList(),
                )
              else
                Text(
                  '暂无更多报告明细数据。',
                  style: TextStyle(
                    fontSize: 13,
                    color: TronTheme.infoColor(ctx),
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: TronColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('关闭'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('课堂报告')),
        body: _loading && _items.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : _items.isEmpty
            ? const TronEmptyView(
                message: '暂无课堂报告',
                icon: Icons.summarize_outlined,
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final r = _items[idx];
                    return TronCard(
                      onTap: () => _openReport(r),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: TronColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.summarize_rounded,
                              color: TronColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: TronTheme.titleColor(context),
                                  ),
                                ),
                                if (r.createdAt != null)
                                  Text(
                                    TronFormat.dateTime(r.createdAt),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (r.attendanceRate != null)
                            TronTag(
                              label:
                                  '出勤 ${(r.attendanceRate! <= 1 ? r.attendanceRate! * 100 : r.attendanceRate!).toStringAsFixed(0)}%',
                              color: TronColors.success,
                            ),
                          const Icon(
                            Icons.chevron_right,
                            color: TronColors.placeholder,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

// ==================== 15. 分组学习 ====================
class CourseGroupsPage extends StatelessWidget {
  const CourseGroupsPage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('分组学习')),
        body: CourseGroupsTab(api: api, courseId: course.id),
      ),
    );
  }
}

// ==================== 16. 成绩 ====================
class CourseScorePage extends StatelessWidget {
  const CourseScorePage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('成绩')),
        body: CourseScoreTab(api: api, courseId: course.id),
      ),
    );
  }
}

// ==================== 17. 学习分析（真实完成率 + 出勤 + 分类进度条） ====================
class CourseAnalyticsPage extends StatefulWidget {
  const CourseAnalyticsPage({
    super.key,
    required this.api,
    required this.course,
    this.userId = 0,
  });

  final TronFullApiService api;
  final TronCourse course;
  final int userId;

  @override
  State<CourseAnalyticsPage> createState() => _CourseAnalyticsPageState();
}

class _CourseAnalyticsPageState extends State<CourseAnalyticsPage> {
  bool _loading = false;
  TronCourseScoreSummary? _summary;
  List<TronActivity> _activities = const [];
  Map<int, TronActivityRead> _reads = const {};
  List<TronCourseRollcallRecord> _rollcalls = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.api
            .getCourseScoreSummary(widget.course.id)
            .catchError((_) => const TronCourseScoreSummary()),
        widget.api
            .getCourseActivities(widget.course.id)
            .catchError((_) => <TronActivity>[]),
        widget.api
            .getActivityReadsForUser(widget.course.id)
            .catchError((_) => <int, TronActivityRead>{}),
        widget.api
            .getCourseRollcallHistory(widget.course.id, widget.userId)
            .catchError((_) => <TronCourseRollcallRecord>[]),
      ]);
      if (mounted) {
        setState(() {
          _summary = results[0] as TronCourseScoreSummary;
          _activities = results[1] as List<TronActivity>;
          _reads = results[2] as Map<int, TronActivityRead>;
          _rollcalls = results[3] as List<TronCourseRollcallRecord>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    final totalActs = _activities.length;
    final doneActs = _activities
        .where((a) => (_reads[a.id]?.isFull ?? false) || a.submitted || a.isRead)
        .length;
    final rawRate = s?.completenessRate ?? (totalActs == 0 ? 0 : doneActs / totalActs);
    final progress = (rawRate > 1 ? rawRate / 100 : rawRate).clamp(0.0, 1.0);

    final rcTotal = _rollcalls.length;
    final rcPresent = _rollcalls.where((r) => r.isPresent).length;
    final rcRate = rcTotal == 0 ? null : rcPresent * 100.0 / rcTotal;

    final byTypeTotal = <String, int>{};
    final byTypeDone = <String, int>{};
    for (final a in _activities) {
      final label = a.typeLabel;
      byTypeTotal[label] = (byTypeTotal[label] ?? 0) + 1;
      if ((_reads[a.id]?.isFull ?? false) || a.submitted || a.isRead) {
        byTypeDone[label] = (byTypeDone[label] ?? 0) + 1;
      }
    }

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('学习分析')),
        body: _loading && s == null
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TronCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TronSectionHeader(title: '课程学习总览'),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 10,
                                    backgroundColor: TronColors.border,
                                    color: TronColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${(progress * 100).toStringAsFixed(0)}%',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: TronColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '已完成 $doneActs / $totalActs 项学习活动',
                            style: TextStyle(
                              fontSize: 12,
                              color: TronTheme.infoColor(context),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _StatBox(
                                  label: '总评成绩',
                                  value: s?.totalScore != null
                                      ? s!.totalScore!.toStringAsFixed(1)
                                      : '暂未公布',
                                  color: TronColors.score,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatBox(
                                  label: '出勤率',
                                  value: rcRate != null
                                      ? '${rcRate.toStringAsFixed(0)}% ($rcPresent/$rcTotal)'
                                      : '暂无点名',
                                  color: TronColors.success,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TronCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TronSectionHeader(title: '各类型完成进度'),
                          const SizedBox(height: 12),
                          if (byTypeTotal.isEmpty)
                            Text(
                              '暂无学习活动统计',
                              style: TextStyle(
                                fontSize: 13,
                                color: TronTheme.infoColor(context),
                              ),
                            )
                          else
                            ...byTypeTotal.entries.map((e) {
                              final d = byTypeDone[e.key] ?? 0;
                              final t = e.value;
                              final ratio = t == 0 ? 0.0 : d / t;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          e.key,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: TronTheme.titleColor(
                                              context,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          '$d / $t',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: TronTheme.infoColor(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 7,
                                        backgroundColor: TronColors.border,
                                        color: ratio >= 1
                                            ? TronColors.success
                                            : TronColors.sky,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    if (s != null && s.percentages.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      TronCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TronSectionHeader(title: '成绩构成权重'),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: s.percentages.entries
                                  .where((e) => e.value > 0)
                                  .map(
                                    (e) => TronTag(
                                      label:
                                          '${e.key} ${e.value.toStringAsFixed(0)}%',
                                      color: TronColors.purple,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: TronTheme.infoColor(context)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== 18. 课堂表现 ====================
class CoursePerformancePage extends StatefulWidget {
  const CoursePerformancePage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CoursePerformancePage> createState() => _CoursePerformancePageState();
}

class _CoursePerformancePageState extends State<CoursePerformancePage> {
  bool _loading = false;
  TronPerformanceSummary? _summary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final s = await widget.api.getPerformanceScore(widget.course.id);
      if (mounted) setState(() => _summary = s);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('课堂表现')),
        body: _loading && s == null
            ? const Center(
                child: CircularProgressIndicator(color: TronColors.primary),
              )
            : RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFA700), Color(0xFFF46E52)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '课堂表现总分',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s?.totalScore != null
                                ? s!.totalScore!.toStringAsFixed(1)
                                : '暂未公布',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const TronSectionHeader(title: '表现记录'),
                    const SizedBox(height: 10),
                    if (s == null || s.items.isEmpty)
                      const TronCard(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              '暂无课堂表现明细记录',
                              style: TextStyle(
                                fontSize: 13,
                                color: TronColors.info,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      ...s.items.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TronCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: TronTheme.titleColor(context),
                                        ),
                                      ),
                                      if (r.comment.isNotEmpty)
                                        Text(
                                          r.comment,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: TronTheme.subtitleColor(
                                              context,
                                            ),
                                          ),
                                        ),
                                      if (r.createdAt != null)
                                        Text(
                                          TronFormat.dateTime(r.createdAt),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: TronTheme.infoColor(context),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (r.score != null)
                                  TronTag(
                                    label: r.score!.toStringAsFixed(1),
                                    color: TronColors.score,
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
    );
  }
}
