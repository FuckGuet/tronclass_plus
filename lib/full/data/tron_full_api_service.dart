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
    final resp = await _client.put(
      _url('/api/user/name'),
      data: {'current_name': name, 'name': name},
    );
    _checkAuth(resp);
    return resp.statusCode == 200 || resp.statusCode == 201;
  }

  Future<bool> updateProfileEmail(
    String email, {
    String currentPassword = '',
  }) async {
    final body = <String, dynamic>{'email': email};
    if (currentPassword.isNotEmpty) {
      body['current_password'] = currentPassword;
    }
    final resp = await _client.put(_url('/api/user/email'), data: body);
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

  /// 更新用户头像（传入通过 `uploadAttachment(..., parentType: 'user_avatar')` 获取的 uploadId）。
  Future<String?> updateProfileAvatar(int uploadId) async {
    final resp = await _client.put(
      _url('/api/user/avatar'),
      data: {'original_id': uploadId},
    );
    _checkAuth(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('更新头像失败：HTTP ${resp.statusCode}');
    }
    final map = _asMap(resp.data);
    final url =
        map['avatar_big_url'] ??
        map['big_avatar'] ??
        map['bigAvatar'] ??
        map['avatar_small_url'] ??
        '';
    return url.toString();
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

  /// 对齐原版 `app.bd305f8d.js` `putRecentVisitedCourses`：
  /// 请求体必须是去重后的 `List<int>` 课程 ID 数组（当前访问置于首位）。
  Future<bool> recordCourseVisit(
    int courseId, {
    List<int>? existingCourseIds,
  }) async {
    try {
      List<int> baseIds;
      if (existingCourseIds != null) {
        baseIds = existingCourseIds;
      } else {
        try {
          final existing = await getRecentlyVisitedCourses();
          baseIds = existing.map((e) => e.id).toList();
        } catch (_) {
          baseIds = const [];
        }
      }
      final ordered = <int>[
        if (courseId > 0) courseId,
        ...baseIds.where((id) => id > 0 && id != courseId),
      ];
      if (ordered.isEmpty) return false;
      final resp = await _client.put(
        _url('/api/user/recently-visited-courses'),
        data: ordered,
      );
      _checkAuth(resp);
      return resp.statusCode == 200 || resp.statusCode == 204;
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {
      return false;
    }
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

  /// 获取当前进行中的签到/点名数量（隐藏模式下恒返回 0）。
  Future<int> getOngoingRollcallCount() async {
    if (FullModeConfig.isRollcallHidden) return 0;
    final resp = await _client.get(
      _url('/api/radar/rollcalls?api_version=1.1.0'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return 0;
    final list = _extractList(resp.data, const ['rollcalls']);
    return list.length;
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

  Future<bool> markActivityRead(
    int activityId, {
    int? uploadId,
    Map<String, dynamic>? extraData,
    bool throwOnError = false,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (uploadId != null && uploadId > 0) 'upload_id': uploadId,
        if (extraData != null) ...extraData,
      };
      final resp = await _client.post(
        _url('/api/course/activities-read/$activityId'),
        data: payload,
      );
      final ok =
          resp.statusCode == 200 ||
          resp.statusCode == 201 ||
          resp.statusCode == 204;
      if (!ok && throwOnError) {
        final map = _asMap(resp.data);
        final msg = (map['msg'] ?? map['message'] ?? '').toString().trim();
        throw Exception(
          msg.isNotEmpty ? msg : 'HTTP ${resp.statusCode ?? '未知错误'}',
        );
      }
      return ok;
    } on DioException catch (e) {
      if (throwOnError) {
        final map = _asMap(e.response?.data);
        final msg = (map['msg'] ?? map['message'] ?? '').toString().trim();
        if (msg.isNotEmpty) throw Exception(msg);
        final code = e.response?.statusCode;
        if (code != null) throw Exception('HTTP $code');
        throw Exception(e.message ?? '网络请求失败');
      }
      return false;
    } catch (_) {
      if (throwOnError) rethrow;
      return false;
    }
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

  String _guessMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return 'application/octet-stream';
  }

  /// 对齐原版畅课 `module 23343` 的两步上传协议（支持直传、S3 预签名、七牛），失败时回退至单步 multipart。
  Future<int?> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    String parentType = 'attachment',
  }) async {
    final mimeType = _guessMimeType(fileName);
    final mediaType = DioMediaType.parse(mimeType);

    // Step A: 创建上传元数据记录
    try {
      final metaResp = await _client.post(
        _url('/api/uploads'),
        data: {
          'name': fileName,
          'size': bytes.length,
          'parent_type': parentType,
        },
      );
      _checkAuth(metaResp);
      if (metaResp.statusCode == 200 || metaResp.statusCode == 201) {
        final map = _asMap(metaResp.data);
        final rawId = map['id'] ?? map['upload_id'];
        final id = rawId is num ? rawId.toInt() : int.tryParse('$rawId');
        final rawUploadUrl =
            (map['upload_url'] ?? map['url'] ?? '').toString().trim();

        if (id != null && id > 0) {
          if (rawUploadUrl.isNotEmpty) {
            final fullUploadUrl = rawUploadUrl.startsWith('http')
                ? rawUploadUrl
                : _url(rawUploadUrl);
            final storageType = (map['storage_type'] ?? '').toString();
            final transcoder = (map['transcoder'] ?? '').toString();
            final key = (map['key'] ?? '').toString();

            if (storageType == 'S3' && transcoder == 'WRPC') {
              final externalDio = Dio();
              final putResp = await externalDio.put<dynamic>(
                fullUploadUrl,
                data: Stream<List<int>>.fromIterable([bytes]),
                options: Options(
                  headers: {
                    'Content-Type': mimeType,
                    'Content-Length': bytes.length,
                  },
                  validateStatus: (s) => s != null && s < 400,
                ),
              );
              if (putResp.statusCode == null || putResp.statusCode! >= 400) {
                throw Exception('S3 上传失败：HTTP ${putResp.statusCode}');
              }
              try {
                await _client.post(_url('/api/uploads/$id/callback'));
              } catch (_) {
                try {
                  await _client.put(_url('/api/uploads/$id/uploaded'));
                } catch (_) {}
              }
            } else if (rawUploadUrl.contains('qiniup.com') ||
                rawUploadUrl.contains('up.qbox.me') ||
                rawUploadUrl.contains('qiniu.com')) {
              final tokenResp = await _client.get(
                _url('/api/uptoken'),
                queryParameters: {'key': key},
              );
              final tokenMap = _asMap(tokenResp.data);
              final upToken = (tokenMap['uptoken'] ?? '').toString();
              final externalDio = Dio();
              await externalDio.post<dynamic>(
                fullUploadUrl,
                data: FormData.fromMap({
                  'key': key,
                  'token': upToken,
                  'file': MultipartFile.fromBytes(
                    bytes,
                    filename: fileName,
                    contentType: mediaType,
                  ),
                }),
              );
            } else {
              final uploadResp = await _client.post<dynamic>(
                fullUploadUrl,
                data: FormData.fromMap({
                  'file': MultipartFile.fromBytes(
                    bytes,
                    filename: fileName,
                    contentType: mediaType,
                  ),
                }),
              );
              _checkAuth(uploadResp);
              try {
                await _client.put(_url('/api/uploads/$id/uploaded'));
              } catch (_) {}
            }
          }
          return id;
        }
      }
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {
      // 回退到旧版单步 multipart
    }

    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: fileName,
        contentType: mediaType,
      ),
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
    return int.tryParse('$id');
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
    final activityTitles = <int, String>{};

    // 1. 学生自查总评成绩（原版 `app.bd305f8d.js` getSelfScore）
    try {
      final resp = await _client.get(
        _url('/api/course/$courseId/student-self-score'),
      );
      _checkAuth(resp);
      if (resp.statusCode == 200) {
        final root = _asMap(resp.data);
        final selfMap = root['self_score'] is Map
            ? Map<String, dynamic>.from(root['self_score'] as Map)
            : root;
        totalScore = _tryDouble(
          selfMap['total_score'] ??
              selfMap['final_score'] ??
              selfMap['raw_score'] ??
              selfMap['score'],
        );
      }
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {}

    // 回退：部分学校/角色走 /api/course/:id/scores
    if (totalScore == null) {
      try {
        final resp = await _client.get(_url('/api/course/$courseId/scores'));
        _checkAuth(resp);
        if (resp.statusCode == 200) {
          final scores = _extractList(
            resp.data,
            const ['course_scores', 'scores'],
          );
          if (scores.isNotEmpty) {
            totalScore = _tryDouble(
              scores.first['total_score'] ??
                  scores.first['final_score'] ??
                  scores.first['score'],
            );
          }
        }
      } on TronClassAuthExpiredException {
        rethrow;
      } catch (_) {}
    }

    // 2. 成绩构成权重
    try {
      final resp = await _client.get(
        _url('/api/course/$courseId/score-percentages'),
      );
      if (resp.statusCode == 200) {
        final root = _asMap(resp.data);
        final target = root['score_percentages'] is Map
            ? Map<String, dynamic>.from(root['score_percentages'] as Map)
            : root['percentages'] is Map
            ? Map<String, dynamic>.from(root['percentages'] as Map)
            : root;
        target.forEach((k, v) {
          final parsed = _tryDouble(v);
          if (parsed != null) percentages[k] = parsed;
        });
      }
    } catch (_) {}

    // 3. 作业成绩（原版返回 { activities: [...], scores: [...] }）
    try {
      final resp = await _client.get(
        _url('/api/course/$courseId/homework-scores'),
      );
      if (resp.statusCode == 200) {
        final root = _asMap(resp.data);
        final hwTitles = <int, String>{};
        for (final act in _extractList(root, const ['activities'])) {
          final id = _asIntId(act['id']);
          final title = (act['title'] ?? act['name'] ?? '').toString().trim();
          if (id > 0 && title.isNotEmpty) {
            hwTitles[id] = title;
            activityTitles[id] = title;
          }
        }
        for (final row in _extractList(
          resp.data,
          const ['scores', 'homework_scores'],
        )) {
          final actId = _asIntId(row['homework_id'] ?? row['activity_id']);
          final title =
              (row['title'] ??
                      row['name'] ??
                      hwTitles[actId] ??
                      (actId > 0 ? '作业 #$actId' : '作业'))
                  .toString();
          items.add(
            TronScoreItem(
              title: title,
              category: '作业',
              score: _tryDouble(row['final_score'] ?? row['score']),
              percentage: _tryDouble(row['score_percentage']),
            ),
          );
        }
      }
    } catch (_) {}

    // 4. 测试成绩（优先 /api/courses/:id/exam-scores）
    try {
      var resp = await _client.get(_url('/api/courses/$courseId/exam-scores'));
      if (resp.statusCode != 200) {
        resp = await _client.get(_url('/api/course/$courseId/exam-scores'));
      }
      if (resp.statusCode == 200) {
        for (final row in _extractList(
          resp.data,
          const ['exam_scores', 'scores'],
        )) {
          final actId = _asIntId(row['activity_id'] ?? row['exam_id']);
          final title =
              (row['title'] ??
                      row['name'] ??
                      activityTitles[actId] ??
                      (actId > 0 ? '测试 #$actId' : '测试'))
                  .toString();
          items.add(
            TronScoreItem(
              title: title,
              category: '测试',
              score: _tryDouble(row['final_score'] ?? row['score']),
              percentage: _tryDouble(row['score_percentage']),
            ),
          );
        }
      }
    } catch (_) {}

    // 5. 其余学生端分项成绩（对齐 `app.bd305f8d.js` 与 `3936.cd9b0fb5.js`）
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/forum-scores',
      const ['forum_scores', 'scores'],
      '讨论',
      titleMap: activityTitles,
    );
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/rollcall-score',
      const ['rollcall_scores', 'scores'],
      '点名',
      fallbackPath: '/api/course/$courseId/rollcall-scores',
      titleMap: activityTitles,
    );
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/performance-score?isOriginalScore=true',
      const ['performance_scores', 'items', 'records'],
      '课堂表现',
      fallbackPath: '/api/course/$courseId/performance-score',
      titleMap: activityTitles,
    );
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/online-video-completeness/score',
      const ['online_video_scores', 'scores'],
      '视频',
      fallbackPath: '/api/course/$courseId/online-video-completeness/scores',
      titleMap: activityTitles,
    );
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/interaction-scores',
      const ['interaction_scores', 'scores'],
      '互动',
      titleMap: activityTitles,
    );
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/questionnaire-scores',
      const ['questionnaire_scores', 'scores'],
      '问卷',
      titleMap: activityTitles,
    );
    await _appendScoreCategory(
      items,
      '/api/course/$courseId/classroom-exam-scores',
      const ['classroom_scores', 'classroom_exam_scores', 'scores'],
      '随堂测试',
      titleMap: activityTitles,
    );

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

  int _asIntId(Object? value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  Future<void> _appendScoreCategory(
    List<TronScoreItem> items,
    String path,
    List<String> keys,
    String category, {
    String? fallbackPath,
    Map<int, String> titleMap = const {},
  }) async {
    try {
      var resp = await _client.get(_url(path));
      if (resp.statusCode != 200 && fallbackPath != null) {
        resp = await _client.get(_url(fallbackPath));
      }
      if (resp.statusCode != 200) return;
      final list = _extractList(resp.data, keys);
      if (list.isNotEmpty) {
        for (final row in list) {
          final actId = _asIntId(row['activity_id'] ?? row['id']);
          final title =
              (row['title'] ??
                      row['name'] ??
                      titleMap[actId] ??
                      (actId > 0 ? '$category #$actId' : category))
                  .toString();
          items.add(
            TronScoreItem(
              title: title,
              category: category,
              score: _tryDouble(row['final_score'] ?? row['score']),
              percentage: _tryDouble(row['score_percentage']),
            ),
          );
        }
      } else {
        final map = _asMap(resp.data);
        final single = _tryDouble(
          map['score'] ?? map['final_score'] ?? map['total_score'],
        );
        if (single != null) {
          items.add(
            TronScoreItem(
              title: '$category总分',
              category: category,
              score: single,
              percentage: _tryDouble(map['score_percentage']),
            ),
          );
        }
      }
    } catch (_) {}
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

  Future<TronCourse> getCourseOutline(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId'),
      queryParameters: {
        'fields':
            'id,name,second_name,course_code,cover,description,syllabus,'
            'credit,compulsory,start_date,end_date,archived,is_started,'
            'is_closed,department(id,name),academic_year(id,name),'
            'semester(id,name),instructors(id,name,email,avatar_big_url),'
            'course_attributes(teaching_class_name,data)',
      },
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      throw Exception('获取课程大纲失败：HTTP ${resp.statusCode}');
    }
    return TronCourse.fromJson(_asMap(resp.data));
  }

  Future<List<TronNavSettingItem>> getCourseNavSetting(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId/nav-setting'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['nav_setting', 'nav_settings', 'items'],
    ).map(TronNavSettingItem.fromJson).toList();
  }

  Future<Map<int, TronActivityRead>> getActivityReadsForUser(
    int courseId,
  ) async {
    final resp = await _client.get(
      _url('/api/course/$courseId/activity-reads-for-user'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const {};
    final list = _extractList(resp.data, const ['activity_reads', 'reads']);
    final map = <int, TronActivityRead>{};
    for (final raw in list) {
      final item = TronActivityRead.fromJson(raw);
      if (item.activityId > 0) map[item.activityId] = item;
    }
    return map;
  }

  Future<Map<int, Map<String, dynamic>>> getHomeworkSubmissionStatus(
    int courseId,
  ) async {
    final resp = await _client.get(
      _url('/api/course/$courseId/homework/submission-status'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const {};
    final map = <int, Map<String, dynamic>>{};
    final list = _extractList(
      resp.data,
      const ['homework_scores', 'submission_status', 'submissions', 'items'],
    );
    for (final row in list) {
      final rawId = row['activity_id'] ?? row['homework_id'] ?? row['id'];
      final id = rawId is num ? rawId.toInt() : int.tryParse('$rawId');
      if (id != null && id > 0) map[id] = row;
    }
    if (map.isEmpty && resp.data is Map) {
      _asMap(resp.data).forEach((k, v) {
        final id = int.tryParse(k);
        if (id != null && v is Map) {
          map[id] = Map<String, dynamic>.from(v);
        }
      });
    }
    return map;
  }

  Future<List<TronCourseRollcallRecord>> getCourseRollcallHistory(
    int courseId,
    int userId,
  ) async {
    Response resp;
    if (userId > 0) {
      resp = await _client.get(
        _url('/api/course/$courseId/student/$userId/rollcalls'),
      );
      _checkAuth(resp);
      if (resp.statusCode != 200) {
        resp = await _client.get(_url('/api/course/$courseId/rollcalls'));
        _checkAuth(resp);
      }
    } else {
      resp = await _client.get(_url('/api/course/$courseId/rollcalls'));
      _checkAuth(resp);
    }
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['rollcalls', 'student_rollcalls', 'items'],
    ).map(TronCourseRollcallRecord.fromJson).toList();
  }

  Future<List<TronInteractionItem>> getCourseInteractions(int courseId) async {
    final resp = await _client.get(_url('/api/courses/$courseId/interactions'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['interactions', 'items'],
    ).map(TronInteractionItem.fromJson).toList();
  }

  Future<List<TronCorrectionItem>> getCourseCorrectionBooks(
    int courseId,
  ) async {
    var resp = await _client.get(
      _url('/api/courses/$courseId/correction-books'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      resp = await _client.get(_url('/api/course/$courseId/subject-libs'));
      _checkAuth(resp);
    }
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['correction_books', 'corrections', 'subjects', 'items'],
    ).map(TronCorrectionItem.fromJson).toList();
  }

  Future<List<TronInclassReportItem>> getInclassReports(int courseId) async {
    final resp = await _client.get(
      _url('/api/course/$courseId/inclass-report'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['reports', 'inclass_reports', 'items'],
    ).map(TronInclassReportItem.fromJson).toList();
  }

  Future<Map<String, dynamic>> getInclassReportOverview(int reportId) async {
    final resp = await _client.get(
      _url('/api/inclass-report/$reportId/overview'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const {};
    return _asMap(resp.data);
  }

  Future<TronExamSubjectSummary?> getExamSubjectsSummary(int examId) async {
    final resp = await _client.get(
      _url('/api/exams/$examId/subjects-summary'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return null;
    return TronExamSubjectSummary.fromJson(_asMap(resp.data));
  }

  Future<List<TronModule>> getCourseModulesWithSyllabuses(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId'),
      queryParameters: {
        'fields': 'id,modules(id,name,sort,syllabuses(id,summary,module_id))',
      },
    );
    _checkAuth(resp);
    if (resp.statusCode == 200) {
      final list = _extractList(resp.data, const ['modules'])
          .map(TronModule.fromJson)
          .toList()
        ..sort((a, b) => a.sort.compareTo(b.sort));
      if (list.isNotEmpty) return list;
    }
    return getCourseModules(courseId);
  }

  Future<List<TronCourseEnrollment>> getCourseEnrollments(int courseId) async {
    var resp = await _client.get(_url('/api/courses/$courseId/enrollments'));
    _checkAuth(resp);
    if (resp.statusCode != 200) {
      resp = await _client.get(_url('/api/$courseId/enrollments'));
      _checkAuth(resp);
    }
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['enrollments', 'users', 'students'],
    ).map(TronCourseEnrollment.fromJson).toList();
  }

  Future<List<TronClassroomItem>> getClassroomList(int courseId) async {
    final resp = await _client.get(
      _url('/api/courses/$courseId/classroom-list'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(
      resp.data,
      const ['classrooms', 'classroom_list', 'activities'],
    ).map(TronClassroomItem.fromJson).toList();
  }

  Future<TronPerformanceSummary> getPerformanceScore(int courseId) async {
    final resp = await _client.get(
      _url('/api/course/$courseId/performance-score'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const TronPerformanceSummary();
    return TronPerformanceSummary.fromJson(_asMap(resp.data));
  }

  Future<List<TronExamSubmission>> getExamSubmissions(int examId) async {
    final resp = await _client.get(_url('/api/exams/$examId/submissions'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['submissions', 'list'])
        .map(TronExamSubmission.fromJson)
        .toList();
  }

  Future<Map<String, dynamic>> getQuestionnaireDetail(
    int questionnaireId,
  ) async {
    final resp = await _client.get(_url('/api/questionnaires/$questionnaireId'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return const {};
    return _asMap(resp.data);
  }

  Future<TronVoteDetail?> getVoteInfo(int voteId) async {
    final resp = await _client.get(_url('/api/votes/$voteId'));
    _checkAuth(resp);
    if (resp.statusCode != 200) return null;
    return TronVoteDetail.fromJson(_asMap(resp.data));
  }

  /// 返回 `null` 表示提交成功；非空字符串为服务端返回的错误提示。
  Future<String?> submitVote(int voteId, List<String> votes) async {
    final resp = await _client.post(
      _url('/api/votes/$voteId/vote'),
      data: {'votes': votes},
    );
    _checkAuth(resp);
    if (resp.statusCode == 200 ||
        resp.statusCode == 201 ||
        resp.statusCode == 204) {
      return null;
    }
    final map = _asMap(resp.data);
    final msg = (map['msg'] ?? map['message'] ?? '').toString().trim();
    return msg.isNotEmpty ? msg : '提交失败（HTTP ${resp.statusCode}）';
  }

  Future<Map<String, dynamic>> getInteractionResult(int interactionId) async {
    final resp = await _client.get(
      _url('/api/courses/interactions/$interactionId/result'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const {};
    return _asMap(resp.data);
  }

  Future<List<Map<String, dynamic>>> getFeedbackList(
    int feedbackActivityId,
  ) async {
    final resp = await _client.get(
      _url('/api/feedback-activities/$feedbackActivityId/feedbacks'),
    );
    _checkAuth(resp);
    if (resp.statusCode != 200) return const [];
    return _extractList(resp.data, const ['feedbacks', 'items']);
  }

  Future<bool> submitFeedback(int feedbackActivityId, String content) async {
    final resp = await _client.post(
      _url('/api/feedback-activities/$feedbackActivityId/feedbacks'),
      data: {'content': content},
    );
    _checkAuth(resp);
    return resp.statusCode == 200 ||
        resp.statusCode == 201 ||
        resp.statusCode == 204;
  }

  double? _tryDouble(Object? v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
