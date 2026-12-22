import 'package:flutter/material.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/backup/storage_access.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class HomeworkDetailPage extends StatefulWidget {
  const HomeworkDetailPage({
    super.key,
    required this.api,
    required this.activity,
    required this.userId,
  });

  final TronFullApiService api;
  final TronActivity activity;
  final int userId;

  @override
  State<HomeworkDetailPage> createState() => _HomeworkDetailPageState();
}

class _HomeworkDetailPageState extends State<HomeworkDetailPage> {
  late TronActivity _activity;
  List<TronSubmission> _submissions = const [];
  bool _loading = false;
  bool _submitting = false;
  final _commentCtrl = TextEditingController();
  final _pickedFiles = <PickedFile>[];

  @override
  void initState() {
    super.initState();
    _activity = widget.activity;
    _load();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await widget.api.getActivityDetail(widget.activity.id);
      if (mounted) setState(() => _activity = detail);

      var uid = widget.userId;
      if (uid <= 0) {
        final p = await widget.api.getProfile();
        uid = p.id;
      }
      if (uid > 0) {
        final subs = await widget.api.getHomeworkSubmissions(
          widget.activity.id,
          uid,
        );
        if (mounted) setState(() => _submissions = subs);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickFile() async {
    try {
      final file = await StorageAccess.openDocument();
      if (file == null) return;
      setState(() => _pickedFiles.add(file));
    } catch (e) {
      toastFailure0('选择文件失败：$e');
    }
  }

  Future<void> _submit() async {
    final comment = _commentCtrl.text.trim();
    if (comment.isEmpty && _pickedFiles.isEmpty) {
      toastFailure0('请填写作业内容或添加附件');
      return;
    }
    setState(() => _submitting = true);
    try {
      final uploadIds = <int>[];
      for (final file in _pickedFiles) {
        final id = await widget.api.uploadAttachment(
          fileName: file.name,
          bytes: file.bytes,
        );
        if (id != null) uploadIds.add(id);
      }
      final ok = await widget.api.submitHomework(
        activityId: _activity.id,
        comment: comment,
        uploadIds: uploadIds,
      );
      if (ok) {
        toastSuccess0('作业提交成功');
        _commentCtrl.clear();
        _pickedFiles.clear();
        await _load();
      } else {
        toastFailure0('作业提交失败');
      }
    } catch (e) {
      toastFailure0('提交失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _activity;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('作业详情')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TronCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TronTag(
                        label: a.submitted || _submissions.isNotEmpty
                            ? '已提交'
                            : '待提交',
                        color: a.submitted || _submissions.isNotEmpty
                            ? TronColors.success
                            : TronColors.warning,
                      ),
                      const SizedBox(width: 8),
                      if (a.score != null)
                        TronTag(
                          label: '得分 ${a.score!.toStringAsFixed(1)}',
                          color: TronColors.score,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    a.title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: TronTheme.titleColor(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    TronFormat.relativeDeadline(a.endTime),
                    style: TextStyle(
                      fontSize: 12,
                      color: TronFormat.deadlineColor(a.endTime),
                    ),
                  ),
                  if (_loading) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(color: TronColors.primary),
                  ],
                  const Divider(height: 22),
                  TronHtmlText(html: a.description),
                  if (a.courseId != null && a.courseId! > 0) ...[
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: () => TronLocalEnginePage.open(
                        route: '/course/${a.courseId}/homework/${a.id}',
                        title: a.title,
                      ),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('在内置畅课引擎中查看完整作业页'),
                      style: TextButton.styleFrom(
                        foregroundColor: TronColors.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            TronCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TronSectionHeader(title: '提交作业'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _commentCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: '输入作业正文或备注说明…',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_pickedFiles.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _pickedFiles
                          .asMap()
                          .entries
                          .map(
                            (entry) => InputChip(
                              label: Text(
                                entry.value.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onDeleted: () => setState(
                                () => _pickedFiles.removeAt(entry.key),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _submitting ? null : _pickFile,
                        icon: const Icon(Icons.attach_file, size: 18),
                        label: const Text('添加附件'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(_submitting ? '提交中…' : '提交作业'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_submissions.isNotEmpty) ...[
              const SizedBox(height: 14),
              TronCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TronSectionHeader(title: '提交记录（${_submissions.length}）'),
                    const SizedBox(height: 10),
                    ..._submissions.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: TronColors.primary.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: TronTheme.borderColor(context),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    TronFormat.dateTime(s.submittedAt),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (s.finalScore != null || s.score != null)
                                    TronTag(
                                      label:
                                          '得分 ${(s.finalScore ?? s.score)!.toStringAsFixed(1)}',
                                      color: TronColors.score,
                                    ),
                                ],
                              ),
                              if (s.comment.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                TronHtmlText(html: s.comment, fontSize: 13),
                              ],
                              if (s.instructorComment.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '教师评语：${TronFormat.stripHtml(s.instructorComment)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: TronColors.primary,
                                  ),
                                ),
                              ],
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
    );
  }
}
