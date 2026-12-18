import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

class StorageUploadException implements Exception {
  const StorageUploadException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Manages Firebase Storage uploads for user profile pictures.
class StorageService {
  bool get isAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  FirebaseStorage? get _storage {
    if (!isAvailable) return null;
    try {
      return FirebaseStorage.instance;
    } catch (_) {
      return null;
    }
  }

  /// Uploads a personal diary memory photo to `users/{uid}/diary_photos/...`
  /// and returns its download URL.
  Future<String> uploadDiaryPhoto({
    required String uid,
    required Uint8List bytes,
    String? filename,
    String contentType = 'image/jpeg',
  }) async {
    final storage = _storage;
    if (storage == null) {
      throw const StorageUploadException(
        'Firebase Storage is not initialized in this environment.',
      );
    }
    if (uid.trim().isEmpty) {
      throw const StorageUploadException(
        'Please sign in before uploading a diary photo.',
      );
    }
    if (bytes.isEmpty) {
      throw const StorageUploadException('Selected image file is empty.');
    }

    final safeName = (filename ?? 'memory.jpg')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    try {
      final ref = storage.ref().child('users/$uid/diary_photos/${stamp}_$safeName');
      final task = await ref
          .putData(bytes, SettableMetadata(contentType: contentType))
          .timeout(const Duration(seconds: 30));
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      switch (e.code) {
        case 'unauthorized':
        case 'permission-denied':
          throw const StorageUploadException(
            'Storage permission denied. Publish storage.rules in Firebase Console.',
          );
        case 'canceled':
          throw const StorageUploadException('Photo upload was canceled.');
        default:
          throw StorageUploadException(
            e.message ?? 'Failed to upload diary photo. Please try again.',
          );
      }
    } catch (e) {
      if (e is StorageUploadException) rethrow;
      throw const StorageUploadException(
        'Photo upload failed. Please check your connection and try again.',
      );
    }
  }

  /// Uploads or replaces the user's profile avatar at `users/{uid}/profile/avatar.jpg`
  /// and returns its public download URL.
  Future<String> uploadProfileAvatar({
    required String uid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final storage = _storage;
    if (storage == null) {
      throw const StorageUploadException(
        'Firebase Storage is not initialized in this environment.',
      );
    }
    if (uid.trim().isEmpty) {
      throw const StorageUploadException(
        'Please sign in before uploading a profile picture.',
      );
    }
    if (bytes.isEmpty) {
      throw const StorageUploadException('Selected image file is empty.');
    }

    try {
      final ref = storage.ref().child('users/$uid/profile/avatar.jpg');
      final task = await ref
          .putData(bytes, SettableMetadata(contentType: contentType))
          .timeout(const Duration(seconds: 30));
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      switch (e.code) {
        case 'unauthorized':
        case 'permission-denied':
          throw const StorageUploadException(
            'Storage permission denied. Publish storage.rules in Firebase Console.',
          );
        case 'canceled':
          throw const StorageUploadException('Photo upload was canceled.');
        default:
          throw StorageUploadException(
            e.message ?? 'Failed to upload profile photo. Please try again.',
          );
      }
    } catch (e) {
      if (e is StorageUploadException) rethrow;
      throw const StorageUploadException(
        'Photo upload failed. Please check your connection and try again.',
      );
    }
  }
}
