import '../artwork/artwork_resolver.dart';
import '../metadata/metadata_normalizer.dart';
import '../models/album.dart';
import '../models/album_skin_id.dart';
import '../models/audio_track.dart';
import '../models/liner_note.dart';
import '../skins/skin_resolver.dart';

/// Pure input record representing one discovered local audio track ready for grouping.
final class ScannedTrackInput {
  const ScannedTrackInput({
    required this.track,
    required this.albumFolderPath,
    this.embeddedArtwork,
  });

  final AudioTrack track;
  final String albumFolderPath;
  final ArtworkCandidate? embeddedArtwork;
}

/// Auxiliary folder-level assets (images & liner notes) discovered alongside tracks.
final class ScannedFolderExtras {
  ScannedFolderExtras({
    required this.folderPath,
    List<ArtworkCandidate> folderArtworks = const <ArtworkCandidate>[],
    List<LinerNote> linerNotes = const <LinerNote>[],
  }) : folderArtworks = List<ArtworkCandidate>.unmodifiable(folderArtworks),
       linerNotes = List<LinerNote>.unmodifiable(linerNotes);

  final String folderPath;
  final List<ArtworkCandidate> folderArtworks;
  final List<LinerNote> linerNotes;
}

final class _AlbumBucket {
  _AlbumBucket({
    required this.primaryFolderPath,
  });

  final String primaryFolderPath;
  final Set<String> folderPaths = <String>{};
  final List<ScannedTrackInput> tracks = <ScannedTrackInput>[];
}

