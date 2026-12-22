import '../models/album_skin_id.dart';

/// Result of resolving an album's visual skin, tracking manual overrides.
final class SkinResolutionResult {
  const SkinResolutionResult({
    required this.skinId,
    required this.isOverridden,
  });

  final AlbumSkinId skinId;
  final bool isOverridden;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SkinResolutionResult &&
        other.skinId == skinId &&
        other.isOverridden == isOverridden;
  }

  @override
  int get hashCode => Object.hash(skinId, isOverridden);

  @override
  String toString() =>
      'SkinResolutionResult(skinId: $skinId, isOverridden: $isOverridden)';
}

/// Pure Dart tolerant metadata matcher resolving artisanal V1 album skins and
/// applying per-album manual overrides (SPEC.md Rules 7 & 8).
abstract final class SkinResolver {
  static final RegExp _bracketedSuffixPattern = RegExp(
    r'[\(\[\{][^\)\]\}]*[\)\]\}]',
  );

  static final RegExp _punctuationPattern = RegExp(
    r'[,.\!\?\-_:\;\x27"\/\\&+]+',
  );

  /// Expected normalized artist aliases for the V1 artisanal skins.
  static const Set<String> _v1ExpectedArtistTokens = <String>{
    'frank ocean',
    'christopher breaux',
    'lonny breaux',
    'frank ocean odd future',
  };

  /// Normalizes an album title or artist name for tolerant skin matching:
  /// strips edition suffixes in `(...)`/`[...]`, lowercases, removes
  /// punctuation (`, . ! ? - _`), and collapses whitespace.
  static String normalizeKey(String raw) {
    String value = raw.trim();
    if (value.isEmpty) {
      return '';
    }
    value = value.replaceAll(_bracketedSuffixPattern, ' ');
    value = value.toLowerCase();
    value = value.replaceAll(_punctuationPattern, ' ');
    value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return value;
  }

  /// Resolves the active [AlbumSkinId] for an album.
  ///
  /// Priority:
  /// 1. [directOverride] if provided.
  /// 2. [manualOverrides] entry matching [albumId] (including explicit
  ///    [AlbumSkinId.deadwaxCore] to disable a dedicated skin).
  /// 3. Automatic tolerant matching on normalized [albumTitle] and [artist].
  static SkinResolutionResult resolve({
    required String albumTitle,
    String artist = '',
    String? albumId,
    Map<String, AlbumSkinId> manualOverrides = const <String, AlbumSkinId>{},
    AlbumSkinId? directOverride,
  }) {
    if (directOverride != null) {
      return SkinResolutionResult(
        skinId: directOverride,
        isOverridden: true,
      );
    }

    if (albumId != null && manualOverrides.containsKey(albumId)) {
      return SkinResolutionResult(
        skinId: manualOverrides[albumId]!,
        isOverridden: true,
      );
    }

    final AlbumSkinId detected = detectAutomaticSkin(
      albumTitle: albumTitle,
      artist: artist,
    );
    return SkinResolutionResult(
      skinId: detected,
      isOverridden: false,
    );
  }

  /// Automatically detects an artisanal V1 skin from [albumTitle] and [artist].
  ///
  /// Matches only when [artist] is empty or matches the expected artist/aliases
  /// (`Frank Ocean` / `Christopher Breaux` / `Lonny Breaux`), preventing false
  /// positives when an unrelated artist releases an album with the same name
  /// (such as `"Endless"`).
  static AlbumSkinId detectAutomaticSkin({
    required String albumTitle,
    String artist = '',
  }) {
    final String normalizedTitle = normalizeKey(albumTitle);
    if (normalizedTitle.isEmpty) {
      return AlbumSkinId.deadwaxCore;
    }

    final String normalizedArtist = normalizeKey(artist);
    if (!_matchesExpectedV1Artist(normalizedArtist)) {
      return AlbumSkinId.deadwaxCore;
    }

    return switch (normalizedTitle) {
      'nostalgia ultra' => AlbumSkinId.nostalgiaUltra,
      'unreleased misc' => AlbumSkinId.unreleasedMisc,
      'endless' => AlbumSkinId.endless,
      _ => AlbumSkinId.deadwaxCore,
    };
  }

  static bool _matchesExpectedV1Artist(String normalizedArtist) {
    if (normalizedArtist.isEmpty) {
      return true;
    }
    if (_v1ExpectedArtistTokens.contains(normalizedArtist)) {
      return true;
    }
    return normalizedArtist.contains('frank ocean') ||
        normalizedArtist.contains('christopher breaux') ||
        normalizedArtist.contains('lonny breaux');
  }
}
