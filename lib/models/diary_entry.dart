import 'dart:convert';
import 'package:flutter/material.dart';

/// Supported moods for personal diary reflections.
class DiaryMood {
  const DiaryMood({
    required this.key,
    required this.label,
    required this.emoji,
    required this.color,
  });

  final String key;
  final String label;
  final String emoji;
  final Color color;

  static const List<DiaryMood> all = [
    DiaryMood(
      key: 'inspired',
      label: 'Inspired',
      emoji: '✨',
      color: Color(0xFFE5A93C),
    ),
    DiaryMood(
      key: 'cozy',
      label: 'Cozy',
      emoji: '☕',
      color: Color(0xFFD97736),
    ),
    DiaryMood(
      key: 'thrilled',
      label: 'Thrilled',
      emoji: '⚡',
      color: Color(0xFF5CA4E6),
    ),
    DiaryMood(
      key: 'nostalgic',
      label: 'Nostalgic',
      emoji: '🎞️',
      color: Color(0xFFB388EB),
    ),
    DiaryMood(
      key: 'heartbroken',
      label: 'Heartbroken',
      emoji: '💔',
      color: Color(0xFFE05A6D),
    ),
    DiaryMood(
      key: 'mind_blown',
      label: 'Mind-Blown',
      emoji: '🤯',
      color: Color(0xFF3FB984),
    ),
    DiaryMood(
      key: 'laughing',
      label: 'Amused',
      emoji: '😄',
      color: Color(0xFFF6C667),
    ),
    DiaryMood(
      key: 'reflective',
      label: 'Reflective',
      emoji: '🌙',
      color: Color(0xFF8C9EFF),
    ),
  ];

  static DiaryMood fromKey(String key) {
    return all.firstWhere(
      (m) => m.key == key || m.label.toLowerCase() == key.toLowerCase(),
      orElse: () => all.first,
    );
  }
}

/// Represents a personal movie diary entry linked to a watched movie.
class DiaryEntry {
  const DiaryEntry({
    this.id,
    required this.movieId,
    required this.tmdbId,
    required this.movieTitle,
    this.moviePosterPath,
    this.movieReleaseDate = '',
    required this.watchDate,
    required this.rating,
    required this.review,
    required this.mood,
    this.photoPaths = const [],
    required this.createdAt,
  });

  final int? id;
  final int movieId;
  final int tmdbId;
  final String movieTitle;
  final String? moviePosterPath;
  final String movieReleaseDate;
  final DateTime watchDate;
  final double rating;
  final String review;
  final String mood;
  final List<String> photoPaths;
  final DateTime createdAt;

  bool get hasMood => mood.trim().isNotEmpty;

  DiaryMood get moodInfo => DiaryMood.fromKey(mood);

  String? get moviePosterUrl {
    if (moviePosterPath == null || moviePosterPath!.isEmpty) return null;
    if (moviePosterPath!.startsWith('http')) return moviePosterPath;
    return 'https://image.tmdb.org/t/p/w500$moviePosterPath';
  }

  factory DiaryEntry.fromDbMap(Map<String, dynamic> map) {
    List<String> decodedPhotos = const [];
    final rawPhotos = map['photo_paths']?.toString() ?? '';
    if (rawPhotos.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPhotos);
        if (decoded is List) {
          decodedPhotos = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        decodedPhotos = const [];
      }
    }

    return DiaryEntry(
      id: (map['id'] as num?)?.toInt(),
      movieId: (map['movie_id'] as num).toInt(),
      tmdbId: (map['tmdb_id'] as num?)?.toInt() ?? 0,
      movieTitle: (map['movie_title'] ?? 'Untitled Movie').toString(),
      moviePosterPath: map['movie_poster_path']?.toString(),
      movieReleaseDate: (map['movie_release_date'] ?? '').toString(),
      watchDate: DateTime.tryParse(map['watch_date'].toString()) ?? DateTime.now(),
      rating: (map['rating'] as num?)?.toDouble() ?? 4.0,
      review: (map['review'] ?? '').toString(),
      mood: (map['mood'] ?? 'inspired').toString(),
      photoPaths: decodedPhotos,
      createdAt:
          DateTime.tryParse((map['created_at'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      if (id != null) 'id': id,
      'movie_id': movieId,
      'watch_date': watchDate.toIso8601String(),
      'rating': rating,
      'review': review,
      'mood': mood,
      'photo_paths': jsonEncode(photoPaths),
      'created_at': createdAt.toIso8601String(),
    };
  }

  DiaryEntry copyWith({
    int? id,
    int? movieId,
    int? tmdbId,
    String? movieTitle,
    String? moviePosterPath,
    String? movieReleaseDate,
    DateTime? watchDate,
    double? rating,
    String? review,
    String? mood,
    List<String>? photoPaths,
    DateTime? createdAt,
  }) {
    return DiaryEntry(
      id: id ?? this.id,
      movieId: movieId ?? this.movieId,
      tmdbId: tmdbId ?? this.tmdbId,
      movieTitle: movieTitle ?? this.movieTitle,
      moviePosterPath: moviePosterPath ?? this.moviePosterPath,
      movieReleaseDate: movieReleaseDate ?? this.movieReleaseDate,
      watchDate: watchDate ?? this.watchDate,
      rating: rating ?? this.rating,
      review: review ?? this.review,
      mood: mood ?? this.mood,
      photoPaths: photoPaths ?? this.photoPaths,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
