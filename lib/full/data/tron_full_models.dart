/// 畅课完整功能的数据模型（字段对齐 apk-c 逆向接口，全部做防御性空安全解析）。
class TronUserProfile {
  const TronUserProfile({
    required this.id,
    required this.name,
    this.userNo = '',
    this.email = '',
    this.mobilePhone = '',
    this.avatarUrl = '',
    this.departmentName = '',
    this.orgId,
    this.role = '',
  });

  final int id;
  final String name;
  final String userNo;
  final String email;
  final String mobilePhone;
  final String avatarUrl;
  final String departmentName;
  final int? orgId;
  final String role;

  factory TronUserProfile.fromJson(Map<String, dynamic> json) {
    final dept = json['department'];
    final org = json['org'];
    return TronUserProfile(
      id: _asInt(json['id']),
      name: _asString(json['name'], fallback: _asString(json['user_no'])),
      userNo: _asString(json['user_no']),
      email: _asString(json['email']),
      mobilePhone: _asString(json['mobile_phone']),
      avatarUrl: _asString(
        json['avatar_big_url'],
        fallback: _asString(json['avatar_small_url']),
      ),
      departmentName: dept is Map ? _asString(dept['name']) : '',
      orgId: org is Map ? _tryInt(org['id']) : _tryInt(json['org_id']),
      role: _asString(json['role']),
    );
  }

  Map<String, dynamic> toBridgeJson() => {
    'id': id,
    'name': name,
    'user_no': userNo,
    'userNo': userNo,
    'email': email,
    'mobile_phone': mobilePhone,
    'avatar_big_url': avatarUrl,
    'avatar_small_url': avatarUrl,
    'department': {'name': departmentName},
    'org_id': orgId,
  };
}

class TronTermOption {
  const TronTermOption({
    required this.id,
    required this.name,
    this.isActive = false,
  });

  final int id;
  final String name;
  final bool isActive;

  factory TronTermOption.fromJson(Map<String, dynamic> json) => TronTermOption(
    id: _asInt(json['id']),
    name: _asString(json['name'], fallback: _asString(json['code'])),
    isActive: json['is_active'] == true || json['current'] == true,
  );
}

class TronInstructor {
  const TronInstructor({
    required this.id,
    required this.name,
    this.avatarUrl = '',
    this.email = '',
  });

  final int id;
  final String name;
  final String avatarUrl;
  final String email;

  factory TronInstructor.fromJson(Map<String, dynamic> json) => TronInstructor(
    id: _asInt(json['id']),
    name: _asString(json['name']),
    avatarUrl: _asString(
      json['avatar_small_url'],
      fallback: _asString(json['avatar_big_url']),
    ),
    email: _asString(json['email']),
  );
}

class TronCourse {
  const TronCourse({
    required this.id,
    required this.name,
    this.secondName = '',
    this.courseCode = '',
    this.cover = '',
    this.departmentName = '',
    this.academicYearId,
    this.academicYearName = '',
    this.semesterId,
    this.semesterName = '',
    this.startDate,
    this.endDate,
    this.credit,
    this.compulsory,
    this.archived = false,
    this.isStarted = true,
    this.isClosed = false,
    this.courseType,
    this.teachingClassName = '',
    this.instructors = const [],
    this.timetableSessions = const [],
  });

  final int id;
  final String name;
  final String secondName;
  final String courseCode;
  final String cover;
  final String departmentName;
  final int? academicYearId;
  final String academicYearName;
  final int? semesterId;
  final String semesterName;
  final DateTime? startDate;
  final DateTime? endDate;
  final double? credit;
  final bool? compulsory;
  final bool archived;
  final bool isStarted;
  final bool isClosed;
  final int? courseType;
  final String teachingClassName;
  final List<TronInstructor> instructors;
  final List<TronTimetableEntry> timetableSessions;

  String get instructorsText =>
      instructors.map((e) => e.name).where((e) => e.isNotEmpty).join('、');

  String get statusLabel {
    if (archived) return '已归档';
    final now = DateTime.now();
    if (isClosed || (endDate != null && endDate!.isBefore(now))) {
      return '已结束';
    }
    if (!isStarted || (startDate != null && startDate!.isAfter(now))) {
      return '未开始';
    }
    return '进行中';
  }

