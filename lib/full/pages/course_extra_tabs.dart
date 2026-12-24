import 'package:flutter/material.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/full/data/score_snapshot_storage.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

class CourseScoreTab extends StatefulWidget {
  const CourseScoreTab({super.key, required this.api, required this.courseId});

  final TronFullApiService api;
  final int courseId;

  @override
  State<CourseScoreTab> createState() => _CourseScoreTabState();
}

class _CourseScoreTabState extends State<CourseScoreTab> {
  bool _loading = false;
  String _error = '';
  TronCourseScoreSummary? _summary;
  ScoreDiffResult _scoreDiff = ScoreDiffResult.empty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final s = await widget.api.getCourseScoreSummary(widget.courseId);
      final accountKey =
          '${AppOrg.current.orgKey}|${ChangkeClient.instance.username}';
      final diff = await ScoreSnapshotStorage.compareAndSave(
        accountKey,
        widget.courseId,
        s,
      );
      if (mounted) {
        setState(() {
          _summary = s;
          _scoreDiff = diff;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _summary == null) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    final s = _summary;
    if (s == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.grade_outlined,
                size: 44,
                color: TronColors.placeholder,
              ),
              const SizedBox(height: 10),
              Text(
                _error.isNotEmpty ? '获取成绩失败：$_error' : '暂未获取到成绩信息',
                textAlign: TextAlign.center,
                style: const TextStyle(color: TronColors.info, fontSize: 13.5),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_scoreDiff.changedCount > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: TronColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: TronColors.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    size: 18,
                    color: TronColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '发现 ${_scoreDiff.changedCount} 项新出或变动成绩：'
                      '${_scoreDiff.changedTitles.take(3).join('、')}'
                      '${_scoreDiff.changedTitles.length > 3 ? '等' : ''}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: TronColors.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: TronColors.primaryGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '当前总评成绩',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.totalScore != null
                            ? s.totalScore!.toStringAsFixed(1)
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
                if (s.completenessRate != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        '学习进度',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(s.completenessRate! <= 1 ? s.completenessRate! * 100 : s.completenessRate!).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (s.percentages.isNotEmpty) ...[
            const SizedBox(height: 16),
            TronCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TronSectionHeader(title: '成绩构成权重'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: s.percentages.entries
                        .where((e) => e.value > 0)
                        .map(
                          (e) => TronTag(
                            label: '${_translateWeightKey(e.key)} ${e.value.toStringAsFixed(0)}%',
                            color: TronColors.primary,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          const TronSectionHeader(title: '分项明细（按类别汇总）'),
          const SizedBox(height: 10),
          if (s.items.isEmpty)
            const TronCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    '暂无已公布的分项成绩',
                    style: TextStyle(color: TronColors.info, fontSize: 13),
                  ),
                ),
              ),
            )
          else
            ..._buildGroupedScoreCards(context, s),
        ],
      ),
    );
  }

