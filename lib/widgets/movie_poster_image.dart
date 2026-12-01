import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movie_memoir/theme/app_theme.dart';

/// Displays a TMDB poster or backdrop image with cinematic loading and fallback states.
class MoviePosterImage extends StatelessWidget {
  const MoviePosterImage({
    super.key,
    required this.imageUrl,
    required this.title,
    this.width,
    this.height,
    this.borderRadius = 14,
    this.fit = BoxFit.cover,
  });

  final String? imageUrl;
  final String title;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: imageUrl == null || imageUrl!.isEmpty
            ? _buildFallback()
            : Image.network(
                imageUrl!,
                fit: fit,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: AppColors.cardSurface,
                    child: const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  );
                },
                errorBuilder: (_, __, ___) => _buildFallback(),
              ),
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.elevatedSurface,
            AppColors.charcoal,
          ],
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.movie_creation_outlined,
            color: AppColors.gold,
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.slate,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Safely renders a local device gallery image file, web blob/network URL, or base64 data URI.
class LocalPhotoImage extends StatelessWidget {
  const LocalPhotoImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.borderRadius = 12,
    this.fit = BoxFit.cover,
  });

  final String path;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: _buildImage(),
      ),
    );
  }

  Widget _buildImage() {
    if (path.startsWith('data:image')) {
      final commaIdx = path.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(path.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: fit,
            errorBuilder: (_, __, ___) => _fallback(),
          );
        } catch (_) {
          return _fallback();
        }
      }
      return _fallback();
    }

    if (kIsWeb ||
        path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('blob:')) {
      return Image.network(
        path,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }

    final file = File(path);
    if (!file.existsSync()) return _fallback();
    return Image.file(
      file,
      fit: fit,
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }

  Widget _fallback() {
    return Container(
      color: AppColors.elevatedSurface,
      child: const Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: AppColors.muted,
          size: 24,
        ),
      ),
    );
  }
}
