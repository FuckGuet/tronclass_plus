import 'package:flutter/material.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/backup/storage_access.dart';
import 'package:tronclass/full/data/downloaded_files_storage.dart';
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
  List<TronHomeworkInterScore> _interScores = const [];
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
        final results = await Future.wait<dynamic>([
          widget.api
              .getHomeworkSubmissions(widget.activity.id, uid)
              .catchError((_) => <TronSubmission>[]),
          widget.api
              .getHomeworkInterScores(widget.activity.id)
              .catchError((_) => <TronHomeworkInterScore>[]),
        ]);
        if (mounted) {
          setState(() {
            _submissions = results[0] as List<TronSubmission>;
            _interScores = results[1] as List<TronHomeworkInterScore>;
          });
        }
      } else {
        final scores = await widget.api
            .getHomeworkInterScores(widget.activity.id)
            .catchError((_) => <TronHomeworkInterScore>[]);
        if (mounted) setState(() => _interScores = scores);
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

  Future<void> _downloadAttachment(TronUploadItem u) async {
    final record = await DownloadedFilesStorage.downloadWithFeedback(
      context,
      task: () async {
        final url = u.downloadUrl.isNotEmpty
            ? u.downloadUrl
            : await widget.api.getUploadDownloadUrl(u.id);
        if (url == null) {
          toastFailure0('暂时无法获取下载地址');
          return null;
        }
        final bytes = await widget.api.downloadBytes(url);
        return DownloadedFilesStorage.saveBytes(
          fileName: u.name,
          bytes: bytes,
          sourceLabel: '作业附件',
        );
      },
    );
    if (record != null && mounted) {
      await DownloadedFilesStorage.showDownloadCompleteSheet(context, record);
    }
  }

  Future<void> _openInterScoreDialog(TronHomeworkInterScore item) async {
    final submitted = await showDialog<bool>(
      context: context,
      builder: (_) => _InterScoreDialog(api: widget.api, item: item),
    );
    if (submitted == true && mounted) {
      await _load();
    }
  }

  Widget _buildInterScoresSection(BuildContext context) {
    final scoredCount = _interScores.where((e) => e.isScored).length;
    return TronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TronSectionHeader(
            title: '作业互评（已评 $scoredCount / 共 ${_interScores.length} 份）',
          ),
          const SizedBox(height: 10),
          ..._interScores.map((item) {
            final scored = item.isScored;
            final scoreText = item.score != null
                ? '${item.score!.toStringAsFixed(item.score! % 1 == 0 ? 0 : 1)} 分'
                : '已评分';
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TronTheme.cardColor(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: TronTheme.borderColor(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.targetName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: TronFontSize.body,
                              fontWeight: FontWeight.w600,
                              color: TronTheme.titleColor(context),
                            ),
                          ),
                        ),
                        TronTag(
                          label: scored ? scoreText : '待评分',
                          color: scored ? TronColors.success : TronColors.warning,
                        ),
                      ],
                    ),
                    if (item.deadline != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '互评截止：${TronFormat.dateTime(item.deadline)}',
                        style: TextStyle(
                          fontSize: TronFontSize.caption,
                          color: TronTheme.infoColor(context),
                          fontFeatures: TronFormat.tabular,
                        ),
                      ),
                    ],
                    if (item.content.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      TronHtmlText(html: item.content, fontSize: TronFontSize.body),
                    ],
                    if (item.uploads.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...item.uploads.map(
                        (u) => InkWell(
                          onTap: () => _downloadAttachment(u),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.attach_file,
                                  size: 16,
                                  color: TronColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    u.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: TronFontSize.caption,
                                      color: TronColors.primary,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.download_outlined,
                                  size: 16,
                                  color: TronColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (item.comment.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '我的评语：${item.comment}',
                        style: TextStyle(
                          fontSize: TronFontSize.caption,
                          color: TronTheme.subtitleColor(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: scored
                          ? FilledButton.tonal(
                              onPressed: () => _openInterScoreDialog(item),
                              child: const Text('修改评分'),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: TronColors.primary,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _openInterScoreDialog(item),
                              child: const Text('去评分'),
                            ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = _activity;
    final canFallbackWeb = a.courseId != null && a.courseId! > 0;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('作业详情'),
          actions: [
            if (canFallbackWeb)
              PopupMenuButton<String>(
                tooltip: '更多',
                onSelected: (v) {
                  if (v == 'webview') {
                    TronLocalEnginePage.open(
                      route: '/course/${a.courseId}/homework/${a.id}',
                      title: a.title,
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
                  if (a.uploads.isNotEmpty) ...[
                    const Divider(height: 22),
                    Text(
                      '作业附件（${a.uploads.length}）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: TronTheme.titleColor(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...a.uploads.map(
                      (u) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.description_outlined,
                          size: 20,
                          color: TronColors.primary,
                        ),
                        title: Text(
                          u.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                        subtitle: u.sizeLabel.isNotEmpty
                            ? Text(
                                u.sizeLabel,
                                style: const TextStyle(fontSize: 11),
                              )
                            : null,
                        trailing: IconButton(
                          tooltip: '保存附件',
                          icon: const Icon(
                            Icons.download_outlined,
                            size: 20,
                            color: TronColors.primary,
                          ),
                          onPressed: () => _downloadAttachment(u),
                        ),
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
            if (_interScores.isNotEmpty) ...[
              const SizedBox(height: 14),
              _buildInterScoresSection(context),
            ],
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
                              if (s.uploads.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                ...s.uploads.map(
                                  (u) => InkWell(
                                    onTap: () => _downloadAttachment(u),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.attach_file,
                                            size: 15,
                                            color: TronColors.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              u.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: TronColors.primary,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.download_outlined,
                                            size: 15,
                                            color: TronColors.primary,
                                          ),
                                        ],
                                      ),
                                    ),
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

class _InterScoreDialog extends StatefulWidget {
  const _InterScoreDialog({required this.api, required this.item});

  final TronFullApiService api;
  final TronHomeworkInterScore item;

  @override
  State<_InterScoreDialog> createState() => _InterScoreDialogState();
}

class _InterScoreDialogState extends State<_InterScoreDialog> {
  late final TextEditingController _scoreCtrl;
  late final TextEditingController _commentCtrl;
  String _errorText = '';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final initialScore = widget.item.score;
    _scoreCtrl = TextEditingController(
      text: initialScore == null
          ? ''
          : initialScore.toStringAsFixed(initialScore % 1 == 0 ? 0 : 1),
    );
    _commentCtrl = TextEditingController(text: widget.item.comment);
  }

  @override
  void dispose() {
    _scoreCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final rawScore = _scoreCtrl.text.trim();
    final score = double.tryParse(rawScore);
    if (score == null || score < 0 || score > 100) {
      setState(() => _errorText = '请输入 0 ~ 100 之间的有效分数');
      return;
    }
    setState(() {
      _errorText = '';
      _submitting = true;
    });
    try {
      final ok = await widget.api.submitHomeworkInterScore(
        interScoreId: widget.item.id,
        score: score,
        comment: _commentCtrl.text.trim(),
      );
      if (!mounted) return;
      if (ok) {
        toastSuccess0('评分已提交');
        Navigator.of(context).pop(true);
      } else {
        setState(() => _errorText = '提交失败，请稍后重试');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = '提交失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        '互评 · ${widget.item.targetName}',
        style: const TextStyle(fontSize: TronFontSize.heading),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _scoreCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(
                fontSize: TronFontSize.body,
                fontFeatures: TronFormat.tabular,
              ),
              decoration: const InputDecoration(
                labelText: '分数（0 ~ 100）',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '互评评语（选填）',
                hintText: '输入具体建议或肯定',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _errorText,
                style: const TextStyle(
                  fontSize: TronFontSize.caption,
                  color: TronColors.danger,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: TronColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: _submitting ? null : _submit,
          child: Text(_submitting ? '提交中…' : '提交评分'),
        ),
      ],
    );
  }
}
