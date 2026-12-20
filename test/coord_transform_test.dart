import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/utils/coord_transform.dart';

void main() {
  group('CoordTransform.wgs84ToGcj02', () {
    test('transforms coordinates inside China with expected offset', () {
      const lat = 25.2854;
      const lon = 110.3290;
      final result = CoordTransform.wgs84ToGcj02(lat, lon);

      expect(result.length, 2);
      expect((result[0] - lat).abs(), inInclusiveRange(0.0001, 0.02));
      expect((result[1] - lon).abs(), inInclusiveRange(0.0001, 0.02));
    });

    test('returns original coordinates outside China', () {
      final london = CoordTransform.wgs84ToGcj02(51.5074, -0.1278);
      expect(london, [51.5074, -0.1278]);

      final newYork = CoordTransform.wgs84ToGcj02(40.7128, -74.0060);
      expect(newYork, [40.7128, -74.0060]);
    });
  });
}
