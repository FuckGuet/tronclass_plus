import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/full/config/full_mode_config.dart';

void main() {
  tearDown(() => FullModeConfig.setBehaviorForTest(null));

  test('detects rollcall activity and notification types', () {
    expect(FullModeConfig.isRollcallType('rollcall'), isTrue);
    expect(FullModeConfig.isRollcallType('qr_rollcall'), isTrue);
    expect(FullModeConfig.isRollcallType('number_rollcall'), isTrue);
    expect(FullModeConfig.isRollcallType('radar_rollcall'), isTrue);
    expect(FullModeConfig.isRollcallType('self_registration_rollcall'), isTrue);
    expect(FullModeConfig.isRollcallType('group_rollcall'), isTrue);
    expect(FullModeConfig.isRollcallType('rollcall_alert'), isTrue);

    expect(FullModeConfig.isRollcallType('homework'), isFalse);
    expect(FullModeConfig.isRollcallType('exam'), isFalse);
    expect(FullModeConfig.isRollcallType('forum'), isFalse);
    expect(FullModeConfig.isRollcallType(null), isFalse);
  });

  test('detects rollcall URLs and API routes', () {
    expect(
      FullModeConfig.isRollcallUrlOrRoute('/ongoing-rollcall-list'),
      isTrue,
    );
    expect(
      FullModeConfig.isRollcallUrlOrRoute('/course/12/qrcode-rollcall/9'),
      isTrue,
    );
    expect(
      FullModeConfig.isRollcallUrlOrRoute('/api/radar/rollcalls?api_version=1.1.0'),
      isTrue,
    );
    expect(
      FullModeConfig.isRollcallUrlOrRoute('/api/rollcall/42/answer'),
      isTrue,
    );
    expect(
      FullModeConfig.isRollcallUrlOrRoute('/api/course/1/student-onprogress-rollcalls'),
      isTrue,
    );
    expect(
      FullModeConfig.isRollcallUrlOrRoute('/api/courses/1/homework-activities'),
      isFalse,
    );
    expect(FullModeConfig.isRollcallUrlOrRoute('/api/my-courses'), isFalse);
  });

  test('defaults to bridge behavior and switches cleanly between hide and bridge', () {
    expect(FullModeConfig.behavior, FullModeRollcallBehavior.bridge);
    expect(FullModeConfig.isRollcallBridged, isTrue);
    expect(FullModeConfig.isRollcallHidden, isFalse);

    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.hide);
    expect(FullModeConfig.isRollcallHidden, isTrue);
    expect(FullModeConfig.isRollcallBridged, isFalse);
    expect(FullModeConfig.buildVariantKey, 'hide');

    FullModeConfig.setBehaviorForTest(FullModeRollcallBehavior.bridge);
    expect(FullModeConfig.isRollcallHidden, isFalse);
    expect(FullModeConfig.isRollcallBridged, isTrue);
    expect(FullModeConfig.buildVariantKey, 'bridge');
  });
}
