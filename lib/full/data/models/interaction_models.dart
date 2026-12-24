part of '../tron_full_models.dart';

class TronCourseEnrollment {
  const TronCourseEnrollment({
    required this.id,
    required this.name,
    this.userNo = '',
    this.avatarUrl = '',
    this.role = '',
    this.departmentName = '',
  });

  final int id;
  final String name;
  final String userNo;
  final String avatarUrl;
  final String role;
  final String departmentName;

  bool get isInstructor {
    final lower = role.toLowerCase();
    return lower.contains('instructor') || lower.contains('lecturer');
  }

  String get roleLabel {
    final lower = role.toLowerCase();
    if (lower.contains('assistant')) return '助教';
    if (lower.contains('instructor') || lower.contains('lecturer')) {
      return '授课教师';
    }
    return '学生';
  }

  factory TronCourseEnrollment.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : json;
    final dept = userObj['department'] ?? json['department'];
    final roles = json['roles'];
    String role = _asString(json['role']);
    if (role.isEmpty && roles is List && roles.isNotEmpty) {
      role = roles.first.toString();
    }
    return TronCourseEnrollment(
      id: _asInt(userObj['id'] ?? json['user_id'] ?? json['id']),
      name: _asString(
        userObj['name'],
        fallback: _asString(userObj['user_no'], fallback: '未命名成员'),
      ),
      userNo: _asString(userObj['user_no']),
      avatarUrl: _asString(
        userObj['avatar_small_url'],
        fallback: _asString(userObj['avatar_big_url']),
      ),
      role: role,
      departmentName: dept is Map ? _asString(dept['name']) : '',
    );
  }
}

class TronClassroomItem {
  const TronClassroomItem({
    required this.id,
    required this.title,
    this.status = '',
    this.startTime,
    this.endTime,
    this.score,
    this.submitted = false,
  });

  final int id;
  final String title;
  final String status;
  final DateTime? startTime;
  final DateTime? endTime;
  final double? score;
  final bool submitted;

  String get effectiveStatus {
    final lower = status.toLowerCase();
    if (lower == 'start' || lower == 'in_progress' || lower == 'ongoing') {
      return 'start';
    }
    if (lower == 'finish' ||
        lower == 'finished' ||
        lower == 'ended' ||
        lower == 'closed') {
      return 'finish';
    }
    if (lower == 'none' || lower == 'not_start' || lower == 'waiting') {
      return 'none';
    }
    if (endTime != null && endTime!.isBefore(DateTime.now())) {
      return 'finish';
    }
    return 'start';
  }

  bool get isOngoing => effectiveStatus == 'start';
  bool get isEnded => effectiveStatus == 'finish';

  String get statusLabel {
    if (submitted) return '已提交';
    switch (effectiveStatus) {
      case 'start':
        return '进行中';
      case 'finish':
        return '已结束';
      case 'none':
        return '未开始';
      default:
        return '进行中';
    }
  }

  factory TronClassroomItem.fromJson(Map<String, dynamic> json) =>
      TronClassroomItem(
        id: _asInt(json['id']),
        title: _asString(json['title'], fallback: '随堂测试'),
        status: _asString(json['status']),
        startTime: _parseDate(json['start_time'] ?? json['created_at']),
        endTime: _parseDate(json['end_time']),
        score: _tryDouble(json['final_score'] ?? json['score']),
        submitted: json['submitted'] == true || json['is_submitted'] == true,
      );
}

class TronPerformanceRecord {
  const TronPerformanceRecord({
    required this.title,
    this.score,
    this.createdAt,
    this.comment = '',
  });

  final String title;
  final double? score;
  final DateTime? createdAt;
  final String comment;

  factory TronPerformanceRecord.fromJson(Map<String, dynamic> json) =>
      TronPerformanceRecord(
        title: _asString(
          json['title'],
          fallback: _asString(json['name'], fallback: '课堂表现记录'),
        ),
        score: _tryDouble(json['score'] ?? json['final_score']),
        createdAt: _parseDate(json['created_at'] ?? json['date']),
        comment: _asString(json['comment'], fallback: _asString(json['note'])),
      );
}

class TronPerformanceSummary {
  const TronPerformanceSummary({
    this.totalScore,
    this.items = const [],
  });

