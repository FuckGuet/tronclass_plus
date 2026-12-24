import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/data/tron_full_models.dart';

class ScoreDiffResult {
  const ScoreDiffResult({
    required this.changedCount,
    required this.changedTitles,
  });

  static const empty = ScoreDiffResult(changedCount: 0, changedTitles: []);

  final int changedCount;
  final List<String> changedTitles;
}

class ScoreSnapshotStorage {
  ScoreSnapshotStorage._();

  static String _storageKey(String accountKey, int courseId) =>
      'score_snapshot_${accountKey}_$courseId';

  static Map<String, String> _serializeSummary(TronCourseScoreSummary summary) {
    final snapshot = <String, String>{};
    if (summary.totalScore != null) {
      snapshot['__total__'] = summary.totalScore!.toStringAsFixed(2);
    }
    for (final item in summary.items) {
      final key = '${item.category}|${item.title}';
      final val = item.score?.toStringAsFixed(2) ??
          item.percentage?.toStringAsFixed(2) ??
          '';
      snapshot[key] = val;
    }
    return snapshot;
  }

  /// 对比并更新课程成绩快照。首次无历史快照时仅保存，返回 changedCount = 0。
  static Future<ScoreDiffResult> compareAndSave(
    String accountKey,
    int courseId,
    TronCourseScoreSummary summary,
  ) async {
    final key = _storageKey(accountKey, courseId);
    final rawPrev = networkCacheStorage.read<Map>(key);
    final current = _serializeSummary(summary);
    await networkCacheStorage.write(key, current);

    if (rawPrev == null) return ScoreDiffResult.empty;

    final prev = rawPrev.map((k, v) => MapEntry('$k', '$v'));
    final changed = <String>[];
    for (final entry in current.entries) {
      if (entry.value.isEmpty) continue;
      if (prev[entry.key] != entry.value) {
        if (entry.key == '__total__') {
          changed.add('总评成绩');
        } else {
          final sep = entry.key.indexOf('|');
          changed.add(sep >= 0 ? entry.key.substring(sep + 1) : entry.key);
        }
      }
    }
    return ScoreDiffResult(changedCount: changed.length, changedTitles: changed);
  }
}
