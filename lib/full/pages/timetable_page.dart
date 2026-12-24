import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/full/data/timetable_cache_storage.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/course_detail_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key, required this.api});

  final TronFullApiService api;

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  late DateTime _selectedDate;
  late DateTime _weekStart;
  bool _loading = false;
  bool _fromCache = false;
  String _error = '';
  List<TronTimetableEntry> _entries = const [];

  static const _weekLabels = ['一', '二', '三', '四', '五', '六', '日'];

  String get _accountKey =>
      '${AppOrg.current.orgKey}|${ChangkeClient.instance.username}';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _weekStart = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
    _load();
  }

  Future<void> _load() async {
    final targetDate = _selectedDate;
    final accountKey = _accountKey;
    final cached = TimetableCacheStorage.load(accountKey, targetDate);
    setState(() {
      _loading = true;
      _error = '';
      if (cached != null) {
        _entries = cached.entries;
        _fromCache = true;
      } else {
        _fromCache = false;
      }
    });
    try {
      final list = await widget.api.getTimetableForDate(targetDate);
      await TimetableCacheStorage.save(accountKey, targetDate, list);
      if (!mounted) return;
      setState(() {
        _entries = list;
        _fromCache = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_fromCache && _entries.isNotEmpty) {
        toastFailure0('网络异常，当前展示离线缓存课表');
      } else {
        setState(() => _error = '加载课表失败：$e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shiftWeek(int delta) {
    setState(() {
      _weekStart = _weekStart.add(Duration(days: delta * 7));
      _selectedDate = _selectedDate.add(Duration(days: delta * 7));
    });
    _load();
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _selectedDate = DateTime(now.year, now.month, now.day);
      _weekStart = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('我的课表'),
          actions: [
            TextButton(
              onPressed: _goToday,
              child: const Text(
                '今天',
                style: TextStyle(color: TronColors.primary),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => _shiftWeek(-1),
                      ),
                      Text(
                        '${_weekStart.year}年${_weekStart.month}月',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: TronTheme.titleColor(context),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => _shiftWeek(1),
                      ),
                    ],
                  ),
                  Row(
                    children: List.generate(7, (i) {
                      final day = _weekStart.add(Duration(days: i));
                      final isSelected = day == _selectedDate;
                      final isToday = day == today;
                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            setState(() => _selectedDate = day);
                            _load();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? TronColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  _weekLabels[i],
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isSelected
                                        ? Colors.white
                                        : TronTheme.infoColor(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected || isToday
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? Colors.white
                                        : (isToday
                                              ? TronColors.primary
                                              : TronTheme.titleColor(context)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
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
                        : _entries.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 48),
                                  TronEmptyView(
                                    message: '课程在此时间内无课表信息',
                                    icon: Icons.event_available_outlined,
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _entries.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final item = _entries[index];
                                  return TronCard(
                                    onTap: item.courseId > 0
                                        ? () => Get.to(
                                              () => CourseDetailPage(
                                                course: TronCourse(
                                                  id: item.courseId,
                                                  name: item.courseName,
                                                ),
                                              ),
                                            )
                                        : null,
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 4,
                                          height: 52,
                                          decoration: BoxDecoration(
                                            color: TronColors.coursePalette[
                                                    item.courseId.abs() %
                                                        TronColors
                                                            .coursePalette.length]
                                                .first,
                                            borderRadius: BorderRadius.circular(2),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.courseName.isNotEmpty
                                                    ? item.courseName
                                                    : item.title,
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: TronTheme.titleColor(
                                                    context,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Wrap(
                                                spacing: 12,
                                                runSpacing: 4,
                                                children: [
                                                  if (item.startTime.isNotEmpty ||
                                                      item.endTime.isNotEmpty)
                                                    _meta(
                                                      Icons.access_time,
                                                      '${item.startTime}${item.endTime.isNotEmpty ? ' - ${item.endTime}' : ''}',
                                                      context,
                                                    ),
                                                  if (item.location.isNotEmpty)
                                                    _meta(
                                                      Icons.location_on_outlined,
                                                      item.location,
                                                      context,
                                                    ),
                                                  if (item.instructor.isNotEmpty)
                                                    _meta(
                                                      Icons.person_outline,
                                                      item.instructor,
                                                      context,
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right,
                                          color: TronColors.placeholder,
                                        ),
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

  Widget _meta(IconData icon, String text, BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: TronTheme.infoColor(context)),
        const SizedBox(width: 3),
        Text(
          text,
          style: TextStyle(fontSize: 12, color: TronTheme.infoColor(context)),
        ),
      ],
    );
  }
}
