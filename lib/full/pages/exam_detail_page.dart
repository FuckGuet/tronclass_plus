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
      final detail = await widget.api.getExamDetail(widget.exam.id);
      if (mounted) setState(() => _exam = detail);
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
        appBar: AppBar(title: const Text('测验与考试')),
        body: ListView(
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
                        label: e.submitted ? '已交卷' : (e.isClosed ? '已结束' : '进行中'),
                        color: e.submitted
                            ? TronColors.success
                            : (e.isClosed ? TronColors.info : TronColors.danger),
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
                    _infoRow(context, '开始时间', TronFormat.dateTime(e.startTime)),
                  if (e.endTime != null)
                    _infoRow(context, '截止时间', TronFormat.dateTime(e.endTime)),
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
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => TronLocalEnginePage.open(
                        route: '/course/${widget.courseId}/exam/${e.id}/info',
                        title: e.title,
                      ),
                      icon: const Icon(Icons.edit_note),
                      label: const Text('在内置考试引擎中作答 / 查看详情'),
                      style: FilledButton.styleFrom(
                        backgroundColor: TronColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
              style: TextStyle(fontSize: 12, color: TronTheme.infoColor(context)),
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
