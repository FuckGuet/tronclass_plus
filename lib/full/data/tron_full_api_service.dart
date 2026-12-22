import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/model/tron_org.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/tronclass.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_models.dart';

/// 畅课完整功能 API 服务层（基于 apk-c 逆向契约，直接复用 `ChangkeClient` 多账号会话）。
class TronFullApiService {
  TronFullApiService({Dio? dio, TronOrg? org}) : _dio = dio, _org = org;

  final Dio? _dio;
  final TronOrg? _org;

  Dio get _client => _dio ?? ChangkeClient.instance.dio;
  TronOrg get _currentOrg => _org ?? AppOrg.current;

  String get _apiBase => _currentOrg.apiUrl.endsWith('/')
      ? _currentOrg.apiUrl.substring(0, _currentOrg.apiUrl.length - 1)
      : _currentOrg.apiUrl;

  String get _ntfBase {
    final raw = _currentOrg.ntfUrl;
    if (raw != null && raw.isNotEmpty) {
      return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
    }
    return '$_apiBase/ntf';
  }

  String _url(String path) => '$_apiBase$path';

  static const String _myCoursesFields =
      'id,name,second_name,course_code,department(id,name),grade(id,name),'
      'klass(id,name),assistants(id),instructor_assistants(id),course_type,'
      'cover,start_date,end_date,academic_year(id,name),semester(id,name),'
      'credit,compulsory,archived,instructors(id,name,email,avatar_small_url),'
      'course_attributes(teaching_class_name,data)';

