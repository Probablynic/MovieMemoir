import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:movie_memoir/models/tmdb_account.dart';
import 'package:movie_memoir/services/auth_service.dart';
import 'package:movie_memoir/services/firestore_sync_service.dart';
import 'package:movie_memoir/services/preferences_service.dart';
import 'package:movie_memoir/services/storage_service.dart';

/// Manages personal profile details, Firebase authentication, Firebase Storage
/// avatar uploads, Firestore `users/{uid}` sync, and user preferences.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({
    required PreferencesService preferencesService,
    AuthService? authService,
    FirestoreSyncService? firestoreSyncService,
    StorageService? storageService,
    Future<void> Function(String uid)? onAuthUserActive,
    Future<void> Function()? onAuthSignedOut,
  })  : _prefs = preferencesService,
        _auth = authService ?? AuthService(),
        _firestoreSync = firestoreSyncService ?? FirestoreSyncService(),
        _storage = storageService ?? StorageService(),
        _onAuthUserActive = onAuthUserActive,
        _onAuthSignedOut = onAuthSignedOut;

  final PreferencesService _prefs;
  final AuthService _auth;
  final FirestoreSyncService _firestoreSync;
  final StorageService _storage;
  final Future<void> Function(String uid)? _onAuthUserActive;
  final Future<void> Function()? _onAuthSignedOut;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<FirestoreUserProfile?>? _profileSubscription;

  String _username = PreferencesService.defaultUsername;
  String _bio = PreferencesService.defaultBio;
  String? _avatarPath;
  String? _uid;
  String? _email;
  String _tmdbApiKey = '';
  TmdbAccount? _tmdbAccount;
  bool _compactGrid = false;
  bool _isLoaded = false;
  bool _isAuthBusy = false;
  bool _suppressAuthListener = false;
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    _authSubscription?.cancel();
    _profileSubscription?.cancel();
    super.dispose();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  String get username => _username;
  String get bio => _bio;
  String? get avatarPath => _avatarPath;
  String? get uid => _uid;
  String? get email => _email;
  bool get isSignedIn =>
      _uid != null &&
      _uid!.isNotEmpty &&
      (!isAuthAvailable || _auth.currentUser != null);
  bool get isAuthAvailable => _auth.isAvailable;
  bool get isAuthBusy => _isAuthBusy;
  String get tmdbApiKey => _tmdbApiKey;
  TmdbAccount? get tmdbAccount => _tmdbAccount;
  bool get isTmdbAccountConnected => _tmdbAccount != null;
  bool get compactGrid => _compactGrid;
  bool get isLoaded => _isLoaded;

  Future<void> loadProfile() async {
    _username = await _prefs.getUsername();
    _bio = await _prefs.getBio();
    _avatarPath = await _prefs.getAvatarPath();
    _tmdbApiKey = await _prefs.getTmdbApiKey();
    _tmdbAccount = await _prefs.getTmdbAccount();
    _compactGrid = await _prefs.getCompactGrid();

    final current = _auth.currentUser ?? await _auth.waitForInitialUser();
    if (current != null) {
      _uid = current.uid;
      _email = current.email;
      await _loadOrSeedFirestoreProfile(current);
      _startProfileRealtimeListener(current.uid);
      if (_onAuthUserActive != null) {
        await _onAuthUserActive(current.uid);
      }
    }

    _authSubscription ??= _auth.authStateChanges.listen((user) async {
      if (_isDisposed || _suppressAuthListener) return;
      if (user == null) {
        final wasSignedIn = _uid != null;
        _profileSubscription?.cancel();
        _profileSubscription = null;
        _uid = null;
        _email = null;
        if (wasSignedIn) {
          await _resetLocalProfilePrefs();
          if (_onAuthSignedOut != null) {
            await _onAuthSignedOut();
          }
        }
        _safeNotify();
        return;
      }

      final uidChanged = _uid != user.uid;
      _uid = user.uid;
      _email = user.email;
      await _loadOrSeedFirestoreProfile(user);
      _startProfileRealtimeListener(user.uid);
      if (uidChanged && _onAuthUserActive != null) {
        await _onAuthUserActive(user.uid);
      }
      _safeNotify();
    });

    _isLoaded = true;
    _safeNotify();
  }

  void _startProfileRealtimeListener(String uid) {
    if (!_firestoreSync.isAvailable || uid.isEmpty) return;
    _profileSubscription?.cancel();
    _profileSubscription = _firestoreSync.watchUserProfile(uid).listen((
      remote,
    ) async {
      if (_isDisposed || remote == null || _uid != uid) return;
      bool changed = false;
      if (remote.username.trim().isNotEmpty &&
          remote.username.trim() != _username) {
        await _prefs.setUsername(remote.username);
        _username = await _prefs.getUsername();
        changed = true;
      }
      if (remote.bio != _bio) {
        await _prefs.setBio(remote.bio);
        _bio = await _prefs.getBio();
        changed = true;
      }
      if (remote.avatarUrl != null &&
          remote.avatarUrl!.isNotEmpty &&
          remote.avatarUrl != _avatarPath) {
        await _prefs.setAvatarPath(remote.avatarUrl);
        _avatarPath = remote.avatarUrl;
        changed = true;
      }
      if (remote.email != null &&
          remote.email!.trim().isNotEmpty &&
          remote.email != _email) {
        _email = remote.email;
        changed = true;
      }
      if (changed) _safeNotify();
    });
  }

  /// Fetches the authenticated user's profile document from Firestore `users/{uid}`
  /// and synchronizes local state across the app.
  Future<void> refreshProfileFromFirestore() async {
    final user = _auth.currentUser;
    if (user == null) return;
    _uid = user.uid;
    _email = user.email;
    await _loadOrSeedFirestoreProfile(user, rethrowFirestoreErrors: true);
    _safeNotify();
  }

  Future<void> _loadOrSeedFirestoreProfile(
    User user, {
    bool rethrowFirestoreErrors = false,
  }) async {
    if (!_firestoreSync.isAvailable) return;
    try {
      final remote = await _firestoreSync.getUserProfile(user.uid);
      if (remote != null) {
        if (remote.username.trim().isNotEmpty) {
          await _prefs.setUsername(remote.username);
          _username = await _prefs.getUsername();
        }
        await _prefs.setBio(remote.bio);
        _bio = await _prefs.getBio();

        final remoteAvatar = remote.avatarUrl;
        if (remoteAvatar != null && remoteAvatar.isNotEmpty) {
          await _prefs.setAvatarPath(remoteAvatar);
          _avatarPath = remoteAvatar;
        }
        _email = (remote.email != null && remote.email!.trim().isNotEmpty)
            ? remote.email
            : user.email;
      } else {
        final fallbackName =
            (user.displayName != null && user.displayName!.trim().isNotEmpty)
                ? user.displayName!.trim()
                : _username;
        await _prefs.setUsername(fallbackName);
        _username = await _prefs.getUsername();
        await _firestoreSync.upsertUserProfile(
          uid: user.uid,
          username: _username,
          bio: _bio,
          email: user.email,
          avatarUrl: _avatarPath,
        );
      }
    } catch (e) {
      debugPrint('Failed to load Firestore user profile: $e');
      if (rethrowFirestoreErrors) rethrow;
    }
  }

  Future<void> registerWithEmailPassword({
    required String email,
    required String password,
    required String username,
    String? bio,
  }) async {
    _isAuthBusy = true;
    _suppressAuthListener = true;
    _safeNotify();
    try {
      final trimmedName = username.trim();
      final trimmedBio = (bio ?? '').trim();
      final existingUser = _auth.currentUser;
      final bool createdFreshUser;
      final User user;
      if (existingUser != null &&
          (existingUser.email ?? '').toLowerCase() ==
              email.trim().toLowerCase()) {
        createdFreshUser = false;
        user = existingUser;
        await _auth.updateDisplayName(trimmedName);
      } else {
        createdFreshUser = true;
        user = await _auth.registerWithEmailPassword(
          email: email,
          password: password,
          displayName: trimmedName,
        );
      }

      try {
        _uid = user.uid;
        _email = user.email ?? email.trim();

        await _prefs.setUsername(trimmedName);
        _username = await _prefs.getUsername();
        if (trimmedBio.isNotEmpty) {
          await _prefs.setBio(trimmedBio);
          _bio = await _prefs.getBio();
        }

        if (_firestoreSync.isAvailable) {
          await _firestoreSync.upsertUserProfile(
            uid: user.uid,
            username: _username,
            bio: _bio,
            email: _email,
            avatarUrl: _avatarPath,
          );
        }
        if (_onAuthUserActive != null) {
          await _onAuthUserActive(user.uid);
        }
        _startProfileRealtimeListener(user.uid);
      } catch (e) {
        if (createdFreshUser) {
          await _auth.deleteUserSafely(user);
          _uid = null;
          _email = null;
          await _resetLocalProfilePrefs();
        }
        rethrow;
      }
    } finally {
      _suppressAuthListener = false;
      _isAuthBusy = false;
      _safeNotify();
    }
  }

  Future<void> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    _isAuthBusy = true;
    _suppressAuthListener = true;
    _safeNotify();
    try {
      final user = await _auth.signInWithEmailPassword(
        email: email,
        password: password,
      );
      _uid = user.uid;
      _email = user.email;
      await _loadOrSeedFirestoreProfile(user, rethrowFirestoreErrors: true);
      _startProfileRealtimeListener(user.uid);
      if (_onAuthUserActive != null) {
        await _onAuthUserActive(user.uid);
      }
    } finally {
      _suppressAuthListener = false;
      _isAuthBusy = false;
      _safeNotify();
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email);
  }

  Future<void> signOut() async {
    _isAuthBusy = true;
    _suppressAuthListener = true;
    _safeNotify();
    try {
      _profileSubscription?.cancel();
      _profileSubscription = null;
      await _auth.signOut();
      _uid = null;
      _email = null;
      await _resetLocalProfilePrefs();
      if (_onAuthSignedOut != null) {
        await _onAuthSignedOut();
      }
    } finally {
      _suppressAuthListener = false;
      _isAuthBusy = false;
      _safeNotify();
    }
  }

  Future<void> _resetLocalProfilePrefs() async {
    await _prefs.setUsername(PreferencesService.defaultUsername);
    await _prefs.setBio(PreferencesService.defaultBio);
    await _prefs.setAvatarPath(null);
    _username = await _prefs.getUsername();
    _bio = await _prefs.getBio();
    _avatarPath = null;
  }

  Future<String> uploadAvatarBytes(
    Uint8List bytes, {
    String? fallbackLocalPath,
  }) async {
    final activeUid = _uid ?? _auth.currentUid;
    if (isAuthAvailable && (activeUid == null || activeUid.isEmpty)) {
      throw const StorageUploadException(
        'Please sign in before uploading a profile picture.',
      );
    }

    String resolvedUrl;
    if (_storage.isAvailable && activeUid != null && activeUid.isNotEmpty) {
      resolvedUrl = await _storage.uploadProfileAvatar(
        uid: activeUid,
        bytes: bytes,
      );
    } else if (fallbackLocalPath != null && fallbackLocalPath.isNotEmpty) {
      resolvedUrl = fallbackLocalPath;
    } else {
      throw const StorageUploadException(
        'Unable to resolve selected image.',
      );
    }

    await updateProfile(avatarPath: resolvedUrl);
    return resolvedUrl;
  }

  Future<void> updateProfile({
    String? username,
    String? bio,
    String? avatarPath,
    bool clearAvatar = false,
  }) async {
    final nextUsername = username != null ? username.trim() : _username;
    final nextBio = bio != null ? bio.trim() : _bio;
    final String? nextAvatar = clearAvatar
        ? null
        : (avatarPath ?? _avatarPath);

    final activeUid = _uid ?? _auth.currentUid;
    if (activeUid != null &&
        activeUid.isNotEmpty &&
        _firestoreSync.isAvailable) {
      await _firestoreSync.upsertUserProfile(
        uid: activeUid,
        username: nextUsername,
        bio: nextBio,
        email: _email ?? _auth.currentUser?.email,
        avatarUrl: nextAvatar,
      );
      await _auth.updateDisplayName(nextUsername);
    }

    if (username != null) {
      await _prefs.setUsername(nextUsername);
      _username = await _prefs.getUsername();
    }
    if (bio != null) {
      await _prefs.setBio(nextBio);
      _bio = await _prefs.getBio();
    }
    if (clearAvatar) {
      await _prefs.setAvatarPath(null);
      _avatarPath = null;
    } else if (avatarPath != null) {
      await _prefs.setAvatarPath(avatarPath);
      _avatarPath = avatarPath;
    }
    _safeNotify();
  }

  Future<void> updateEmailWithReauth({
    required String newEmail,
    required String currentPassword,
  }) async {
    await _auth.updateEmailWithReauth(
      newEmail: newEmail,
      currentPassword: currentPassword,
    );
    _email = newEmail.trim();
    final activeUid = _uid ?? _auth.currentUid;
    if (activeUid != null &&
        activeUid.isNotEmpty &&
        _firestoreSync.isAvailable) {
      await _firestoreSync.upsertUserProfile(
        uid: activeUid,
        username: _username,
        bio: _bio,
        email: _email,
        avatarUrl: _avatarPath,
      );
    }
    _safeNotify();
  }

  Future<void> refreshApiKeyFromPrefs() async {
    _tmdbApiKey = await _prefs.getTmdbApiKey();
    _tmdbAccount = await _prefs.getTmdbAccount();
    _safeNotify();
  }

  Future<void> setTmdbAccount(TmdbAccount? account) async {
    await _prefs.setTmdbAccount(account);
    _tmdbAccount = account;
    _tmdbApiKey = await _prefs.getTmdbApiKey();
    _safeNotify();
  }

  Future<void> clearTmdbConnection() async {
    await _prefs.clearTmdbConnection();
    _tmdbApiKey = '';
    _tmdbAccount = null;
    _safeNotify();
  }

  Future<void> setCompactGrid(bool value) async {
    await _prefs.setCompactGrid(value);
    _compactGrid = value;
    notifyListeners();
  }
}