  bool matchesStatus(String statusFilter) {
    switch (statusFilter) {
      case 'ongoing':
        return statusLabel == '进行中';
      case 'notStarted':
        return statusLabel == '未开始';
      case 'closed':
        return statusLabel == '已结束';
      case 'archived':
        return archived;
      default:
        return true;
    }
  }

  factory TronCourse.fromJson(Map<String, dynamic> json) {
    final dept = json['department'];
    final ay = json['academic_year'];
    final sem = json['semester'];
    final attrs = json['course_attributes'];
    final rawInstructors = json['instructors'];
    final rawSchedules =
        json['classroom_schedule'] ?? json['timetable'] ?? json['timetables'];

    final parsedSchedules = <TronTimetableEntry>[];
    if (rawSchedules is List) {
      for (final item in rawSchedules) {
        if (item is Map) {
          parsedSchedules.add(
            TronTimetableEntry.fromJson(
              Map<String, dynamic>.from(item),
              courseId: _asInt(json['id']),
              courseName: _asString(json['name']),
            ),
          );
        }
      }
    }

    return TronCourse(
      id: _asInt(json['id']),
      name: _asString(json['name'], fallback: '未命名课程'),
      secondName: _asString(json['second_name']),
      courseCode: _asString(json['course_code']),
      cover: _asString(json['cover']),
      departmentName: dept is Map ? _asString(dept['name']) : '',
      academicYearId: ay is Map ? _tryInt(ay['id']) : null,
      academicYearName: ay is Map ? _asString(ay['name']) : '',
      semesterId: sem is Map ? _tryInt(sem['id']) : null,
      semesterName: sem is Map ? _asString(sem['name']) : '',
      startDate: _parseDate(json['start_date']),
      endDate: _parseDate(json['end_date']),
      credit: _tryDouble(json['credit']),
      compulsory: json['compulsory'] is bool ? json['compulsory'] as bool : null,
      archived: json['archived'] == true,
      isStarted: json['is_started'] is bool ? json['is_started'] as bool : true,
      isClosed: json['is_closed'] == true,
      courseType: _tryInt(json['course_type']),
      teachingClassName:
          attrs is Map ? _asString(attrs['teaching_class_name']) : '',
      instructors: rawInstructors is List
          ? rawInstructors
                .whereType<Map>()
                .map((e) => TronInstructor.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
      timetableSessions: parsedSchedules,
    );
  }
}

class TronTodoItem {
  const TronTodoItem({
    required this.id,
    required this.courseId,
    required this.courseName,
    required this.title,
    required this.type,
    this.endTime,
    this.isLocked = false,
    this.isStudent = true,
    this.prerequisites = const [],
  });

  final int id;
  final int courseId;
  final String courseName;
  final String title;
  final String type;
  final DateTime? endTime;
  final bool isLocked;
  final bool isStudent;
  final List<dynamic> prerequisites;

  String get typeLabel => _activityTypeLabel(type);

  factory TronTodoItem.fromJson(Map<String, dynamic> json) => TronTodoItem(
    id: _asInt(json['id']),
    courseId: _asInt(json['course_id']),
    courseName: _asString(json['course_name']),
    title: _asString(json['title'], fallback: '未命名待办'),
    type: _asString(json['type']),
    endTime: _parseDate(json['end_time']),
    isLocked: json['is_locked'] == true,
    isStudent: json['is_student'] is bool ? json['is_student'] as bool : true,
    prerequisites:
        json['prerequisites'] is List ? json['prerequisites'] as List : const [],
  );
}

class TronTimetableEntry {
  const TronTimetableEntry({
    required this.courseId,
    required this.courseName,
    this.title = '',
    this.startTime = '',
    this.endTime = '',
    this.location = '',
    this.instructor = '',
    this.weekDay,
    this.date,
    this.source = '',
  });

  final int courseId;
  final String courseName;
  final String title;
  final String startTime;
  final String endTime;
  final String location;
  final String instructor;
  final int? weekDay;
  final DateTime? date;
  final String source;

