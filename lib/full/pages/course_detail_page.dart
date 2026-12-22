import 'package:flutter/material.dart';
import 'package:get/get.dart';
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

class CourseDetailPage extends StatefulWidget {
  const CourseDetailPage({super.key, required this.course});

  final TronCourse course;

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage>
    with SingleTickerProviderStateMixin {
  final _api = TronFullApiService();
  late final TabController _tabController;

  TronCourse? _detail;
  int _userId = 0;

  bool _loadingContent = false;
  List<TronModule> _modules = const [];
  List<TronActivity> _activities = const [];

  bool _loadingBulletins = false;
  List<TronBulletin> _bulletins = const [];

  bool _loadingHomework = false;
  List<TronActivity> _homeworks = const [];

  bool _loadingExams = false;
  List<TronExam> _exams = const [];

  bool _loadingForum = false;
  List<TronTopicCategory> _categories = const [];

  bool _loadingMore = false;
  List<TronActivity> _questionnaires = const [];
  List<TronLiveActivity> _lives = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 8, vsync: this);
    _detail = widget.course;
    _loadInitial();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    try {
      final p = await _api.getProfile();
      if (mounted) setState(() => _userId = p.id);
    } catch (_) {}

    try {
      final d = await _api.getCourseDetail(widget.course.id);
      if (mounted) setState(() => _detail = d);
    } catch (_) {}

