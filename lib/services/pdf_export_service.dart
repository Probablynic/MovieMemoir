import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/models/movie_collection.dart';
import 'package:movie_memoir/services/file_export_stub.dart'
    if (dart.library.js_interop) 'package:movie_memoir/services/file_export_web.dart'
    if (dart.library.io) 'package:movie_memoir/services/file_export_io.dart';

/// Generates valid multi-page PDF reports for MovieMemoir without external PDF plugins.
class PdfExportService {
  PdfExportService._();

  static Future<String> exportReportPdf({
    required String username,
    required String bio,
    required List<Movie> watchlistMovies,
    required List<DiaryEntry> diaryEntries,
    required List<MovieCollection> collections,
  }) async {
    final bytes = generateReportPdfBytes(
      username: username,
      bio: bio,
      watchlistMovies: watchlistMovies,
      diaryEntries: diaryEntries,
      collections: collections,
    );
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    return saveExportedFile(
      filename: 'MovieMemoir_Report_$stamp.pdf',
      bytes: bytes,
      mimeType: 'application/pdf',
    );
  }

  static Uint8List generateReportPdfBytes({
    required String username,
    required String bio,
    required List<Movie> watchlistMovies,
    required List<DiaryEntry> diaryEntries,
    required List<MovieCollection> collections,
  }) {
    final watched = watchlistMovies.where((m) => m.isWatched).toList();
    final want = watchlistMovies.where((m) => m.isWantToWatch).toList();
    final avgRating = diaryEntries.isEmpty
        ? 0.0
        : diaryEntries.fold<double>(0.0, (a, e) => a + e.rating) /
            diaryEntries.length;

    final List<_PdfLine> lines = [
      _PdfLine('MovieMemoir - Personal Cinema Journal', bold: true, size: 18),
      _PdfLine(
        'Exported on ${DateFormat('MMMM d, yyyy · h:mm a').format(DateTime.now())}',
        size: 10,
      ),
      _PdfLine(''),
      _PdfLine('Profile: $username', bold: true, size: 12),
      ..._wrap(bio, maxChars: 86).map((t) => _PdfLine(t, size: 10)),
      _PdfLine(''),
      _PdfLine('Cinema Statistics', bold: true, size: 13),
      _PdfLine(
        'Watched: ${watched.length}   |   Want to Watch: ${want.length}   |   Diary Entries: ${diaryEntries.length}   |   Avg Rating: ${avgRating > 0 ? avgRating.toStringAsFixed(1) : 'N/A'} / 5.0',
        size: 10,
      ),
      _PdfLine(''),
      _PdfLine('My List (${watchlistMovies.length} films)', bold: true, size: 13),
    ];

    if (watchlistMovies.isEmpty) {
      lines.add(_PdfLine('  No movies saved in your list yet.', size: 10));
    } else {
      for (var i = 0; i < watchlistMovies.length; i++) {
        final m = watchlistMovies[i];
        final status = m.isWatched ? 'Watched' : 'Want to Watch';
        final rating = m.personalRating != null
            ? ' | Rating: ${m.personalRating!.toStringAsFixed(1)}/5'
            : '';
        lines.addAll(
          _wrap(
            '${i + 1}. ${m.title} (${m.releaseYear}) - $status$rating',
            maxChars: 84,
          ).map((t) => _PdfLine(t, size: 10)),
        );
      }
    }

    lines.add(_PdfLine(''));
    lines.add(
      _PdfLine('My Diary (${diaryEntries.length} entries)', bold: true, size: 13),
    );

    if (diaryEntries.isEmpty) {
      lines.add(_PdfLine('  No diary entries recorded yet.', size: 10));
    } else {
      for (var i = 0; i < diaryEntries.length; i++) {
        final e = diaryEntries[i];
        final dateStr = DateFormat('MMM d, yyyy').format(e.watchDate);
        final moodStr = e.hasMood ? ' | Mood: ${e.moodInfo.label}' : '';
        lines.add(
          _PdfLine(
            '${i + 1}. ${e.movieTitle} ($dateStr) - ${e.rating.toStringAsFixed(1)}/5$moodStr',
            bold: true,
            size: 10.5,
          ),
        );
        if (e.review.isNotEmpty) {
          lines.addAll(
            _wrap('   "${e.review}"', maxChars: 84)
                .map((t) => _PdfLine(t, size: 10)),
          );
        }
        lines.add(_PdfLine('', size: 6));
      }
    }

    lines.add(_PdfLine(''));
    lines.add(
      _PdfLine(
        'Custom Collections (${collections.length})',
        bold: true,
        size: 13,
      ),
    );

    if (collections.isEmpty) {
      lines.add(_PdfLine('  No custom collections created yet.', size: 10));
    } else {
      for (final col in collections) {
        lines.add(
          _PdfLine(
            '- ${col.name} (${col.movies.length} ${col.movies.length == 1 ? 'movie' : 'movies'})',
            bold: true,
            size: 10.5,
          ),
        );
        if (col.description.isNotEmpty) {
          lines.addAll(
            _wrap('  ${col.description}', maxChars: 84)
                .map((t) => _PdfLine(t, size: 9.5)),
          );
        }
        if (col.movies.isNotEmpty) {
          final titles = col.movies.map((m) => m.title).join(', ');
          lines.addAll(
            _wrap('  Films: $titles', maxChars: 84)
                .map((t) => _PdfLine(t, size: 9.5)),
          );
        }
      }
    }

    lines.add(_PdfLine(''));
    lines.add(
      _PdfLine(
        'The Movie Database (TMDB): This product uses the TMDB API but is not endorsed or certified by TMDB.',
        size: 8.5,
      ),
    );
    lines.add(
      _PdfLine(
        '(c) 2026 MovieMemoir. All rights reserved. Designed & built by Niecos Apostol.',
        size: 8.5,
      ),
    );

    return _buildPdfDocument(lines);
  }

