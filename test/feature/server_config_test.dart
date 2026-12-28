import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plane/config/apis.dart';
import 'package:plane/config/config_variables.dart';
import 'package:plane/config/const.dart';
import 'package:plane/config/plane_keys.dart';
import 'package:plane/config/server_config.dart';
import 'package:plane/repository/profile_provider_service.dart';
import 'package:plane/services/dio_service.dart';
import 'package:plane/services/session_auth_service.dart';
import 'package:plane/services/shared_preference_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake Plane server that records the paths it was asked for.
Future<HttpServer> _fakePlane(List<String> seen, {bool plane = true}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    seen.add('${request.method} ${request.uri.path}');
    final res = request.response;
    res.headers.contentType = ContentType.json;
    if (!plane) {
      res.statusCode = HttpStatus.notFound;
      res.write('{"detail": "Not found"}');
    } else if (request.uri.path == '/api/instances/') {
      res.write(jsonEncode({
        'instance': {'instance_name': 'Test'},
        'config': {'is_email_password_enabled': true},
      }));
    } else if (request.uri.path == '/auth/get-csrf-token/') {
      res.write(jsonEncode({'csrf_token': 't'}));
    } else if (request.uri.path == '/auth/sign-in/') {
      res.statusCode = HttpStatus.found;
      res.headers.add('set-cookie', 'session-id=s1; Path=/');
      res.headers.set('location', '/');
    } else if (request.uri.path == '/api/users/me/') {
      res.write(jsonEncode({'id': 'u1', 'email': 'a@b.co'}));
    } else if (request.uri.path == '/api/users/me/profile/') {
      res.write(jsonEncode({'id': 'p1', 'is_onboarded': true}));
    } else {
      res.statusCode = HttpStatus.notFound;
    }
    await res.close();
  });
  return server;
}

