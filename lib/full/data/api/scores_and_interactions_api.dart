part of '../tron_full_api_service.dart';

mixin _TronScoresAndInteractionsApi
    on
        _TronFullApiBase,
        _TronProfileAndCoursesApi,
        _TronModulesAndAssessmentsApi {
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

  Future<List<Map<String, dynamic>>> getOngoingInteractions(
    int courseId,
  ) async {
    try {
      final resp = await _client.get(
        _url('/api/courses/$courseId/interactions/is-ongoing'),
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      _checkAuth(resp);
      if (resp.statusCode != 200) return const [];
      return _extractList(
        resp.data,
        const ['interactions', 'items', 'data'],
      );
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {
      return const [];
    }
  }

  Future<({bool ok, String message})> submitRaceAnswer(
    int interactionId,
    int userId,
  ) async {
    try {
      final resp = await _client.post(
        _url('/api/courses/student-interactions/$interactionId'),
        data: {'student_id': userId},
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      _checkAuth(resp);
      final code = resp.statusCode ?? 0;
      if (code >= 200 && code < 300) {
        return (ok: true, message: '抢答成功');
      }
      final map = _asMap(resp.data);
      final msg = (map['message'] ?? map['error'] ?? map['msg'] ?? '')
          .toString()
          .trim();
      return (
        ok: false,
        message: msg.isNotEmpty ? msg : '抢答失败（HTTP $code）',
      );
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (e) {
      return (ok: false, message: '抢答失败：$e');
    }
  }

  Future<Map<String, dynamic>?> getDanmuConfig(int courseId) async {
    try {
      final resp = await _client.get(
        _url('/api/courses/danmu/$courseId/config'),
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      _checkAuth(resp);
      if (resp.statusCode != 200) return null;
      final map = _asMap(resp.data);
      return map.isEmpty ? null : map;
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  String _normalizeDanmuEndpoint(String server, int interactionId) {
    final trimmed = server.trim();
    final base = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    final full = '$base/danmus/interaction-$interactionId';
    return full.startsWith('http://') || full.startsWith('https://')
        ? full
        : _url(full);
  }

  Future<List<Map<String, dynamic>>> getDanmuList({
    required String server,
    required String token,
    required int interactionId,
  }) async {
    try {
      final url = _normalizeDanmuEndpoint(server, interactionId);
      final resp = await _client.get(
        url,
        options: Options(
          headers: {
            if (token.trim().isNotEmpty) 'Authorization': 'Bearer $token',
          },
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (resp.statusCode != 200) return const [];
      return _extractList(
        resp.data,
        const ['danmus', 'messages', 'items', 'data'],
      );
    } catch (_) {
      return const [];
    }
  }

  Future<bool> sendDanmu({
    required String server,
    required String token,
    required int interactionId,
    required String content,
  }) async {
    try {
      final url = _normalizeDanmuEndpoint(server, interactionId);
      final resp = await _client.post(
        url,
        data: {'content': content},
        options: Options(
          headers: {
            if (token.trim().isNotEmpty) 'Authorization': 'Bearer $token',
          },
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final code = resp.statusCode ?? 0;
      return code >= 200 && code < 300;
    } catch (_) {
      return false;
    }
  }

  double? _tryDouble(Object? v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