  static List<String> _wrap(String text, {int maxChars = 84}) {
    final cleaned = _sanitizeAscii(text).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return const [];
    final words = cleaned.split(' ');
    final result = <String>[];
    var current = StringBuffer();

    for (final word in words) {
      if (current.isEmpty) {
        current.write(word);
      } else if (current.length + 1 + word.length <= maxChars) {
        current.write(' $word');
      } else {
        result.add(current.toString());
        current = StringBuffer(word);
      }
    }
    if (current.isNotEmpty) {
      result.add(current.toString());
    }
    return result;
  }

  static String _sanitizeAscii(String input) {
    final normalized = input
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u00B7', '|')
        .replaceAll('\u00A9', '(c)')
        .replaceAll('\u2605', '*');
    final buffer = StringBuffer();
    for (final code in normalized.codeUnits) {
      if (code >= 32 && code <= 126) {
        buffer.writeCharCode(code);
      }
    }
    return buffer.toString();
  }

  static String _escapePdfText(String text) {
    return _sanitizeAscii(text)
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  static Uint8List _buildPdfDocument(List<_PdfLine> lines) {
    // Paginate lines onto 612 x 792 US Letter pages.
    final List<List<String>> pagesCommands = [];
    var currentCommands = <String>[];
    double y = 748;

    for (final line in lines) {
      final lineHeight = line.size * 1.45;
      if (y - lineHeight < 50 && currentCommands.isNotEmpty) {
        pagesCommands.add(currentCommands);
        currentCommands = <String>[];
        y = 748;
      }
      if (line.text.isNotEmpty) {
        final fontRef = line.bold ? '/F2' : '/F1';
        final escaped = _escapePdfText(line.text);
        currentCommands.add(
          'BT $fontRef ${line.size.toStringAsFixed(1)} Tf 48 ${y.toStringAsFixed(1)} Td ($escaped) Tj ET',
        );
      }
      y -= lineHeight;
    }
    if (currentCommands.isNotEmpty || pagesCommands.isEmpty) {
      pagesCommands.add(currentCommands);
    }

    // Object numbering:
    // 1: Catalog
    // 2: Pages
    // 3: Font Helvetica (/F1)
    // 4: Font Helvetica-Bold (/F2)
    // 5..: Alternating Page and Content objects
    final objects = <int, String>{};
    objects[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>';
    objects[4] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>';

    final pageRefs = <String>[];
    var nextObj = 5;
    for (final cmds in pagesCommands) {
      final pageObjId = nextObj++;
      final contentObjId = nextObj++;
      final streamBody = cmds.join('\n');
      final streamBytesLength = latin1.encode(streamBody).length;

      objects[contentObjId] =
          '<< /Length $streamBytesLength >>\nstream\n$streamBody\nendstream';
      objects[pageObjId] =
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $contentObjId 0 R >>';
      pageRefs.add('$pageObjId 0 R');
    }

    objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
    objects[2] =
        '<< /Type /Pages /Kids [${pageRefs.join(' ')}] /Count ${pageRefs.length} >>';

    final out = StringBuffer('%PDF-1.4\n');
    final offsets = <int, int>{};
    final totalObjs = nextObj - 1;

    for (var id = 1; id <= totalObjs; id++) {
      offsets[id] = latin1.encode(out.toString()).length;
      out.write('$id 0 obj\n${objects[id]}\nendobj\n');
    }

    final xrefOffset = latin1.encode(out.toString()).length;
    out.write('xref\n0 ${totalObjs + 1}\n');
    out.write('0000000000 65535 f \n');
    for (var id = 1; id <= totalObjs; id++) {
      final off = offsets[id]!.toString().padLeft(10, '0');
      out.write('$off 00000 n \n');
    }

    out.write(
      'trailer\n<< /Size ${totalObjs + 1} /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
    );
    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}

class _PdfLine {
  const _PdfLine(this.text, {this.bold = false, this.size = 11});

  final String text;
  final bool bold;
  final double size;
}
