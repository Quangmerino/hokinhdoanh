import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/store_config.dart';
import '../models/user_model.dart';

/// Lưu trữ phiên đăng nhập (JWT access token + hồ sơ người dùng + cấu hình)
/// đa nền tảng (Web/PWA, Android, iOS, Desktop).
class TokenStorage {
  static const _tokenKey = 'hkd_access_token';
  static const _cachedUserKey = 'hkd_cached_user';
  static const _cachedStoreKey = 'hkd_cached_store_config';
  static const _lastIdentifierKey = 'hkd_last_identifier';
  static const _rememberMeKey = 'hkd_remember_me';
  static const _themeKey = 'hkd_theme_mode';
  static const _fontScaleKey = 'hkd_font_scale';
  static const _pendingSyncKey = 'hkd_pending_sync_queue';
  static const _morningReportReadKey = 'hkd_morning_report_read_date';
  static const _timeout = Duration(seconds: 8);

  SharedPreferences? _cachedPrefs;

  Future<SharedPreferences?> _getPrefs() async {
    if (_cachedPrefs != null) return _cachedPrefs;
    try {
      _cachedPrefs = await SharedPreferences.getInstance().timeout(_timeout);
      return _cachedPrefs;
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

  Future<void> saveUser(UserModel user) async {
    final prefs = await _getPrefs();
    if (prefs == null) return;
    // Không lưu passwordHash vào SharedPreferences
    final safeUser = user.copyWith(passwordHash: '');
    await prefs.setString(_cachedUserKey, jsonEncode(safeUser.toMap()));
  }

  Future<UserModel?> getUser() async {
    final prefs = await _getPrefs();
    final raw = prefs?.getString(_cachedUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        final user = UserModel.fromMap(map);
        if (user.id > 0 || user.phone.isNotEmpty || user.email.isNotEmpty) {
          return user;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> clearUser() async {
    final prefs = await _getPrefs();
    await prefs?.remove(_cachedUserKey);
  }

  Future<void> saveStoreConfig(StoreConfig config) async {
    final prefs = await _getPrefs();
    if (prefs == null) return;
    await prefs.setString(_cachedStoreKey, jsonEncode(config.toMap()));
  }

  Future<StoreConfig?> getStoreConfig() async {
    final prefs = await _getPrefs();
    final raw = prefs?.getString(_cachedStoreKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return StoreConfig.fromMap(map);
      }
    } catch (_) {}
    return null;
  }

  Future<void> clearStoreConfig() async {
    final prefs = await _getPrefs();
    await prefs?.remove(_cachedStoreKey);
  }

  Future<void> saveLastIdentifier(String identifier) async {
    final clean = identifier.trim();
    if (clean.isEmpty) return;
    final prefs = await _getPrefs();
    await prefs?.setString(_lastIdentifierKey, clean);
  }

  Future<String?> getLastIdentifier() async {
    final prefs = await _getPrefs();
    final val = prefs?.getString(_lastIdentifierKey);
    if (val != null && val.isNotEmpty) return val;
    return null;
  }

  Future<void> saveRememberMe(bool remember) async {
    final prefs = await _getPrefs();
    await prefs?.setBool(_rememberMeKey, remember);
  }

  Future<bool> getRememberMe() async {
    final prefs = await _getPrefs();
    return prefs?.getBool(_rememberMeKey) ?? true;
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

  Future<void> savePendingSyncQueue(List<Map<String, dynamic>> items) async {
    final prefs = await _getPrefs();
    if (prefs == null) return;
    if (items.isEmpty) {
      await prefs.remove(_pendingSyncKey);
    } else {
      await prefs.setString(_pendingSyncKey, jsonEncode(items));
    }
  }

  Future<List<Map<String, dynamic>>> getPendingSyncQueue() async {
    final prefs = await _getPrefs();
    final raw = prefs?.getString(_pendingSyncKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> clearPendingSyncQueue() async {
    final prefs = await _getPrefs();
    await prefs?.remove(_pendingSyncKey);
  }

  Future<void> saveLastReadMorningReportDate(String isoDate) async {
    final prefs = await _getPrefs();
    await prefs?.setString(_morningReportReadKey, isoDate);
  }

  Future<String?> getLastReadMorningReportDate() async {
    final prefs = await _getPrefs();
    final val = prefs?.getString(_morningReportReadKey);
    if (val != null && val.isNotEmpty) return val;
    return null;
  }
}