  final double? totalScore;
  final List<TronPerformanceRecord> items;

  factory TronPerformanceSummary.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['records'] ?? json['details'];
    return TronPerformanceSummary(
      totalScore: _tryDouble(
        json['score'] ?? json['total_score'] ?? json['performance_score'],
      ),
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (e) => TronPerformanceRecord.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

class TronExamSubmission {
  const TronExamSubmission({
    required this.id,
    this.score,
    this.finalScore,
    this.submittedAt,
    this.status = '',
  });

  final int id;
  final double? score;
  final double? finalScore;
  final DateTime? submittedAt;
  final String status;

  factory TronExamSubmission.fromJson(Map<String, dynamic> json) =>
      TronExamSubmission(
        id: _asInt(json['id']),
        score: _tryDouble(json['score']),
        finalScore: _tryDouble(json['final_score']),
        submittedAt: _parseDate(json['submitted_at'] ?? json['created_at']),
        status: _asString(json['status']),
      );
}

class TronNavSettingItem {
  const TronNavSettingItem({
    required this.type,
    required this.parent,
    this.disabled = false,
  });

  final String type;
  final String parent;
  final bool disabled;

  String get normalizedKey {
    switch (type) {
      case 'correction-books':
      case 'correction_books':
        return 'correctionBooks';
      case 'live_activities':
        return 'liveActivities';
      case 'live_record':
        return 'liveRecord';
      case 'inclass_report':
        return 'inclassReport';
      case 'classroom_report':
        return 'classroomReport';
      case 'knowledge_graph':
        return 'knowledgeGraph';
      case 'lams_lesson':
      case 'virtual_experiment':
        return 'lamsLesson';
      case 'teaching_plan':
        return 'teachingPlan';
      case 'other_resources':
        return 'otherResources';
      case 'micro_review':
        return 'microReview';
      case 'ouya_review':
        return 'ouyaReview';
      case 'medical_image':
        return 'medicalImage';
      default:
        return type;
    }
  }

  factory TronNavSettingItem.fromJson(Map<String, dynamic> json) =>
      TronNavSettingItem(
        type: _asString(json['type']),
        parent: _asString(json['parent']),
        disabled: json['disabled'] == true,
      );
}

class TronActivityRead {
  const TronActivityRead({
    required this.activityId,
    required this.completeness,
  });

  final int activityId;
  final String completeness;

  bool get isFull => completeness.toLowerCase() == 'full';
  bool get isPartial => completeness.toLowerCase() == 'part';

  factory TronActivityRead.fromJson(Map<String, dynamic> json) =>
      TronActivityRead(
        activityId: _asInt(json['activity_id'] ?? json['id']),
        completeness: _asString(json['completeness'], fallback: 'none'),
      );
}

class TronCourseRollcallRecord {
  const TronCourseRollcallRecord({
    required this.id,
    required this.title,
    this.type = '',
    this.status = '',
    this.createdAt,
    this.score,
  });

  final int id;
  final String title;
  final String type;
  final String status;
  final DateTime? createdAt;
  final double? score;

  String get normalizedStatus => status.toLowerCase();

  bool get isPresent =>
      normalizedStatus == 'on_call' ||
      normalizedStatus == 'on_call_fine' ||
      normalizedStatus == 'present';

  String get statusLabel {
    switch (normalizedStatus) {
      case 'on_call':
      case 'on_call_fine':
      case 'present':
        return '已签到';
      case 'late':
        return '迟到';
      case 'leave_early':
        return '早退';
      case 'absent':
        return '旷课';
      case 'leave':
      case 'sick_leave':
      case 'personal_leave':
        return '请假';
      default:
        return status.isEmpty ? '未签到' : status;
    }
  }

  String get typeLabel {
    final lower = type.toLowerCase();
    if (lower.contains('radar')) return '雷达点名';
    if (lower.contains('number')) return '数字点名';
    if (lower.contains('qr')) return '扫码点名';
    if (lower.contains('manual')) return '手动点名';
    return type.isEmpty ? '课堂点名' : type;
  }

  factory TronCourseRollcallRecord.fromJson(Map<String, dynamic> json) =>
      TronCourseRollcallRecord(
        id: _asInt(json['rollcall_id'] ?? json['id']),
        title: _asString(
          json['title'],
          fallback: _asString(json['course_title'], fallback: '课堂点名'),
        ),
        type: _asString(json['source'], fallback: _asString(json['type'])),
        status: _asString(
          json['status'],
          fallback: _asString(json['student_status']),
        ),
        createdAt: _parseDate(
          json['rollcall_time'] ?? json['created_at'] ?? json['start_time'],
        ),
        score: _tryDouble(json['score']),
      );
}

class TronInteractionItem {
  const TronInteractionItem({
    required this.id,
    required this.title,
    this.type = '',
    this.status = '',
    this.createdAt,
    this.endTime,
    this.score,
    this.submitted = false,
    this.data = const {},
    this.studentIds = const [],
  });

  final int id;
  final String title;
  final String type;
  final String status;
  final DateTime? createdAt;
  final DateTime? endTime;
  final double? score;
  final bool submitted;
  final Map<String, dynamic> data;
  final List<int> studentIds;

  String get effectiveStatus {
    final lower = status.toLowerCase();
    if (lower == 'start' || lower == 'in_progress' || lower == 'ongoing') {
      return 'start';
    }
    if (lower == 'finish' ||
        lower == 'finished' ||
        lower == 'ended' ||
        lower == 'closed') {
      return 'finish';
    }
    if (lower == 'none' || lower == 'not_start' || lower == 'waiting') {
      return 'none';
    }
    if (endTime != null && endTime!.isBefore(DateTime.now())) {
      return 'finish';
    }
    return 'start';
  }

  bool get isOngoing => effectiveStatus == 'start';
  bool get isEnded => effectiveStatus == 'finish';
  bool get isNotStart => effectiveStatus == 'none';

  String get statusLabel {
    switch (effectiveStatus) {
      case 'start':
        return '进行中';
      case 'finish':
        return '已结束';
      case 'none':
        return '未开始';
      default:
        return '进行中';
    }
  }

  bool hasParticipated(int userId) =>
      submitted || (userId > 0 && studentIds.contains(userId));

  String get typeLabel {
    final lower = type.toLowerCase();
    if (lower == 'vote' || lower.contains('vote')) return '投票';
    if (lower == 'race_answer' || lower.contains('rush')) return '抢答';
    if (lower == 'select_student' || lower == 'select_group') return '提问选人';
    if (lower == 'danmu') return '弹幕';
    if (lower == 'feedback') return '课堂反馈';
    if (lower == 'group_rollcall') return '分组签到';
    if (lower == 'classroom') return '随堂测试';
    if (lower.contains('select')) return '选人';
    if (lower.contains('question')) return '提问';
    return '课堂互动';
  }

  String get displayTitle {
    final lower = type.toLowerCase();
    if (lower == 'vote') {
      final topic = _asString(data['topic']);
      if (topic.isNotEmpty) return topic;
    }
    if (lower == 'select_student' || lower == 'select_group') {
      final question = _asString(data['question']);
      if (question.isNotEmpty) return question;
    }
    return title;
  }

  factory TronInteractionItem.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final dataMap = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : const <String, dynamic>{};
    final rawStudents = json['student_interactions'];
    final ids = <int>[];
    if (rawStudents is List) {
      for (final row in rawStudents) {
        if (row is Map) {
          final sid = _tryInt(row['student_id']);
          if (sid != null && sid > 0) ids.add(sid);
        }
      }
    }
    return TronInteractionItem(
      id: _asInt(json['id']),
      title: _asString(json['title'], fallback: '课堂互动'),
      type: _asString(json['type']),
      status: _asString(json['status']),
      createdAt: _parseDate(
        json['start_at'] ?? json['created_at'] ?? json['start_time'],
      ),
      endTime: _parseDate(json['end_time']),
      score: _tryDouble(json['score']),
      submitted: json['submitted'] == true || json['is_submitted'] == true,
      data: dataMap,
      studentIds: ids,
    );
  }
}

class TronVoteOption {
  const TronVoteOption({
    required this.label,
    required this.text,
    this.voterIds = const [],
  });

