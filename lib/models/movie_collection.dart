import 'package:movie_memoir/models/movie.dart';

/// Represents a user-created custom movie collection (e.g., Comfort Movies).
class MovieCollection {
  const MovieCollection({
    this.id,
    required this.name,
    this.description = '',
    required this.createdAt,
    this.movies = const [],
  });

  final int? id;
  final String name;
  final String description;
  final DateTime createdAt;
  final List<Movie> movies;

  static const List<Map<String, String>> starterSuggestions = [
    {
      'name': 'Comfort Movies',
      'description': 'Warm, familiar films to revisit on quiet nights.',
    },
    {
      'name': 'Childhood Favorites',
      'description': 'Stories that sparked a lifelong love for cinema.',
    },
    {
      'name': 'Sad Romance',
      'description': 'Bittersweet love stories that linger long after credits.',
    },
    {
      'name': 'Favorite Horror Movies',
      'description': 'Atmospheric chills and unforgettable midnight scares.',
    },
    {
      'name': 'Movies Worth Rewatching',
      'description': 'Masterpieces that reveal something new every viewing.',
    },
  ];

  factory MovieCollection.fromDbMap(
    Map<String, dynamic> map, {
    List<Movie> movies = const [],
  }) {
    return MovieCollection(
      id: (map['id'] as num?)?.toInt(),
      name: (map['collection_name'] ?? 'Untitled Collection').toString(),
      description: (map['description'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((map['created_at'] ?? '').toString()) ?? DateTime.now(),
      movies: movies,
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      if (id != null) 'id': id,
      'collection_name': name,
      'description': description,
      'created_at': createdAt.toIso8601String(),
    };
  }

  MovieCollection copyWith({
    int? id,
    String? name,
    String? description,
    DateTime? createdAt,
    List<Movie>? movies,
  }) {
    return MovieCollection(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      movies: movies ?? this.movies,
    );
  }
}
