import 'package:plane/config/server_config.dart';

class Config {
  static String? googleClientId;
  static String? googleServerClientId;
  static String? googleIosClientId;
  static String? reversedGoogleIosClientId;
  static String? posthogApiKey;
  static String? posthogHost;
  static bool? magicLogin;
  static bool? emailPasswordLogin;
  static bool? hasUnsplashConfigured;
  static bool? hasOpenaiConfigured;
  static double? fileSizeLimit;
  static bool? isSmtpConfigured;
  /// Web app address, the same server the user chose (see [ServerConfig]).
  static String? get webUrl => ServerConfig.url;
  static set webUrl(String? value) => ServerConfig.url = value;
  static String? sentryDsn;

  /// [webUrl] joined with [path], with exactly one slash between them
  /// (WEB_URL may be configured with or without a trailing slash).
  static String webPath(String path) {
    final base = (webUrl ?? '').replaceAll(RegExp(r'/+$'), '');
    return '$base/${path.replaceAll(RegExp(r'^/+'), '')}';
  }
}