  List<Widget> _buildGroupedScoreCards(
    BuildContext context,
    TronCourseScoreSummary s,
  ) {
    final grouped = <String, List<TronScoreItem>>{};
    for (final item in s.items) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    Color colorFor(String category) {
      switch (category) {
        case '作业':
          return TronColors.warning;
        case '测试':
        case '测验':
          return TronColors.danger;
        case '讨论':
          return TronColors.purple;
        case '点名':
          return TronColors.sky;
        case '课堂表现':
          return TronColors.orangeTag;
        case '视频':
          return TronColors.primary;
        case '问卷':
          return TronColors.clickable;
        default:
          return TronColors.score;
      }
    }

    double? weightFor(String category) {
      for (final entry in s.percentages.entries) {
        if (_translateWeightKey(entry.key) == category && entry.value > 0) {
          return entry.value;
        }
      }
      return null;
    }

    return grouped.entries.map((entry) {
      final cat = entry.key;
      final list = entry.value;
      final color = colorFor(cat);
      final weight = weightFor(cat);
      final scored = list.where((e) => e.score != null).toList();
      final avg = scored.isEmpty
          ? null
          : scored.fold<double>(0, (sum, e) => sum + (e.score ?? 0)) /
                scored.length;

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TronCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            initiallyExpanded: true,
            leading: TronTag(label: cat, color: color),
            title: Text(
              '共 ${list.length} 项${weight != null ? ' · 占比 ${weight.toStringAsFixed(0)}%' : ''}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: TronTheme.titleColor(context),
              ),
            ),
            trailing: Text(
              avg != null ? '均分 ${avg.toStringAsFixed(1)}' : '未出分',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: avg != null ? TronColors.score : TronColors.info,
              ),
            ),
            children: list.map((item) {
              return ListTile(
                dense: true,
                title: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: TronTheme.subtitleColor(context),
                  ),
                ),
                subtitle: item.percentage != null && item.percentage! > 0
                    ? Text(
                        '分项权重 ${item.percentage!.toStringAsFixed(0)}%',
                        style: const TextStyle(fontSize: 11),
                      )
                    : null,
                trailing: Text(
                  item.score != null ? item.score!.toStringAsFixed(1) : '未批改',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: item.score != null
                        ? TronColors.score
                        : TronColors.info,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      );
    }).toList();
  }

  String _translateWeightKey(String key) {
    final lower = key.toLowerCase();
    if (lower.contains('homework')) return '作业';
    if (lower.contains('exam')) return '测试';
    if (lower.contains('forum')) return '讨论';
    if (lower.contains('performance')) return '课堂表现';
    if (lower.contains('video')) return '视频';
    if (lower.contains('rollcall')) return '点名';
    if (lower.contains('questionnaire')) return '问卷';
    if (lower.contains('classroom')) return '随堂测试';
    if (lower.contains('interaction')) return '互动';
    return key;
  }
}

class CourseGroupsTab extends StatefulWidget {
  const CourseGroupsTab({super.key, required this.api, required this.courseId});

  final TronFullApiService api;
  final int courseId;

  @override
  State<CourseGroupsTab> createState() => _CourseGroupsTabState();
}

class _CourseGroupsTabState extends State<CourseGroupsTab> {
  bool _loading = false;
  List<TronGroupSet> _groupSets = const [];
  final Map<int, List<TronGroup>> _groupsBySet = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final sets = await widget.api.getGroupSets(widget.courseId);
      final map = <int, List<TronGroup>>{};
      for (final s in sets) {
        map[s.id] = await widget.api.getGroups(s.id);
      }
      if (mounted) {
        setState(() {
          _groupSets = sets;
          _groupsBySet
            ..clear()
            ..addAll(map);
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _groupSets.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TronColors.primary),
      );
    }
    if (_groupSets.isEmpty) {
      return const TronEmptyView(
        message: '本课程暂无分组',
        icon: Icons.groups_outlined,
      );
    }
    return RefreshIndicator(
      color: TronColors.primary,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _groupSets.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, idx) {
          final gs = _groupSets[idx];
          final groups = _groupsBySet[gs.id] ?? const [];
          return TronCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        gs.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: TronTheme.titleColor(context),
                        ),
                      ),
                    ),
                    if (gs.canSelfJoin)
                      const TronTag(label: '可自选', color: TronColors.success),
                  ],
                ),
                if (gs.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    gs.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: TronTheme.infoColor(context),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (groups.isEmpty)
                  const Text(
                    '暂无小组',
                    style: TextStyle(fontSize: 12, color: TronColors.info),
                  )
                else
                  ...groups.map(
                    (g) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TronColors.primary.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${g.name}（${g.memberCount}${g.maxMembers != null ? '/${g.maxMembers}' : ''}人）',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: TronTheme.titleColor(context),
                                    ),
                                  ),
                                  if (g.members.isNotEmpty)
                                    Text(
                                      g.members.map((m) => m.name).join('、'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: TronTheme.infoColor(context),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (gs.canSelfJoin)
                              TextButton(
                                onPressed: () async {
                                  try {
                                    final ok = g.isJoined
                                        ? await widget.api.leaveGroup(g.id)
                                        : await widget.api.joinGroup(g.id);
                                    if (ok) {
                                      toastSuccess0(g.isJoined ? '已退出小组' : '已加入小组');
                                      _load();
                                    } else {
                                      toastFailure0('操作失败');
                                    }
                                  } catch (e) {
                                    toastFailure0('操作失败：$e');
                                  }
                                },
                                child: Text(
                                  g.isJoined ? '退出' : '加入',
                                  style: TextStyle(
                                    color: g.isJoined
                                        ? TronColors.danger
                                        : TronColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