    await Future.wait([
      _loadContent(),
      _loadBulletins(),
      _loadHomeworks(),
      _loadExams(),
      _loadForum(),
      _loadMore(),
    ]);
  }

  Future<void> _loadContent() async {
    setState(() => _loadingContent = true);
    try {
      final results = await Future.wait([
        _api.getCourseModules(widget.course.id),
        _api.getCourseActivities(widget.course.id),
      ]);
      if (mounted) {
        setState(() {
          _modules = results[0] as List<TronModule>;
          _activities = results[1] as List<TronActivity>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingContent = false);
    }
  }

  Future<void> _loadBulletins() async {
    setState(() => _loadingBulletins = true);
    try {
      final list = await _api.getCourseBulletins(widget.course.id);
      if (mounted) setState(() => _bulletins = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingBulletins = false);
    }
  }

  Future<void> _loadHomeworks() async {
    setState(() => _loadingHomework = true);
    try {
      final list = await _api.getHomeworkList(widget.course.id);
      if (mounted) setState(() => _homeworks = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingHomework = false);
    }
  }

  Future<void> _loadExams() async {
    setState(() => _loadingExams = true);
    try {
      final list = await _api.getExamList(widget.course.id);
      if (mounted) setState(() => _exams = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingExams = false);
    }
  }

  Future<void> _loadForum() async {
    setState(() => _loadingForum = true);
    try {
      final list = await _api.getTopicCategories(widget.course.id);
      if (mounted) setState(() => _categories = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingForum = false);
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final results = await Future.wait([
        _api.getQuestionnaires(widget.course.id),
        _api.getLiveActivities(widget.course.id),
      ]);
      if (mounted) {
        setState(() {
          _questionnaires = results[0] as List<TronActivity>;
          _lives = results[1] as List<TronLiveActivity>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _detail ?? widget.course;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            if (FullModeConfig.isRollcallBridged)
              TextButton.icon(
                onPressed: () => FullModeConfig.openPlusRollcall(),
                icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                label: const Text('去签到'),
                style: TextButton.styleFrom(foregroundColor: TronColors.apple),
              ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            labelColor: TronColors.primary,
            unselectedLabelColor: TronTheme.infoColor(context),
            indicatorColor: TronColors.primary,
            tabs: const [
              Tab(text: '章节'),
              Tab(text: '公告'),
              Tab(text: '作业'),
              Tab(text: '测验'),
              Tab(text: '讨论'),
              Tab(text: '成绩'),
              Tab(text: '分组'),
              Tab(text: '更多'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildContentTab(),
            _buildBulletinsTab(),
            _buildHomeworksTab(),
            _buildExamsTab(),
            _buildForumTab(),
            CourseScoreTab(api: _api, courseId: widget.course.id),
            CourseGroupsTab(api: _api, courseId: widget.course.id),
            _buildMoreTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildContentTab() {
    if (_loadingContent && _activities.isEmpty && _modules.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    if (_activities.isEmpty && _modules.isEmpty) {
      return TronEmptyView(
        message: '暂无章节课件',
        icon: Icons.folder_open_outlined,
        actionLabel: '在内置畅课引擎中查看',
        onAction: () => TronLocalEnginePage.open(
          route: '/course/${widget.course.id}/content',
          title: widget.course.name,
        ),
      );
    }

    final byModule = <int, List<TronActivity>>{};
    final ungrouped = <TronActivity>[];
    for (final a in _activities) {
      if (a.moduleId != null && _modules.any((m) => m.id == a.moduleId)) {
        byModule.putIfAbsent(a.moduleId!, () => []).add(a);
      } else {
        ungrouped.add(a);
      }
    }

    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _loadContent,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ..._modules.map((m) {
            final items = byModule[m.id] ?? const [];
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
                  children: items.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.all(14),
                            child: Text(
                              '本章节暂无学习活动',
                              style: TextStyle(
                                fontSize: 12,
                                color: TronColors.info,
                              ),
                            ),
                          ),
                        ]
                      : items.map((a) => _activityTile(a)).toList(),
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
                    child: TronSectionHeader(title: '课程活动'),
                  ),
                  ...ungrouped.map((a) => _activityTile(a)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _activityTile(TronActivity a) {
    final color = switch (a.type.toLowerCase()) {
      'homework' => TronColors.warning,
      'exam' => TronColors.danger,
      'online_video' => TronColors.sky,
      'forum' => TronColors.purple,
      'material' => TronColors.primary,
      _ => TronColors.info,
    };
    return ListTile(
      leading: TronTag(label: a.typeLabel, color: color),
      title: Text(
        a.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 14, color: TronTheme.titleColor(context)),
      ),
      subtitle: a.endTime != null
          ? Text(
              TronFormat.relativeDeadline(a.endTime),
              style: TextStyle(
                fontSize: 11,
                color: TronFormat.deadlineColor(a.endTime),
              ),
            )
          : null,
      trailing: const Icon(Icons.chevron_right, color: TronColors.placeholder),
      onTap: () => _openActivity(a),
    );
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
        () => HomeworkDetailPage(api: _api, activity: a, userId: _userId),
      );
      return;
    }
    if (lower == 'exam' || lower == 'classroom') {
      Get.to(
        () => ExamDetailPage(
          api: _api,
          courseId: widget.course.id,
          exam: TronExam(id: a.id, title: a.title, endTime: a.endTime),
        ),
      );
      return;
    }
    Get.to(() => ActivityDetailPage(api: _api, activity: a));
  }

  Widget _buildBulletinsTab() {
    if (_loadingBulletins && _bulletins.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    if (_bulletins.isEmpty) {
      return const TronEmptyView(
        message: '暂无课程公告',
        icon: Icons.campaign_outlined,
      );
    }
    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _loadBulletins,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _bulletins.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final b = _bulletins[index];
          return TronCard(
            onTap: () {
              _api.markCourseBulletinRead(b.id);
              Get.to(() => BulletinDetailPage(bulletin: b, api: _api));
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: TronTheme.titleColor(context),
                  ),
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
                  TronFormat.dateTime(b.createdAt),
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
    );
  }

  Widget _buildHomeworksTab() {
    if (_loadingHomework && _homeworks.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    if (_homeworks.isEmpty) {
      return const TronEmptyView(
        message: '暂无课程作业',
        icon: Icons.assignment_outlined,
      );
    }
    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _loadHomeworks,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _homeworks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final h = _homeworks[index];
          return TronCard(
            onTap: () => Get.to(
              () => HomeworkDetailPage(
                api: _api,
                activity: h,
                userId: _userId,
              ),
            )?.then((_) => _loadHomeworks()),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TronTag(
                      label: h.submitted ? '已提交' : '待提交',
                      color: h.submitted
                          ? TronColors.success
                          : TronColors.warning,
                    ),
                    const SizedBox(width: 8),
                    if (h.score != null)
                      TronTag(
                        label: '${h.score!.toStringAsFixed(1)} 分',
                        color: TronColors.score,
                      ),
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
    );
  }

  Widget _buildExamsTab() {
    if (_loadingExams && _exams.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    if (_exams.isEmpty) {
      return const TronEmptyView(
        message: '暂无测验或考试',
        icon: Icons.quiz_outlined,
      );
    }
    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _loadExams,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _exams.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final e = _exams[index];
          return TronCard(
            onTap: () => Get.to(
              () => ExamDetailPage(
                api: _api,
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
                          : (e.isClosed ? TronColors.info : TronColors.danger),
                    ),
                    const SizedBox(width: 8),
                    if (e.score != null)
                      TronTag(
                        label: '${e.score!.toStringAsFixed(1)} 分',
                        color: TronColors.score,
                      ),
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
                if (e.endTime != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    TronFormat.relativeDeadline(e.endTime),
                    style: TextStyle(
                      fontSize: 12,
                      color: TronFormat.deadlineColor(e.endTime),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildForumTab() {
    if (_loadingForum && _categories.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    if (_categories.isEmpty) {
      return const TronEmptyView(
        message: '暂无讨论版块',
        icon: Icons.forum_outlined,
      );
    }
    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _loadForum,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          return TronCard(
            onTap: () => Get.to(
              () => ForumTopicListPage(api: _api, category: cat),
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
                const Icon(Icons.chevron_right, color: TronColors.placeholder),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMoreTab() {
    if (_loadingMore && _questionnaires.isEmpty && _lives.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TronCard(
          onTap: () => TronLocalEnginePage.open(
            route: '/course/${widget.course.id}/content',
            title: '${widget.course.name}（内置引擎）',
          ),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.widgets_outlined, color: TronColors.primary),
            title: Text('在内置畅课引擎中打开本课程'),
            subtitle: Text('使用已授权内置原版 JS 引擎渲染，支持 PDF/公式/互动课件'),
            trailing: Icon(Icons.chevron_right),
          ),
        ),
        const SizedBox(height: 16),
        const TronSectionHeader(title: '问卷调查'),
        const SizedBox(height: 8),
        if (_questionnaires.isEmpty)
          const TronCard(
            child: Text(
              '暂无问卷',
              style: TextStyle(color: TronColors.info, fontSize: 13),
            ),
          )
        else
          ..._questionnaires.map(
            (q) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TronCard(
                onTap: () => TronLocalEnginePage.open(
                  route: '/course/${widget.course.id}/questionnaire/${q.id}/info',
                  title: q.title,
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const TronTag(label: '问卷', color: TronColors.purple),
                  title: Text(q.title),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        const TronSectionHeader(title: '直播与在线课堂'),
        const SizedBox(height: 8),
        if (_lives.isEmpty)
          const TronCard(
            child: Text(
              '暂无直播活动',
              style: TextStyle(color: TronColors.info, fontSize: 13),
            ),
          )
        else
          ..._lives.map(
            (live) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TronCard(
                onTap: () => TronLocalEnginePage.open(
                  route: '/course/${widget.course.id}/live/${live.id}/info',
                  title: live.title,
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const TronTag(label: '直播', color: TronColors.primary),
                  title: Text(live.title),
                  subtitle: live.startTime != null
                      ? Text(TronFormat.dateTime(live.startTime))
                      : null,
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
