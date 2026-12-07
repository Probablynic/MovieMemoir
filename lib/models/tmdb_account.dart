/// Represents a user's TMDB account details returned by `/3/account`.
class TmdbAccount {
  const TmdbAccount({
    required this.id,
    required this.username,
    this.name = '',
    this.iso6391 = 'en',
    this.iso31661 = 'US',
    this.includeAdult = false,
    this.avatarPath,
    this.gravatarHash,
    this.sessionId,
  });

  final int id;
  final String username;
  final String name;
  final String iso6391;
  final String iso31661;
  final bool includeAdult;
  final String? avatarPath;
  final String? gravatarHash;
  final String? sessionId;

  String? get avatarUrl {
    if (avatarPath != null && avatarPath!.isNotEmpty) {
      if (avatarPath!.startsWith('http')) return avatarPath;
      return 'https://image.tmdb.org/t/p/w185$avatarPath';
    }
    if (gravatarHash != null && gravatarHash!.isNotEmpty) {
      return 'https://www.gravatar.com/avatar/$gravatarHash?s=185';
    }
    return null;
  }

  String get displayName => name.trim().isNotEmpty ? name.trim() : username;

  factory TmdbAccount.fromJson(
    Map<String, dynamic> json, {
    String? sessionId,
  }) {
    final avatar = json['avatar'];
    String? tmdbAvatar;
    String? gravatar;
    if (avatar is Map<String, dynamic>) {
      final tmdb = avatar['tmdb'];
      if (tmdb is Map<String, dynamic>) {
        tmdbAvatar = tmdb['avatar_path']?.toString();
      }
      final grav = avatar['gravatar'];
      if (grav is Map<String, dynamic>) {
        gravatar = grav['hash']?.toString();
      }
    }

    return TmdbAccount(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: (json['username'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      iso6391: (json['iso_639_1'] ?? 'en').toString(),
      iso31661: (json['iso_3166_1'] ?? 'US').toString(),
      includeAdult: json['include_adult'] == true,
      avatarPath: tmdbAvatar ?? json['avatar_path']?.toString(),
      gravatarHash: gravatar ?? json['gravatar_hash']?.toString(),
      sessionId: sessionId ?? json['session_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'name': name,
      'iso_639_1': iso6391,
      'iso_3166_1': iso31661,
      'include_adult': includeAdult,
      'avatar_path': avatarPath,
      'gravatar_hash': gravatarHash,
      'session_id': sessionId,
    };
  }
}