  final String label;
  final String text;
  final List<int> voterIds;

  int get count => voterIds.length;

  bool selectedBy(int userId) => userId > 0 && voterIds.contains(userId);
}

class TronVoteDetail {
  const TronVoteDetail({
    required this.id,
    required this.title,
    this.topic = '',
    this.voteType = 'single-select',
    this.voteOptions = '',
    this.isAnonymous = false,
    this.createdAt,
    this.endTime,
    this.interactionStudentIds = const [],
    this.options = const [],
  });

  final int id;
  final String title;
  final String topic;
  final String voteType;
  final String voteOptions;
  final bool isAnonymous;
  final DateTime? createdAt;
  final DateTime? endTime;
  final List<int> interactionStudentIds;
  final List<TronVoteOption> options;

  bool get isEnded => endTime != null && endTime!.isBefore(DateTime.now());
  bool get isMultiSelect => voteType == 'multi-select';

  bool hasVoted(int userId) =>
      userId > 0 && interactionStudentIds.contains(userId);

  String get voteTypeLabel {
    switch (voteType) {
      case 'multi-select':
        return '多选题';
      case 'judgment':
        return '判断题';
      default:
        return '单选题';
    }
  }

  String get displayTitle => topic.isNotEmpty ? topic : title;

  int get totalParticipants => interactionStudentIds.length;

