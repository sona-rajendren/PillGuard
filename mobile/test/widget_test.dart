import 'package:flutter_test/flutter_test.dart';
import 'package:pillguard/api.dart';

void main() {
  group('Api.normalizeUrl', () {
    test('adds scheme and /api to a bare host:port', () {
      expect(
        Api.normalizeUrl('192.168.1.10:5000'),
        'http://192.168.1.10:5000/api',
      );
    });
    test('keeps https and does not double /api', () {
      expect(
        Api.normalizeUrl('https://pg.onrender.com/api/'),
        'https://pg.onrender.com/api',
      );
    });
    test('appends /api to a deployed root URL', () {
      expect(
        Api.normalizeUrl('https://pg.onrender.com'),
        'https://pg.onrender.com/api',
      );
    });
    test('empty input falls back to the build-time default', () {
      expect(Api.normalizeUrl('  '), defaultBaseUrl);
    });
  });
}
