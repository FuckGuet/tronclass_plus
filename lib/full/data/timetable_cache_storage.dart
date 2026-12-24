import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/data/tron_full_models.dart';

class TimetableCacheSnapshot {
  const TimetableCacheSnapshot({
    required this.entries,
    required this.cachedAt,
  });

  final List<TronTimetableEntry> entries;
  final DateTime cachedAt;
}

class TimetableCacheStorage {
  TimetableCacheStorage._();

  static String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  static String _storageKey(String accountKey, DateTime date) =>
      'timetable_cache_${accountKey}_${_dateKey(date)}';

  static Future<void> save(
    String accountKey,
    DateTime date,
    List<TronTimetableEntry> entries,
  ) async {
    final payload = {
      'cachedAt': DateTime.now().toIso8601String(),
      'entries': entries
          .map(
            (e) => {
              'courseId': e.courseId,
              'courseName': e.courseName,
              'title': e.title,
              'startTime': e.startTime,
              'endTime': e.endTime,
              'location': e.location,
              'instructor': e.instructor,
              'weekDay': e.weekDay,
              'date': e.date?.toIso8601String(),
              'source': e.source,
            },
          )
          .toList(),
    };
    await networkCacheStorage.write(_storageKey(accountKey, date), payload);
  }

  static TimetableCacheSnapshot? load(String accountKey, DateTime date) {
    final raw = networkCacheStorage.read<Map>(_storageKey(accountKey, date));
    if (raw == null) return null;
    final map = Map<String, dynamic>.from(raw);
    final cachedAt = DateTime.tryParse('${map['cachedAt'] ?? ''}');
    final rawList = map['entries'];
    if (cachedAt == null || rawList is! List) return null;

    final entries = rawList
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .map(
          (m) => TronTimetableEntry(
            courseId: (m['courseId'] as num?)?.toInt() ?? 0,
            courseName: '${m['courseName'] ?? ''}',
            title: '${m['title'] ?? ''}',
            startTime: '${m['startTime'] ?? ''}',
            endTime: '${m['endTime'] ?? ''}',
            location: '${m['location'] ?? ''}',
            instructor: '${m['instructor'] ?? ''}',
            weekDay: (m['weekDay'] as num?)?.toInt(),
            date: DateTime.tryParse('${m['date'] ?? ''}'),
            source: '${m['source'] ?? ''}',
          ),
        )
        .toList();
    return TimetableCacheSnapshot(entries: entries, cachedAt: cachedAt);
  }
}
