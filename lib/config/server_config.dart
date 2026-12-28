import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thrown by [ServerConfig.verify] with a message that can be shown as is.
class ServerUrlException implements Exception {
  ServerUrlException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The Plane server the app talks to, entered by the user and saved in
/// shared preferences.
///
/// Every API, auth and web URL is built from [url] (see `APIs.baseApi` and
/// `Config.webUrl`). `BASE_API` from `.env` is only used to prefill the
/// server field ([suggestedUrl]); it is never used without the user saving it.
class ServerConfig {
  static const String prefKey = 'plane_server_url';

  static String? _url;

  /// The saved server, normalized (e.g. `https://plane.example.com`), or
  /// null when the user has not chosen one yet.
  static String? get url => _url;

  static bool get isSet => (_url ?? '').isNotEmpty;

  /// Sets the server for this run only (tests, or after [save]).
  static set url(String? value) =>
      _url = value == null ? null : (normalize(value) ?? value);

  /// Reads the saved server from [prefs].
  static String? load(SharedPreferences prefs) {
    final saved = prefs.getString(prefKey);
    _url = saved == null ? null : normalize(saved);
    return _url;
  }

  /// Normalizes and saves [input]; returns the saved URL.
  static Future<String> save(SharedPreferences prefs, String input) async {
    final normalized = normalize(input);
    if (normalized == null) {
      throw ServerUrlException('Enter a valid server address, '
          'for example https://plane.example.com');
    }
    await prefs.setString(prefKey, normalized);
    _url = normalized;
    return normalized;
  }

  /// Value to prefill the server field with: the saved server, else
  /// `BASE_API` from `.env` when one was bundled, else empty.
  static String get suggestedUrl {
    if (isSet) return _url!;
    final fromEnv = dotenv.isInitialized ? dotenv.env['BASE_API'] : null;
    return normalize(fromEnv ?? '') ?? '';
  }

  /// Turns user input such as `plane.example.com/` into
  /// `https://plane.example.com`: adds `https://` when no scheme is given,
  /// lowercases scheme and host, drops credentials, query, fragment and
  /// trailing slashes. Returns null when [input] is not an http(s) address.
  static String? normalize(String input) {
    var text = input.trim();
    if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
    if (!text.contains('://')) text = 'https://$text';
    final Uri uri;
    try {
      uri = Uri.parse(text);
    } on FormatException {
      return null;
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    final port = uri.hasPort ? ':${uri.port}' : '';
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    return '$scheme://${uri.host.toLowerCase()}$port$path';
  }

  /// Checks that [url] (already normalized) is a reachable Plane instance by
  /// calling `GET /api/instances/`, which every Plane server answers without
  /// authentication. Throws [ServerUrlException] with a readable message.
  static Future<void> verify(String url, {Dio? dio}) async {
    final client = dio ??
        Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ));
    final Response response;
    try {
      response = await client.get('$url/api/instances/',
          options: Options(responseType: ResponseType.json));
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null) {
        throw ServerUrlException('$url answered with HTTP $status. '
            'It does not look like a Plane server; check the address.');
      }
      throw ServerUrlException('Could not reach $url. Check the address and '
          'your connection (${_describe(e)}).');
    }
    final data = response.data;
    if (data is! Map ||
        !(data.containsKey('instance') || data.containsKey('config'))) {
      throw ServerUrlException('$url is reachable but is not a Plane server '
          '(no Plane instance information at /api/instances/).');
    }
  }

  static String _describe(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'timed out';
      case DioExceptionType.badCertificate:
        return 'invalid TLS certificate';
      default:
        final error = e.error?.toString() ?? e.message ?? '';
        return error.isEmpty ? 'connection failed' : error;
    }
  }
}
