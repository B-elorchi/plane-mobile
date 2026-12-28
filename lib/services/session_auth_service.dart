import 'package:dio/dio.dart';
import 'package:plane/config/apis.dart';

/// Error returned by Plane's `/auth/*` endpoints.
///
/// Plane reports auth failures by redirecting to the web app with
/// `error_code` / `error_message` query parameters, or (for JSON endpoints
/// such as magic-generate) with a JSON body containing the same keys.
class PlaneAuthException implements Exception {
  PlaneAuthException(this.code, this.message);
  final String? code;
  final String message;

  /// Turns `USER_DOES_NOT_EXIST` into `User does not exist`.
  String get readableMessage {
    if (message.isEmpty) {
      return code != null ? 'Error code $code' : 'Something went wrong!';
    }
    if (!RegExp(r'^[A-Z0-9_]+$').hasMatch(message)) return message;
    final text = message.replaceAll('_', ' ').toLowerCase();
    return text[0].toUpperCase() + text.substring(1);
  }

  @override
  String toString() => 'PlaneAuthException($code, $message)';
}

/// Session (cookie) based authentication against current Plane servers.
///
/// Plane removed the old JWT endpoints (`/api/sign-in/`, `/api/magic-sign-in/`,
/// `/api/social-auth/` ...) which now return 404. Authentication lives under
/// `/auth/` and works like the web app: a CSRF protected form POST that sets a
/// `session-id` cookie and answers with a redirect. The API (`/api/...`)
/// authenticates requests with that cookie.
class SessionAuthService {
  static Dio _dio() => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          followRedirects: false,
          // Successful auth and auth errors are both 302 redirects.
          validateStatus: (status) => status != null && status < 400,
        ),
      );

  /// POSTs [fields] to the `/auth/` endpoint [path] (e.g. `/auth/sign-in/`)
  /// and returns the `Cookie` header value for the new session.
  static Future<String> login(String path, Map<String, String> fields) async {
    final dio = _dio();
    final baseUrl = APIs.baseApi;

    final csrfResponse = await dio.get('$baseUrl/auth/get-csrf-token/');
    final String csrfToken = csrfResponse.data['csrf_token'].toString();
    final csrfCookies = _cookies(csrfResponse.headers);

    final response = await dio.post(
      '$baseUrl$path',
      data: {...fields, 'csrfmiddlewaretoken': csrfToken},
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {
          'X-CSRFToken': csrfToken,
          // Django checks the Referer of HTTPS form posts against the host.
          'Referer': '$baseUrl/',
          if (csrfCookies.isNotEmpty) 'Cookie': _cookieHeader(csrfCookies),
        },
      ),
    );

    final location = response.headers.value('location');
    if (location != null) {
      final params = Uri.tryParse(location)?.queryParameters ?? {};
      if (params['error_code'] != null || params['error_message'] != null) {
        throw PlaneAuthException(
            params['error_code'], params['error_message'] ?? '');
      }
    }

    final sessionCookies = Map.of(_cookies(response.headers))
      ..removeWhere((name, _) => !name.toLowerCase().contains('session'));
    if (sessionCookies.isEmpty) {
      throw PlaneAuthException(
          null,
          'Sign-in returned no session cookie (HTTP ${response.statusCode}, '
          'redirect: ${location ?? 'none'})');
    }
    return _cookieHeader(sessionCookies);
  }

  /// Converts a DioException from a JSON auth endpoint into a readable error.
  static PlaneAuthException fromDioException(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      return PlaneAuthException(data['error_code']?.toString(),
          (data['error_message'] ?? data['error'] ?? data['detail'] ?? '')
              .toString());
    }
    return PlaneAuthException(null, '');
  }

  static Map<String, String> _cookies(Headers headers) {
    final result = <String, String>{};
    for (final raw in headers['set-cookie'] ?? const <String>[]) {
      final pair = raw.split(';').first;
      final index = pair.indexOf('=');
      if (index <= 0) continue;
      final value = pair.substring(index + 1).trim();
      // Expired cookies (e.g. `sessionid=""; Max-Age=0`) are deletions.
      if (value.isEmpty || value == '""') continue;
      result[pair.substring(0, index).trim()] = value;
    }
    return result;
  }

  static String _cookieHeader(Map<String, String> cookies) =>
      cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
}
