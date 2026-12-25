import 'dart:convert';

import '../metadata/metadata_normalizer.dart';
import '../skins/skin_resolver.dart';
import 'discord_activity_payload.dart';

/// Origin tier that produced the resolved Discord Rich Presence artwork key
/// (`SPEC.md` section 5).
enum DiscordCoverSource {
  /// Level 1: User-defined local map (`discord_covers.json` / Settings UI).
  manual('manual'),

  /// Level 2: Opt-in public MusicBrainz + Cover Art Archive lookup (cached).
  coverArtArchive('cover_art_archive'),

  /// Level 3: Safe generic fallback (`deadwax_vinyl`).
  fallback('fallback');

  const DiscordCoverSource(this.id);

  final String id;
}

/// Result of resolving a Discord `assets.large_image` value for an album.
final class DiscordCoverResolution {
  const DiscordCoverResolution({
    required this.largeImageKey,
    required this.source,
    this.matchedKey,
  });

  final String largeImageKey;
  final DiscordCoverSource source;
  final String? matchedKey;

  bool get isManual => source == DiscordCoverSource.manual;
  bool get isArchive => source == DiscordCoverSource.coverArtArchive;
  bool get isFallback => source == DiscordCoverSource.fallback;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DiscordCoverResolution &&
        other.largeImageKey == largeImageKey &&
        other.source == source &&
        other.matchedKey == matchedKey;
  }

  @override
  int get hashCode => Object.hash(largeImageKey, source, matchedKey);
}

/// Validates and normalizes Discord `large_image` values (either public
/// `https://` image URLs or Discord Developer Portal asset keys).
abstract final class DiscordCoverValidator {
  static final RegExp _assetKeyPattern = RegExp(r'^[a-zA-Z0-9_\-]{2,128}$');

  /// Returns a trimmed valid value (`https://...` URL or Discord asset key),
  /// or `null` when invalid (e.g., local file paths, `http://`, blank strings).
  static String? normalizeValidValue(String? raw) {
    final String? cleaned = normalizeOptionalText(raw);
    if (cleaned == null) {
      return null;
    }
    if (isValidHttpsCoverUrl(cleaned)) {
      return cleaned;
    }
    if (isValidAssetKey(cleaned)) {
      return cleaned;
    }
    return null;
  }

  static final RegExp _ipv4Pattern = RegExp(
    r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$',
  );
  static const int maxCoverUrlLength = 256;

  /// Returns `true` when [value] is a valid public `https://` URL accepted by
  /// Discord IPC (`assets.large_image`), rejecting loopback/private hosts,
  /// embedded credentials, and overlong URLs.
  static bool isValidHttpsCoverUrl(String value) {
    final String trimmed = value.trim();
    if (trimmed.length > maxCoverUrlLength ||
        !trimmed.toLowerCase().startsWith('https://')) {
      return false;
    }
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
      return false;
    }
    final String host = uri.host.trim().toLowerCase();
    if (host.isEmpty || !host.contains('.') || host.contains(':')) {
      return false;
    }
    if (host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal')) {
      return false;
    }
    final RegExpMatch? ipv4 = _ipv4Pattern.firstMatch(host);
    if (ipv4 != null) {
      final int? a = int.tryParse(ipv4.group(1)!);
      final int? b = int.tryParse(ipv4.group(2)!);
      final int? c = int.tryParse(ipv4.group(3)!);
      final int? d = int.tryParse(ipv4.group(4)!);
      if (a == null ||
          b == null ||
          c == null ||
          d == null ||
          a > 255 ||
          b > 255 ||
          c > 255 ||
          d > 255) {
        return false;
      }
      final bool isPrivateOrReserved =
          a == 0 ||
          a == 10 ||
          a == 127 ||
          (a == 100 && b >= 64 && b <= 127) ||
          (a == 169 && b == 254) ||
          (a == 172 && b >= 16 && b <= 31) ||
          (a == 192 && b == 168);
      if (isPrivateOrReserved) {
        return false;
      }
    }
    return true;
  }

  /// Returns `true` when [value] is a valid Discord Developer App asset key.
  static bool isValidAssetKey(String value) {
    final String trimmed = value.trim();
    if (trimmed.contains('://') ||
        trimmed.contains(r'\') ||
        trimmed.contains('/') ||
        trimmed.contains(':')) {
      return false;
    }
    return _assetKeyPattern.hasMatch(trimmed);
  }
}

