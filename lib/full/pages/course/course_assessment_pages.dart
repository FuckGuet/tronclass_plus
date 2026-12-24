part of '../course_subpages.dart';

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

