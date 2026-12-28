import 'package:shared_preferences/shared_preferences.dart';

/// Persists authentication tokens, onboarding completion, and active role mode.
class TokenStorage {
  TokenStorage(this._prefs);

  static const _accessTokenKey = 'dekatin_access_token';
  static const _refreshTokenKey = 'dekatin_refresh_token';
  static const _onboardingKey = 'dekatin_onboarding_done';
  static const _activeModeKey = 'dekatin_active_mode';
  static const _rememberedEmailKey = 'dekatin_remembered_email';
  static const _dismissedUpdateVersionKey = 'dekatin_dismissed_update_version';

  final SharedPreferences _prefs;

  String? get accessToken => _prefs.getString(_accessTokenKey);
  String? get refreshToken => _prefs.getString(_refreshTokenKey);
  bool get onboardingCompleted => _prefs.getBool(_onboardingKey) ?? false;
  String get activeMode => _prefs.getString(_activeModeKey) ?? 'customer';
  String? get rememberedEmail => _prefs.getString(_rememberedEmailKey);
  String? get dismissedUpdateVersion =>
      _prefs.getString(_dismissedUpdateVersionKey);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _prefs.setString(_accessTokenKey, accessToken);
    await _prefs.setString(_refreshTokenKey, refreshToken);
  }

  Future<void> clearTokens() async {
    await _prefs.remove(_accessTokenKey);
    await _prefs.remove(_refreshTokenKey);
  }

  Future<void> setOnboardingCompleted(bool value) async {
    await _prefs.setBool(_onboardingKey, value);
  }

  Future<void> setActiveMode(String mode) async {
    await _prefs.setString(_activeModeKey, mode);
  }

  Future<void> setRememberedEmail(String? email) async {
    final trimmed = email?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _prefs.remove(_rememberedEmailKey);
    } else {
      await _prefs.setString(_rememberedEmailKey, trimmed);
    }
  }

  Future<void> setDismissedUpdateVersion(String? version) async {
    final trimmed = version?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _prefs.remove(_dismissedUpdateVersionKey);
    } else {
      await _prefs.setString(_dismissedUpdateVersionKey, trimmed);
    }
  }
}
