part of '../tron_full_models.dart';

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
    this.description = '',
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
  final String description;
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
      description: _asString(
        json['description'],
        fallback: _asString(json['syllabus']),
      ),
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

  TronNotificationItem copyWith({bool? isRead}) => TronNotificationItem(
    id: id,
    type: type,
    title: title,
    content: content,
    courseName: courseName,
    courseId: courseId,
    activityId: activityId,
    bulletinId: bulletinId,
    createdAt: createdAt,
    isRead: isRead ?? this.isRead,
    rawPayload: rawPayload,
  );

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

