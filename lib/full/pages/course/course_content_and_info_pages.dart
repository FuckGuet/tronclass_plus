part of '../course_subpages.dart';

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

