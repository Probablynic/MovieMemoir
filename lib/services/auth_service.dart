import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  bool get isAvailable => Firebase.apps.isNotEmpty;

  FirebaseAuth? get _auth {
    if (!isAvailable) return null;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  User? get currentUser => _auth?.currentUser;

  String? get currentUid => _auth?.currentUser?.uid;

  /// Waits briefly on startup (especially Flutter Web) for Firebase Auth to
  /// restore any persisted session from local storage.
  Future<User?> waitForInitialUser({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final auth = _auth;
    if (auth == null) return null;
    if (auth.currentUser != null) return auth.currentUser;
    try {
      return await auth.authStateChanges().first.timeout(timeout);
    } catch (_) {
      return auth.currentUser;
    }
  }

  Stream<User?> get authStateChanges {
    final auth = _auth;
    if (auth == null) {
      return const Stream<User?>.empty();
    }
    return auth.authStateChanges();
  }

  Future<User> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final auth = _requireAuth();
    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Unable to create account. Please try again.');
      }
      final trimmedName = displayName?.trim() ?? '';
      if (trimmedName.isNotEmpty) {
        try {
          await user.updateDisplayName(trimmedName);
        } catch (_) {
          // Non-fatal: Firestore users/{uid} stores the primary username.
        }
      }
      return auth.currentUser ?? user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('Unable to create account. Please try again.');
    }
  }

  Future<User> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final auth = _requireAuth();
    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Unable to sign in. Please try again.');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('Unable to sign in. Please try again.');
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final auth = _requireAuth();
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    } catch (_) {
      throw const AuthException(
        'Could not send password reset email. Please try again.',
      );
    }
  }

  Future<void> updateDisplayName(String displayName) async {
    final user = _auth?.currentUser;
    if (user == null) return;
    final trimmed = displayName.trim();
    if (trimmed.isEmpty || user.displayName == trimmed) return;
    try {
      await user.updateDisplayName(trimmed);
    } catch (_) {
      // Non-fatal: Firestore users/{uid} holds the primary profile username.
    }
  }

  Future<void> updateEmailWithReauth({
    required String newEmail,
    required String currentPassword,
  }) async {
    final auth = _requireAuth();
    final user = auth.currentUser;
    if (user == null) {
      throw const AuthException('Please sign in to update your email.');
    }
    final existingEmail = user.email?.trim() ?? '';
    final targetEmail = newEmail.trim();
    if (targetEmail.isEmpty) {
      throw const AuthException('Please enter a valid email address.');
    }
    if (existingEmail.toLowerCase() == targetEmail.toLowerCase()) {
      return;
    }
    if (existingEmail.isEmpty) {
      throw const AuthException('No existing email is linked to this account.');
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: existingEmail,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.verifyBeforeUpdateEmail(targetEmail);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException(
        'Failed to update email. Please check your password and try again.',
      );
    }
  }

  Future<void> signOut() async {
    final auth = _auth;
    if (auth == null) return;
    await auth.signOut();
  }

  /// Rolls back a newly created Auth user if initial Firestore profile setup fails,
  /// preventing incomplete accounts without a corresponding `users/{uid}` document.
  Future<void> deleteUserSafely(User user) async {
    try {
      await user.delete();
    } catch (_) {
      try {
        await _auth?.signOut();
      } catch (_) {}
    }
  }

  FirebaseAuth _requireAuth() {
    final auth = _auth;
    if (auth == null) {
      throw const AuthException(
        'Firebase Authentication is not initialized in this environment.',
      );
    }
    return auth;
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'requires-recent-login':
        return 'Please re-enter your current password to verify this change.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase Console.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