/// Pure Dart multi-disc album grouper and catalog builder implementing
/// SPEC.md Rules 1, 2, 3, 4, 6, 7, and 8.
abstract final class AlbumGrouper {
  /// Groups flat scanned audio tracks and folder extras into deterministic,
  /// skin-resolved [Album] instances.
  ///
  /// - Empty folders or non-audio artifacts never produce ghost albums.
  /// - Inconsistent `TPOS` tags (e.g. Disc 1 `1/1` + Disc 2 `2/2`) trust each
  ///   track's disc index, recalculate `totalDiscs = max(discNumbers)`, and sort
  ///   tracks deterministically by `(discNumber, trackNumber, filename)`.
  /// - Highest-quality cover artwork is chosen per album via [ArtworkResolver].
  /// - [resolveEmbeddedArtworkPath] lets the services layer supply a cached
  ///   file path when an embedded `APIC` candidate wins.
  static List<Album> group({
    required List<ScannedTrackInput> tracks,
    Map<String, ScannedFolderExtras> folderExtrasByPath =
        const <String, ScannedFolderExtras>{},
    Map<String, AlbumSkinId> skinOverrides = const <String, AlbumSkinId>{},
    String? Function(ArtworkCandidate winningEmbedded, String albumId)?
    resolveEmbeddedArtworkPath,
  }) {
    if (tracks.isEmpty) {
      return const <Album>[];
    }

    // Normalize folder extras keys so Windows `\` and POSIX `/` match identically.
    final Map<String, ScannedFolderExtras> normalizedExtras =
        <String, ScannedFolderExtras>{};
    for (final MapEntry<String, ScannedFolderExtras> entry
        in folderExtrasByPath.entries) {
      final String normKey = normalizePathSeparators(entry.key).toLowerCase();
      normalizedExtras[normKey] = entry.value;
    }

    // Step 1: Partition tracks into album buckets without splitting featured
    // artists or multi-disc subfolders, while avoiding ghost albums.
    final Map<String, _AlbumBucket> buckets = <String, _AlbumBucket>{};
    for (final ScannedTrackInput input in tracks) {
      if (!isSupportedAudioPath(input.track.filePath)) {
        continue;
      }

      final String normalizedFolder = normalizePathSeparators(
        input.albumFolderPath.isNotEmpty
            ? input.albumFolderPath
            : deriveAlbumFolderPath(input.track.filePath),
      );
      final String folderKey = normalizedFolder.toLowerCase();
      final String normalizedTitle = SkinResolver.normalizeKey(
        input.track.album,
      );
      final String normalizedAlbumArtist = SkinResolver.normalizeKey(
        input.track.albumArtist ?? '',
      );

      final String bucketKey;
      if (normalizedTitle.isNotEmpty && normalizedAlbumArtist.isNotEmpty) {
        // Explicit ALBUM + ALBUMARTIST merges even split sibling disc folders.
        bucketKey = 'tag::$normalizedAlbumArtist::$normalizedTitle';
      } else if (normalizedTitle.isNotEmpty) {
        // Same folder + same album title keeps featured-artist tracks together.
        bucketKey = 'dir::$folderKey::$normalizedTitle';
      } else {
        bucketKey = 'dir::$folderKey';
      }

      final _AlbumBucket bucket = buckets.putIfAbsent(
        bucketKey,
        () => _AlbumBucket(primaryFolderPath: normalizedFolder),
      );
      bucket.folderPaths.add(normalizedFolder);
      bucket.tracks.add(input);
    }

    if (buckets.isEmpty) {
      return const <Album>[];
    }

    // Step 2: Build immutable Album objects with recalculated multi-disc metadata.
    final List<Album> builtAlbums = <Album>[];
    final Set<String> usedAlbumIds = <String>{};

    for (final _AlbumBucket bucket in buckets.values) {
      final String albumTitle = _resolveCanonicalAlbumTitle(bucket);
      final String albumArtist = _resolveCanonicalAlbumArtist(bucket);
      final int? albumYear = _mostFrequentInt(
        bucket.tracks.map((ScannedTrackInput i) => i.track.year),
      );
      final String? albumGenre = _mostFrequentString(
        bucket.tracks.map((ScannedTrackInput i) => i.track.genre),
      );

      final String albumId = _allocateStableAlbumId(
        artist: albumArtist,
        title: albumTitle,
        folderPath: bucket.primaryFolderPath,
        usedIds: usedAlbumIds,
      );

      // Collect folder artwork & liner notes from all directories contributing
      // to this album (including disc subfolders and parent album folder).
      final List<ArtworkCandidate> artworkCandidates = <ArtworkCandidate>[];
      final Map<String, LinerNote> linerNotesByPath = <String, LinerNote>{};

      final Set<String> extraLookupKeys = <String>{};
      for (final String folder in bucket.folderPaths) {
        extraLookupKeys.add(normalizePathSeparators(folder).toLowerCase());
      }
      for (final ScannedTrackInput input in bucket.tracks) {
        final String trackParent = extractParentDirectoryPath(
          input.track.filePath,
        );
        if (trackParent.isNotEmpty) {
          extraLookupKeys.add(trackParent.toLowerCase());
        }
        if (input.embeddedArtwork != null) {
          artworkCandidates.add(input.embeddedArtwork!);
        }
      }

      for (final String key in extraLookupKeys) {
        final ScannedFolderExtras? extras = normalizedExtras[key];
        if (extras == null) {
          continue;
        }
        artworkCandidates.addAll(extras.folderArtworks);
        for (final LinerNote note in extras.linerNotes) {
          final String noteKey = normalizePathSeparators(
            note.filePath,
          ).toLowerCase();
          linerNotesByPath.putIfAbsent(noteKey, () => note);
        }
      }

      final ArtworkCandidate? winningArtwork = ArtworkResolver.selectBest(
        artworkCandidates,
      );
      AlbumArtwork? resolvedArtwork;
      if (winningArtwork != null) {
        if (winningArtwork.sourceType == ArtworkSourceType.embeddedApic) {
          final String? cachedPath = resolveEmbeddedArtworkPath?.call(
            winningArtwork,
            albumId,
          );
          resolvedArtwork = winningArtwork.toAlbumArtwork(
            resolvedPathOverride: cachedPath ?? winningArtwork.filePath,
          );
        } else {
          resolvedArtwork = winningArtwork.toAlbumArtwork();
        }
      }

      // Recalculate multi-disc layout cleanly (Rule 3).
      final List<({int discNumber, AudioTrack track})> normalizedEntries =
          <({int discNumber, AudioTrack track})>[];
      int maxDiscNumber = 1;

      for (final ScannedTrackInput input in bucket.tracks) {
        final ParsedFileNameHints hints = parseFileNameHints(
          input.track.filePath,
        );
        final int effectiveDisc =
            (input.track.discNumber != null && input.track.discNumber! > 0)
            ? input.track.discNumber!
            : (hints.discNumber ?? 1);
        final int? effectiveTrackNo =
            (input.track.trackNumber != null && input.track.trackNumber! > 0)
            ? input.track.trackNumber
            : hints.trackNumber;

        if (effectiveDisc > maxDiscNumber) {
          maxDiscNumber = effectiveDisc;
        }

        normalizedEntries.add((
          discNumber: effectiveDisc,
          track: input.track.copyWith(
            album: albumTitle,
            artist: input.track.artist.trim().isNotEmpty
                ? input.track.artist.trim()
                : albumArtist,
            albumArtist: albumArtist.isNotEmpty ? albumArtist : null,
            discNumber: effectiveDisc,
            trackNumber: effectiveTrackNo,
            artworkPath: resolvedArtwork?.filePath,
          ),
        ));
      }

      // Apply recalculated totalDiscs = max(discNumbers) to every track.
      final Map<int, List<AudioTrack>> tracksByDisc = <int, List<AudioTrack>>{};
      for (final ({int discNumber, AudioTrack track}) entry
          in normalizedEntries) {
        final AudioTrack updatedTrack = entry.track.copyWith(
          totalDiscs: maxDiscNumber,
        );
        tracksByDisc
            .putIfAbsent(entry.discNumber, () => <AudioTrack>[])
            .add(updatedTrack);
      }

      final List<int> sortedDiscNumbers = tracksByDisc.keys.toList()..sort();
      final List<DiscGroup> discs = <DiscGroup>[];
      for (final int discNo in sortedDiscNumbers) {
        final List<AudioTrack> discTracks = tracksByDisc[discNo]!
          ..sort(_compareTracksDeterministically);
        discs.add(DiscGroup(discNumber: discNo, tracks: discTracks));
      }

      final List<LinerNote> sortedLinerNotes = linerNotesByPath.values.toList()
        ..sort(
          (LinerNote a, LinerNote b) =>
              a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );

      final SkinResolutionResult skin = SkinResolver.resolve(
        albumId: albumId,
        albumTitle: albumTitle,
        artist: albumArtist,
        manualOverrides: skinOverrides,
      );

      builtAlbums.add(
        Album(
          id: albumId,
          title: albumTitle,
          artist: albumArtist,
          year: albumYear,
          genre: albumGenre,
          folderPath: bucket.primaryFolderPath,
          discs: discs,
          totalDiscs: maxDiscNumber,
          artwork: resolvedArtwork,
          linerNotes: sortedLinerNotes,
          resolvedSkinId: skin.skinId,
          isSkinOverridden: skin.isOverridden,
        ),
      );
    }

    // Step 3: Sort albums deterministically and assign archival catalog numbers.
    builtAlbums.sort((Album a, Album b) {
      final int artistCmp = a.artist.toLowerCase().compareTo(
        b.artist.toLowerCase(),
      );
      if (artistCmp != 0) {
        return artistCmp;
      }
      final int titleCmp = a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      );
      if (titleCmp != 0) {
        return titleCmp;
      }
      return a.folderPath.toLowerCase().compareTo(b.folderPath.toLowerCase());
    });

