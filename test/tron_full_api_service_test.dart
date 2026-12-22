import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/data/model/tron_org.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json; charset=utf-8'],
  },
);

void main() {
  const testOrg = TronOrg(
    id: 1,
    orgName: '测试大学',
    apiUrl: 'https://courses.example.edu.cn',
    ntfUrl: 'https://ntf.example.edu.cn',
  );

  tearDown(() => FullModeConfig.setBehaviorForTest(null));

  test('getMyCourses sends POST /api/my-courses with fields and parses courses', () async {
    final adapter = _FakeAdapter((opts) {
      if (opts.path.endsWith('/api/my-courses') && opts.method == 'POST') {
        return _json({
          'courses': [
            {
              'id': 101,
              'name': '数据结构与算法',
              'course_code': 'CS201',
              'archived': false,
              'instructors': [
                {'id': 7, 'name': '张老师'},
              ],
              'semester': {'id': 2, 'name': '2026秋'},
            },
          ],
        });
      }
      return _json({}, status: 404);
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final api = TronFullApiService(dio: dio, org: testOrg);
    final courses = await api.getMyCourses(keyword: '数据');

    expect(courses, hasLength(1));
    expect(courses.first.id, 101);
    expect(courses.first.name, '数据结构与算法');
    expect(courses.first.instructorsText, '张老师');
    expect(adapter.requests.first.method, 'POST');
    final body = adapter.requests.first.data as Map;
    expect(body['fields'], contains('instructors'));
    expect((body['conditions'] as Map)['keyword'], '数据');
  });

  test('todos and notifications filter rollcalls in hide mode and retain in bridge mode', () async {
    final adapter = _FakeAdapter((opts) {
      if (opts.path.endsWith('/api/todos')) {
        return _json({
          'todo_list': [
            {'id': 1, 'course_id': 10, 'title': '实验报告1', 'type': 'homework'},
            {'id': 2, 'course_id': 10, 'title': '课堂点名', 'type': 'qr_rollcall'},
          ],
        });
      }
      if (opts.path.contains('/users/99/notifications')) {
        return _json({
          'notifications': [
            {'id': 'n1', 'type': 'homework_created', 'title': '新作业'},
            {'id': 'n2', 'type': 'rollcall_alert', 'title': '签到提醒'},
          ],
        });
      }
      return _json({}, status: 404);
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final api = TronFullApiService(dio: dio, org: testOrg);

    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.hide);
    final hiddenTodos = await api.getTodos();
    final hiddenNotifs = await api.getNotifications(userId: 99);
    expect(hiddenTodos.map((e) => e.id).toList(), [1]);
    expect(hiddenNotifs.map((e) => e.id).toList(), ['n1']);

    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.bridge);
    final bridgedTodos = await api.getTodos();
    final bridgedNotifs = await api.getNotifications(userId: 99);
    expect(bridgedTodos.map((e) => e.id).toList(), [1, 2]);
    expect(bridgedNotifs.map((e) => e.id).toList(), ['n1', 'n2']);
    expect(
      adapter.requests.any(
        (r) => r.uri.host == 'ntf.example.edu.cn',
      ),
      isTrue,
    );
  });

  test('parses modules, activities, exams, forums, and groups cleanly', () async {
    final adapter = _FakeAdapter((opts) {
      if (opts.path.endsWith('/api/courses/10/modules')) {
        return _json({
          'modules': [
            {'id': 2, 'name': '第二章', 'sort': 2},
            {'id': 1, 'name': '第一章', 'sort': 1},
          ],
        });
      }
      if (opts.path.endsWith('/api/courses/10/activities')) {
        return _json({
          'activities': [
            {'id': 11, 'title': 'PPT课件', 'type': 'material', 'module_id': 1},
            {'id': 12, 'title': '数字签到', 'type': 'number_rollcall', 'module_id': 1},
          ],
        });
      }
      if (opts.path.endsWith('/api/courses/10/exam-list')) {
        return _json({
          'exams': [
            {'id': 31, 'title': '期中测验', 'submitted': true, 'final_score': 92.5},
          ],
        });
      }
      if (opts.path.endsWith('/api/courses/10/topic-categories')) {
        return _json({
          'topic_categories': [
            {'id': 41, 'title': '答疑区', 'topics_count': 3},
          ],
        });
      }
      if (opts.path.endsWith('/api/courses/10/group-sets')) {
        return _json({
          'group_sets': [
            {'id': 51, 'name': '课程设计分组', 'allow_self_signup': true},
          ],
        });
      }
      return _json({}, status: 404);
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final api = TronFullApiService(dio: dio, org: testOrg);
    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.hide);

    final modules = await api.getCourseModules(10);
    expect(modules.map((e) => e.id).toList(), [1, 2]);
    final activities = await api.getCourseActivities(10);
    expect(activities.map((e) => e.id).toList(), [11]);
    final exams = await api.getExamList(10);
    expect(exams.first.score, 92.5);
    final categories = await api.getTopicCategories(10);
    expect(categories.first.title, '答疑区');
    final groupSets = await api.getGroupSets(10);
    expect(groupSets.first.canSelfJoin, isTrue);
  });

  test('recordCourseVisit sends deduplicated List<int> array with newest first', () async {
    final adapter = _FakeAdapter((opts) {
      if (opts.path.endsWith('/api/user/recently-visited-courses') &&
          opts.method == 'PUT') {
        return _json({}, status: 200);
      }
      return _json({}, status: 404);
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final api = TronFullApiService(dio: dio, org: testOrg);
    final ok = await api.recordCourseVisit(
      202,
      existingCourseIds: const [101, 202, 303],
    );

    expect(ok, isTrue);
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.first.method, 'PUT');
    expect(adapter.requests.first.data, [202, 101, 303]);
  });

  test('getCourseScoreSummary reads student-self-score and official category keys', () async {
    final adapter = _FakeAdapter((opts) {
      if (opts.path.endsWith('/api/course/10/student-self-score')) {
        return _json({
          'self_score': {'total_score': '91.5', 'raw_score': '89.0'},
        });
      }
      if (opts.path.endsWith('/api/course/10/score-percentages')) {
        return _json({'homework': '30', 'rollcall': 10});
      }
      if (opts.path.endsWith('/api/course/10/homework-scores')) {
        return _json({
          'activities': [
            {'id': 1, 'title': 'HW1'},
          ],
          'scores': [
            {'homework_id': 1, 'final_score': '95.0'},
          ],
        });
      }
      if (opts.path.endsWith('/api/course/10/rollcall-score')) {
        return _json({'score': '100.0', 'score_percentage': '10'});
      }
      if (opts.path.endsWith('/api/course/10/interaction-scores')) {
        return _json({
          'interaction_scores': [
            {'activity_id': 8, 'score': '100'},
          ],
        });
      }
      if (opts.path.endsWith('/api/course/10/classroom-exam-scores')) {
        return _json({
          'classroom_scores': [
            {'activity_id': 7, 'score': '88.0'},
          ],
        });
      }
      return _json({}, status: 404);
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final api = TronFullApiService(dio: dio, org: testOrg);
    final summary = await api.getCourseScoreSummary(10);

    expect(summary.totalScore, 91.5);
    expect(summary.percentages['homework'], 30.0);
    expect(summary.percentages['rollcall'], 10.0);
    expect(
      summary.items.any((e) => e.category == '作业' && e.title == 'HW1' && e.score == 95.0),
      isTrue,
    );
    expect(
      summary.items.any((e) => e.category == '点名' && e.score == 100.0),
      isTrue,
    );
    expect(
      summary.items.any((e) => e.category == '互动' && e.score == 100.0),
      isTrue,
    );
    expect(
      summary.items.any((e) => e.category == '随堂测试' && e.score == 88.0),
      isTrue,
    );
  });
}