/// Pure Dart 3-level Discord cover resolver implementing SPEC.md section 5:
/// 1. User local map (`discord_covers.json` / UI overrides) — highest priority.
/// 2. Opt-in Cover Art Archive cache (`coverartarchive.org`) — when enabled.
/// 3. Fallback safe key (`deadwax_vinyl`).
abstract final class DiscordCoverResolver {
  /// Builds the canonical lookup key (`artist::album`) used by the Cover Art
  /// Archive cache and friendly manual matching.
  static String buildLookupKey({
    required String albumTitle,
    String artist = '',
  }) {
    final String normArtist = SkinResolver.normalizeKey(
      artist,
    ).replaceAll(' ', '-');
    final String normAlbum = SkinResolver.normalizeKey(
      albumTitle,
    ).replaceAll(' ', '-');
    if (normArtist.isNotEmpty && normAlbum.isNotEmpty) {
      return '$normArtist::$normAlbum';
    }
    if (normAlbum.isNotEmpty) {
      return 'album::$normAlbum';
    }
    return '';
  }

  /// Resolves the best valid `large_image` value for an album/track.
  static DiscordCoverResolution resolve({
    required String albumTitle,
    String artist = '',
    String? albumId,
    Map<String, String> manualCovers = const <String, String>{},
    Map<String, String> archiveCacheCovers = const <String, String>{},
    bool allowArchiveLookup = false,
  }) {
    // Level 1: User local map (supports exact albumId, artist::album, or
    // human-friendly normalized titles like `"Unreleased, MISC."`).
    final ({String key, String value})? manualMatch = _lookupInMap(
      map: manualCovers,
      albumId: albumId,
      artist: artist,
      albumTitle: albumTitle,
    );
    if (manualMatch != null) {
      return DiscordCoverResolution(
        largeImageKey: manualMatch.value,
        source: DiscordCoverSource.manual,
        matchedKey: manualMatch.key,
      );
    }

    // Level 2: Opt-in cached Cover Art Archive URL (only if enabled).
    if (allowArchiveLookup) {
      final ({String key, String value})? archiveMatch = _lookupInMap(
        map: archiveCacheCovers,
        albumId: albumId,
        artist: artist,
        albumTitle: albumTitle,
      );
      if (archiveMatch != null) {
        return DiscordCoverResolution(
          largeImageKey: archiveMatch.value,
          source: DiscordCoverSource.coverArtArchive,
          matchedKey: archiveMatch.key,
        );
      }
    }

    // Level 3: Always-safe generic fallback.
    return const DiscordCoverResolution(
      largeImageKey: DiscordActivityBuilder.defaultLargeImageKey,
      source: DiscordCoverSource.fallback,
    );
  }

