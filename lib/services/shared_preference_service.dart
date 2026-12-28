import 'package:plane/config/const.dart';
import 'package:plane/config/plane_keys.dart';
import 'package:plane/config/server_config.dart';
import 'package:plane/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/enums.dart';

class SharedPrefrenceServices {
  static late SharedPreferences instance;
  static Future<void> init() async {
    instance = await SharedPreferences.getInstance();
    ServerConfig.load(instance);
  }

  /// Signs out locally: removes the session cookie, user and cached settings
  /// but keeps the chosen server ([ServerConfig.prefKey]).
  static Future<void> clearSession() async {
    Const.accessToken = null;
    Const.refreshToken = null;
    Const.userId = null;
    for (final key in instance.getKeys().toList()) {
      if (key == ServerConfig.prefKey) continue;
      await instance.remove(key);
    }
  }

  static Future<Map<String, String>> setTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    Const.accessToken = accessToken;
    Const.refreshToken = refreshToken;
    await instance.setString(PlaneKeys.ACCESS_TOKEN, accessToken);
    await instance.setString(PlaneKeys.REFRESH_TOKEN, refreshToken);
    return {
      PlaneKeys.ACCESS_TOKEN: Const.accessToken!,
      PlaneKeys.REFRESH_TOKEN: Const.refreshToken!,
    };
  }

  static Map<String, String?> getTokens() {
    Const.accessToken = instance.getString(PlaneKeys.ACCESS_TOKEN);
    Const.refreshToken = instance.getString(PlaneKeys.REFRESH_TOKEN);
    // Older app versions stored a JWT here; Plane servers no longer accept
    // it. A session is stored as a cookie string (`name=value`), so drop
    // legacy tokens and let the user sign in again.
    if (Const.accessToken != null && !Const.accessToken!.contains('=')) {
      instance.remove(PlaneKeys.ACCESS_TOKEN);
      instance.remove(PlaneKeys.REFRESH_TOKEN);
      Const.accessToken = null;
      Const.refreshToken = null;
    }
    return {
      PlaneKeys.ACCESS_TOKEN: Const.accessToken,
      PlaneKeys.REFRESH_TOKEN: Const.refreshToken,
    };
  }

  static String? getUserID() {
    Const.userId = instance.getString(PlaneKeys.USER_ID);
    return Const.userId;
  }

  static Future<String> setUserID(String userId) async {
    Const.userId = userId;
    await instance.setString(PlaneKeys.USER_ID, userId);
    return Const.userId!;
  }

  static Future setDarkMode(bool value) async {
    await instance.setBool('dark_mode', value);
  }

  static bool getTheme() {
    return instance.getBool('dark_mode') ?? false;
  }

  static Future<void> setTheme(Map themeData) async {
    THEME theme = themeParser(theme: themeData['theme']??'light');
    await instance
        .setString(PlaneKeys.SELECTED_THEME, fromTHEME(theme: theme))
        .then((value) {
      if (theme == THEME.custom) {
        instance.setString('primary', themeData['primary'].toString());
        instance.setString('background', themeData['background'].toString());
        instance.setString('text', themeData['text'].toString());
        instance.setString(
            'sidebarBackground', themeData['sidebarBackground'].toString());
        instance.setString('sidebarText', themeData['sidebarText'].toString());
      }
    });
  }
}
