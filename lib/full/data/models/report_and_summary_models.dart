part of '../tron_full_models.dart';

class TronCorrectionItem {
  const TronCorrectionItem({
    required this.id,
    required this.title,
    this.subjectType = '',
    this.content = '',
    this.answer = '',
    this.analysis = '',
    this.createdAt,
  });

  final int id;
  final String title;
  final String subjectType;
  final String content;
  final String answer;
  final String analysis;
  final DateTime? createdAt;

  factory TronCorrectionItem.fromJson(Map<String, dynamic> json) {
    final subj = json['subject'] is Map
        ? Map<String, dynamic>.from(json['subject'] as Map)
        : json;
    return TronCorrectionItem(
      id: _asInt(json['id'] ?? subj['id']),
      title: _asString(
        json['title'],
        fallback: _asString(subj['title'], fallback: '练习题'),
      ),
      subjectType: _asString(
        subj['type'],
        fallback: _asString(json['subject_type']),
      ),
      content: _asString(
        subj['description'],
        fallback: _asString(json['content']),
      ),
      answer: _asString(
        subj['answer'],
        fallback: _asString(json['correct_answer']),
      ),
      analysis: _asString(
        subj['note'],
        fallback: _asString(subj['analysis']),
      ),
      createdAt: _parseDate(json['created_at'] ?? json['updated_at']),
    );
  }
}

class TronInclassReportItem {
  const TronInclassReportItem({
    required this.id,
    required this.title,
    this.createdAt,
    this.status = '',
    this.summary = '',
    this.attendanceRate,
  });

  final int id;
  final String title;
  final DateTime? createdAt;
  final String status;
  final String summary;
  final double? attendanceRate;

  factory TronInclassReportItem.fromJson(Map<String, dynamic> json) =>
      TronInclassReportItem(
        id: _asInt(json['id']),
        title: _asString(
          json['title'],
          fallback: _asString(json['name'], fallback: '课堂报告'),
        ),
        createdAt: _parseDate(json['created_at'] ?? json['start_time']),
        status: _asString(json['status']),
        summary: _asString(json['summary']),
        attendanceRate: _tryDouble(json['attendance_rate']),
      );
}

class TronExamSubjectSummary {
  const TronExamSubjectSummary({
    required this.totalCount,
    this.totalScore,
    this.typeCounts = const {},
  });

  final int totalCount;
  final double? totalScore;
  final Map<String, int> typeCounts;

  factory TronExamSubjectSummary.fromJson(Map<String, dynamic> json) {
    final counts = <String, int>{};
    var total = 0;
    final rawTypes =
        json['types'] ?? json['type_counts'] ?? json['subjects_summary'];
    if (rawTypes is Map) {
      rawTypes.forEach((k, v) {
        final n = _asInt(v);
        if (n > 0) {
          counts[k.toString()] = n;
          total += n;
        }
      });
    } else if (rawTypes is List) {
      for (final item in rawTypes) {
        if (item is Map) {
          final key = _asString(item['type'] ?? item['name']);
          final n = _asInt(item['count'] ?? item['num']);
          if (key.isNotEmpty && n > 0) {
            counts[key] = n;
            total += n;
          }
        }
      }
    }
    final explicitCount = _tryInt(json['total_count'] ?? json['subjects_count']);
    return TronExamSubjectSummary(
      totalCount: explicitCount ?? total,
      totalScore: _tryDouble(json['total_score'] ?? json['full_score']),
      typeCounts: counts,
    );
  }
}

String _activityTypeLabel(String type) {
  switch (type.toLowerCase()) {
    case 'homework':
      return '作业';
    case 'exam':
      return '测验';
    case 'classroom':
      return '课堂测验';
    case 'questionnaire':
      return '问卷';
    case 'forum':
      return '讨论';
    case 'material':
      return '资料';
    case 'page':
      return '页面';
    case 'online_video':
      return '视频';
    case 'web_link':
      return '外链';
    case 'scorm':
      return 'SCORM';
    case 'lams':
      return 'LAMS';
    case 'virtual_experiment':
      return '虚拟实验';
    case 'programming_exercise':
    case 'lti_tool':
      return '编程/工具';
    case 'chinamcloud_live':
    case 'live':
      return '直播';
    default:
      if (type.toLowerCase().contains('rollcall')) return '签到';
      return type.isEmpty ? '活动' : type;
  }
}

String _asString(Object? value, {String fallback = ''}) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  return s.isEmpty ? fallback : s;
}

int _asInt(Object? value, {int fallback = 0}) => _tryInt(value) ?? fallback;

int? _tryInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double? _tryDouble(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

DateTime? _parseDate(Object? value) {
  if (value == null) return null;
  final raw = value.toString().trim();
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

String _formatTimeOnly(String raw) {
  if (raw.isEmpty) return '';
  final dt = DateTime.tryParse(raw)?.toLocal();
  if (dt != null) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
  final match = RegExp(r'(\d{1,2}:\d{2})').firstMatch(raw);
  return match?.group(1) ?? raw;
}