  static ({String key, String value})? _lookupInMap({
    required Map<String, String> map,
    required String? albumId,
    required String artist,
    required String albumTitle,
  }) {
    if (map.isEmpty) {
      return null;
    }

    final List<String> exactCandidates = <String>[];
    if (albumId != null && albumId.trim().isNotEmpty) {
      exactCandidates.add(albumId.trim());
      exactCandidates.add(albumId.trim().toLowerCase());
    }
    final String canonical = buildLookupKey(
      albumTitle: albumTitle,
      artist: artist,
    );
    if (canonical.isNotEmpty) {
      exactCandidates.add(canonical);
    }

    for (final String candidate in exactCandidates) {
      final String? direct = map[candidate];
      final String? valid = DiscordCoverValidator.normalizeValidValue(direct);
      if (valid != null) {
        return (key: candidate, value: valid);
      }
    }

    // Flexible case-insensitive & human-friendly key matching for hand-edited
    // `discord_covers.json` files (e.g. `"Unreleased, MISC."`,
    // `"Frank Ocean - Endless"`, `"frank-ocean::endless"`).
    final String normAlbum = SkinResolver.normalizeKey(albumTitle);
    final String normArtist = SkinResolver.normalizeKey(artist);
    final String normCombined =
        normArtist.isNotEmpty && normAlbum.isNotEmpty
            ? '$normArtist $normAlbum'
            : normAlbum;
    final String? lowerAlbumId = albumId?.trim().toLowerCase();

    for (final MapEntry<String, String> entry in map.entries) {
      final String? valid = DiscordCoverValidator.normalizeValidValue(
        entry.value,
      );
      if (valid == null) {
        continue;
      }

      final String rawKey = entry.key.trim();
      if (rawKey.isEmpty) {
        continue;
      }
      final String lowerKey = rawKey.toLowerCase();
      if (lowerAlbumId != null && lowerKey == lowerAlbumId) {
        return (key: rawKey, value: valid);
      }
      if (canonical.isNotEmpty && lowerKey == canonical) {
        return (key: rawKey, value: valid);
      }

      if (rawKey.contains('::')) {
        final List<String> parts = rawKey.split('::');
        if (parts.length == 2) {
          final String kArtist = SkinResolver.normalizeKey(parts[0]);
          final String kAlbum = SkinResolver.normalizeKey(parts[1]);
          if (normAlbum.isNotEmpty &&
              kAlbum == normAlbum &&
              (kArtist.isEmpty ||
                  kArtist == 'album' ||
                  normArtist.isEmpty ||
                  kArtist == normArtist)) {
            return (key: rawKey, value: valid);
          }
        }
      }

      final String normKey = SkinResolver.normalizeKey(rawKey);
      if (normKey.isEmpty) {
        continue;
      }
      if (normCombined.isNotEmpty && normKey == normCombined) {
        return (key: rawKey, value: valid);
      }
      if (normAlbum.isNotEmpty && normKey == normAlbum) {
        return (key: rawKey, value: valid);
      }
    }

    return null;
  }
}

/// Pure JSON encoder/decoder for `discord_covers.json` (tolerating flat maps
/// or `{ "covers": { ... } }` structure and ignoring invalid entries).
abstract final class DiscordCoverMapCodec {
  static Map<String, String> decode(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const <String, String>{};
    }

    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return const <String, String>{};
    }

    if (decoded is! Map<Object?, Object?>) {
      return const <String, String>{};
    }

    final Object? nested = decoded['covers'];
    final Map<Object?, Object?> source =
        nested is Map<Object?, Object?> ? nested : decoded;

    final Map<String, String> out = <String, String>{};
    for (final MapEntry<Object?, Object?> entry in source.entries) {
      final String key = entry.key.toString().trim();
      if (key.isEmpty || key.startsWith('_') || key == 'schemaVersion') {
        continue;
      }
      final String? value = DiscordCoverValidator.normalizeValidValue(
        entry.value?.toString(),
      );
      if (value != null) {
        out[key] = value;
      }
    }
    return Map<String, String>.unmodifiable(out);
  }

  static String encode(Map<String, String> covers) {
    final Map<String, String> clean = <String, String>{};
    final List<String> sortedKeys = covers.keys.toList()..sort();
    for (final String key in sortedKeys) {
      final String trimmedKey = key.trim();
      final String? valid = DiscordCoverValidator.normalizeValidValue(
        covers[key],
      );
      if (trimmedKey.isNotEmpty && valid != null) {
        clean[trimmedKey] = valid;
      }
    }
    return const JsonEncoder.withIndent('  ').convert(clean);
  }
}

