part of '../tron_full_models.dart';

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

class TronHomeworkInterScore {
  const TronHomeworkInterScore({
    required this.id,
    this.submissionId,
    this.targetName = '匿名同学',
    this.isAnonymous = false,
    this.content = '',
    this.uploads = const [],
    this.score,
    this.comment = '',
    this.status = '',
    this.deadline,
  });

  final int id;
  final int? submissionId;
  final String targetName;
  final bool isAnonymous;
  final String content;
  final List<TronUploadItem> uploads;
  final double? score;
  final String comment;
  final String status;
  final DateTime? deadline;

  bool get isScored {
    final s = status.toLowerCase();
    return score != null || s == 'scored' || s == 'submitted';
  }

  TronHomeworkInterScore copyWith({
    double? score,
    String? comment,
    String? status,
  }) => TronHomeworkInterScore(
    id: id,
    submissionId: submissionId,
    targetName: targetName,
    isAnonymous: isAnonymous,
    content: content,
    uploads: uploads,
    score: score ?? this.score,
    comment: comment ?? this.comment,
    status: status ?? this.status,
    deadline: deadline,
  );

  factory TronHomeworkInterScore.fromJson(Map<String, dynamic> json) {
    final submission = json['submission'] is Map
        ? Map<String, dynamic>.from(json['submission'] as Map)
        : const <String, dynamic>{};

    final anonymous = json['is_anonymous'] == true || json['anonymous'] == true;
    final rawName = _asString(
      json['student_name'],
      fallback: _asString(
        json['user_name'],
        fallback: _asString(
          json['group_name'],
          fallback: _asString(
            submission['student_name'],
            fallback: _asString(submission['user_name']),
          ),
        ),
      ),
    );
    final displayName = (anonymous || rawName.isEmpty) ? '匿名同学' : rawName;

    final rawContent = _asString(
      submission['comment'],
      fallback: _asString(
        submission['content'],
        fallback: _asString(
          json['submission_content'],
          fallback: _asString(json['content']),
        ),
      ),
    );

    final rawComment = _asString(
      json['reviewer_comment'],
      fallback: _asString(
        json['inter_score_comment'],
        fallback: _asString(json['comment']),
      ),
    );

    final rawUploads = submission['uploads'] is List
        ? submission['uploads']
        : json['uploads'];
    final parsedUploads = rawUploads is List
        ? rawUploads
              .whereType<Map>()
              .map((e) => TronUploadItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <TronUploadItem>[];

    return TronHomeworkInterScore(
      id: _asInt(json['id'] ?? json['inter_score_id']),
      submissionId: _tryInt(
        json['submission_id'] ??
            json['homework_submission_id'] ??
            submission['id'],
      ),
      targetName: displayName,
      isAnonymous: anonymous,
      content: rawContent,
      uploads: parsedUploads,
      score: _tryDouble(json['score'] ?? json['final_score']),
      comment: rawComment,
      status: _asString(json['status']),
      deadline: _parseDate(
        json['inter_score_end_time'] ?? json['end_time'] ?? json['deadline'],
      ),
    );
  }
}