    final List<Album> cataloged = <Album>[];
    for (int i = 0; i < builtAlbums.length; i++) {
      final String catalogNo = 'DW-${(i + 1).toString().padLeft(3, '0')}';
      cataloged.add(builtAlbums[i].copyWith(catalogNumber: catalogNo));
    }
    return List<Album>.unmodifiable(cataloged);
  }

  /// Deterministic track comparator: `(discNumber, trackNumber, filename, filePath)`.
  static int _compareTracksDeterministically(AudioTrack a, AudioTrack b) {
    final int discA = a.discNumber ?? 1;
    final int discB = b.discNumber ?? 1;
    if (discA != discB) {
      return discA.compareTo(discB);
    }

    final int? trackA = a.trackNumber;
    final int? trackB = b.trackNumber;
    if (trackA != null && trackB != null && trackA != trackB) {
      return trackA.compareTo(trackB);
    }
    if (trackA != null && trackB == null) {
      return -1;
    }
    if (trackA == null && trackB != null) {
      return 1;
    }

    final int nameCmp = a.fileName.toLowerCase().compareTo(
      b.fileName.toLowerCase(),
    );
    if (nameCmp != 0) {
      return nameCmp;
    }
    return a.filePath.toLowerCase().compareTo(b.filePath.toLowerCase());
  }

  static String _resolveCanonicalAlbumTitle(_AlbumBucket bucket) {
    final String? tagged = _mostFrequentString(
      bucket.tracks.map((ScannedTrackInput i) => i.track.album),
    );
    if (tagged != null) {
      return tagged;
    }
    final String folderName = extractFileName(bucket.primaryFolderPath).trim();
    return folderName.isNotEmpty ? folderName : 'Untitled Album';
  }

  static String _resolveCanonicalAlbumArtist(_AlbumBucket bucket) {
    final String? albumArtist = _mostFrequentString(
      bucket.tracks.map((ScannedTrackInput i) => i.track.albumArtist),
    );
    if (albumArtist != null) {
      return albumArtist;
    }
    final String? trackArtist = _mostFrequentString(
      bucket.tracks.map((ScannedTrackInput i) => i.track.artist),
    );
    return trackArtist ?? '';
  }

  static String _allocateStableAlbumId({
    required String artist,
    required String title,
    required String folderPath,
    required Set<String> usedIds,
  }) {
    final String normArtist = SkinResolver.normalizeKey(
      artist,
    ).replaceAll(' ', '-');
    final String normTitle = SkinResolver.normalizeKey(
      title,
    ).replaceAll(' ', '-');

    String base;
    if (normArtist.isNotEmpty && normTitle.isNotEmpty) {
      base = '$normArtist::$normTitle';
    } else if (normTitle.isNotEmpty) {
      base = 'album::$normTitle';
    } else {
      base = 'folder::${normalizePathSeparators(folderPath).toLowerCase()}';
    }

    if (usedIds.add(base)) {
      return base;
    }
    int suffix = 2;
    while (!usedIds.add('$base#$suffix')) {
      suffix++;
    }
    return '$base#$suffix';
  }

  static String? _mostFrequentString(Iterable<String?> values) {
    final Map<String, int> counts = <String, int>{};
    final Map<String, String> displayByLower = <String, String>{};
    for (final String? raw in values) {
      final String? clean = normalizeOptionalText(raw);
      if (clean == null) {
        continue;
      }
      final String key = clean.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
      displayByLower.putIfAbsent(key, () => clean);
    }
    if (counts.isEmpty) {
      return null;
    }
    String bestKey = counts.keys.first;
    int bestCount = counts[bestKey]!;
    for (final MapEntry<String, int> entry in counts.entries) {
      if (entry.value > bestCount) {
        bestKey = entry.key;
        bestCount = entry.value;
      }
    }
    return displayByLower[bestKey];
  }

  static int? _mostFrequentInt(Iterable<int?> values) {
    final Map<int, int> counts = <int, int>{};
    for (final int? val in values) {
      if (val == null || val <= 0) {
        continue;
      }
      counts[val] = (counts[val] ?? 0) + 1;
    }
    if (counts.isEmpty) {
      return null;
    }
    int bestVal = counts.keys.first;
    int bestCount = counts[bestVal]!;
    for (final MapEntry<int, int> entry in counts.entries) {
      if (entry.value > bestCount) {
        bestVal = entry.key;
        bestCount = entry.value;
      }
    }
    return bestVal;
  }
}
