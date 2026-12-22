import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/activity_detail_page.dart';
import 'package:tronclass/full/pages/exam_detail_page.dart';
import 'package:tronclass/full/pages/homework_detail_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class TodoListPage extends StatefulWidget {
  const TodoListPage({super.key, required this.api});

  final TronFullApiService api;

  @override
  State<TodoListPage> createState() => _TodoListPageState();
}

class _TodoListPageState extends State<TodoListPage> {
  bool _loading = false;
  String _error = '';
  String _filter = 'all';
  List<TronTodoItem> _todos = const [];
  int _userId = 0;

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
      final results = await Future.wait<dynamic>([
        widget.api.getTodos(),
        widget.api.getProfile().then<int>((p) => p.id).catchError((_) => 0),
      ]);
      if (!mounted) return;
      setState(() {
        _todos = results[0] as List<TronTodoItem>;
        _userId = results[1] as int;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '加载待办失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<TronTodoItem> get _filtered {
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final tomorrowEnd = todayEnd.add(const Duration(days: 1));
    final weekEnd = todayEnd.add(const Duration(days: 7));

    return _todos.where((item) {
      final end = item.endTime;
      switch (_filter) {
        case 'today':
          return end != null && !end.isAfter(todayEnd);
        case 'tomorrow':
          return end != null && end.isAfter(todayEnd) && !end.isAfter(tomorrowEnd);
        case 'week':
          return end != null && !end.isAfter(weekEnd);
        case 'later':
          return end == null || end.isAfter(weekEnd);
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = const [
      ('all', '全部'),
      ('today', '今天'),
      ('tomorrow', '明天'),
      ('week', '近7天'),
      ('later', '以后'),
    ];
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('待办事项')),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: tabs.map((t) {
                    final selected = _filter == t.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(t.$2),
                        selected: selected,
                        selectedColor: TronColors.primary.withValues(alpha: 0.16),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: selected
                              ? TronColors.primary
                              : TronTheme.subtitleColor(context),
                        ),
                        onSelected: (_) => setState(() => _filter = t.$1),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: TronColors.primary,
                onRefresh: _load,
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: TronColors.primary),
                      )
                    : _error.isNotEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 40),
                              TronErrorView(message: _error, onRetry: _load),
                            ],
                          )
                        : _filtered.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 48),
                                  TronEmptyView(
                                    message: '暂无待办事项',
                                    icon: Icons.task_alt_outlined,
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) => TodoCard(
                                  todo: _filtered[i],
                                  api: widget.api,
                                  userId: _userId,
                                ),
                              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TodoCard extends StatelessWidget {
  const TodoCard({
    super.key,
    required this.todo,
    required this.api,
    this.userId = 0,
  });

  final TronTodoItem todo;
  final TronFullApiService api;
  final int userId;

  @override
  Widget build(BuildContext context) {
    final badgeColor = switch (todo.type.toLowerCase()) {
      'homework' => TronColors.warning,
      'exam' => TronColors.danger,
      'questionnaire' => TronColors.purple,
      'forum' => TronColors.sky,
      _ => TronColors.primary,
    };
    return TronCard(
      onTap: () => _open(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TronTag(label: todo.typeLabel, color: badgeColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  todo.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: TronTheme.titleColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                if (todo.courseName.isNotEmpty)
                  Text(
                    todo.courseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: TronTheme.infoColor(context),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  TronFormat.relativeDeadline(todo.endTime),
                  style: TextStyle(
                    fontSize: 11,
                    color: TronFormat.deadlineColor(todo.endTime),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: TronColors.placeholder),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    if (FullModeConfig.isRollcallType(todo.type)) {
      if (FullModeConfig.isRollcallBridged) {
        FullModeConfig.openPlusRollcall(
          qr: todo.type.toLowerCase().contains('qr'),
        );
      }
      return;
    }

    final lower = todo.type.toLowerCase();
    if (lower == 'homework') {
      final activity = TronActivity(
        id: todo.id,
        title: todo.title,
        type: todo.type,
        courseId: todo.courseId,
        endTime: todo.endTime,
      );
      Get.to(
        () => HomeworkDetailPage(
          api: api,
          activity: activity,
          userId: userId,
        ),
      );
      return;
    }
    if (lower == 'exam' || lower == 'classroom') {
      Get.to(
        () => ExamDetailPage(
          api: api,
          courseId: todo.courseId,
          exam: TronExam(id: todo.id, title: todo.title, endTime: todo.endTime),
        ),
      );
      return;
    }
    Get.to(
      () => ActivityDetailPage(
        api: api,
        activity: TronActivity(
          id: todo.id,
          title: todo.title,
          type: todo.type,
          courseId: todo.courseId,
          endTime: todo.endTime,
        ),
      ),
    );
  }
}
