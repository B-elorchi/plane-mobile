class ConfigsModel {
  ConfigsModel({
    this.googleClientId,
    this.googleServerClientId,
    this.googleIosClientId,
    this.reversedGoogleIosClientId,
    this.posthogApiKey,
    this.posthogHost,
    this.magicLogin,
    this.emailPasswordLogin,
    this.hasUnsplashConfigured,
    this.hasOpenaiConfigured,
    this.fileSizeLimit,
    this.isSmtpConfigured,
  });

  factory ConfigsModel.fromJson(Map<String, dynamic> response) {
    // Current Plane servers expose the config at /api/instances/ as
    // {"instance": {...}, "config": {...}}; the old /api/mobile-configs
    // endpoint returned a flat object.
    final Map<String, dynamic> json = response['config'] is Map
        ? Map<String, dynamic>.from(response['config'])
        : response;
    return ConfigsModel(
      googleClientId: json['google_client_id'] ?? '',
      googleServerClientId: json['google_server_client_id'] ?? '',
      googleIosClientId: json['google_ios_client_id'] ?? '',
      reversedGoogleIosClientId: json['reversed_google_ios_client_id'] ?? '',
      posthogApiKey: json['posthog_api_key'] ?? '',
      posthogHost: json['posthog_host'] ?? '',
      magicLogin: json['magic_login'] ?? json['is_magic_login_enabled'] ?? false,
      emailPasswordLogin: json['email_password_login'] ??
          json['is_email_password_enabled'] ??
          false,
      hasUnsplashConfigured: json['has_unsplash_configured'] ?? false,
      hasOpenaiConfigured:
          json['has_openai_configured'] ?? json['has_llm_configured'] ?? false,
      fileSizeLimit: json['file_size_limit']?.toDouble() ?? 0.0,
      isSmtpConfigured: json['is_smtp_configured'] ?? false,
    );
  }

  ConfigsModel empty() {
    return ConfigsModel(
      googleClientId: '',
      googleServerClientId: '',
      googleIosClientId: '',
      reversedGoogleIosClientId: '',
      posthogApiKey: '',
      posthogHost: '',
      magicLogin: false,
      emailPasswordLogin: false,
      hasUnsplashConfigured: false,
      hasOpenaiConfigured: false,
      fileSizeLimit: 0.0,
      isSmtpConfigured: false,
    );
  }

  String? googleClientId;
  String? googleServerClientId;
  String? googleIosClientId;
  String? reversedGoogleIosClientId;
  String? posthogApiKey;
  String? posthogHost;
  bool? magicLogin;
  bool? emailPasswordLogin;
  bool? hasUnsplashConfigured;
  bool? hasOpenaiConfigured;
  double? fileSizeLimit;
  bool? isSmtpConfigured;
}
