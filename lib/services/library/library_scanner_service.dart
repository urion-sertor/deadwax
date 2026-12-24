import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../core/core.dart';
import 'library_index_store.dart';

/// Lifecycle phase emitted during a local library scan.
enum LibraryScanPhase {
  idle,
  discovering,
  scanning,
  grouping,
  saving,
  completed,
  error,
}

/// Real-time scan progress snapshot for non-blocking UI indicators.
final class LibraryScanProgress {
  const LibraryScanProgress({
    required this.phase,
    this.scannedFiles = 0,
    this.totalFiles = 0,
    this.currentFolder,
    this.errorMessage,
  });

  const LibraryScanProgress.idle()
    : phase = LibraryScanPhase.idle,
      scannedFiles = 0,
      totalFiles = 0,
      currentFolder = null,
      errorMessage = null;

  final LibraryScanPhase phase;
  final int scannedFiles;
  final int totalFiles;
  final String? currentFolder;
  final String? errorMessage;

  double get progress {
    if (totalFiles <= 0) {
      return 0.0;
    }
    return (scannedFiles / totalFiles).clamp(0.0, 1.0);
  }
}

final class _DiscoveredDirectoryContents {
  final List<File> audioFiles = <File>[];
  final List<File> imageFiles = <File>[];
  final List<File> lrcFiles = <File>[];
  final List<File> docFiles = <File>[];
  final List<File> chapterFiles = <File>[];
}

/// Platform I/O adapter scanning local folders, reading binary audio tags
/// read-only via [AudioTagParser], resolving high-resolution artwork, parsing
/// `.lrc` / `.rtf` files, and caching the library index for instant startup.
final class LibraryScannerService {
  LibraryScannerService({
    LibraryIndexStore? indexStore,
  }) : _indexStore = indexStore ?? LibraryIndexStore();

  /// Maximum bytes ever read from a single audio file's metadata header to
  /// prevent pathological allocations on corrupted files (24 MiB).
  static const int maxMetadataReadBytes = 24 * 1024 * 1024;
  static const int _imageHeaderProbeBytes = 64 * 1024;

  final LibraryIndexStore _indexStore;
  final StreamController<LibraryScanProgress> _progressController =
      StreamController<LibraryScanProgress>.broadcast();

  LibraryScanProgress _currentProgress = const LibraryScanProgress.idle();
  bool _disposed = false;

  LibraryIndexStore get indexStore => _indexStore;
  Stream<LibraryScanProgress> get progressStream => _progressController.stream;
  LibraryScanProgress get currentProgress => _currentProgress;

  /// Loads the persisted library index immediately without hitting music folders.
  Future<LibrarySnapshot> loadCachedLibrary() => _indexStore.loadSnapshot();

  /// Loads manual per-album skin overrides.
  Future<Map<String, AlbumSkinId>> loadSkinOverrides() =>
      _indexStore.loadSkinOverrides();

  /// Saves (or clears when [skinId] is `null`) a manual skin override for
  /// [albumId], and refreshes the cached snapshot's resolved skin immediately.
  Future<LibrarySnapshot> setSkinOverride(
    String albumId,
    AlbumSkinId? skinId,
  ) async {
    final Map<String, AlbumSkinId> overrides = Map<String, AlbumSkinId>.of(
      await _indexStore.loadSkinOverrides(),
    );
    if (skinId == null) {
      overrides.remove(albumId);
    } else {
      overrides[albumId] = skinId;
    }
    await _indexStore.saveSkinOverrides(overrides);

    final LibrarySnapshot cached = await _indexStore.loadSnapshot();
    if (cached.albums.isEmpty) {
      return cached;
    }

    final List<Album> updatedAlbums = cached.albums.map((Album album) {
      final SkinResolutionResult resolved = SkinResolver.resolve(
        albumId: album.id,
        albumTitle: album.title,
        artist: album.artist,
        manualOverrides: overrides,
      );
      return album.copyWith(
        resolvedSkinId: resolved.skinId,
        isSkinOverridden: resolved.isOverridden,
      );
    }).toList();

    final LibrarySnapshot updated = LibrarySnapshot(
      rootFolders: cached.rootFolders,
      albums: updatedAlbums,
      scannedAtMs: cached.scannedAtMs,
      cachedFiles: cached.cachedFiles,
    );
    await _indexStore.saveSnapshot(updated);
    return updated;
  }

