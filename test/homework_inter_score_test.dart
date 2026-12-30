import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/full/data/tron_full_models.dart';

void main() {
  group('TronHomeworkInterScore.fromJson', () {
    test('匿名任务与嵌套 submission 字段解析（区分正文与互评评语）', () {
      final item = TronHomeworkInterScore.fromJson({
        'inter_score_id': 12,
        'is_anonymous': true,
        'student_name': '张三',
        'reviewer_comment': '逻辑清晰，排版整洁',
        'score': '92.5',
        'status': 'scored',
        'inter_score_end_time': '2026-12-31T12:00:00Z',
        'submission': {
          'id': 88,
          'comment': '<p>这是待评作业正文</p>',
          'uploads': [
            {'id': 501, 'name': 'report.pdf', 'size': 2048},
          ],
        },
      });

      expect(item.id, 12);
      expect(item.submissionId, 88);
      expect(item.isAnonymous, isTrue);
      expect(item.targetName, '匿名同学');
      expect(item.content, '<p>这是待评作业正文</p>');
      expect(item.comment, '逻辑清晰，排版整洁');
      expect(item.uploads.length, 1);
      expect(item.uploads.first.name, 'report.pdf');
      expect(item.score, 92.5);
      expect(item.isScored, isTrue);
      expect(item.deadline, isNotNull);
    });

    test('实名待评分任务与 score 为 null 的状态判断', () {
      final item = TronHomeworkInterScore.fromJson({
        'id': 25,
        'homework_submission_id': 102,
        'user_name': '李四',
        'submission_content': '第二份作业内容',
        'status': 'pending',
        'score': null,
        'comment': '',
      });

      expect(item.id, 25);
      expect(item.submissionId, 102);
      expect(item.isAnonymous, isFalse);
      expect(item.targetName, '李四');
      expect(item.content, '第二份作业内容');
      expect(item.score, isNull);
      expect(item.isScored, isFalse);

      final updated = item.copyWith(
        score: 88,
        comment: '完成度不错',
        status: 'scored',
      );
      expect(updated.score, 88);
      expect(updated.comment, '完成度不错');
      expect(updated.isScored, isTrue);
      expect(updated.targetName, '李四');
    });

    test('无姓名与数值型 score 兼容解析', () {
      final item = TronHomeworkInterScore.fromJson({
        'id': 30,
        'score': 95,
        'content': '纯文本正文',
      });

      expect(item.targetName, '匿名同学');
      expect(item.score, 95.0);
      expect(item.isScored, isTrue);
      expect(item.uploads, isEmpty);
    });
  });
}