  factory TronTimetableEntry.fromJson(
    Map<String, dynamic> json, {
    int? courseId,
    String? courseName,
  }) {
    final startRaw = _asString(
      json['start_time'],
      fallback: _asString(json['begin_time']),
    );
    final endRaw = _asString(json['end_time']);
    return TronTimetableEntry(
      courseId: courseId ?? _asInt(json['course_id']),
      courseName: courseName ?? _asString(json['course_name']),
      title: _asString(json['name'], fallback: _asString(json['title'])),
      startTime: _formatTimeOnly(startRaw),
      endTime: _formatTimeOnly(endRaw),
      location: _asString(
        json['location'],
        fallback: _asString(
          json['room'],
          fallback: _asString(json['classroom']),
        ),
      ),
      instructor: _asString(json['instructor_name']),
      weekDay: _tryInt(json['day_of_week'] ?? json['weekday']),
      date: _parseDate(json['date'] ?? json['course_date'] ?? startRaw),
      source: _asString(json['source']),
    );
  }
}

class TronNotificationItem {
  const TronNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    this.content = '',
    this.courseName = '',
    this.courseId,
    this.activityId,
    this.bulletinId,
    this.createdAt,
    this.isRead = false,
    this.rawPayload = const {},
  });

  final String id;
  final String type;
  final String title;
  final String content;
  final String courseName;
  final int? courseId;
  final int? activityId;
  final int? bulletinId;
  final DateTime? createdAt;
  final bool isRead;
  final Map<String, dynamic> rawPayload;

  String get categoryLabel {
    final t = type.toLowerCase();
    if (t.contains('bulletin')) return '公告';
    if (t.contains('homework') || t.contains('submission')) return '作业';
    if (t.contains('exam') || t.contains('quiz')) return '测验';
    if (t.contains('forum') || t.contains('topic') || t.contains('reply')) {
      return '讨论';
    }
    if (t.contains('live') || t.contains('meeting')) return '直播';
    if (t.contains('rollcall')) return '签到';
    if (t.contains('score') || t.contains('grade')) return '成绩';
    return '通知';
  }

  factory TronNotificationItem.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : <String, dynamic>{};
    final title = _asString(
      json['title'],
      fallback: _asString(
        payload['title'],
        fallback: _asString(
          payload['activity_title'],
          fallback: _asString(
            payload['bulletin_title'],
            fallback: _asString(payload['topic_title'], fallback: '课程通知'),
          ),
        ),
      ),
    );
    final content = _asString(
      json['content'],
      fallback: _asString(
        payload['content'],
        fallback: _asString(
          payload['message'],
          fallback: _asString(payload['comment']),
        ),
      ),
    );
    return TronNotificationItem(
      id: _asString(json['id'], fallback: '${json.hashCode}'),
      type: _asString(json['type']),
      title: title,
      content: content,
      courseName: _asString(
        payload['course_name'],
        fallback: _asString(json['course_name']),
      ),
      courseId: _tryInt(payload['course_id'] ?? json['course_id']),
      activityId: _tryInt(
        payload['activity_id'] ?? payload['homework_id'] ?? payload['exam_id'],
      ),
      bulletinId: _tryInt(payload['bulletin_id']),
      createdAt: _parseDate(json['created_at']),
      isRead: json['read'] == true || json['is_read'] == true,
      rawPayload: payload,
    );
  }
}

class TronUploadItem {
  const TronUploadItem({
    required this.id,
    required this.name,
    this.type = '',
    this.size,
    this.referenceId,
    this.downloadUrl = '',
    this.allowDownload = true,
  });

  final int id;
  final String name;
  final String type;
  final int? size;
  final int? referenceId;
  final String downloadUrl;
  final bool allowDownload;

  String get sizeLabel {
    final s = size;
    if (s == null || s <= 0) return '';
    if (s < 1024) return '$s B';
    if (s < 1024 * 1024) return '${(s / 1024).toStringAsFixed(1)} KB';
    return '${(s / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  factory TronUploadItem.fromJson(Map<String, dynamic> json) => TronUploadItem(
    id: _asInt(json['id']),
    name: _asString(
      json['name'],
      fallback: _asString(json['file_name'], fallback: '未命名附件'),
    ),
    type: _asString(json['type']),
    size: _tryInt(json['size']),
    referenceId: _tryInt(json['reference_id']),
    downloadUrl: _asString(json['download_url'], fallback: _asString(json['url'])),
    allowDownload:
        json['allow_download'] is bool ? json['allow_download'] as bool : true,
  );
}

class TronBulletin {
  const TronBulletin({
    required this.id,
    required this.title,
    this.content = '',
    this.createdAt,
    this.courseId,
    this.isRead = false,
    this.isTop = false,
    this.authorName = '',
    this.uploads = const [],
  });