void main() {
  group('normalize', () {
    final cases = {
      'plane.example.com': 'https://plane.example.com',
      '  plane.example.com/  ': 'https://plane.example.com',
      'https://plane.example.com///': 'https://plane.example.com',
      'HTTPS://Plane.Example.COM': 'https://plane.example.com',
      'http://192.168.1.10:8080/': 'http://192.168.1.10:8080',
      'plane.example.com:8443': 'https://plane.example.com:8443',
      'https://example.com/plane/': 'https://example.com/plane',
      'https://plane.example.com/?x=1#top': 'https://plane.example.com',
      'https://user:pw@plane.example.com': 'https://plane.example.com',
    };
    cases.forEach((input, expected) {
      test('"$input" -> $expected', () {
        expect(ServerConfig.normalize(input), expected);
      });
    });

    for (final bad in ['', '   ', 'ftp://plane.example.com', 'https://',
        'plane example.com']) {
      test('rejects "$bad"', () => expect(ServerConfig.normalize(bad), null));
    }
  });

  group('persistence', () {
    setUp(() async {
      ServerConfig.url = null;
      dotenv.testLoad(fileInput: '');
    });

    test('nothing saved means no server', () async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefrenceServices.init();
      expect(ServerConfig.isSet, false);
      expect(APIs.baseApi, '');
      expect(ServerConfig.suggestedUrl, '');
    });

    test('.env BASE_API is only a prefilled suggestion', () async {
      SharedPreferences.setMockInitialValues({});
      dotenv.testLoad(fileInput: 'BASE_API=https://env.example/');
      await SharedPrefrenceServices.init();
      expect(ServerConfig.isSet, false);
      expect(APIs.baseApi, '');
      expect(ServerConfig.suggestedUrl, 'https://env.example');
    });

    test('save normalizes, stores and is read back on the next start',
        () async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefrenceServices.init();
      final saved = await ServerConfig.save(
          SharedPrefrenceServices.instance, 'plane.example.com/');
      expect(saved, 'https://plane.example.com');
      expect(SharedPrefrenceServices.instance.getString(ServerConfig.prefKey),
          'https://plane.example.com');

      // Next app start.
      ServerConfig.url = null;
      await SharedPrefrenceServices.init();
      expect(ServerConfig.url, 'https://plane.example.com');
      expect(ServerConfig.suggestedUrl, 'https://plane.example.com');
    });

    test('save rejects an invalid address', () async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefrenceServices.init();
      expect(
          () => ServerConfig.save(SharedPrefrenceServices.instance, 'ftp://x'),
          throwsA(isA<ServerUrlException>()));
      expect(ServerConfig.isSet, false);
    });

    test('signing out clears the session cookie but keeps the server',
        () async {
      SharedPreferences.setMockInitialValues({
        ServerConfig.prefKey: 'https://plane.example.com',
        PlaneKeys.ACCESS_TOKEN: 'session-id=abc',
        PlaneKeys.REFRESH_TOKEN: 'r',
        PlaneKeys.USER_ID: 'u1',
      });
      await SharedPrefrenceServices.init();
      SharedPrefrenceServices.getTokens();
      expect(Const.accessToken, 'session-id=abc');

      await SharedPrefrenceServices.clearSession();
      final prefs = SharedPrefrenceServices.instance;
      expect(Const.accessToken, null);
      expect(Const.userId, null);
      expect(prefs.getString(PlaneKeys.ACCESS_TOKEN), null);
      expect(prefs.getString(PlaneKeys.USER_ID), null);
      expect(prefs.getString(ServerConfig.prefKey), 'https://plane.example.com');
      expect(ServerConfig.url, 'https://plane.example.com');
    });
  });

  group('requests use the saved server', () {
    late HttpServer a;
    late HttpServer b;
    final seenA = <String>[];
    final seenB = <String>[];

    setUpAll(() async {
      a = await _fakePlane(seenA);
      b = await _fakePlane(seenB);
    });

    tearDownAll(() async {
      await a.close(force: true);
      await b.close(force: true);
    });

    setUp(() {
      seenA.clear();
      seenB.clear();
    });

    test('API, auth and web URLs follow the saved server', () async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefrenceServices.init();
      final urlA = 'http://127.0.0.1:${a.port}';
      final urlB = 'http://127.0.0.1:${b.port}';

      await ServerConfig.save(SharedPrefrenceServices.instance, '$urlA/');
      expect(APIs.configApi, '$urlA/api/instances/');
      expect(APIs.listWorkspaces, '$urlA/api/users/me/workspaces/');
      expect(Config.webUrl, urlA);
      expect(Config.webPath('ws/projects'), '$urlA/ws/projects');

      final cookie = await SessionAuthService.login(
          APIs.signIn, {'email': 'a@b.co', 'password': 'x'});
      expect(cookie, 'session-id=s1');
      Const.accessToken = cookie;
      await ProfileService(DioConfig()).getProfile();
      expect(seenA, containsAll(['POST /auth/sign-in/', 'GET /api/users/me/']));
      expect(seenB, isEmpty);

      // Changing server: the same getters now point at the new one.
      await ServerConfig.save(SharedPrefrenceServices.instance, urlB);
      seenA.clear();
      expect(APIs.configApi, '$urlB/api/instances/');
      expect(Config.webUrl, urlB);
      await ProfileService(DioConfig()).getProfile();
      expect(seenB, contains('GET /api/users/me/'));
      expect(seenA, isEmpty);
    });

    test('verify accepts a Plane instance', () async {
      await ServerConfig.verify('http://127.0.0.1:${a.port}');
      expect(seenA, ['GET /api/instances/']);
    });
  });

  group('verify reports a clear error', () {
    test('for a server that is not Plane', () async {
      final seen = <String>[];
      final other = await _fakePlane(seen, plane: false);
      addTearDown(() => other.close(force: true));
      await expectLater(
          ServerConfig.verify('http://127.0.0.1:${other.port}'),
          throwsA(isA<ServerUrlException>().having((e) => e.message, 'message',
              contains('does not look like a Plane server'))));
    });

    test('for a server that is not reachable', () async {
      // Bind and close to get a port nothing listens on.
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = s.port;
      await s.close();
      await expectLater(
          ServerConfig.verify('http://127.0.0.1:$port'),
          throwsA(isA<ServerUrlException>()
              .having((e) => e.message, 'message', contains('Could not reach'))));
    });
  });
}
