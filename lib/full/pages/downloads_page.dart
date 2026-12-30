import 'package:flutter/material.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/data/downloaded_files_storage.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  static const _categories = <(String, String)>[
    ('all', '全部'),
    ('doc', '文档'),
    ('ppt', 'PPT'),
    ('pdf', 'PDF'),
    ('media', '音视频'),
    ('archive', '压缩包'),
  ];

  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<DownloadedFileRecord> _records = const [];
  String _category = 'all';
  String _keyword = '';
  bool _multiSelect = false;
  final Set<String> _selectedIds = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await DownloadedFilesStorage.listExisting();
      if (!mounted) return;
      final aliveIds = list.map((r) => r.id).toSet();
      setState(() {
        _records = list;
        _selectedIds.removeWhere((id) => !aliveIds.contains(id));
        if (_records.isEmpty) {
          _multiSelect = false;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<DownloadedFileRecord> get _filtered {
    final kw = _keyword.trim().toLowerCase();
    return _records.where((r) {
      if (_category != 'all' && r.category != _category) {
        return false;
      }
      if (kw.isEmpty) return true;
      return r.fileName.toLowerCase().contains(kw) ||
          r.courseTitle.toLowerCase().contains(kw) ||
          r.sourceLabel.toLowerCase().contains(kw);
    }).toList();
  }

  Future<void> _shareSelected() async {
    final targets = _records.where((r) => _selectedIds.contains(r.id)).toList();
    if (targets.isEmpty) return;
    try {
      await DownloadedFilesStorage.shareRecords(targets);
    } catch (e) {
      toastFailure0('转发失败：$e');
    }
  }

  Future<void> _shareOne(DownloadedFileRecord record) async {
    try {
      await DownloadedFilesStorage.shareRecord(record);
    } catch (e) {
      toastFailure0('转发失败：$e');
    }
  }

  Future<void> _exportOne(DownloadedFileRecord record) async {
    try {
      final saved = await DownloadedFilesStorage.exportToDevice(record);
      if (saved != null) {
        toastSuccess0('已另存为：$saved');
      }
    } catch (e) {
      toastFailure0('另存失败：$e');
    }
  }

  Future<void> _deleteOne(DownloadedFileRecord record) async {
    await DownloadedFilesStorage.deleteRecord(record);
    toastSuccess0('已删除：${record.fileName}');
    await _load();
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空全部下载'),
        content: Text('确定删除全部 ${_records.length} 个已下载文件吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TronColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await DownloadedFilesStorage.clearAll();
    toastSuccess0('已清空下载记录');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final selectedCount = _selectedIds.length;

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(_multiSelect ? '已选 $selectedCount 项' : '我的下载'),
          actions: [
            if (_records.isNotEmpty && !_multiSelect)
              TextButton.icon(
                onPressed: () => setState(() => _multiSelect = true),
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: const Text('多选转发'),
              ),
            if (_multiSelect)
              TextButton(
                onPressed: () => setState(() {
                  _multiSelect = false;
                  _selectedIds.clear();
                }),
                child: const Text('取消'),
              ),
            if (_records.isNotEmpty && !_multiSelect)
              IconButton(
                tooltip: '清空全部',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: _confirmClearAll,
              ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _keyword = v),
                    decoration: InputDecoration(
                      hintText: '搜索文件名、课程或来源',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _keyword.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _keyword = '');
                              },
                            ),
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
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final opt in _categories)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(opt.$2),
                              selected: _category == opt.$1,
                              selectedColor: TronColors.primary.withValues(
                                alpha: 0.16,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                color: _category == opt.$1
                                    ? TronColors.primary
                                    : TronTheme.subtitleColor(context),
                                fontWeight: _category == opt.$1
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                              side: BorderSide(
                                color: _category == opt.$1
                                    ? TronColors.primary
                                    : TronTheme.borderColor(context),
                              ),
                              onSelected: (_) =>
                                  setState(() => _category = opt.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    )
                  : filtered.isEmpty
                  ? TronEmptyView(
                      icon: Icons.download_for_offline_outlined,
                      message: _records.isEmpty
                          ? '暂无已下载文件\n下载课件、作业附件、公告附件后都会保存在这里，可随时一键转发给好友'
                          : '没有符合筛选条件的文件',
                    )
                  : RefreshIndicator(
                      color: TronColors.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          14,
                          16,
                          _multiSelect
                              ? 96 + MediaQuery.paddingOf(context).bottom
                              : 24,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final r = filtered[idx];
                          final fi = DownloadedFilesStorage.fileIconFor(
                            r.fileName,
                          );
                          final selected = _selectedIds.contains(r.id);
                          final subtitleParts = [
                            if (r.courseTitle.isNotEmpty) r.courseTitle,
                            if (r.sourceLabel.isNotEmpty) r.sourceLabel,
                            r.sizeLabel,
                            TronFormat.dateTime(r.downloadedAt),
                          ];

                          return TronCard(
                            onTap: _multiSelect
                                ? () => setState(() {
                                    if (selected) {
                                      _selectedIds.remove(r.id);
                                    } else {
                                      _selectedIds.add(r.id);
                                    }
                                  })
                                : () => DownloadedFilesStorage.openRecord(r),
                            child: Row(
                              children: [
                                if (_multiSelect) ...[
                                  Checkbox(
                                    value: selected,
                                    activeColor: TronColors.primary,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    visualDensity: VisualDensity.compact,
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        _selectedIds.add(r.id);
                                      } else {
                                        _selectedIds.remove(r.id);
                                      }
                                    }),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: fi.$2.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(fi.$1, color: fi.$2, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.fileName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: TronTheme.titleColor(context),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        subtitleParts.join(' · '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: TronTheme.infoColor(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!_multiSelect) ...[
                                  IconButton(
                                    tooltip: '转发给好友',
                                    icon: const Icon(
                                      Icons.share_rounded,
                                      size: 20,
                                      color: TronColors.primary,
                                    ),
                                    onPressed: () => _shareOne(r),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: '更多操作',
                                    onSelected: (value) {
                                      if (value == 'open') {
                                        DownloadedFilesStorage.openRecord(r);
                                      } else if (value == 'export') {
                                        _exportOne(r);
                                      } else if (value == 'delete') {
                                        _deleteOne(r);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'open',
                                        child: ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            Icons.open_in_new_rounded,
                                            size: 20,
                                          ),
                                          title: Text('用其他应用打开'),
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'export',
                                        child: ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            Icons.save_alt_rounded,
                                            size: 20,
                                          ),
                                          title: Text('另存到设备'),
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            Icons.delete_outline,
                                            size: 20,
                                            color: TronColors.danger,
                                          ),
                                          title: Text(
                                            '删除',
                                            style: TextStyle(
                                              color: TronColors.danger,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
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
        bottomNavigationBar: _multiSelect
            ? SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  decoration: BoxDecoration(
                    color: TronTheme.cardColor(context),
                    border: Border(
                      top: BorderSide(color: TronTheme.borderColor(context)),
                    ),
                  ),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: filtered.isEmpty
                            ? null
                            : () => setState(() {
                                _selectedIds.addAll(filtered.map((e) => e.id));
                              }),
                        child: const Text('全选当前'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: selectedCount == 0 ? null : _shareSelected,
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: Text('转发 ($selectedCount)'),
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
