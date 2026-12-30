import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xjtu_course_genius/models/course.dart';
import 'package:xjtu_course_genius/services/api_service.dart';

void main() {
  late HttpServer server;
  late ApiService api;
  String? lastUri;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    api = ApiService()..connectPort(server.port);
    lastUri = null;

    server.listen((req) async {
      lastUri = req.uri.toString();
      req.response.headers.contentType = ContentType.json;
      switch (req.uri.path) {
        case '/api/batches':
          req.response.write('null');
          break;
        case '/api/volunteer/slots':
          req.response.write('null');
          break;
        case '/api/volunteer/check-slots':
          req.response.write('null');
          break;
        case '/api/courses/query/XGXK':
          req.response.write(jsonEncode({
            'total': 1,
            'courses': [
              {
                'teachingClassId': 'C1',
                'courseName': 'C++程序设计',
                'classCapacity': 80,
                'numberOfSelected': 45,
              }
            ],
          }));
          break;
        case '/api/courses/capacity':
          req.response.write(jsonEncode([
            {
              'teachingClassId': 'C1',
              'selected': 46,
              'capacity': 80,
              'hasRoom': true,
            }
          ]));
          break;
        case '/api/settings':
          if (req.method == 'POST') {
            final body = await utf8.decoder.bind(req).join();
            req.response.write(body);
          } else {
            req.response.write(jsonEncode({
              'pollIntervalMs': 300,
              'autoImeSwitch': false,
            }));
          }
          break;
        case '/api/session/check':
          req.response.statusCode = 500;
          req.response.write(jsonEncode({'error': '会话已过期'}));
          break;
        default:
          req.response.statusCode = 404;
          req.response.write(jsonEncode({'error': 'not found'}));
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    api.dispose();
    await server.close(force: true);
  });

  test('null list responses safely return empty lists', () async {
    expect(await api.getBatches(), isEmpty);
    expect(await api.getVolunteerSlots(), isEmpty);
    expect(await api.checkVolunteerSlots('A&B', 'XGXK', '1'), isEmpty);
    expect(lastUri, contains('A%26B'));
  });

  test('encodes keyword query parameter including + and refresh flag', () async {
    final res = await api.queryCourses('XGXK', keyword: 'C++', refresh: true);
    expect(lastUri, contains('keyword=C%2B%2B'));
    expect(lastUri, contains('refresh=1'));
    expect((res['courses'] as List), hasLength(1));
  });

  test('fetches batch capacity and settings', () async {
    final caps = await api.checkCapacityBatch(['C1']);
    expect(caps, hasLength(1));
    expect(caps.first.selected, 46);
    expect(caps.first.capacity, 80);

    final settings = await api.getSettings();
    expect(settings.pollIntervalMs, 300);
    expect(settings.autoImeSwitch, isFalse);

    final saved = await api.saveSettings(
        const AppSettings(pollIntervalMs: 500, autoImeSwitch: true));
    expect(saved.pollIntervalMs, 500);
    expect(saved.autoImeSwitch, isTrue);
  });

  test('maps expired session error to SessionExpiredException', () async {
    expect(() => api.checkSession(), throwsA(isA<SessionExpiredException>()));
  });
}