/// Pure helpers for MusicBrainz Release-Group search + Cover Art Archive URL
/// construction (`coverartarchive.org`, no API key required, SPEC.md §5).
abstract final class CoverArtArchiveQuery {
  /// Builds the MusicBrainz `ws/2/release-group` JSON search URI for
  /// [albumTitle] and optional [artist].
  static Uri buildMusicBrainzSearchUri({
    required String albumTitle,
    String artist = '',
    int limit = 5,
  }) {
    final String cleanAlbum = _sanitizeLuceneValue(
      SkinResolver.normalizeKey(albumTitle).isNotEmpty
          ? albumTitle.trim()
          : '',
    );
    final String cleanArtist = _sanitizeLuceneValue(artist.trim());

    final List<String> clauses = <String>[];
    if (cleanAlbum.isNotEmpty) {
      clauses.add('releasegroup:"$cleanAlbum"');
    }
    if (cleanArtist.isNotEmpty) {
      clauses.add('artist:"$cleanArtist"');
    }

    return Uri.https(
      'musicbrainz.org',
      '/ws/2/release-group/',
      <String, String>{
        'query': clauses.join(' AND '),
        'fmt': 'json',
        'limit': limit.clamp(1, 10).toString(),
      },
    );
  }

  /// Extracts ranked MusicBrainz Release Group MBIDs matching [albumTitle] and
  /// [artist] from a MusicBrainz `ws/2/release-group` JSON response body.
  static List<String> extractCandidateReleaseGroupIds({
    required String responseBody,
    required String albumTitle,
    String artist = '',
    int minScore = 60,
  }) {
    final String trimmed = responseBody.trim();
    if (trimmed.isEmpty) {
      return const <String>[];
    }

    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return const <String>[];
    }

    if (decoded is! Map<Object?, Object?>) {
      return const <String>[];
    }
    final Object? rawGroups = decoded['release-groups'];
    if (rawGroups is! List<Object?>) {
      return const <String>[];
    }

    final String targetAlbum = SkinResolver.normalizeKey(albumTitle);
    final String targetArtist = SkinResolver.normalizeKey(artist);

    final List<({String id, int rank})> scored = <({String id, int rank})>[];
    final Set<String> seenIds = <String>{};

    for (final Object? item in rawGroups) {
      if (item is! Map<Object?, Object?>) {
        continue;
      }
      final String id = (item['id']?.toString() ?? '').trim();
      if (id.isEmpty || !seenIds.add(id)) {
        continue;
      }

      final int mbScore = (item['score'] as num?)?.toInt() ?? 0;
      if (mbScore < minScore) {
        continue;
      }

      final String groupTitle = SkinResolver.normalizeKey(
        item['title']?.toString() ?? '',
      );
      final String groupArtist = _extractArtistCredit(item['artist-credit']);

      // Verify loose title compatibility so unrelated high-scoring releases
      // are never matched accidentally.
      if (targetAlbum.isNotEmpty &&
          groupTitle.isNotEmpty &&
          groupTitle != targetAlbum &&
          !groupTitle.contains(targetAlbum) &&
          !targetAlbum.contains(groupTitle)) {
        continue;
      }

      if (targetArtist.isNotEmpty &&
          groupArtist.isNotEmpty &&
          groupArtist != targetArtist &&
          !groupArtist.contains(targetArtist) &&
          !targetArtist.contains(groupArtist)) {
        continue;
      }

      int rank = mbScore;
      if (targetAlbum.isNotEmpty && groupTitle == targetAlbum) {
        rank += 25;
      }
      if (targetArtist.isNotEmpty && groupArtist == targetArtist) {
        rank += 25;
      }
      scored.add((id: id, rank: rank));
    }

