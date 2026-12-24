part of '../course_subpages.dart';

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
