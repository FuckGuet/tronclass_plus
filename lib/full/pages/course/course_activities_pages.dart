part of '../course_subpages.dart';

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