    scored.sort((a, b) => b.rank.compareTo(a.rank));
    return List<String>.unmodifiable(scored.map((e) => e.id));
  }

  /// Builds the Cover Art Archive metadata JSON URI for [releaseGroupMbid].
  static Uri buildCoverArtArchiveJsonUri(String releaseGroupMbid) {
    return Uri.https(
      'coverartarchive.org',
      '/release-group/${releaseGroupMbid.trim()}',
    );
  }

  /// Extracts a verified `https://` front cover image URL (preferring the
  /// crisp 500px `.jpg` thumbnail for Discord Rich Presence) from a Cover Art
  /// Archive release-group JSON response body.
  static String? extractFrontCoverUrlFromArchiveJson(String responseBody) {
    final String trimmed = responseBody.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return null;
    }

    if (decoded is! Map<Object?, Object?>) {
      return null;
    }
    final Object? rawImages = decoded['images'];
    if (rawImages is! List<Object?> || rawImages.isEmpty) {
      return null;
    }

    Map<Object?, Object?>? chosen;
    for (final Object? item in rawImages) {
      if (item is! Map<Object?, Object?>) {
        continue;
      }
      final bool isFront = item['front'] == true;
      final Object? types = item['types'];
      final bool hasFrontType = types is List<Object?> &&
          types.any(
            (Object? t) => t?.toString().trim().toLowerCase() == 'front',
          );
      if (isFront || hasFrontType) {
        chosen = item;
        break;
      }
      chosen ??= item;
    }

    if (chosen == null) {
      return null;
    }

    final List<String?> candidates = <String?>[];
    final Object? thumbs = chosen['thumbnails'];
    if (thumbs is Map<Object?, Object?>) {
      candidates
        ..add(thumbs['500']?.toString())
        ..add(thumbs['large']?.toString())
        ..add(thumbs['1200']?.toString())
        ..add(thumbs['250']?.toString())
        ..add(thumbs['small']?.toString());
    }
    candidates.add(chosen['image']?.toString());

    for (final String? raw in candidates) {
      if (raw == null || raw.trim().isEmpty) {
        continue;
      }
      String candidate = raw.trim();
      if (candidate.toLowerCase().startsWith('http://coverartarchive.org/')) {
        candidate = 'https://${candidate.substring(7)}';
      } else if (candidate.toLowerCase().startsWith('http://archive.org/')) {
        candidate = 'https://${candidate.substring(7)}';
      }
      if (DiscordCoverValidator.isValidHttpsCoverUrl(candidate)) {
        return candidate;
      }
    }
    return null;
  }

  /// Builds the Cover Art Archive front cover URI (`front-500` keeps Discord
  /// thumbnails crisp and lightweight).
  static Uri buildCoverArtArchiveFrontUri(String releaseGroupMbid) {
    return Uri.https(
      'coverartarchive.org',
      '/release-group/${releaseGroupMbid.trim()}/front-500',
    );
  }

  static String _extractArtistCredit(Object? rawCredits) {
    if (rawCredits is! List<Object?>) {
      return '';
    }
    final StringBuffer buffer = StringBuffer();
    for (final Object? credit in rawCredits) {
      if (credit is Map<Object?, Object?>) {
        final String? name = credit['name']?.toString();
        if (name != null && name.trim().isNotEmpty) {
          buffer.write(name);
          buffer.write(' ');
        } else if (credit['artist'] is Map<Object?, Object?>) {
          final Map<Object?, Object?> artistObj =
              credit['artist']! as Map<Object?, Object?>;
          final String? nestedName = artistObj['name']?.toString();
          if (nestedName != null && nestedName.trim().isNotEmpty) {
            buffer.write(nestedName);
            buffer.write(' ');
          }
        }
      }
    }
    return SkinResolver.normalizeKey(buffer.toString());
  }

  static String _sanitizeLuceneValue(String value) {
    return value
        .replaceAll(RegExp(r'["\\]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
