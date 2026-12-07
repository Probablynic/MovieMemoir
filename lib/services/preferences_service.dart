import 'dart:convert';
import 'package:movie_memoir/models/tmdb_account.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists lightweight user profile, TMDB connection, and app settings via SharedPreferences.
class PreferencesService {
  static const String _keyUsername = 'mm_username';
  static const String _keyBio = 'mm_bio';
  static const String _keyAvatarPath = 'mm_avatar_path';
  static const String _keyTmdbApiKey = 'mm_tmdb_api_key';
  static const String _keyTmdbSessionId = 'mm_tmdb_session_id';
  static const String _keyTmdbAccount = 'mm_tmdb_account';
  static const String _keyTmdbDisconnected = 'mm_tmdb_disconnected';
  static const String _keyBackupSnapshot = 'mm_backup_snapshot_v1';
  static const String _keyCompactGrid = 'mm_compact_grid';

  static const String defaultUsername = 'Cinema Lover';
  static const String defaultBio =
      'Collecting stories frame by frame in my private film journal.';
  static const String envTmdbKey = String.fromEnvironment('TMDB_API_KEY');
  static const String defaultTmdbToken =
      'eyJhbGciOiJIUzI1NiJ9.eyJhdWQiOiJhM2VlMjJkY2Q2MjAwMmU5YzBkZjhjNzMxMTU1ODcxYSIsIm5iZiI6MTc5NjE0Mzg0MS40OTUwMDAxLCJzdWIiOiI2YjBlZmFlMWE1ZTAwZjdiMzJiNGU3MjQiLCJzY29wZXMiOlsiYXBpX3JlYWQiXSwidmVyc2lvbiI6MX0.spC_5x4A1uHTlyPrHmg-HhSc6CHKxhpyIFzpjhYOySc';
  static const String defaultTmdbApiKey = 'a3ee22dcd62002e9c0df8c731155871a';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String> getUsername() async {
    final prefs = await _prefs;
    return prefs.getString(_keyUsername) ?? defaultUsername;
  }

  Future<void> setUsername(String value) async {
    final prefs = await _prefs;
    await prefs.setString(
      _keyUsername,
      value.trim().isEmpty ? defaultUsername : value.trim(),
    );
  }

  Future<String> getBio() async {
    final prefs = await _prefs;
    return prefs.getString(_keyBio) ?? defaultBio;
  }

  Future<void> setBio(String value) async {
    final prefs = await _prefs;
    await prefs.setString(
      _keyBio,
      value.trim().isEmpty ? defaultBio : value.trim(),
    );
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
    if (prefs.getBool(_keyTmdbDisconnected) == true) {
      return '';
    }
    final stored = prefs.getString(_keyTmdbApiKey)?.trim() ?? '';
    if (stored.isNotEmpty) return stored;
    if (envTmdbKey.trim().isNotEmpty) return envTmdbKey.trim();
    return defaultTmdbToken;
  }

  Future<void> setTmdbApiKey(String key) async {
    final prefs = await _prefs;
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_keyTmdbApiKey);
      await prefs.setBool(_keyTmdbDisconnected, true);
    } else {
      await prefs.setBool(_keyTmdbDisconnected, false);
      await prefs.setString(_keyTmdbApiKey, trimmed);
    }
  }

  Future<String?> getTmdbSessionId() async {
    final prefs = await _prefs;
    return prefs.getString(_keyTmdbSessionId);
  }

  Future<void> setTmdbSessionId(String? sessionId) async {
    final prefs = await _prefs;
    final trimmed = sessionId?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(_keyTmdbSessionId);
    } else {
      await prefs.setString(_keyTmdbSessionId, trimmed);
    }
  }

  Future<TmdbAccount?> getTmdbAccount() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keyTmdbAccount);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return TmdbAccount.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<void> setTmdbAccount(TmdbAccount? account) async {
    final prefs = await _prefs;
    if (account == null) {
      await prefs.remove(_keyTmdbAccount);
      await prefs.remove(_keyTmdbSessionId);
    } else {
      await prefs.setString(_keyTmdbAccount, jsonEncode(account.toJson()));
      if (account.sessionId != null && account.sessionId!.isNotEmpty) {
        await prefs.setString(_keyTmdbSessionId, account.sessionId!);
      }
    }
  }

  Future<void> clearTmdbConnection() async {
    final prefs = await _prefs;
    await prefs.setBool(_keyTmdbDisconnected, true);
    await prefs.remove(_keyTmdbApiKey);
    await prefs.remove(_keyTmdbSessionId);
    await prefs.remove(_keyTmdbAccount);
  }

  Future<bool> getCompactGrid() async {
    final prefs = await _prefs;
    return prefs.getBool(_keyCompactGrid) ?? false;
  }

  Future<void> setCompactGrid(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_keyCompactGrid, value);
  }

  Future<void> saveBackupSnapshot(String jsonString) async {
    final prefs = await _prefs;
    await prefs.setString(_keyBackupSnapshot, jsonString);
  }

  Future<String?> getBackupSnapshot() async {
    final prefs = await _prefs;
    return prefs.getString(_keyBackupSnapshot);
  }
}