  final int id;
  final String title;
  final String content;
  final DateTime? createdAt;
  final int? courseId;
  final bool isRead;
  final bool isTop;
  final String authorName;
  final List<TronUploadItem> uploads;

  factory TronBulletin.fromJson(Map<String, dynamic> json) {
    final creator = json['created_by'];
    final rawUploads = json['uploads'];
    return TronBulletin(
      id: _asInt(json['id']),
      title: _asString(json['title'], fallback: '无标题公告'),
      content: _asString(json['content']),
      createdAt: _parseDate(json['created_at'] ?? json['updated_at']),
      courseId: _tryInt(json['course_id']),
      isRead: json['read'] == true || json['is_read'] == true,
      isTop: json['is_top'] == true || json['topped'] == true,
      authorName: creator is Map ? _asString(creator['name']) : '',
      uploads: rawUploads is List
          ? rawUploads
                .whereType<Map>()
                .map((e) => TronUploadItem.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
    );
  }
}

class TronSyllabus {
  const TronSyllabus({
    required this.id,
    required this.summary,
    required this.moduleId,
  });

  final int id;
  final String summary;
  final int moduleId;

  factory TronSyllabus.fromJson(Map<String, dynamic> json) => TronSyllabus(
    id: _asInt(json['id']),
    summary: _asString(json['summary'], fallback: _asString(json['title'])),
    moduleId: _asInt(json['module_id']),
  );
}

class TronModule {
  const TronModule({
    required this.id,
    required this.name,
    this.sort = 0,
    this.syllabuses = const [],
  });

  final int id;
  final String name;
  final int sort;
  final List<TronSyllabus> syllabuses;

  factory TronModule.fromJson(Map<String, dynamic> json) {
    final rawSyllabuses = json['syllabuses'];
    return TronModule(
      id: _asInt(json['id']),
      name: _asString(json['name'], fallback: '未命名章节'),
      sort: _asInt(json['sort']),
      syllabuses: rawSyllabuses is List
          ? rawSyllabuses
                .whereType<Map>()
                .map((e) => TronSyllabus.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
    );
  }
}

class TronActivity {
  const TronActivity({
    required this.id,
    required this.title,
    required this.type,
    this.courseId,
    this.moduleId,
    this.syllabusId,
    this.description = '',
    this.startTime,
    this.endTime,
    this.isStarted = true,
    this.isClosed = false,
    this.submitted = false,
    this.scorePercentage,
    this.score,
    this.uploads = const [],
    this.data = const {},
    this.isRead = false,
  });

  final int id;
  final String title;
  final String type;
  final int? courseId;
  final int? moduleId;
  final int? syllabusId;
  final String description;
  final DateTime? startTime;
  final DateTime? endTime;
  final bool isStarted;
  final bool isClosed;
  final bool submitted;
  final double? scorePercentage;
  final double? score;
  final List<TronUploadItem> uploads;
  final Map<String, dynamic> data;
  final bool isRead;

  String get typeLabel => _activityTypeLabel(type);

  factory TronActivity.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : <String, dynamic>{};
    final rawUploads = json['uploads'];
    final desc = _asString(
      json['description'],
      fallback: _asString(data['description']),
    );
    return TronActivity(
      id: _asInt(json['id']),
      title: _asString(json['title'], fallback: '未命名活动'),
      type: _asString(json['type']),
      courseId: _tryInt(json['course_id']),
      moduleId: _tryInt(json['module_id']),
      syllabusId: _tryInt(json['syllabus_id']),
      description: desc,
      startTime: _parseDate(json['start_time'] ?? data['start_time']),
      endTime: _parseDate(json['end_time'] ?? json['deadline'] ?? data['end_time']),
      isStarted: json['is_started'] is bool ? json['is_started'] as bool : true,
      isClosed: json['is_closed'] == true,
      submitted: json['submitted'] == true || json['is_submitted'] == true,
      scorePercentage: _tryDouble(json['score_percentage']),
      score: _tryDouble(json['score'] ?? json['final_score']),
      uploads: rawUploads is List
          ? rawUploads
                .whereType<Map>()
                .map((e) => TronUploadItem.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
      data: data,
      isRead: json['read'] == true || json['is_read'] == true,
    );
  }
}

class TronSubmission {
  const TronSubmission({
    required this.id,
    this.comment = '',
    this.score,
    this.finalScore,
    this.instructorComment = '',
    this.submittedAt,
    this.status = '',
    this.uploads = const [],
  });