  /// Recursively scans [rootFolders], incrementally reusing unchanged cached
  /// entries unless [forceFullRescan] is `true`, and persists the new snapshot.
  Future<LibrarySnapshot> scanFolders(
    List<String> rootFolders, {
    bool forceFullRescan = false,
  }) async {
    final List<String> cleanRoots = <String>[];
    final Set<String> seenRoots = <String>{};
    for (final String raw in rootFolders) {
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      final String key = normalizePathSeparators(trimmed).toLowerCase();
      if (seenRoots.add(key)) {
        cleanRoots.add(trimmed);
      }
    }

    _emitProgress(
      const LibraryScanProgress(phase: LibraryScanPhase.discovering),
    );

    final LibrarySnapshot previousSnapshot = forceFullRescan
        ? LibrarySnapshot.empty()
        : await _indexStore.loadSnapshot();
    final Map<String, AlbumSkinId> skinOverrides = await _indexStore
        .loadSkinOverrides();

    final Map<String, _DiscoveredDirectoryContents> directories =
        <String, _DiscoveredDirectoryContents>{};

    for (final String rootPath in cleanRoots) {
      final Directory rootDir = Directory(rootPath);
      if (!await rootDir.exists()) {
        continue;
      }
      await _discoverDirectoryRecursive(rootDir, directories);
    }

    final List<({String dirPath, File audioFile})> discoveredAudio =
        <({String dirPath, File audioFile})>[];
    for (final MapEntry<String, _DiscoveredDirectoryContents> entry
        in directories.entries) {
      for (final File file in entry.value.audioFiles) {
        discoveredAudio.add((dirPath: entry.key, audioFile: file));
      }
    }

    final int totalAudio = discoveredAudio.length;
    int scannedAudio = 0;

    final List<ScannedTrackInput> scannedInputs = <ScannedTrackInput>[];
    final Map<String, ScannedTrackInput> scannedAudioByLowerPath =
        <String, ScannedTrackInput>{};
    final Map<String, CachedAudioFileEntry> nextCachedFiles =
        <String, CachedAudioFileEntry>{};
    final Map<String, EmbeddedArtworkData> pendingEmbeddedArtwork =
        <String, EmbeddedArtworkData>{};

    // Map lowercase lyrics paths per directory for fast pairing.
    final Map<String, Map<String, String>> lyricsLookupByDir =
        <String, Map<String, String>>{};
    final Map<String, Set<String>> audioStemsByDir = <String, Set<String>>{};

    for (final MapEntry<String, _DiscoveredDirectoryContents> entry
        in directories.entries) {
      final String dirKey = entry.key;
      final _DiscoveredDirectoryContents contents = entry.value;

      final Set<String> stems = contents.audioFiles
          .map((File f) => extractFileStem(f.path).toLowerCase())
          .toSet();
      audioStemsByDir[dirKey] = stems;

      final Map<String, String> lyricsByStem = <String, String>{};
      // Static `.txt` matching an audio stem acts as fallback lyrics.
      for (final File doc in contents.docFiles) {
        if (extractLowercaseExtension(doc.path) == 'txt') {
          final String stem = extractFileStem(doc.path).toLowerCase();
          if (stems.contains(stem)) {
            lyricsByStem[stem] = doc.path;
          }
        }
      }
      // Synchronized `.lrc` always takes priority over static `.txt`.
      for (final File lrc in contents.lrcFiles) {
        final String stem = extractFileStem(lrc.path).toLowerCase();
        lyricsByStem[stem] = lrc.path;
      }
      lyricsLookupByDir[dirKey] = lyricsByStem;
    }

    // Scan each discovered audio file (reusing cached metadata when unchanged).
    for (final ({String dirPath, File audioFile}) item in discoveredAudio) {
      final File audioFile = item.audioFile;
      final String filePath = audioFile.path;
      final String cacheKey = normalizePathSeparators(filePath).toLowerCase();
      final String albumFolderPath = deriveAlbumFolderPath(filePath);
      final String audioStemLower = extractFileStem(filePath).toLowerCase();
      final String? pairedLyricsPath =
          lyricsLookupByDir[item.dirPath]?[audioStemLower];

      _emitProgress(
        LibraryScanProgress(
          phase: LibraryScanPhase.scanning,
          scannedFiles: scannedAudio,
          totalFiles: totalAudio,
          currentFolder: albumFolderPath,
        ),
      );

      FileStat stat;
      try {
        stat = await audioFile.stat();
      } catch (_) {
        scannedAudio++;
        continue;
      }

      final int sizeBytes = stat.size;
      final int modifiedMs = stat.modified.millisecondsSinceEpoch;

      final CachedAudioFileEntry? cachedEntry =
          previousSnapshot.cachedFiles[cacheKey];
      final bool cachedArtworkStillValid =
          cachedEntry?.embeddedArtworkPath == null ||
          await File(cachedEntry!.embeddedArtworkPath!).exists();

      if (!forceFullRescan &&
          cachedEntry != null &&
          cachedEntry.matchesStat(
            sizeBytes: sizeBytes,
            modifiedMs: modifiedMs,
          ) &&
          cachedArtworkStillValid) {
        final AudioTrack reusedTrack = cachedEntry.track.copyWith(
          lyricsPath: pairedLyricsPath,
          clearLyricsPath: pairedLyricsPath == null,
          isAvailable: true,
        );
        final ArtworkCandidate? cachedArtCandidate =
            cachedEntry.embeddedArtworkByteSize != null &&
                cachedEntry.embeddedArtworkByteSize! > 0
            ? ArtworkCandidate(
                sourceType: ArtworkSourceType.embeddedApic,
                filePath: cachedEntry.embeddedArtworkPath,
                sourceTrackPath: filePath,
                width: cachedEntry.embeddedArtworkWidth,
                height: cachedEntry.embeddedArtworkHeight,
                byteSize: cachedEntry.embeddedArtworkByteSize!,
                mimeType: cachedEntry.embeddedArtworkMimeType,
                pictureType: cachedEntry.embeddedArtworkPictureType,
              )
            : null;

        scannedAudioByLowerPath[cacheKey] = ScannedTrackInput(
          track: reusedTrack,
          albumFolderPath: albumFolderPath,
          embeddedArtwork: cachedArtCandidate,
        );
        nextCachedFiles[cacheKey] = CachedAudioFileEntry(
          filePath: filePath,
          fileSizeBytes: sizeBytes,
          modifiedAtMs: modifiedMs,
          track: reusedTrack,
          embeddedArtworkPath: cachedEntry.embeddedArtworkPath,
          embeddedArtworkWidth: cachedEntry.embeddedArtworkWidth,
          embeddedArtworkHeight: cachedEntry.embeddedArtworkHeight,
          embeddedArtworkByteSize: cachedEntry.embeddedArtworkByteSize,
          embeddedArtworkMimeType: cachedEntry.embeddedArtworkMimeType,
          embeddedArtworkPictureType: cachedEntry.embeddedArtworkPictureType,
        );
        scannedAudio++;
        continue;
      }

      // Cache miss: parse tags read-only from file headers/boxes.
      final RawAudioMetadata rawMeta = await _readAudioFileMetadata(
        audioFile,
        fileSizeBytes: sizeBytes,
      );

      final AudioTrack track = AudioTrack.fromFilePath(
        filePath,
        title: rawMeta.title,
        artist: rawMeta.artist,
        albumArtist: rawMeta.albumArtist,
        album: rawMeta.album,
        discNumber: rawMeta.discNumber,
        totalDiscs: rawMeta.totalDiscs,
        trackNumber: rawMeta.trackNumber,
        totalTracks: rawMeta.totalTracks,
        year: rawMeta.year,
        genre: rawMeta.genre,
        durationMs: rawMeta.durationMs,
        bitrateKbps: rawMeta.bitrateKbps,
        sampleRateHz: rawMeta.sampleRateHz,
        fileSizeBytes: sizeBytes,
        modifiedAtMs: modifiedMs,
        lyricsPath: pairedLyricsPath,
      );

      ArtworkCandidate? embeddedCandidate;
      final EmbeddedArtworkData? embedded = rawMeta.embeddedArtwork;
      if (embedded != null && embedded.byteSize > 0) {
        pendingEmbeddedArtwork[filePath] = embedded;
        embeddedCandidate = ArtworkCandidate(
          sourceType: ArtworkSourceType.embeddedApic,
          sourceTrackPath: filePath,
          width: embedded.width,
          height: embedded.height,
          byteSize: embedded.byteSize,
          mimeType: embedded.mimeType,
          pictureType: embedded.pictureType,
        );
      }

      scannedAudioByLowerPath[cacheKey] = ScannedTrackInput(
        track: track,
        albumFolderPath: albumFolderPath,
        embeddedArtwork: embeddedCandidate,
      );
      nextCachedFiles[cacheKey] = CachedAudioFileEntry(
        filePath: filePath,
        fileSizeBytes: sizeBytes,
        modifiedAtMs: modifiedMs,
        track: track,
        embeddedArtworkWidth: embedded?.width,
        embeddedArtworkHeight: embedded?.height,
        embeddedArtworkByteSize: embedded?.byteSize,
        embeddedArtworkMimeType: embedded?.mimeType,
        embeddedArtworkPictureType: embedded?.pictureType,
      );

      scannedAudio++;
    }

    // Expand `.cue` and explicit chapter sheets into virtual tracks (SPEC Rule 11)
    // without duplicating the underlying single audio file on disk.
    final Set<String> consumedAudioKeys = <String>{};
    for (final MapEntry<String, _DiscoveredDirectoryContents> entry
        in directories.entries) {
      final _DiscoveredDirectoryContents contents = entry.value;
      if (contents.chapterFiles.isEmpty || contents.audioFiles.isEmpty) {
        continue;
      }

      final List<File> sortedChapterFiles = List<File>.of(contents.chapterFiles)
        ..sort((File a, File b) {
          final int prioA = isSupportedCuePath(a.path) ? 0 : 1;
          final int prioB = isSupportedCuePath(b.path) ? 0 : 1;
          if (prioA != prioB) {
            return prioA.compareTo(prioB);
          }
          return a.path.toLowerCase().compareTo(b.path.toLowerCase());
        });

      final List<String> dirAudioPaths = contents.audioFiles
          .map((File f) => f.path)
          .toList();
      final Map<String, String> dirLyricsByStem =
          lyricsLookupByDir[entry.key] ?? const <String, String>{};

      for (final File chapterFile in sortedChapterFiles) {
        final String rawContent;
        try {
          rawContent = await _readTextFileWithFallback(chapterFile);
        } catch (_) {
          continue;
        }
        final CueSheet sheet = CueSheetParser.parseForPath(
          filePath: chapterFile.path,
          content: rawContent,
        );
        if (sheet.isEmpty) {
          continue;
        }

        final String? primaryMatchedPath =
            CueSheetParser.matchReferencedAudioPath(
              referencedFileName:
                  sheet.primaryFileName ?? sheet.tracks.first.fileName,
              availableAudioPaths: dirAudioPaths,
            );
        if (primaryMatchedPath == null) {
          continue;
        }
        final String primaryKey = normalizePathSeparators(
          primaryMatchedPath,
        ).toLowerCase();
        if (consumedAudioKeys.contains(primaryKey)) {
          continue;
        }
        final ScannedTrackInput? primaryInput =
            scannedAudioByLowerPath[primaryKey];
        if (primaryInput == null) {
          continue;
        }

        final List<AudioTrack> virtualTracks = CueSheetParser.buildVirtualTracks(
          sheet: sheet,
          cueSheetPath: chapterFile.path,
          sourceTrack: primaryInput.track,
          resolveTrackForFileName: (String? refFileName) {
            final String? matched = CueSheetParser.matchReferencedAudioPath(
              referencedFileName: refFileName,
              availableAudioPaths: dirAudioPaths,
              allowSingleFileFallback: sheet.referencedFileNames.length <= 1,
            );
            if (matched == null) {
              return null;
            }
            return scannedAudioByLowerPath[normalizePathSeparators(
                  matched,
                ).toLowerCase()]
                ?.track;
          },
        );

        if (virtualTracks.isEmpty) {
          continue;
        }

        for (final AudioTrack vTrack in virtualTracks) {
          final String vKey = normalizePathSeparators(
            vTrack.filePath,
          ).toLowerCase();
          consumedAudioKeys.add(vKey);
          final ScannedTrackInput? sourceInput = scannedAudioByLowerPath[vKey];

          // Match chapter-specific lyrics if present (e.g., `At Your Best.lrc`),
          // avoiding attaching unrelated container lyrics blindly.
          final String? chapterLyrics =
              dirLyricsByStem[vTrack.title.trim().toLowerCase()];

          scannedInputs.add(
            ScannedTrackInput(
              track: vTrack.copyWith(
                lyricsPath: chapterLyrics,
                clearLyricsPath: chapterLyrics == null,
              ),
              albumFolderPath:
                  sourceInput?.albumFolderPath ?? primaryInput.albumFolderPath,
              embeddedArtwork:
                  sourceInput?.embeddedArtwork ?? primaryInput.embeddedArtwork,
            ),
          );
        }
      }
    }

    for (final MapEntry<String, ScannedTrackInput> entry
        in scannedAudioByLowerPath.entries) {
      if (!consumedAudioKeys.contains(entry.key)) {
        scannedInputs.add(entry.value);
      }
    }

    // Build folder extras (folder covers + liner notes) only for directories
    // relevant to discovered audio folders.
    _emitProgress(
      LibraryScanProgress(
        phase: LibraryScanPhase.grouping,
        scannedFiles: totalAudio,
        totalFiles: totalAudio,
      ),
    );

    final Set<String> cleanRootKeys = cleanRoots
        .map(
          (String r) => normalizePathSeparators(r)
              .replaceAll(RegExp(r'/+$'), '')
              .toLowerCase(),
        )
        .toSet();

    final Set<String> albumDirKeys = <String>{};
    for (final ScannedTrackInput input in scannedInputs) {
      albumDirKeys.add(
        normalizePathSeparators(input.albumFolderPath).toLowerCase(),
      );
      final String parentDir = extractParentDirectoryPath(input.track.filePath);
      if (parentDir.isNotEmpty) {
        albumDirKeys.add(parentDir.toLowerCase());
      }
    }

    final Map<String, Set<String>> targetDirsBySourceDir =
        <String, Set<String>>{};
    for (final String albumDir in albumDirKeys) {
      targetDirsBySourceDir
          .putIfAbsent(albumDir, () => <String>{})
          .add(albumDir);

      // Include single-album outer wrapper folder (e.g. `Album/Album/`) when
      // strictly beneath the configured root folder.
      final String outerParent = extractParentDirectoryPath(
        albumDir,
      ).toLowerCase();
      if (outerParent.isNotEmpty && !cleanRootKeys.contains(outerParent)) {
        final String outerName = SkinResolver.normalizeKey(
          extractFileName(outerParent),
        );
        final String innerName = SkinResolver.normalizeKey(
          extractFileName(albumDir),
        );
        final bool hasOtherAlbumSiblings = albumDirKeys.any(
          (String other) =>
              other != albumDir &&
              extractParentDirectoryPath(other).toLowerCase() == outerParent,
        );
        if (outerName == innerName ||
            (!hasOtherAlbumSiblings &&
                (directories[outerParent]?.audioFiles.isEmpty ?? true))) {
          targetDirsBySourceDir
              .putIfAbsent(outerParent, () => <String>{})
              .add(albumDir);
        }
      }

      // Include non-audio child subfolders inside an album folder (`Booklet/`, `Scans/`).
      final String prefix = '$albumDir/';
      for (final MapEntry<String, _DiscoveredDirectoryContents> dirEntry
          in directories.entries) {
        if (dirEntry.key.startsWith(prefix) &&
            dirEntry.value.audioFiles.isEmpty &&
            !albumDirKeys.contains(dirEntry.key)) {
          targetDirsBySourceDir
              .putIfAbsent(dirEntry.key, () => <String>{})
              .add(albumDir);
        }
      }
    }

    final Map<String, List<ArtworkCandidate>> artworksByTarget =
        <String, List<ArtworkCandidate>>{};
    final Map<String, List<LinerNote>> notesByTarget =
        <String, List<LinerNote>>{};

    for (final MapEntry<String, _DiscoveredDirectoryContents> entry
        in directories.entries) {
      final String normDirKey = entry.key;
      final Set<String>? targets = targetDirsBySourceDir[normDirKey];
      if (targets == null || targets.isEmpty) {
        continue;
      }

      final _DiscoveredDirectoryContents contents = entry.value;
      final Set<String> audioStems =
          audioStemsByDir[normDirKey] ?? const <String>{};

      final List<ArtworkCandidate> folderArtworks = <ArtworkCandidate>[];
      for (final File imgFile in contents.imageFiles) {
        final ArtworkCandidate? candidate = await _inspectFolderImage(imgFile);
        if (candidate != null) {
          folderArtworks.add(candidate);
        }
      }

      final List<LinerNote> linerNotes = <LinerNote>[];
      for (final File docFile in contents.docFiles) {
        final String? ext = extractLowercaseExtension(docFile.path);
        final String stemLower = extractFileStem(docFile.path).toLowerCase();
        // Skip `.txt` files paired as static lyrics for a specific track.
        if (ext == 'txt' && audioStems.contains(stemLower)) {
          continue;
        }
        final LinerNote? note = await _readLinerNoteFile(docFile);
        if (note != null) {
          linerNotes.add(note);
        }
      }

      if (folderArtworks.isNotEmpty || linerNotes.isNotEmpty) {
        for (final String targetKey in targets) {
          if (folderArtworks.isNotEmpty) {
            artworksByTarget
                .putIfAbsent(targetKey, () => <ArtworkCandidate>[])
                .addAll(folderArtworks);
          }
          if (linerNotes.isNotEmpty) {
            notesByTarget
                .putIfAbsent(targetKey, () => <LinerNote>[])
                .addAll(linerNotes);
          }
        }
      }
    }

    final Map<String, ScannedFolderExtras> folderExtras =
        <String, ScannedFolderExtras>{};
    for (final String targetKey in <String>{
      ...artworksByTarget.keys,
      ...notesByTarget.keys,
    }) {
      folderExtras[targetKey] = ScannedFolderExtras(
        folderPath: targetKey,
        folderArtworks:
            artworksByTarget[targetKey] ?? const <ArtworkCandidate>[],
        linerNotes: notesByTarget[targetKey] ?? const <LinerNote>[],
      );
    }

    final List<Album> groupedAlbums = AlbumGrouper.group(
      tracks: scannedInputs,
      folderExtrasByPath: folderExtras,
      skinOverrides: skinOverrides,
    );

    // Extract & cache embedded APIC bytes ONLY for albums where APIC won.
    final List<Album> finalizedAlbums = <Album>[];
    for (final Album album in groupedAlbums) {
      final AlbumArtwork? art = album.artwork;
      if (art != null &&
          art.sourceType == ArtworkSourceType.embeddedApic &&
          !art.hasFile &&
          art.sourceTrackPath != null) {
        EmbeddedArtworkData? embeddedData =
            pendingEmbeddedArtwork[art.sourceTrackPath!];
        if (embeddedData == null) {
          // Was reused from cache without an extracted file yet: extract once.
          final File sourceFile = File(art.sourceTrackPath!);
          if (await sourceFile.exists()) {
            final FileStat stat = await sourceFile.stat();
            final RawAudioMetadata fresh = await _readAudioFileMetadata(
              sourceFile,
              fileSizeBytes: stat.size,
            );
            embeddedData = fresh.embeddedArtwork;
          }
        }

        if (embeddedData != null && embeddedData.byteSize > 0) {
          final String cachedPath = await _indexStore.cacheEmbeddedArtwork(
            cacheKey: '${album.id}::${art.sourceTrackPath}',
            bytes: embeddedData.bytes,
            mimeType: embeddedData.mimeType,
          );

          final AlbumArtwork updatedArtwork = AlbumArtwork(
            sourceType: ArtworkSourceType.embeddedApic,
            filePath: cachedPath,
            width: art.width,
            height: art.height,
            byteSize: art.byteSize,
            mimeType: art.mimeType,
            sourceTrackPath: art.sourceTrackPath,
          );

          final List<DiscGroup> updatedDiscs = album.discs
              .map(
                (DiscGroup disc) => DiscGroup(
                  discNumber: disc.discNumber,
                  tracks: disc.tracks
                      .map((AudioTrack t) => t.copyWith(artworkPath: cachedPath))
                      .toList(),
                ),
              )
              .toList();

          final String sourceKey = normalizePathSeparators(
            art.sourceTrackPath!,
          ).toLowerCase();
          final CachedAudioFileEntry? existingCache = nextCachedFiles[sourceKey];
          if (existingCache != null) {
            nextCachedFiles[sourceKey] = CachedAudioFileEntry(
              filePath: existingCache.filePath,
              fileSizeBytes: existingCache.fileSizeBytes,
              modifiedAtMs: existingCache.modifiedAtMs,
              track: existingCache.track.copyWith(artworkPath: cachedPath),
              embeddedArtworkPath: cachedPath,
              embeddedArtworkWidth: existingCache.embeddedArtworkWidth,
              embeddedArtworkHeight: existingCache.embeddedArtworkHeight,
              embeddedArtworkByteSize: existingCache.embeddedArtworkByteSize,
              embeddedArtworkMimeType: existingCache.embeddedArtworkMimeType,
              embeddedArtworkPictureType:
                  existingCache.embeddedArtworkPictureType,
            );
          }

          finalizedAlbums.add(
            album.copyWith(
              artwork: updatedArtwork,
              discs: updatedDiscs,
            ),
          );
          continue;
        }
      }
      finalizedAlbums.add(album);
    }

    _emitProgress(
      LibraryScanProgress(
        phase: LibraryScanPhase.saving,
        scannedFiles: totalAudio,
        totalFiles: totalAudio,
      ),
    );

    final LibrarySnapshot snapshot = LibrarySnapshot(
      rootFolders: cleanRoots,
      albums: finalizedAlbums,
      scannedAtMs: DateTime.now().millisecondsSinceEpoch,
      cachedFiles: nextCachedFiles,
    );

    await _indexStore.saveSnapshot(snapshot);

    _emitProgress(
      LibraryScanProgress(
        phase: LibraryScanPhase.completed,
        scannedFiles: totalAudio,
        totalFiles: totalAudio,
      ),
    );
    return snapshot;
  }

