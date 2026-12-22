import 'package:flutter/material.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class ExamDetailPage extends StatefulWidget {
  const ExamDetailPage({
    super.key,
    required this.api,
    required this.courseId,
    required this.exam,
  });

  final TronFullApiService api;
  final int courseId;
  final TronExam exam;

  @override
  State<ExamDetailPage> createState() => _ExamDetailPageState();
}

class _ExamDetailPageState extends State<ExamDetailPage> {
  late TronExam _exam;
  List<TronExamSubmission> _submissions = const [];
  TronExamSubjectSummary? _summary;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _exam = widget.exam;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.api
            .getExamDetail(widget.exam.id)
            .then<TronExam?>((v) => v)
            .catchError((_) => null),
        widget.api
            .getExamSubmissions(widget.exam.id)
            .catchError((_) => <TronExamSubmission>[]),
        widget.api
            .getExamSubjectsSummary(widget.exam.id)
            .catchError((_) => null),
      ]);
      if (!mounted) return;
      final detail = results[0] as TronExam?;
      final subs = results[1] as List<TronExamSubmission>;
      final summary = results[2] as TronExamSubjectSummary?;
      setState(() {
        if (detail != null) _exam = detail;
        _submissions = subs;
        _summary = summary;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _exam;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('测验与考试'),
          actions: [
            PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: (v) {
                if (v == 'webview') {
                  TronLocalEnginePage.open(
                    route: '/course/${widget.courseId}/exam/${e.id}/info',
                    title: e.title,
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
                    title: Text('网页视图兜底'),
                  ),
                ),
              ],
            ),
          ],
        ),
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
                        const SizedBox(width: 8),
                        if (e.score != null)
                          TronTag(
                            label:
                                '得分 ${e.score!.toStringAsFixed(1)}${e.totalScore != null ? ' / ${e.totalScore!.toStringAsFixed(0)}' : ''}',
                            color: TronColors.score,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      e.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: TronTheme.titleColor(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (e.startTime != null)
                      _infoRow(
                        context,
                        '开始时间',
                        TronFormat.dateTime(e.startTime),
                      ),
                    if (e.endTime != null)
                      _infoRow(
                        context,
                        '截止时间',
                        TronFormat.dateTime(e.endTime),
                      ),
                    if (e.timeLimit != null && e.timeLimit! > 0)
                      _infoRow(context, '作答时长', '${e.timeLimit} 分钟'),
                    if (e.submitTimes != null)
                      _infoRow(context, '允许次数', '${e.submitTimes} 次'),
                    if (_loading) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(color: TronColors.primary),
                    ],
                    if (e.description.isNotEmpty) ...[
                      const Divider(height: 24),
                      TronHtmlText(html: e.description),
                    ],
                    if (!e.isClosed) ...[
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => TronLocalEnginePage.open(
                            route:
                                '/course/${widget.courseId}/exam/${e.id}/info',
                            title: e.title,
                          ),
                          icon: const Icon(Icons.edit_note),
                          label: Text(e.submitted ? '查看作答 / 再次作答' : '开始作答'),
                          style: FilledButton.styleFrom(
                            backgroundColor: TronColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_summary != null &&
                  (_summary!.totalCount > 0 ||
                      _summary!.typeCounts.isNotEmpty)) ...[
                const SizedBox(height: 14),
                TronCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TronSectionHeader(title: '试卷结构'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (_summary!.totalCount > 0)
                            TronTag(
                              label: '共 ${_summary!.totalCount} 题',
                              color: TronColors.primary,
                            ),
                          if (_summary!.totalScore != null)
                            TronTag(
                              label:
                                  '满分 ${_summary!.totalScore!.toStringAsFixed(1)}',
                              color: TronColors.score,
                            ),
                          ..._summary!.typeCounts.entries.map(
                            (entry) => TronTag(
                              label:
                                  '${_subjectTypeLabel(entry.key)} ${entry.value} 题',
                              color: TronColors.sky,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (_submissions.isNotEmpty) ...[
                const SizedBox(height: 14),
                TronCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TronSectionHeader(
                        title: '交卷记录（${_submissions.length}）',
                      ),
                      const SizedBox(height: 10),
                      ..._submissions.map(
                        (s) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: TronColors.primary.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: TronTheme.borderColor(context),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.submittedAt != null
                                            ? TronFormat.dateTime(s.submittedAt)
                                            : '提交记录 #${s.id}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: TronTheme.titleColor(context),
                                        ),
                                      ),
                                      if (s.status.isNotEmpty)
                                        Text(
                                          '状态：${s.status}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: TronTheme.infoColor(context),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (s.finalScore != null || s.score != null)
                                  TronTag(
                                    label:
                                        '得分 ${(s.finalScore ?? s.score)!.toStringAsFixed(1)}',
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
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _subjectTypeLabel(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('single')) return '单选';
    if (lower.contains('multiple')) return '多选';
    if (lower.contains('true_or_false') || lower.contains('judge')) {
      return '判断';
    }
    if (lower.contains('fill')) return '填空';
    if (lower.contains('short_answer') || lower.contains('essay')) {
      return '简答';
    }
    if (lower.contains('cloze')) return '完形';
    return type;
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: TronTheme.infoColor(context),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: TronTheme.subtitleColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