  final int id;
  final String comment;
  final double? score;
  final double? finalScore;
  final String instructorComment;
  final DateTime? submittedAt;
  final String status;
  final List<TronUploadItem> uploads;

  factory TronSubmission.fromJson(Map<String, dynamic> json) {
    final rawUploads = json['uploads'];
    return TronSubmission(
      id: _asInt(json['id']),
      comment: _asString(json['comment']),
      score: _tryDouble(json['score']),
      finalScore: _tryDouble(json['final_score']),
      instructorComment: _asString(json['instructor_comment']),
      submittedAt: _parseDate(json['submitted_at'] ?? json['created_at']),
      status: _asString(json['status']),
      uploads: rawUploads is List
          ? rawUploads
                .whereType<Map>()
                .map((e) => TronUploadItem.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
    );
  }
}

class TronExam {
  const TronExam({
    required this.id,
    required this.title,
    this.description = '',
    this.startTime,
    this.endTime,
    this.timeLimit,
    this.submitTimes,
    this.isStarted = true,
    this.isClosed = false,
    this.score,
    this.totalScore,
    this.submitted = false,
    this.status = '',
    this.type = 'exam',
  });

  final int id;
  final String title;
  final String description;
  final DateTime? startTime;
  final DateTime? endTime;
  final int? timeLimit;
  final int? submitTimes;
  final bool isStarted;
  final bool isClosed;
  final double? score;
  final double? totalScore;
  final bool submitted;
  final String status;
  final String type;

  factory TronExam.fromJson(Map<String, dynamic> json) => TronExam(
    id: _asInt(json['id']),
    title: _asString(json['title'], fallback: '未命名测验'),
    description: _asString(json['description']),
    startTime: _parseDate(json['start_time']),
    endTime: _parseDate(json['end_time']),
    timeLimit: _tryInt(json['time_limit'] ?? json['limit_time']),
    submitTimes: _tryInt(json['submit_times']),
    isStarted: json['is_started'] is bool ? json['is_started'] as bool : true,
    isClosed: json['is_closed'] == true,
    score: _tryDouble(json['final_score'] ?? json['score']),
    totalScore: _tryDouble(json['total_score'] ?? json['full_score']),
    submitted: json['submitted'] == true || json['is_submitted'] == true,
    status: _asString(json['status']),
    type: _asString(json['type'], fallback: 'exam'),
  );
}

class TronTopicCategory {
  const TronTopicCategory({
    required this.id,
    required this.title,
    this.description = '',
    this.topicCount = 0,
    this.unreadCount = 0,
  });

  final int id;
  final String title;
  final String description;
  final int topicCount;
  final int unreadCount;

  factory TronTopicCategory.fromJson(Map<String, dynamic> json) =>
      TronTopicCategory(
        id: _asInt(json['id']),
        title: _asString(json['title'], fallback: '讨论区'),
        description: _asString(json['description']),
        topicCount: _asInt(
          json['topics_count'] ?? json['topics_and_replies_count'],
        ),
        unreadCount: _asInt(json['category_unread_topic_count']),
      );
}

class TronTopicReply {
  const TronTopicReply({
    required this.id,
    required this.content,
    this.authorName = '',
    this.createdAt,
    this.likeCount = 0,
    this.liked = false,
  });

  final int id;
  final String content;
  final String authorName;
  final DateTime? createdAt;
  final int likeCount;
  final bool liked;

  factory TronTopicReply.fromJson(Map<String, dynamic> json) {
    final creator = json['created_by'];
    return TronTopicReply(
      id: _asInt(json['id']),
      content: _asString(json['content']),
      authorName: creator is Map ? _asString(creator['name']) : '',
      createdAt: _parseDate(json['created_at']),
      likeCount: _asInt(json['like_count']),
      liked: json['current_user_liked'] == true,
    );
  }
}

class TronTopic {
  const TronTopic({
    required this.id,
    required this.title,
    this.content = '',
    this.categoryId,
    this.authorName = '',
    this.createdAt,
    this.likeCount = 0,
    this.replyCount = 0,
    this.liked = false,
    this.replies = const [],
  });