  /// Loads and parses the paired `.lrc` or `.txt` lyrics for [track], or `null`
  /// if absent or unreadable.
  Future<LrcDocument?> loadTrackLyrics(AudioTrack track) async {
    final String? lyricsPath = track.lyricsPath;
    if (lyricsPath == null || lyricsPath.trim().isEmpty) {
      return null;
    }
    try {
      final File file = File(lyricsPath);
      if (!await file.exists()) {
        return null;
      }
      final String content = await _readTextFileWithFallback(file);
      if (isSupportedLrcPath(lyricsPath)) {
        return LrcParser.parse(content);
      }
      return LrcParser.parsePlainText(content);
    } catch (_) {
      return null;
    }
  }

  /// Checks whether [track.filePath] still exists on disk without throwing
  /// (SPEC.md Rule 10).
  Future<bool> checkTrackExists(AudioTrack track) async {
    if (track.filePath.startsWith('content://')) {
      return true;
    }
    try {
      return await File(track.filePath).exists();
    } catch (_) {
      return false;
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _progressController.close();
  }

  void _emitProgress(LibraryScanProgress progress) {
    if (_disposed) {
      return;
    }
    _currentProgress = progress;
    _progressController.add(progress);
  }

  Future<void> _discoverDirectoryRecursive(
    Directory dir,
    Map<String, _DiscoveredDirectoryContents> directories,
  ) async {
    final String dirKey = normalizePathSeparators(dir.path).toLowerCase();
    final List<FileSystemEntity> entities;
    try {
      entities = await dir.list(followLinks: false).toList();
    } catch (_) {
      // Skip unreadable directories without aborting library scan.
      return;
    }

    for (final FileSystemEntity entity in entities) {
      if (entity is Directory) {
        final String folderName = extractFileName(entity.path);
        if (folderName.startsWith('.') || folderName == '__MACOSX') {
          continue;
        }
        await _discoverDirectoryRecursive(entity, directories);
      } else if (entity is File) {
        final String path = entity.path;
        if (isIgnoredFilePath(path)) {
          continue;
        }
        if (isSupportedAudioPath(path)) {
          directories
              .putIfAbsent(dirKey, _DiscoveredDirectoryContents.new)
              .audioFiles
              .add(entity);
        } else if (isSupportedImagePath(path)) {
          directories
              .putIfAbsent(dirKey, _DiscoveredDirectoryContents.new)
              .imageFiles
              .add(entity);
        } else if (isSupportedLrcPath(path)) {
          directories
              .putIfAbsent(dirKey, _DiscoveredDirectoryContents.new)
              .lrcFiles
              .add(entity);
        } else if (isSupportedChapterSheetPath(path)) {
          directories
              .putIfAbsent(dirKey, _DiscoveredDirectoryContents.new)
              .chapterFiles
              .add(entity);
        } else if (isSupportedLinerNotePath(path)) {
          directories
              .putIfAbsent(dirKey, _DiscoveredDirectoryContents.new)
              .docFiles
              .add(entity);
        }
      }
    }
  }

  Future<RawAudioMetadata> _readAudioFileMetadata(
    File file, {
    required int fileSizeBytes,
  }) async {
    if (fileSizeBytes <= 0) {
      return const RawAudioMetadata.empty();
    }

    final String ext = extractLowercaseExtension(file.path) ?? '';
    RandomAccessFile? raf;
    try {
      raf = await file.open();

      switch (ext) {
        case 'mp3':
          return await _readMp3Metadata(raf, fileSizeBytes: fileSizeBytes);
        case 'flac':
          return await _readFlacMetadata(raf, fileSizeBytes: fileSizeBytes);
        case 'm4a' || 'mp4' || 'aac' || 'alac':
          return await _readMp4Metadata(raf, fileSizeBytes: fileSizeBytes);
        case 'ogg' || 'opus':
          return await _readOggMetadata(
            raf,
            ext: ext,
            fileSizeBytes: fileSizeBytes,
          );
        case 'wav':
          return await _readWavMetadata(raf, fileSizeBytes: fileSizeBytes);
        default:
          final int headLen = fileSizeBytes < 65536 ? fileSizeBytes : 65536;
          final Uint8List head = await raf.read(headLen);
          return AudioTagParser.parse(
            extension: ext,
            headBytes: head,
            totalFileSizeBytes: fileSizeBytes,
          );
      }
    } catch (_) {
      return const RawAudioMetadata.empty();
    } finally {
      try {
        await raf?.close();
      } catch (_) {
        // Ignore close errors on read-only handles.
      }
    }
  }

  Future<RawAudioMetadata> _readMp3Metadata(
    RandomAccessFile raf, {
    required int fileSizeBytes,
  }) async {
    final Uint8List header10 = await raf.read(
      fileSizeBytes < 10 ? fileSizeBytes : 10,
    );
    final int id3Size = AudioTagParser.peekId3v2TotalBytes(header10);
    int headReadLen = id3Size + 16384;
    if (headReadLen < 65536) {
      headReadLen = 65536;
    }
    if (headReadLen > maxMetadataReadBytes) {
      headReadLen = maxMetadataReadBytes;
    }
    if (headReadLen > fileSizeBytes) {
      headReadLen = fileSizeBytes;
    }

    await raf.setPosition(0);
    final Uint8List head = await raf.read(headReadLen);

    Uint8List? tail;
    if (fileSizeBytes >= 128) {
      await raf.setPosition(fileSizeBytes - 128);
      tail = await raf.read(128);
    }

    return AudioTagParser.parseMp3(
      head,
      tailBytes: tail,
      totalFileSizeBytes: fileSizeBytes,
    );
  }

  Future<RawAudioMetadata> _readFlacMetadata(
    RandomAccessFile raf, {
    required int fileSizeBytes,
  }) async {
    if (fileSizeBytes < 8) {
      return const RawAudioMetadata.empty();
    }
    final Uint8List magic = await raf.read(4);
    if (magic.length < 4 ||
        magic[0] != 0x66 ||
        magic[1] != 0x4C ||
        magic[2] != 0x61 ||
        magic[3] != 0x43) {
      return const RawAudioMetadata.empty();
    }

    // Walk metadata block headers to find exact end of metadata section.
    int cursor = 4;
    while (cursor + 4 <= fileSizeBytes && cursor < maxMetadataReadBytes) {
      await raf.setPosition(cursor);
      final Uint8List hdr = await raf.read(4);
      if (hdr.length < 4) {
        break;
      }
      final bool isLast = (hdr[0] & 0x80) != 0;
      final int blockLen = (hdr[1] << 16) | (hdr[2] << 8) | hdr[3];
      cursor += 4 + blockLen;
      if (isLast) {
        break;
      }
    }

    final int toRead = cursor > maxMetadataReadBytes
        ? maxMetadataReadBytes
        : (cursor > fileSizeBytes ? fileSizeBytes : cursor);
    await raf.setPosition(0);
    final Uint8List metadataBytes = await raf.read(toRead);
    return AudioTagParser.parseFlac(
      metadataBytes,
      totalFileSizeBytes: fileSizeBytes,
    );
  }

  Future<RawAudioMetadata> _readMp4Metadata(
    RandomAccessFile raf, {
    required int fileSizeBytes,
  }) async {
    int offset = 0;
    while (offset + 8 <= fileSizeBytes) {
      await raf.setPosition(offset);
      final Uint8List hdr = await raf.read(8);
      if (hdr.length < 8) {
        break;
      }
      final ByteData view = ByteData.sublistView(hdr);
      int size = view.getUint32(0);
      final String type = latin1.decode(hdr.sublist(4, 8));
      int headerLen = 8;

      if (size == 1) {
        final Uint8List ext = await raf.read(8);
        if (ext.length < 8) {
          break;
        }
        size = ByteData.sublistView(ext).getUint64(0);
        headerLen = 16;
      } else if (size == 0) {
        size = fileSizeBytes - offset;
      }

      if (size < headerLen) {
        break;
      }

      if (type == 'moov') {
        final int payloadLen = size - headerLen;
        if (payloadLen > 0 && payloadLen <= maxMetadataReadBytes) {
          final Uint8List moovPayload = await raf.read(payloadLen);
          return AudioTagParser.parseMp4Moov(
            moovPayload,
            totalFileSizeBytes: fileSizeBytes,
          );
        }
        break;
      }

      offset += size;
    }
    return const RawAudioMetadata.empty();
  }

  Future<RawAudioMetadata> _readOggMetadata(
    RandomAccessFile raf, {
    required String ext,
    required int fileSizeBytes,
  }) async {
    final int headLen = fileSizeBytes < 262144 ? fileSizeBytes : 262144;
    final Uint8List head = await raf.read(headLen);

    Uint8List tail = head;
    if (fileSizeBytes > headLen) {
      final int tailLen = fileSizeBytes < 65536 ? fileSizeBytes : 65536;
      await raf.setPosition(fileSizeBytes - tailLen);
      tail = await raf.read(tailLen);
    }

    return AudioTagParser.parse(
      extension: ext,
      headBytes: head,
      tailBytes: tail,
      totalFileSizeBytes: fileSizeBytes,
    );
  }

  Future<RawAudioMetadata> _readWavMetadata(
    RandomAccessFile raf, {
    required int fileSizeBytes,
  }) async {
    final int headLen = fileSizeBytes < 65536 ? fileSizeBytes : 65536;
    final Uint8List head = await raf.read(headLen);

    Uint8List? tail;
    if (fileSizeBytes > headLen) {
      final int tailLen = fileSizeBytes < 262144 ? fileSizeBytes : 262144;
      await raf.setPosition(fileSizeBytes - tailLen);
      tail = await raf.read(tailLen);
    }

    return AudioTagParser.parseWav(
      head,
      tailBytes: tail,
      totalFileSizeBytes: fileSizeBytes,
    );
  }

  Future<ArtworkCandidate?> _inspectFolderImage(File imageFile) async {
    try {
      final FileStat stat = await imageFile.stat();
      if (stat.size <= 0) {
        return null;
      }
      final RandomAccessFile raf = await imageFile.open();
      Uint8List headerBytes;
      try {
        final int probeLen = stat.size < _imageHeaderProbeBytes
            ? stat.size
            : _imageHeaderProbeBytes;
        headerBytes = await raf.read(probeLen);
      } finally {
        await raf.close();
      }
      final ImageDimensions? dims = ImageHeaderParser.parse(headerBytes);
      return ArtworkCandidate(
        sourceType: ArtworkSourceType.folderImage,
        filePath: imageFile.path,
        fileName: extractFileName(imageFile.path),
        width: dims?.width,
        height: dims?.height,
        byteSize: stat.size,
        mimeType: dims?.mimeType,
      );
    } catch (_) {
      return null;
    }
  }

  Future<LinerNote?> _readLinerNoteFile(File docFile) async {
    try {
      final FileStat stat = await docFile.stat();
      if (stat.size <= 0 || stat.size > 2 * 1024 * 1024) {
        return null;
      }
      final String? ext = extractLowercaseExtension(docFile.path);
      final LinerNoteFormat? format = LinerNoteFormat.fromExtension(ext);
      if (format == null) {
        return null;
      }

      final String raw = await _readTextFileWithFallback(docFile);
      final String plainText = format == LinerNoteFormat.rtf
          ? RtfParser.toPlainText(raw)
          : raw.replaceAll('\r\n', '\n').trim();
      if (plainText.isEmpty) {
        return null;
      }

      return LinerNote(
        id: normalizePathSeparators(docFile.path),
        filePath: docFile.path,
        title: deriveLinerNoteTitle(docFile.path),
        format: format,
        plainText: plainText,
        modifiedAtMs: stat.modified.millisecondsSinceEpoch,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> _readTextFileWithFallback(File file) async {
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length >= 2) {
      // UTF-16LE BOM
      if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
        final int unitCount = (bytes.length - 2) ~/ 2;
        final List<int> units = List<int>.generate(
          unitCount,
          (int i) => bytes[2 + i * 2] | (bytes[3 + i * 2] << 8),
        );
        return String.fromCharCodes(units);
      }
      // UTF-16BE BOM
      if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
        final int unitCount = (bytes.length - 2) ~/ 2;
        final List<int> units = List<int>.generate(
          unitCount,
          (int i) => (bytes[2 + i * 2] << 8) | bytes[3 + i * 2],
        );
        return String.fromCharCodes(units);
      }
    }
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }
}
