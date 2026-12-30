part of '../course_subpages.dart';

// ==================== 5. 课件（文件类型图标 + 阅读态 + 分类筛选 + 本地测试批量上报） ====================
class _BatchReadFailure {
  const _BatchReadFailure({required this.activity, required this.reason});

  final TronActivity activity;
  final String reason;
}

class _BatchReadSummary {
  const _BatchReadSummary({
    required this.successCount,
    required this.skippedCount,
    required this.failures,
  });

  final int successCount;
  final int skippedCount;
  final List<_BatchReadFailure> failures;
}

class CoursewarePage extends StatefulWidget {
  const CoursewarePage({
    super.key,
    required this.api,
    required this.course,
  });

  final TronFullApiService api;
  final TronCourse course;

  @override
  State<CoursewarePage> createState() => _CoursewarePageState();
}

class _CoursewarePageState extends State<CoursewarePage> {
  bool _loading = false;
  List<TronActivity> _items = const [];
  Map<int, TronActivityRead> _reads = const {};
  String _typeFilter = 'all';

  bool _selectionMode = false;
  final Set<int> _selectedIds = <int>{};
  bool _batchRunning = false;
  int _batchDone = 0;
  int _batchTotal = 0;
  String _batchCurrentTitle = '';
  _BatchReadSummary? _lastSummary;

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
            .getCourseActivities(widget.course.id)
            .catchError((_) => <TronActivity>[]),
        widget.api
            .getActivityReadsForUser(widget.course.id)
            .catchError((_) => <int, TronActivityRead>{}),
      ]);
      const types = {'material', 'online_video', 'page', 'web_link', 'scorm'};
      final list = (results[0] as List<TronActivity>)
          .where(
            (a) => types.contains(a.type.toLowerCase()) || a.uploads.isNotEmpty,
          )
          .toList();
      if (mounted) {
        setState(() {
          _items = list;
          _reads = results[1] as Map<int, TronActivityRead>;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download(TronActivity activity, TronUploadItem u) async {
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
        final saved = await DownloadedFilesStorage.saveBytes(
          fileName: u.name,
          bytes: bytes,
          courseTitle: widget.course.name,
          sourceLabel: '课件',
        );
        await widget.api.markActivityRead(activity.id, uploadId: u.id);
        return saved;
      },
    );
    if (record != null && mounted) {
      await DownloadedFilesStorage.showDownloadCompleteSheet(context, record);
      await _load();
    }
  }

  (IconData, Color) _fileIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return (Icons.picture_as_pdf_rounded, TronColors.danger);
    }
    if (lower.endsWith('.ppt') || lower.endsWith('.pptx')) {
      return (Icons.slideshow_rounded, TronColors.score);
    }
    if (lower.endsWith('.doc') || lower.endsWith('.docx')) {
      return (Icons.description_rounded, TronColors.sky);
    }
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv')) {
      return (Icons.video_file_rounded, TronColors.purple);
    }
    if (lower.endsWith('.zip') || lower.endsWith('.rar')) {
      return (Icons.folder_zip_rounded, TronColors.warning);
    }
    return (Icons.insert_drive_file_rounded, TronColors.primary);
  }

  bool _isCompleted(TronActivity a) =>
      (_reads[a.id]?.isFull ?? false) || a.isRead;

  Map<String, dynamic>? _extraDataForActivity(TronActivity a) {
    if (a.type.toLowerCase() == 'online_video') {
      final raw = a.data['duration'] ?? a.data['video_duration'];
      final d = raw is num ? raw.toDouble() : double.tryParse('$raw');
      if (d != null && d > 0) {
        return {'start': 0, 'end': d.round()};
      }
    }
    return null;
  }

  String _formatBatchError(Object e) {
    final s = e.toString().trim();
    if (s.startsWith('Exception: ')) return s.substring('Exception: '.length);
    return s.isEmpty ? '未知错误' : s;
  }

  Future<void> _runBatchReport(List<TronActivity> targets) async {
    if (_batchRunning || targets.isEmpty) return;
    setState(() {
      _batchRunning = true;
      _batchDone = 0;
      _batchTotal = targets.length;
      _batchCurrentTitle = '';
      _lastSummary = null;
    });

    var success = 0;
    var skipped = 0;
    final succeededIds = <int>{};
    final failures = <_BatchReadFailure>[];

    for (final a in targets) {
      if (!mounted) break;
      setState(() => _batchCurrentTitle = a.title);

      if (_isCompleted(a)) {
        skipped++;
      } else {
        try {
          final extra = _extraDataForActivity(a);
          if (a.uploads.isNotEmpty) {
            for (final u in a.uploads) {
              await widget.api.markActivityRead(
                a.id,
                uploadId: u.id,
                extraData: extra,
                throwOnError: true,
              );
            }
          } else {
            await widget.api.markActivityRead(
              a.id,
              extraData: extra,
              throwOnError: true,
            );
          }
          success++;
          succeededIds.add(a.id);
        } catch (e) {
          failures.add(
            _BatchReadFailure(activity: a, reason: _formatBatchError(e)),
          );
        }
      }

      if (mounted) {
        setState(() => _batchDone++);
      }
    }

    if (!mounted) return;
    setState(() {
      _batchRunning = false;
      _batchCurrentTitle = '';
      _selectedIds.removeAll(succeededIds);
      _lastSummary = _BatchReadSummary(
        successCount: success,
        skippedCount: skipped,
        failures: failures,
      );
    });
    await _load();
    final summaryText = '成功 $success / 跳过 $skipped / 失败 ${failures.length}';
    if (failures.isEmpty) {
      toastSuccess0(summaryText);
    } else {
      toastFailure0(summaryText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _typeFilter == 'all'
        ? _items
        : _items
              .where((a) => a.type.toLowerCase() == _typeFilter)
              .toList();
    final selectedTargets = _items
        .where((a) => _selectedIds.contains(a.id))
        .toList();
    final summary = _lastSummary;

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('课件'),
          actions: [
            IconButton(
              tooltip: '我的下载',
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: () => Get.toNamed(AppRoute.downloadsPage),
            ),
            if (!_selectionMode)
              TextButton.icon(
                onPressed: _items.isEmpty
                    ? null
                    : () => setState(() => _selectionMode = true),
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: const Text('批量上报'),
              )
            else
              TextButton(
                onPressed: _batchRunning
                    ? null
                    : () => setState(() {
                        _selectionMode = false;
                        _selectedIds.clear();
                      }),
                child: const Text('取消'),
              ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final opt in const [
                      ('all', '全部'),
                      ('material', '资料'),
                      ('online_video', '视频'),
                      ('page', '页面'),
                      ('web_link', '外链'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _MiniFilterChip(
                          label: opt.$2,
                          selected: _typeFilter == opt.$1,
                          onTap: () => setState(() => _typeFilter = opt.$1),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_selectionMode && !_batchRunning)
              Container(
                width: double.infinity,
                color: TronTheme.cardColor(context),
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: filtered.isEmpty
                          ? null
                          : () => setState(() {
                              _selectedIds.addAll(
                                filtered
                                    .where((a) => !_isCompleted(a))
                                    .map((a) => a.id),
                              );
                            }),
                      child: const Text('全选可上报'),
                    ),
                    OutlinedButton(
                      onPressed: filtered.isEmpty
                          ? null
                          : () => setState(() {
                              _selectedIds.addAll(filtered.map((a) => a.id));
                            }),
                      child: const Text('全选本页'),
                    ),
                    TextButton(
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () => setState(() => _selectedIds.clear()),
                      child: const Text('清空'),
                    ),
                    FilledButton(
                      onPressed: selectedTargets.isEmpty
                          ? null
                          : () => _runBatchReport(selectedTargets),
                      style: FilledButton.styleFrom(
                        backgroundColor: TronColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: Text('上报已完成 (${_selectedIds.length})'),
                    ),
                  ],
                ),
              ),
            if (_batchRunning)
              Container(
                width: double.infinity,
                color: TronTheme.cardColor(context),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: _batchTotal > 0 ? _batchDone / _batchTotal : null,
                      color: TronColors.primary,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '正在上报 $_batchDone / $_batchTotal：$_batchCurrentTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: TronTheme.subtitleColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            if (!_batchRunning && summary != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TronCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            summary.failures.isEmpty
                                ? Icons.check_circle_outline_rounded
                                : Icons.error_outline_rounded,
                            size: 18,
                            color: summary.failures.isEmpty
                                ? TronColors.success
                                : TronColors.danger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '成功 ${summary.successCount} / 跳过 ${summary.skippedCount} / 失败 ${summary.failures.length}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: TronTheme.titleColor(context),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '关闭',
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () =>
                                setState(() => _lastSummary = null),
                          ),
                        ],
                      ),
                      if (summary.failures.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final f in summary.failures)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '#${f.activity.id} ${f.activity.title}：${f.reason}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TronColors.danger,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _runBatchReport(
                              summary.failures.map((f) => f.activity).toList(),
                            ),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('重试失败项'),
                          ),
                        ),
                      ],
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
                  : filtered.isEmpty
                  ? const TronEmptyView(
                      message: '暂无课件或学习资料',
                      icon: Icons.folder_copy_outlined,
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final a = filtered[idx];
                          final done = _isCompleted(a);
                          final selected = _selectedIds.contains(a.id);
                          return TronCard(
                            onTap: _selectionMode
                                ? (_batchRunning
                                      ? null
                                      : () => setState(() {
                                          if (selected) {
                                            _selectedIds.remove(a.id);
                                          } else {
                                            _selectedIds.add(a.id);
                                          }
                                        }))
                                : () => Get.to(
                                    () => ActivityDetailPage(
                                      api: widget.api,
                                      activity: a,
                                    ),
                                  )?.then((_) => _load()),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (_selectionMode) ...[
                                      Checkbox(
                                        value: selected,
                                        activeColor: TronColors.primary,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        visualDensity: VisualDensity.compact,
                                        onChanged: _batchRunning
                                            ? null
                                            : (v) => setState(() {
                                                if (v == true) {
                                                  _selectedIds.add(a.id);
                                                } else {
                                                  _selectedIds.remove(a.id);
                                                }
                                              }),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    TronTag(
                                      label: a.typeLabel,
                                      color: TronColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    TronTag(
                                      label: done ? '已学完' : '未完成',
                                      color: done
                                          ? TronColors.success
                                          : TronColors.info,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        a.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: TronTheme.titleColor(context),
                                        ),
                                      ),
                                    ),
                                    if (!_selectionMode)
                                      const Icon(
                                        Icons.chevron_right,
                                        color: TronColors.placeholder,
                                      ),
                                  ],
                                ),
                                if (a.uploads.isNotEmpty) ...[
                                  const Divider(height: 16),
                                  ...a.uploads.map((u) {
                                    final fi = _fileIcon(u.name);
                                    return Row(
                                      children: [
                                        Icon(fi.$1, size: 18, color: fi.$2),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            u.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: TronTheme.subtitleColor(
                                                context,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (u.sizeLabel.isNotEmpty)
                                          Text(
                                            u.sizeLabel,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: TronTheme.infoColor(
                                                context,
                                              ),
                                            ),
                                          ),
                                        IconButton(
                                          tooltip: '保存',
                                          icon: const Icon(
                                            Icons.download_outlined,
                                            size: 20,
                                            color: TronColors.primary,
                                          ),
                                          onPressed: () => _download(a, u),
                                        ),
                                      ],
                                    );
                                  }),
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

