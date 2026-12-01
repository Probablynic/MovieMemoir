import 'package:flutter/foundation.dart';
import 'package:movie_memoir/services/preferences_service.dart';

/// Manages personal profile details and user preferences.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({required PreferencesService preferencesService})
      : _prefs = preferencesService;

  final PreferencesService _prefs;

  String _username = PreferencesService.defaultUsername;
  String _bio = PreferencesService.defaultBio;
  String? _avatarPath;
  String _tmdbApiKey = '';
  bool _compactGrid = false;
  bool _isLoaded = false;
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  String get username => _username;
  String get bio => _bio;
  String? get avatarPath => _avatarPath;
  String get tmdbApiKey => _tmdbApiKey;
  bool get compactGrid => _compactGrid;
  bool get isLoaded => _isLoaded;

  Future<void> loadProfile() async {
    _username = await _prefs.getUsername();
    _bio = await _prefs.getBio();
    _avatarPath = await _prefs.getAvatarPath();
    _tmdbApiKey = await _prefs.getTmdbApiKey();
    _compactGrid = await _prefs.getCompactGrid();
    _isLoaded = true;
    _safeNotify();
  }

  Future<void> updateProfile({
    String? username,
    String? bio,
    String? avatarPath,
    bool clearAvatar = false,
  }) async {
    if (username != null) {
      await _prefs.setUsername(username);
      _username = await _prefs.getUsername();
    }
    if (bio != null) {
      await _prefs.setBio(bio);
      _bio = await _prefs.getBio();
    }
    if (clearAvatar) {
      await _prefs.setAvatarPath(null);
      _avatarPath = null;
    } else if (avatarPath != null) {
      await _prefs.setAvatarPath(avatarPath);
      _avatarPath = avatarPath;
    }
    notifyListeners();
  }

  Future<void> refreshApiKeyFromPrefs() async {
    _tmdbApiKey = await _prefs.getTmdbApiKey();
    notifyListeners();
  }

  Future<void> setCompactGrid(bool value) async {
    await _prefs.setCompactGrid(value);
    _compactGrid = value;
    notifyListeners();
  }
}
