import 'metadata_normalizer.dart';

/// Pure visual decomposition of a track title into its clean base title and
/// optional featured guest credits (without ever mutating files on disk).
final class ParsedTrackTitle {
  const ParsedTrackTitle({
    required this.cleanTitle,
    this.featuredArtists,
  });

  final String cleanTitle;
  final String? featuredArtists;

  bool get hasFeaturing =>
      featuredArtists != null && featuredArtists!.trim().isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ParsedTrackTitle &&
        other.cleanTitle == cleanTitle &&
        other.featuredArtists == featuredArtists;
  }

  @override
  int get hashCode => Object.hash(cleanTitle, featuredArtists);

  @override
  String toString() =>
      'ParsedTrackTitle(cleanTitle: "$cleanTitle", featuredArtists: "$featuredArtists")';
}

/// Pure Dart parser extracting `(feat. ...)`, `(ft. ...)`, `[feat. ...]`, or
/// trailing `feat. ...` guest credits for clean display in tracklists and
/// *Now Playing* screens.
abstract final class TitleFeaturingParser {
  // Matches parenthesized or bracketed featuring blocks, e.g.:
  // `At Your Best (You Are Love) (feat. James Blake, Jonny Greenwood & ...)`
  // `Hero (feat. Mick Jones, Paul Simonon & Diplo)`
  // `Oceans [ft. Jay Z]`
  static final RegExp _bracketedFeatPattern = RegExp(
    r'\s*[\(\[]\s*(?:feat\.?|ft\.?|featuring)\s+([^\)\]]+?)\s*[\)\]]',
    caseSensitive: false,
  );

  // Matches unparenthesized trailing `feat. ...` / `ft. ...` / `featuring ...`
  // when preceded by whitespace and at least one character of base title.
  static final RegExp _trailingFeatPattern = RegExp(
    r'\s+(?:feat\.?|ft\.?|featuring)\s+(.+)$',
    caseSensitive: false,
  );

  /// Splits [rawTitle] into its clean base title and optional featured guests.
  ///
  /// Non-featuring parenthetical subtitles such as `(You Are Love)`, `(Reprise)`,
  /// `(Blue Whale)`, `(Fool's Gold)`, or `(ASR)` are preserved intact.
  static ParsedTrackTitle parse(String rawTitle) {
    final String trimmed = rawTitle.trim();
    if (trimmed.isEmpty) {
      return const ParsedTrackTitle(cleanTitle: '');
    }

    final List<String> extractedGuests = <String>[];
    String working = trimmed;

    final Iterable<RegExpMatch> bracketMatches = _bracketedFeatPattern
        .allMatches(working)
        .toList();
    if (bracketMatches.isNotEmpty) {
      for (final RegExpMatch m in bracketMatches) {
        final String? guest = normalizeOptionalText(m.group(1));
        if (guest != null) {
          extractedGuests.add(guest);
        }
      }
      working = working.replaceAll(_bracketedFeatPattern, ' ');
    }

    final RegExpMatch? trailingMatch = _trailingFeatPattern.firstMatch(working);
    if (trailingMatch != null) {
      final String before = working.substring(0, trailingMatch.start).trim();
      final String? guest = normalizeOptionalText(trailingMatch.group(1));
      if (before.isNotEmpty && guest != null) {
        extractedGuests.add(guest);
        working = before;
      }
    }

    final String cleanTitle = working.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleanTitle.isEmpty || extractedGuests.isEmpty) {
      return ParsedTrackTitle(cleanTitle: trimmed);
    }

    return ParsedTrackTitle(
      cleanTitle: cleanTitle,
      featuredArtists: extractedGuests.join(', '),
    );
  }

  /// Combines [artist] and optional [featuredArtists] into a clean editorial
  /// subtitle (`Frank Ocean · feat. Alex G & Jazmine Sullivan`), avoiding
  /// duplicate `feat.` credits if [artist] already lists them.
  static String formatArtistLine({
    required String artist,
    String? featuredArtists,
    String fallbackArtist = '',
  }) {
    final String baseArtist = artist.trim().isNotEmpty
        ? artist.trim()
        : fallbackArtist.trim();
    final String? cleanFeat = normalizeOptionalText(featuredArtists);

    if (cleanFeat == null) {
      return baseArtist;
    }

    if (baseArtist.isEmpty) {
      return 'feat. $cleanFeat';
    }

    final String lowerArtist = baseArtist.toLowerCase();
    final String lowerFeat = cleanFeat.toLowerCase();
    if (lowerArtist.contains(lowerFeat) ||
        lowerArtist.contains('feat.') ||
        lowerArtist.contains('ft.')) {
      return baseArtist;
    }

    return '$baseArtist · feat. $cleanFeat';
  }

  /// Formats [artist] and optional [featuredArtists] as a clean Spotify-style
  /// comma-separated list (e.g.
  /// `"Frank Ocean, James Blake, Jonny Greenwood, London Contemporary Orchestra"`),
  /// preserving internal commas such as `"Tyler, the Creator"`.
  static String formatCommaSeparatedArtists({
    required String artist,
    String? featuredArtists,
    String fallbackArtist = '',
  }) {
    final String baseArtist = artist.trim().isNotEmpty
        ? artist.trim()
        : fallbackArtist.trim();
    final String? cleanFeat = normalizeOptionalText(featuredArtists);

    if (cleanFeat == null) {
      return baseArtist;
    }

    final String normalizedGuests = cleanFeat
        .replaceAll(RegExp(r'\s*(?:&|\+|/|\band\b)\s*', caseSensitive: false), ', ')
        .replaceAll(RegExp(r',\s*,+'), ', ')
        .replaceAll(RegExp(r'\s+,'), ',')
        .replaceAll(RegExp(r',\s*'), ', ')
        .replaceAll(RegExp(r'^,\s*|\s*,$'), '')
        .trim();

    if (normalizedGuests.isEmpty) {
      return baseArtist;
    }
    if (baseArtist.isEmpty) {
      return normalizedGuests;
    }

    final String lowerArtist = baseArtist.toLowerCase();
    final String lowerGuests = normalizedGuests.toLowerCase();
    if (lowerArtist.contains(lowerGuests)) {
      return baseArtist;
    }

    return '$baseArtist, $normalizedGuests';
  }
}
