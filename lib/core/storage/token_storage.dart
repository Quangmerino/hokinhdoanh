import 'package:shared_preferences/shared_preferences.dart';

/// Lưu trữ phiên đăng nhập (JWT access token) đa nền tảng (Web, Android, iOS, Desktop)
class TokenStorage {
  static const _tokenKey = 'hkd_access_token';
  static const _themeKey = 'hkd_theme_mode';
  static const _fontScaleKey = 'hkd_font_scale';
  static const _timeout = Duration(seconds: 2);

  Future<SharedPreferences?> _getPrefs() async {
    try {
      return await SharedPreferences.getInstance().timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveToken(String token) async {
    final prefs = await _getPrefs();
    await prefs?.setString(_tokenKey, token);
  }

  Future<String?> getToken() async {
    final prefs = await _getPrefs();
    final token = prefs?.getString(_tokenKey);
    if (token != null && token.isNotEmpty) return token;
    return null;
  }

  Future<void> clearToken() async {
    final prefs = await _getPrefs();
    await prefs?.remove(_tokenKey);
  }

  Future<void> saveThemeMode(String mode) async {
    final prefs = await _getPrefs();
    await prefs?.setString(_themeKey, mode);
  }

  Future<String?> getThemeMode() async {
    final prefs = await _getPrefs();
    return prefs?.getString(_themeKey);
  }

  Future<void> saveFontScale(double scale) async {
    final prefs = await _getPrefs();
    await prefs?.setDouble(_fontScaleKey, scale);
  }

  Future<double?> getFontScale() async {
    final prefs = await _getPrefs();
    return prefs?.getDouble(_fontScaleKey);
  }
}