  final int id;
  final String title;
  final String content;
  final int? categoryId;
  final String authorName;
  final DateTime? createdAt;
  final int likeCount;
  final int replyCount;
  final bool liked;
  final List<TronTopicReply> replies;

  factory TronTopic.fromJson(Map<String, dynamic> json) {
    final creator = json['created_by'];
    final rawReplies = json['replies'];
    return TronTopic(
      id: _asInt(json['id']),
      title: _asString(json['title'], fallback: '无标题帖子'),
      content: _asString(json['content']),
      categoryId: _tryInt(json['category_id']),
      authorName: creator is Map ? _asString(creator['name']) : '',
      createdAt: _parseDate(json['created_at']),
      likeCount: _asInt(json['like_count']),
      replyCount: _asInt(json['reply_count']),
      liked: json['current_user_liked'] == true,
      replies: rawReplies is List
          ? rawReplies
                .whereType<Map>()
                .map((e) => TronTopicReply.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
    );
  }
}

class TronGroupMember {
  const TronGroupMember({required this.id, required this.name, this.userNo = ''});

  final int id;
  final String name;
  final String userNo;

  factory TronGroupMember.fromJson(Map<String, dynamic> json) =>
      TronGroupMember(
        id: _asInt(json['id']),
        name: _asString(json['name']),
        userNo: _asString(json['user_no']),
      );
}

class TronGroup {
  const TronGroup({
    required this.id,
    required this.name,
    this.groupSetId,
    this.maxMembers,
    this.memberCount = 0,
    this.isJoined = false,
    this.members = const [],
  });

  final int id;
  final String name;
  final int? groupSetId;
  final int? maxMembers;
  final int memberCount;
  final bool isJoined;
  final List<TronGroupMember> members;

  factory TronGroup.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['group_users'] ?? json['members'];
    final parsed = rawMembers is List
        ? rawMembers
              .whereType<Map>()
              .map((e) => TronGroupMember.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <TronGroupMember>[];
    return TronGroup(
      id: _asInt(json['id']),
      name: _asString(json['name'], fallback: '未命名小组'),
      groupSetId: _tryInt(json['group_set_id']),
      maxMembers: _tryInt(json['max_members'] ?? json['member_limit']),
      memberCount: _tryInt(json['member_count']) ?? parsed.length,
      isJoined: json['is_joined'] == true || json['joined'] == true,
      members: parsed,
    );
  }
}

class TronGroupSet {
  const TronGroupSet({
    required this.id,
    required this.name,
    this.description = '',
    this.canSelfJoin = false,
  });

  final int id;
  final String name;
  final String description;
  final bool canSelfJoin;

  factory TronGroupSet.fromJson(Map<String, dynamic> json) => TronGroupSet(
    id: _asInt(json['id']),
    name: _asString(json['name'], fallback: '未命名分组集'),
    description: _asString(json['description']),
    canSelfJoin: json['allow_self_signup'] == true || json['self_signup'] == true,
  );
}

class TronScoreItem {
  const TronScoreItem({
    required this.title,
    this.category = '',
    this.score,
    this.percentage,
    this.maxScore,
  });

  final String title;
  final String category;
  final double? score;
  final double? percentage;
  final double? maxScore;
}

class TronCourseScoreSummary {
  const TronCourseScoreSummary({
    this.totalScore,
    this.percentages = const {},
    this.items = const [],
    this.completenessRate,
  });

  final double? totalScore;
  final Map<String, double> percentages;
  final List<TronScoreItem> items;
  final double? completenessRate;
}

class TronLiveActivity {
  const TronLiveActivity({
    required this.id,
    required this.title,
    this.courseName = '',
    this.startTime,
    this.endTime,
    this.status = '',
    this.url = '',
  });

  final int id;
  final String title;
  final String courseName;
  final DateTime? startTime;
  final DateTime? endTime;
  final String status;
  final String url;

  factory TronLiveActivity.fromJson(Map<String, dynamic> json) =>
      TronLiveActivity(
        id: _asInt(json['id']),
        title: _asString(json['title'], fallback: _asString(json['name'], fallback: '直播活动')),
        courseName: _asString(json['course_name']),
        startTime: _parseDate(json['start_time']),
        endTime: _parseDate(json['end_time']),
        status: _asString(json['status']),
        url: _asString(json['url'], fallback: _asString(json['join_url'])),
      );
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
