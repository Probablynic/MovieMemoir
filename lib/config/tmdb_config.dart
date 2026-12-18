/// Centralized environment-based TMDB configuration.
///
/// Pass credentials at build/run time using:
/// `flutter run --dart-define-from-file=tmdb.env.json`
/// or `--dart-define=TMDB_READ_ACCESS_TOKEN=...`
class TmdbConfig {
  TmdbConfig._();

  static const String readAccessToken =
      String.fromEnvironment('TMDB_READ_ACCESS_TOKEN');

  static const String apiKey = String.fromEnvironment('TMDB_API_KEY');

  static String get preferredCredential {
    final token = readAccessToken.trim();
    if (token.isNotEmpty) return token;
    return apiKey.trim();
  }
}
