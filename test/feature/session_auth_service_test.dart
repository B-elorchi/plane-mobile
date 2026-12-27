import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plane/config/apis.dart';
import 'package:plane/models/config_model.dart';
import 'package:plane/services/session_auth_service.dart';

/// Minimal stand-in for Plane's `/auth/` endpoints: a CSRF token endpoint and
/// a form sign-in that answers with a redirect, like the real server.
Future<HttpServer> _fakePlane() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final res = request.response;
    if (request.method == 'GET' && request.uri.path == '/auth/get-csrf-token/') {
      res.headers.add('set-cookie', 'csrftoken=cookie-csrf; Path=/');
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'csrf_token': 'form-csrf'}));
    } else if (request.method == 'POST' &&
        request.uri.path == '/auth/sign-in/') {
      final body = Uri.splitQueryString(await utf8.decodeStream(request));
      final csrfOk = request.headers.value('x-csrftoken') == 'form-csrf' &&
          body['csrfmiddlewaretoken'] == 'form-csrf' &&
          (request.headers.value('cookie') ?? '').contains('csrftoken=');
      res.statusCode = HttpStatus.found;
      if (!csrfOk) {
        res.statusCode = HttpStatus.forbidden;
      } else if (body['password'] == 'secret') {
        res.headers.add('set-cookie', 'session-id=abc123; HttpOnly; Path=/');
        res.headers.set('location', 'https://web.example/');
      } else {
        res.headers.set('location',
            'https://web.example/?error_code=5055&error_message=AUTHENTICATION_FAILED_SIGN_IN');
      }
    } else {
      res.statusCode = HttpStatus.notFound;
    }
    await res.close();
  });
  return server;
}

void main() {
  late HttpServer server;

  setUpAll(() async {
    server = await _fakePlane();
    dotenv.testLoad(fileInput: 'BASE_API=http://127.0.0.1:${server.port}');
    APIs.baseApi = 'http://127.0.0.1:${server.port}';
  });

  tearDownAll(() => server.close(force: true));

  test('auth endpoints use the /auth/ routes of current Plane servers', () {
    expect(APIs.signIn, '/auth/sign-in/');
    expect(APIs.signUp, '/auth/sign-up/');
    expect(APIs.magicSignIn, '/auth/magic-sign-in/');
    expect(APIs.magicSignUp, '/auth/magic-sign-up/');
  });

  test('login returns the session cookie on success', () async {
    final cookie = await SessionAuthService.login(
        APIs.signIn, {'email': 'a@b.co', 'password': 'secret'});
    expect(cookie, 'session-id=abc123');
  });

  test('login surfaces the error carried by the redirect', () async {
    expect(
      () => SessionAuthService.login(
          APIs.signIn, {'email': 'a@b.co', 'password': 'wrong'}),
      throwsA(isA<PlaneAuthException>()
          .having((e) => e.message, 'message', 'AUTHENTICATION_FAILED_SIGN_IN')
          .having((e) => e.readableMessage, 'readable',
              'Authentication failed sign in')),
    );
  });

  test('config is read from the /api/instances/ response shape', () {
    final config = ConfigsModel.fromJson({
      'instance': {},
      'config': {
        'is_magic_login_enabled': true,
        'is_email_password_enabled': true,
        'file_size_limit': 5242880,
      },
    });
    expect(config.magicLogin, true);
    expect(config.emailPasswordLogin, true);
    expect(config.fileSizeLimit, 5242880.0);
    expect(config.googleClientId, '');
  });
}
