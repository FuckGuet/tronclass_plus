part of '../tron_full_api_service.dart';

mixin _TronProfileAndCoursesApi on _TronFullApiBase {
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
    final path = '$_ntfBase/users/$userId/notifications/read';
    var resp = await _client.post(
      path,
      queryParameters: qp,
      options: Options(
        listFormat: ListFormat.multi,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    _checkAuth(resp);
    if (resp.statusCode == 405) {
      resp = await _client.put(
        path,
        queryParameters: qp,
        options: Options(
          listFormat: ListFormat.multi,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      _checkAuth(resp);
    }
    return resp.statusCode != null &&
        resp.statusCode! >= 200 &&
        resp.statusCode! < 300;
  }

  Future<bool> markNotificationItemRead(
    int userId,
    String notificationId,
  ) async {
    final id = notificationId.trim();
    if (id.isEmpty) return false;
    final path = '$_ntfBase/users/$userId/notifications/$id/read';
    try {
      var resp = await _client.post(
        path,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (resp.statusCode == 405) {
        resp = await _client.put(
          path,
          options: Options(
            validateStatus: (status) => status != null && status < 500,
          ),
        );
      }
      return resp.statusCode != null &&
          resp.statusCode! >= 200 &&
          resp.statusCode! < 300;
    } catch (_) {
      return false;
    }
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

}
