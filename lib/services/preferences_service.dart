import 'package:shared_preferences/shared_preferences.dart';

/// Persists lightweight user profile and app settings via SharedPreferences.
class PreferencesService {
  static const String _keyUsername = 'mm_username';
  static const String _keyBio = 'mm_bio';
  static const String _keyAvatarPath = 'mm_avatar_path';
  static const String _keyTmdbApiKey = 'mm_tmdb_api_key';
  static const String _keyCompactGrid = 'mm_compact_grid';

  static const String defaultUsername = 'Cinema Lover';
  static const String defaultBio =
      'Collecting stories frame by frame in my private film journal.';
  static const String envTmdbKey = String.fromEnvironment('TMDB_API_KEY');

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String> getUsername() async {
    final prefs = await _prefs;
    return prefs.getString(_keyUsername) ?? defaultUsername;
  }

  Future<void> setUsername(String value) async {
    final prefs = await _prefs;
    await prefs.setString(_keyUsername, value.trim().isEmpty ? defaultUsername : value.trim());
  }

  Future<String> getBio() async {
    final prefs = await _prefs;
    return prefs.getString(_keyBio) ?? defaultBio;
  }

  Future<void> setBio(String value) async {
    final prefs = await _prefs;
    await prefs.setString(_keyBio, value.trim().isEmpty ? defaultBio : value.trim());
  }

  Future<String?> getAvatarPath() async {
    final prefs = await _prefs;
    return prefs.getString(_keyAvatarPath);
  }

  Future<void> setAvatarPath(String? path) async {
    final prefs = await _prefs;
    if (path == null || path.isEmpty) {
      await prefs.remove(_keyAvatarPath);
    } else {
      await prefs.setString(_keyAvatarPath, path);
    }
  }

  Future<String> getTmdbApiKey() async {
    final prefs = await _prefs;
    final stored = prefs.getString(_keyTmdbApiKey)?.trim() ?? '';
    if (stored.isNotEmpty) return stored;
    return envTmdbKey.trim();
  }

  Future<void> setTmdbApiKey(String key) async {
    final prefs = await _prefs;
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_keyTmdbApiKey);
    } else {
      await prefs.setString(_keyTmdbApiKey, trimmed);
    }
  }

  Future<bool> getCompactGrid() async {
    final prefs = await _prefs;
    return prefs.getBool(_keyCompactGrid) ?? false;
  }

  Future<void> setCompactGrid(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_keyCompactGrid, value);
  }
}