  void _checkAuth(Response resp) {
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw const TronClassAuthExpiredException();
    }
  }

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return const {};
  }

  List<Map<String, dynamic>> _extractList(Object? data, List<String> keys) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    final map = _asMap(data);
    for (final k in keys) {
      final value = map[k];
      if (value is List) {
        return value
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

  // ==================== Profile & Org ====================

  Future<TronUserProfile> getProfile() async {
    final resp = await _client.get(
      _url('/api/profile'),
      options: Options(responseType: ResponseType.json),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取个人资料失败：HTTP ${resp.statusCode}');
    }
    return TronUserProfile.fromJson(_asMap(resp.data));
  }

  Future<bool> updateProfileName(String name) async {
    final resp = await _client.put(_url('/api/user/name'), data: {'name': name});
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<bool> updateProfileEmail(String email) async {
    final resp = await _client.put(
      _url('/api/user/email'),
      data: {'email': email},
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<bool> updateProfileMobile(String mobilePhone) async {
    final resp = await _client.put(
      _url('/api/user/mobile-phone'),
      data: {'mobile_phone': mobilePhone},
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<List<TronTermOption>> getAcademicYears() async {
    final resp = await _client.get(_url('/api/my-academic-years'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['academic_years', 'items'])
        .map(TronTermOption.fromJson)
        .toList();
  }

  Future<List<TronTermOption>> getSemesters() async {
    final resp = await _client.get(_url('/api/my-semesters'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['semesters', 'items'])
        .map(TronTermOption.fromJson)
        .toList();
  }

  // ==================== Courses ====================

  Future<List<TronCourse>> getRecentlyVisitedCourses() async {
    final resp = await _client.get(_url('/api/user/recently-visited-courses'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['visited_courses', 'courses'])
        .map(TronCourse.fromJson)
        .toList();
  }

  Future<void> recordCourseVisit(int courseId) async {
    try {
      await _client.put(
        _url('/api/user/recently-visited-courses'),
        data: {'course_id': courseId},
      );
    } catch (_) {}
  }

  Future<List<TronCourse>> getMyCourses({
    List<int>? academicYearIds,
    List<int>? semesterIds,
    String? keyword,
  }) async {
    final conditions = <String, dynamic>{};
    if (academicYearIds != null && academicYearIds.isNotEmpty) {
      conditions['academic_year_id'] = academicYearIds;
    }
    if (semesterIds != null && semesterIds.isNotEmpty) {
      conditions['semester_id'] = semesterIds;
    }
    if (keyword != null && keyword.trim().isNotEmpty) {
      conditions['keyword'] = keyword.trim();
    }
    final resp = await _client.post(
      _url('/api/my-courses'),
      data: {'conditions': conditions, 'fields': _myCoursesFields},
      options: Options(responseType: ResponseType.json),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取课程列表失败：HTTP ${resp.statusCode}');
    }
    return _extractList(resp.data, const ['courses'])
        .map(TronCourse.fromJson)
        .toList();
  }

  Future<TronCourse> getCourseDetail(int courseId) async {
    final resp = await _client.get(_url('/api/courses/$courseId'));
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取课程详情失败：HTTP ${resp.statusCode}');
    }
    return TronCourse.fromJson(_asMap(resp.data));
  }

  Future<bool> joinCourseByAccessCode(String accessCode) async {
    final code = accessCode.trim();
    if (code.isEmpty) return false;
    final resp = await _client.post(_url('/api/course/enrollments/join/$code'));
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  // ==================== Todos ====================

  Future<List<TronTodoItem>> getTodos() async {
    final resp = await _client.get(_url('/api/todos'));
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取待办列表失败：HTTP ${resp.statusCode}');
    }
    final items = _extractList(resp.data, const ['todo_list', 'todos'])
        .map(TronTodoItem.fromJson)
        .toList();
    if (FullModeConfig.isRollcallHidden) {
      return items.where((e) => !FullModeConfig.isRollcallType(e.type)).toList();
    }
    return items;
  }

  // ==================== Timetable ====================

  Future<List<TronTimetableEntry>> getTimetableForDate(
    DateTime date, {
    String keyword = '',
  }) async {
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final conditions = jsonEncode({
      'keyword': keyword,
      'course_date': dateStr,
      'sort_rule': 'time_table_sort_rule',
    });

    final entries = <TronTimetableEntry>[];
    try {
      final resp = await _client.get(
        _url('/api/my-courses'),
        queryParameters: {'conditions': conditions},
      );
      _checkAuth(resp);
      if (resp.statusCode == 200) {
        final courses = _extractList(resp.data, const ['courses'])
            .map(TronCourse.fromJson)
            .toList();
        for (final c in courses) {
          if (c.timetableSessions.isNotEmpty) {
            entries.addAll(c.timetableSessions);
          } else {
            entries.add(
              TronTimetableEntry(
                courseId: c.id,
                courseName: c.name,
                instructor: c.instructorsText,
                date: date,
                source: 'my-courses',
              ),
            );
          }
        }
      }
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {}

    return entries;
  }

  Future<List<TronTimetableEntry>> getCourseTimetables(
    int courseId, {
    String? courseName,
    DateTime? date,
  }) async {
    final d = date ?? DateTime.now();
    final currentDate =
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')} 00:00:00';
    final resp = await _client.get(
      _url('/api/courses/$courseId/timetables'),
      queryParameters: {'current_date': currentDate},
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['timetables', 'items'])
        .map(
          (e) => TronTimetableEntry.fromJson(
            e,
            courseId: courseId,
            courseName: courseName,
          ),
        )
        .toList();
  }

  // ==================== Notifications & Bulletins ====================

  Future<List<TronNotificationItem>> getNotifications({
    required int userId,
    int limit = 20,
    int offset = 0,
    List<String> types = const [],
  }) async {
    final qp = <String, dynamic>{
      'limit': limit,
      'offset': offset,
      'additionalFields': 'unread_count',
    };
    if (types.isNotEmpty) {
      qp['types'] = types;
    }
    final resp = await _client.get(
      '$_ntfBase/users/$userId/notifications',
      queryParameters: qp,
      options: Options(listFormat: ListFormat.multi),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    final list = _extractList(resp.data, const ['notifications', 'items'])
        .map(TronNotificationItem.fromJson)
        .toList();
    if (FullModeConfig.isRollcallHidden) {
      return list
          .where(
            (n) => !FullModeConfig.isRollcallNotification(
              type: n.type,
              category: n.categoryLabel,
            ),
          )
          .toList();
    }
    return list;
  }

  Future<int> getUnreadNotificationCount(int userId) async {
    try {
      final resp = await _client.get(
        '$_ntfBase/users/$userId/notifications/unread-count',
      );
      if (resp.statusCode != 200) return 0;
      final map = _asMap(resp.data);
      final count = map['unread_count'];
      return count is num ? count.toInt() : 0;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> markNotificationsRead(
    int userId, {
    List<String> types = const [],
  }) async {
    final qp = types.isEmpty ? null : <String, dynamic>{'types': types};
    final resp = await _client.post(
      '$_ntfBase/users/$userId/notifications/read',
      queryParameters: qp,
      options: Options(listFormat: ListFormat.multi),
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<List<TronBulletin>> getOrgBulletins() async {
    final resp = await _client.get(_url('/api/org-bulletin/bulletins'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['bulletins'])
        .map(TronBulletin.fromJson)
        .toList();
  }

  Future<void> markOrgBulletinRead(int bulletinId) async {
    try {
      await _client.post(_url('/api/org-bulletin/bulletins/$bulletinId/read'));
    } catch (_) {}
  }

  Future<List<TronBulletin>> getCourseBulletins(int courseId) async {
    final resp = await _client.get(_url('/api/courses/$courseId/bulletins'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['bulletins'])
        .map(TronBulletin.fromJson)
        .toList();
  }

  Future<void> markCourseBulletinRead(int bulletinId) async {
    try {
      await _client.post(_url('/api/bulletins/$bulletinId/read'));
    } catch (_) {}
  }

  // ==================== Modules & Activities ====================

  Future<List<TronModule>> getCourseModules(int courseId) async {
    final resp = await _client.get(_url('/api/courses/$courseId/modules'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    final list = _extractList(resp.data, const ['modules'])
        .map(TronModule.fromJson)
        .toList();
    list.sort((a, b) => a.sort.compareTo(b.sort));
    return list;
  }

  Future<List<TronActivity>> getCourseActivities(int courseId) async {
    final resp = await _client.get(_url('/api/courses/$courseId/activities'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    final list = _extractList(resp.data, const ['activities'])
        .map(TronActivity.fromJson)
        .toList();
    if (FullModeConfig.isRollcallHidden) {
      return list.where((e) => !FullModeConfig.isRollcallType(e.type)).toList();
    }
    return list;
  }

  Future<TronActivity> getActivityDetail(int activityId) async {
    final resp = await _client.get(_url('/api/activities/$activityId'));
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取活动详情失败：HTTP ${resp.statusCode}');
    }
    return TronActivity.fromJson(_asMap(resp.data));
  }

  Future<void> markActivityRead(int activityId) async {
    try {
      await _client.post(_url('/api/course/activities-read/$activityId'));
    } catch (_) {}
  }

  Future<String?> getUploadDownloadUrl(int uploadId) async {
    try {
      final resp = await _client.get(_url('/api/uploads/$uploadId'));
      if (resp.statusCode == 200) {
        final map = _asMap(resp.data);
        final u = map['url'] ?? map['download_url'];
        if (u is String && u.isNotEmpty) return u;
      }
    } catch (_) {}
    return _url('/api/uploads/$uploadId/blob');
  }

  Future<Uint8List> downloadBytes(String url) async {
    final fullUrl = url.startsWith('http') ? url : _url(url);
    final resp = await _client.get<List<int>>(
      fullUrl,
      options: Options(responseType: ResponseType.bytes),
    );
    _checkAuth(resp);
    final data = resp.data;
    if (resp.statusCode != 200 || data == null) {
      throw Exception('下载失败：HTTP ${resp.statusCode}');
    }
    return Uint8List.fromList(data);
  }

  // ==================== Homework ====================

  Future<List<TronActivity>> getHomeworkList(
    int courseId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId/homework-activities'),
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['homework_activities', 'activities'])
        .map(TronActivity.fromJson)
        .toList();
  }

  Future<List<TronSubmission>> getHomeworkSubmissions(
    int activityId,
    int userId,
  ) async {
    final resp = await _client.get(
      _url('/api/activities/$activityId/students/$userId/submission_list'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['submissions', 'list'])
        .map(TronSubmission.fromJson)
        .toList();
  }

  Future<int?> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
      'name': fileName,
    });
    final resp = await _client.post(_url('/api/uploads'), data: form);
    _checkAuth(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('上传附件失败：HTTP ${resp.statusCode}');
    }
    final map = _asMap(resp.data);
    final id = map['id'] ?? map['upload_id'];
    if (id is num) return id.toInt();
    return null;
  }

  Future<bool> submitHomework({
    required int activityId,
    required String comment,
    List<int> uploadIds = const [],
    bool isDraft = false,
  }) async {
    final resp = await _client.post(
      _url('/api/course/activities/$activityId/submissions'),
      data: {
        'comment': comment,
        'uploads': uploadIds,
        'is_draft': isDraft,
      },
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  // ==================== Exams ====================

  Future<List<TronExam>> getExamList(
    int courseId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    var resp = await _client.get(
      _url('/api/courses/$courseId/exam-list'),
      queryParameters: {'page': page, 'page_size': pageSize},
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      resp = await _client.get(_url('/api/courses/$courseId/exams'));
      _checkAuth(resp);
    }
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['exams', 'exam_list'])
        .map(TronExam.fromJson)
        .toList();
  }

  Future<TronExam> getExamDetail(int examId) async {
    final resp = await _client.get(_url('/api/exams/$examId'));
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取测验详情失败：HTTP ${resp.statusCode}');
    }
    return TronExam.fromJson(_asMap(resp.data));
  }

  // ==================== Forums ====================

  Future<List<TronTopicCategory>> getTopicCategories(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId/topic-categories'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['topic_categories', 'categories'])
        .map(TronTopicCategory.fromJson)
        .toList();
  }

  Future<List<TronTopic>> getTopicsByCategory(
    int categoryId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    final resp = await _client.get(
      _url('/api/forum/categories/$categoryId'),
      queryParameters: {
        'page': page,
        'page_size': pageSize,
        'fields':
            'id,title,created_at,content,like_count,reply_count,'
            'unread_reply_count,current_user_liked,uploads,category_id,'
            'created_by(id,name,avatar_big_url)',
      },
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    final map = _asMap(resp.data);
    final result = map['result'];
    return _extractList(result ?? resp.data, const ['topics'])
        .map(TronTopic.fromJson)
        .toList();
  }

  Future<TronTopic> getTopicDetail(int topicId) async {
    final resp = await _client.get(_url('/api/topics/$topicId'));
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取讨论详情失败：HTTP ${resp.statusCode}');
    }
    return TronTopic.fromJson(_asMap(resp.data));
  }

  Future<bool> createTopic({
    required int categoryId,
    required String title,
    required String content,
  }) async {
    final resp = await _client.post(
      _url('/api/topics'),
      data: {
        'category_id': categoryId,
        'title': title,
        'content': content,
      },
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<bool> replyTopic({
    required int topicId,
    required String content,
  }) async {
    final resp = await _client.post(
      _url('/api/topics/$topicId/replies'),
      data: {'content': content},
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<bool> likeTopic(int topicId) async {
    final resp = await _client.post(_url('/api/topics/$topicId/likes'));
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  // ==================== Scores ====================

  Future<TronCourseScoreSummary> getCourseScoreSummary(int courseId) async {
    double? totalScore;
    double? completeness;
    final percentages = <String, double>{};
    final items = <TronScoreItem>[];

    try {
      final resp = await _client.get(_url('/api/course/$courseId/scores'));
      _checkAuth(resp);
      if (resp.statusCode == 200) {
        final scores = _extractList(resp.data, const ['course_scores', 'scores']);
        if (scores.isNotEmpty) {
          final raw = scores.first['score'] ?? scores.first['final_score'];
          if (raw is num) totalScore = raw.toDouble();
        }
      }
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {}

    try {
      final resp = await _client.get(
        _url('/api/course/$courseId/score-percentages'),
      );
      if (resp.statusCode == 200) {
        final map = _asMap(resp.data);
        map.forEach((k, v) {
          if (v is num) percentages[k] = v.toDouble();
        });
      }
    } catch (_) {}

    try {
      final resp = await _client.get(
        _url('/api/course/$courseId/homework-scores'),
      );
      if (resp.statusCode == 200) {
        for (final row in _extractList(resp.data, const ['homework_scores'])) {
          items.add(
            TronScoreItem(
              title: (row['title'] ?? row['name'] ?? '作业').toString(),
              category: '作业',
              score: _tryDouble(row['final_score'] ?? row['score']),
              percentage: _tryDouble(row['score_percentage']),
            ),
          );
        }
      }
    } catch (_) {}

    try {
      final resp = await _client.get(
        _url('/api/courses/$courseId/exam-scores'),
      );
      if (resp.statusCode == 200) {
        for (final row in _extractList(resp.data, const ['exam_scores'])) {
          items.add(
            TronScoreItem(
              title: (row['title'] ?? row['name'] ?? '测验').toString(),
              category: '测验',
              score: _tryDouble(row['final_score'] ?? row['score']),
              percentage: _tryDouble(row['score_percentage']),
            ),
          );
        }
      }
    } catch (_) {}

    try {
      final resp = await _client.get(
        _url('/api/courses/$courseId/learning-status'),
      );
      if (resp.statusCode == 200) {
        final map = _asMap(resp.data);
        completeness = _tryDouble(
          map['completeness'] ?? map['progress'] ?? map['rate'],
        );
      }
    } catch (_) {}

    return TronCourseScoreSummary(
      totalScore: totalScore,
      percentages: percentages,
      items: items,
      completenessRate: completeness,
    );
  }

  // ==================== Groups, Questionnaires & Live ====================

  Future<List<TronGroupSet>> getGroupSets(int courseId) async {
    final resp = await _client.get(_url('/api/courses/$courseId/group-sets'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['group_sets'])
        .map(TronGroupSet.fromJson)
        .toList();
  }

  Future<List<TronGroup>> getGroups(int groupSetId) async {
    final resp = await _client.get(_url('/api/group-sets/$groupSetId/groups'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['groups'])
        .map(TronGroup.fromJson)
        .toList();
  }

  Future<bool> joinGroup(int groupId) async {
    final resp = await _client.post(_url('/api/groups/$groupId/join'));
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<bool> leaveGroup(int groupId) async {
    final resp = await _client.delete(_url('/api/groups/$groupId/leave'));
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 204;
  }

  Future<List<TronActivity>> getQuestionnaires(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId/questionnaire-list'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['questionnaires', 'activities'])
        .map(TronActivity.fromJson)
        .toList();
  }

  Future<List<TronLiveActivity>> getLiveActivities(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId/live-activities'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['live_activities', 'lives'])
        .map(TronLiveActivity.fromJson)
        .toList();
  }

  double? _tryDouble(Object? v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
