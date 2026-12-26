import 'dart:io' show Cookie;

import 'package:cookie_jar/cookie_jar.dart' show CookieJar;
import 'package:flutter_test/flutter_test.dart';
import 'package:tronclass/data/service/login.dart';

void main() {
  test('清理 CAS 临时会话，保留信任设备、单点登录和业务域会话', () async {
    final jar = CookieJar();
    final cas = Uri.parse('https://cas.guet.edu.cn/authserver/login');
    final courses = Uri.parse('https://courses.guet.edu.cn/');
    await jar.saveFromResponse(cas, [
      Cookie('JSESSIONID', 'session'),
      Cookie('route', 'node01'),
      Cookie('CASTGC', 'ticket'),
      Cookie('MULTIFACTOR_BROWSER_FINGERPRINT', 'device'),
    ]);
    await jar.saveFromResponse(courses, [Cookie('JSESSIONID', 'business')]);

    expect(await currentRoute(jar), 'node01');
    await removeCasSessionCookies(jar);
    expect(await currentRoute(jar), isEmpty);
    final remaining = await jar.loadForRequest(cas);
    expect({for (final c in remaining) c.name: c.value}, {
      'CASTGC': 'ticket',
      'MULTIFACTOR_BROWSER_FINGERPRINT': 'device',
    });
    final business = await jar.loadForRequest(courses);
    expect(business.single.name, 'JSESSIONID');
    expect(business.single.value, 'business');
  });
}
