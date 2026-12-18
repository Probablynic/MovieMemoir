import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movie_memoir/theme/app_theme.dart';

/// Centralized user feedback, confirmation dialogs, required-field labels,
/// and image validation helpers matching MovieMemoir's dark cinematic theme.
class AppFeedback {
  AppFeedback._();

  static void showSuccess(BuildContext context, String message) {
    _showSnackBar(
      context,
      message: message,
      icon: Icons.check_circle_rounded,
      accentColor: AppColors.emerald,
    );
  }

  static void showError(BuildContext context, String message) {
    _showSnackBar(
      context,
      message: message,
      icon: Icons.error_outline_rounded,
      accentColor: AppColors.crimson,
    );
  }

  static void showInfo(BuildContext context, String message) {
    _showSnackBar(
      context,
      message: message,
      icon: Icons.info_outline_rounded,
      accentColor: AppColors.gold,
    );
  }

  static void _showSnackBar(
    BuildContext context, {
    required String message,
    required IconData icon,
    required Color accentColor,
  }) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          backgroundColor: AppColors.elevatedSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: accentColor.withValues(alpha: 0.7)),
          ),
          content: Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  /// Displays a styled confirmation dialog before any destructive deletion.
  static Future<bool> confirmDelete(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Delete',
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.crimson,
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(color: AppColors.slate, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.crimson,
              foregroundColor: AppColors.ivory,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// Validates that a picked image file is a non-empty supported image and
  /// returns a displayable path (`data:<mime>;base64,...` on Web or in-memory
  /// files with empty path, or disk path on mobile/desktop).
  static Future<String> validateAndResolvePickedImage(XFile file) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
      throw const FormatException('Empty or oversized image file.');
    }

    if (!_hasSupportedImageHeaderOrExtension(bytes, file.name, file.path)) {
      throw const FormatException('Unsupported image format.');
    }

    if (kIsWeb || file.path.trim().isEmpty) {
      final mime = _detectImageMimeType(bytes, file.name, file.path);
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    return file.path;
  }

  static String _detectImageMimeType(
    Uint8List bytes,
    String name,
    String path,
  ) {
    if (bytes.length >= 4) {
      if (bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return 'image/png';
      }
      if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) {
        return 'image/gif';
      }
      if (bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46) {
        return 'image/webp';
      }
      if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        return 'image/jpeg';
      }
    }
    final lower = (name.isNotEmpty ? name : path).toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  static bool _hasSupportedImageHeaderOrExtension(
    Uint8List bytes,
    String name,
    String path,
  ) {
    // Check common image magic bytes first (JPEG, PNG, GIF, WEBP, BMP).
    if (bytes.length >= 4) {
      final isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
      final isPng = bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47;
      final isGif = bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46;
      final isBmp = bytes[0] == 0x42 && bytes[1] == 0x4D;
      final isRiff = bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46;
      if (isJpeg || isPng || isGif || isBmp || isRiff) return true;
    }

    final lower = (name.isNotEmpty ? name : path).toLowerCase();
    const allowedExt = [
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.gif',
      '.heic',
      '.heif',
      '.bmp',
    ];
    return allowedExt.any(lower.endsWith);
  }
}

/// Section or field label that clearly marks required (`*`) vs optional fields.
class RequiredFieldLabel extends StatelessWidget {
  const RequiredFieldLabel(
    this.label, {
    super.key,
    this.isRequired = true,
  });

  final String label;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.ivory,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        if (isRequired)
          const Text(
            ' *',
            style: TextStyle(
              color: AppColors.crimson,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          )
        else
          const Text(
            ' (Optional)',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }
}