  factory TronVoteDetail.fromJson(Map<String, dynamic> json) {
    final interaction = json['interaction'] is Map
        ? Map<String, dynamic>.from(json['interaction'] as Map)
        : json;
    final data = interaction['data'] is Map
        ? Map<String, dynamic>.from(interaction['data'] as Map)
        : const <String, dynamic>{};
    final voteType = _asString(data['vote_type'], fallback: 'single-select');
    final rawVoteOptions = _asString(data['vote_options']);

    final studentIds = <int>[];
    final rawStudentIds = json['interaction_student_ids'];
    if (rawStudentIds is List) {
      for (final e in rawStudentIds) {
        final id = _tryInt(e);
        if (id != null && id > 0) studentIds.add(id);
      }
    }

    final resultLists = <List<int>>[];
    final rawResult = json['result'];
    if (rawResult is List) {
      for (final row in rawResult) {
        if (row is List) {
          resultLists.add(
            row
                .map((e) => _tryInt(e))
                .whereType<int>()
                .where((id) => id > 0)
                .toList(),
          );
        } else {
          resultLists.add(const []);
        }
      }
    }

    final pairs = <(String, String)>[];
    if (voteType == 'judgment') {
      if (rawVoteOptions == 'true/false') {
        pairs.addAll(const [('A', '正确'), ('B', '错误')]);
      } else {
        pairs.addAll(const [('A', '同意'), ('B', '反对')]);
      }
    } else {
      Map<String, dynamic>? itemsMap;
      final rawItems = data['vote_option_items'];
      if (rawItems is Map) {
        itemsMap = Map<String, dynamic>.from(rawItems);
      } else if (rawItems is String && rawItems.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(rawItems);
          if (decoded is Map) {
            itemsMap = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
      if (itemsMap != null && itemsMap.isNotEmpty) {
        itemsMap.forEach((k, v) {
          pairs.add((k.toString(), _asString(v)));
        });
      } else {
        final n = int.tryParse(rawVoteOptions) ?? 2;
        final count = n.clamp(1, 26);
        for (var i = 0; i < count; i++) {
          pairs.add((String.fromCharCode(65 + i), ''));
        }
      }
    }

    final opts = <TronVoteOption>[];
    for (var i = 0; i < pairs.length; i++) {
      final voters = i < resultLists.length ? resultLists[i] : const <int>[];
      opts.add(
        TronVoteOption(
          label: pairs[i].$1,
          text: pairs[i].$2,
          voterIds: voters,
        ),
      );
    }

    return TronVoteDetail(
      id: _asInt(interaction['id']),
      title: _asString(interaction['title'], fallback: '课堂投票'),
      topic: _asString(data['topic']),
      voteType: voteType,
      voteOptions: rawVoteOptions,
      isAnonymous: data['is_anonymous_vote'] == true,
      createdAt: _parseDate(interaction['created_at']),
      endTime: _parseDate(interaction['end_time']),
      interactionStudentIds: studentIds,
      options: opts,
    );
  }
}

