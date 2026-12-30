part of '../course_subpages.dart';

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
  final TextEditingController _danmuCtrl = TextEditingController();
  bool _loading = false;
  bool _submittingRace = false;
  bool _sendingDanmu = false;
  String _danmuServer = '';
  String _danmuToken = '';
  String _danmuError = '';
  List<Map<String, dynamic>> _danmus = const [];
  Map<String, dynamic> _result = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _danmuCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final lower = widget.interaction.type.toLowerCase();
    try {
      final res = await widget.api.getInteractionResult(widget.interaction.id);
      if (mounted) setState(() => _result = res);
      if (lower == 'danmu') {
        await _loadDanmu();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadDanmu() async {
    try {
      final config = await widget.api.getDanmuConfig(widget.course.id);
      final server = (config?['server'] ?? config?['url'] ?? '')
          .toString()
          .trim();
      final token = (config?['token'] ?? '').toString().trim();
      if (server.isEmpty) {
        if (mounted) {
          setState(() {
            _danmuServer = '';
            _danmuToken = '';
            _danmuError = '暂未获取到弹幕服务配置，可通过右上角「原版网页打开」参与';
          });
        }
        return;
      }
      final list = await widget.api.getDanmuList(
        server: server,
        token: token,
        interactionId: widget.interaction.id,
      );
      if (mounted) {
        setState(() {
          _danmuServer = server;
          _danmuToken = token;
          _danmuError = '';
          _danmus = list;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _danmuError = '加载弹幕失败，请下拉重试或使用右上角原版网页打开');
      }
    }
  }

  Future<void> _submitRaceAnswer() async {
    if (_submittingRace) return;
    setState(() => _submittingRace = true);
    try {
      var uid = widget.userId;
      if (uid <= 0) {
        final profile = await widget.api.getProfile();
        uid = profile.id;
      }
      if (uid <= 0) {
        toastFailure0('未获取到当前用户信息，请重新登录后重试');
        return;
      }
      final res = await widget.api.submitRaceAnswer(
        widget.interaction.id,
        uid,
      );
      if (res.ok) {
        toastSuccess0(res.message);
        await _load();
      } else {
        toastFailure0(res.message);
      }
    } catch (e) {
      toastFailure0('抢答失败：$e');
    } finally {
      if (mounted) setState(() => _submittingRace = false);
    }
  }

  Future<void> _sendDanmu() async {
    final text = _danmuCtrl.text.trim();
    if (text.isEmpty) {
      toastFailure0('请输入弹幕内容');
      return;
    }
    if (_danmuServer.isEmpty) {
      toastFailure0('弹幕服务尚未就绪');
      return;
    }
    setState(() => _sendingDanmu = true);
    try {
      final ok = await widget.api.sendDanmu(
        server: _danmuServer,
        token: _danmuToken,
        interactionId: widget.interaction.id,
        content: text,
      );
      if (ok) {
        _danmuCtrl.clear();
        toastSuccess0('弹幕已发送');
        await _loadDanmu();
      } else {
        toastFailure0('发送弹幕失败，请稍后重试');
      }
    } catch (e) {
      toastFailure0('发送弹幕失败：$e');
    } finally {
      if (mounted) setState(() => _sendingDanmu = false);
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
    final isRaceOngoing = lower == 'race_answer' && item.isOngoing;
    final isDanmu = lower == 'danmu';
    final isDanmuOngoing = isDanmu && item.isOngoing;
    final isGroupRollcall = lower == 'group_rollcall';
    final rawRecords = _result['student_interactions'] ?? _result['students'];
    final records = rawRecords is List
        ? rawRecords.whereType<Map>().toList()
        : const <Map>[];

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(item.typeLabel),
          actions: [
            PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: (value) {
                if (value == 'webview') {
                  TronLocalEnginePage.open(
                    route: _engineRouteFor(item),
                    title: item.displayTitle,
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'webview',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.open_in_browser, size: 20),
                    title: Text('原版网页打开'),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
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
                              fontSize: TronFontSize.heading,
                              fontWeight: FontWeight.w600,
                              color: TronTheme.titleColor(context),
                            ),
                          ),
                          if (item.createdAt != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              '开始时间：${TronFormat.dateTime(item.createdAt)}',
                              style: TextStyle(
                                fontSize: TronFontSize.caption,
                                color: TronTheme.infoColor(context),
                                fontFeatures: TronFormat.tabular,
                              ),
                            ),
                          ],
                          if (item.endTime != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              '结束时间：${TronFormat.dateTime(item.endTime)}',
                              style: TextStyle(
                                fontSize: TronFontSize.caption,
                                color: TronTheme.infoColor(context),
                                fontFeatures: TronFormat.tabular,
                              ),
                            ),
                          ],
                          if (_loading) ...[
                            const SizedBox(height: 12),
                            const LinearProgressIndicator(
                              color: TronColors.primary,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isRaceOngoing) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          onPressed: _submittingRace ? null : _submitRaceAnswer,
                          icon: _submittingRace
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.bolt_rounded),
                          label: Text(_submittingRace ? '正在抢答…' : '立即抢答'),
                          style: FilledButton.styleFrom(
                            backgroundColor: TronColors.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                    if (isGroupRollcall) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: () => TronLocalEnginePage.open(
                            route: _engineRouteFor(item),
                            title: item.displayTitle,
                          ),
                          icon: const Icon(Icons.groups_rounded),
                          label: const Text('打开分组签到'),
                          style: FilledButton.styleFrom(
                            backgroundColor: TronColors.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                    if (isDanmu) ...[
                      const SizedBox(height: 14),
                      TronCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TronSectionHeader(
                              title: '弹幕消息（${_danmus.length}）',
                            ),
                            const SizedBox(height: 8),
                            if (_danmuError.isNotEmpty)
                              Text(
                                _danmuError,
                                style: TextStyle(
                                  fontSize: TronFontSize.caption,
                                  color: TronTheme.infoColor(context),
                                ),
                              )
                            else if (_danmus.isEmpty)
                              Text(
                                '暂无弹幕',
                                style: TextStyle(
                                  fontSize: TronFontSize.body,
                                  color: TronTheme.infoColor(context),
                                ),
                              )
                            else
                              ..._danmus.map((row) {
                                final content =
                                    (row['content'] ??
                                            row['text'] ??
                                            row['message'] ??
                                            '')
                                        .toString()
                                        .trim();
                                final author =
                                    (row['user_name'] ??
                                            row['student_name'] ??
                                            row['nickname'] ??
                                            '同学')
                                        .toString();
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$author：',
                                        style: TextStyle(
                                          fontSize: TronFontSize.caption,
                                          fontWeight: FontWeight.w600,
                                          color: TronTheme.subtitleColor(
                                            context,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          content.isNotEmpty
                                              ? content
                                              : '（空消息）',
                                          style: TextStyle(
                                            fontSize: TronFontSize.body,
                                            color: TronTheme.titleColor(
                                              context,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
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
                                fontSize: TronFontSize.body,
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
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
                                          fontSize: TronFontSize.body,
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
            if (isDanmuOngoing && _danmuServer.isNotEmpty)
              SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: TronTheme.cardColor(context),
                    border: Border(
                      top: BorderSide(color: TronTheme.borderColor(context)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _danmuCtrl,
                          minLines: 1,
                          maxLines: 2,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendDanmu(),
                          decoration: const InputDecoration(
                            hintText: '发一条弹幕参与互动…',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _sendingDanmu ? null : _sendDanmu,
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(_sendingDanmu ? '发送中' : '发送'),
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

