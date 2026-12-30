part of '../tron_full_api_service.dart';

mixin _TronModulesAndAssessmentsApi on _TronFullApiBase {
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

  Future<List<TronHomeworkInterScore>> getHomeworkInterScores(
    int activityId,
  ) async {
    try {
      final resp = await _client.get(
        _url('/api/homework/$activityId/inter-scores'),
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      _checkAuth(resp);
      if (resp.statusCode == 403 || resp.statusCode == 404) return const [];
      if (resp.statusCode != 200) return const [];
      return _extractList(
        resp.data,
        const ['inter_scores', 'items', 'list'],
      ).map(TronHomeworkInterScore.fromJson).toList();
    } on TronClassAuthExpiredException {
      rethrow;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> submitHomeworkInterScore({
    required int interScoreId,
    required double score,
    String comment = '',
  }) async {
    final resp = await _client.put(
      _url('/api/inter-scores/$interScoreId'),
      data: {'score': score, 'comment': comment},
      options: Options(
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    _checkAuth(resp);
    return resp.statusCode != null &&
        resp.statusCode! >= 200 &&
        resp.statusCode! < 300;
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

}
