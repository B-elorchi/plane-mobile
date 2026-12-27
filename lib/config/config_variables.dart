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
  static String? webUrl;
  static String? sentryDsn;

  /// [webUrl] joined with [path], with exactly one slash between them
  /// (WEB_URL may be configured with or without a trailing slash).
  static String webPath(String path) {
    final base = (webUrl ?? '').replaceAll(RegExp(r'/+$'), '');
    return '$base/${path.replaceAll(RegExp(r'^/+'), '')}';
  }
}
