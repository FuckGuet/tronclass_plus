import 'package:flutter/material.dart';
import 'package:tronclass/data/rollcall_history_storage.dart';

class RollcallHistoryPage extends StatefulWidget {
  const RollcallHistoryPage({super.key});

  @override
  State<RollcallHistoryPage> createState() => _RollcallHistoryPageState();
}

class _RollcallHistoryPageState extends State<RollcallHistoryPage> {
  late List<RollcallHistoryEntry> _entries;

  @override
  void initState() {
    super.initState();
    _entries = RollcallHistoryStorage.loadAll();
  }

  void _reload() {
    setState(() {
      _entries = RollcallHistoryStorage.loadAll();
    });
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空签到记录'),
        content: const Text('确定要清空所有本地签到记录吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await RollcallHistoryStorage.clear();
      if (mounted) _reload();
    }
  }

  Future<void> _removeEntry(RollcallHistoryEntry entry) async {
    await RollcallHistoryStorage.removeById(entry.id);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('签到记录'),
        actions: [
          if (_entries.isNotEmpty)
            IconButton(
              tooltip: '清空记录',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _confirmClear,
            ),
        ],
      ),
      body: _entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.history, size: 56, color: scheme.outline),
                    const SizedBox(height: 12),
                    Text(
                      '暂无签到记录',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '完成扫码、数字或雷达签到后，结果会自动记录在这里',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _entries.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final entry = _entries[index];
                final timeText =
                    entry.createdAt.toLocal().toString().split('.').first;
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                entry.typeLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: entry.success
                                    ? scheme.primaryContainer
                                    : scheme.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                entry.success ? '成功' : '失败',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: entry.success
                                      ? scheme.onPrimaryContainer
                                      : scheme.onErrorContainer,
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: '删除此条',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => _removeEntry(entry),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          entry.detail != null
                              ? '${entry.message}（${entry.detail}）'
                              : entry.message,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (entry.rollcallId.isNotEmpty)
                              '点名 #${entry.rollcallId}',
                            if (entry.orgName.isNotEmpty) entry.orgName,
                            if (entry.username.isNotEmpty) entry.username,
                          ].join(' · '),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeText,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.outline),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
