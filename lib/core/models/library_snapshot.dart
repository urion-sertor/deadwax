import 'album.dart';
import 'audio_track.dart';

/// Cached fingerprint and parsed metadata for a single local audio file,
/// enabling fast incremental re-scans when size and mtime have not changed.
final class CachedAudioFileEntry {
  const CachedAudioFileEntry({
    required this.filePath,
    required this.fileSizeBytes,
    required this.modifiedAtMs,
    required this.track,
    this.embeddedArtworkPath,
    this.embeddedArtworkWidth,
    this.embeddedArtworkHeight,
    this.embeddedArtworkByteSize,
    this.embeddedArtworkMimeType,
    this.embeddedArtworkPictureType,
  });

  factory CachedAudioFileEntry.fromJson(Map<String, Object?> json) {
    final Object? rawTrack = json['track'];
    final AudioTrack track = rawTrack is Map<Object?, Object?>
        ? AudioTrack.fromJson(
            rawTrack.map(
              (Object? k, Object? v) => MapEntry<String, Object?>(
                k.toString(),
                v,
              ),
            ),
          )
        : AudioTrack.fromFilePath((json['filePath'] as String?) ?? '');
    return CachedAudioFileEntry(
      filePath: (json['filePath'] as String?) ?? track.filePath,
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      modifiedAtMs: (json['modifiedAtMs'] as num?)?.toInt() ?? 0,
      track: track,
      embeddedArtworkPath: json['embeddedArtworkPath'] as String?,
      embeddedArtworkWidth: (json['embeddedArtworkWidth'] as num?)?.toInt(),
      embeddedArtworkHeight: (json['embeddedArtworkHeight'] as num?)?.toInt(),
      embeddedArtworkByteSize:
          (json['embeddedArtworkByteSize'] as num?)?.toInt(),
      embeddedArtworkMimeType: json['embeddedArtworkMimeType'] as String?,
      embeddedArtworkPictureType:
          (json['embeddedArtworkPictureType'] as num?)?.toInt(),
    );
  }

  final String filePath;
  final int fileSizeBytes;
  final int modifiedAtMs;
  final AudioTrack track;
  final String? embeddedArtworkPath;
  final int? embeddedArtworkWidth;
  final int? embeddedArtworkHeight;
  final int? embeddedArtworkByteSize;
  final String? embeddedArtworkMimeType;
  final int? embeddedArtworkPictureType;

  bool matchesStat({
    required int sizeBytes,
    required int modifiedMs,
  }) {
    return fileSizeBytes == sizeBytes && modifiedAtMs == modifiedMs;
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'filePath': filePath,
      'fileSizeBytes': fileSizeBytes,
      'modifiedAtMs': modifiedAtMs,
      'track': track.toJson(),
      if (embeddedArtworkPath != null)
        'embeddedArtworkPath': embeddedArtworkPath,
      if (embeddedArtworkWidth != null)
        'embeddedArtworkWidth': embeddedArtworkWidth,
      if (embeddedArtworkHeight != null)
        'embeddedArtworkHeight': embeddedArtworkHeight,
      if (embeddedArtworkByteSize != null)
        'embeddedArtworkByteSize': embeddedArtworkByteSize,
      if (embeddedArtworkMimeType != null)
        'embeddedArtworkMimeType': embeddedArtworkMimeType,
      if (embeddedArtworkPictureType != null)
        'embeddedArtworkPictureType': embeddedArtworkPictureType,
    };
  }
}

/// Persisted snapshot of the entire indexed Deadwax music library.
final class LibrarySnapshot {
  LibrarySnapshot({
    required List<String> rootFolders,
    required List<Album> albums,
    required this.scannedAtMs,
    Map<String, CachedAudioFileEntry> cachedFiles =
        const <String, CachedAudioFileEntry>{},
    this.schemaVersion = currentSchemaVersion,
  }) : rootFolders = List<String>.unmodifiable(rootFolders),
       albums = List<Album>.unmodifiable(albums),
       cachedFiles = Map<String, CachedAudioFileEntry>.unmodifiable(
         cachedFiles,
       );

  factory LibrarySnapshot.empty() {
    return LibrarySnapshot(
      rootFolders: const <String>[],
      albums: const <Album>[],
      scannedAtMs: 0,
    );
  }

  factory LibrarySnapshot.fromJson(Map<String, Object?> json) {
    final int version =
        (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion;
    if (version != currentSchemaVersion) {
      return LibrarySnapshot.empty();
    }

    final List<String> roots =
        ((json['rootFolders'] as List<Object?>?) ?? const <Object?>[])
            .whereType<String>()
            .toList();

    final List<Album> albums =
        ((json['albums'] as List<Object?>?) ?? const <Object?>[])
            .whereType<Map<Object?, Object?>>()
            .map(
              (Map<Object?, Object?> item) => Album.fromJson(
                item.map(
                  (Object? k, Object? v) => MapEntry<String, Object?>(
                    k.toString(),
                    v,
                  ),
                ),
              ),
            )
            .toList();

    final Map<String, CachedAudioFileEntry> cached =
        <String, CachedAudioFileEntry>{};
    final Object? rawCached = json['cachedFiles'];
    if (rawCached is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawCached.entries) {
        final Object? val = entry.value;
        if (val is Map<Object?, Object?>) {
          cached[entry.key.toString()] = CachedAudioFileEntry.fromJson(
            val.map(
              (Object? k, Object? v) => MapEntry<String, Object?>(
                k.toString(),
                v,
              ),
            ),
          );
        }
      }
    }

    return LibrarySnapshot(
      schemaVersion: version,
      rootFolders: roots,
      albums: albums,
      scannedAtMs: (json['scannedAtMs'] as num?)?.toInt() ?? 0,
      cachedFiles: cached,
    );
  }

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final List<String> rootFolders;
  final List<Album> albums;
  final int scannedAtMs;
  final Map<String, CachedAudioFileEntry> cachedFiles;

  int get albumCount => albums.length;

  int get totalTrackCount => albums.fold<int>(
    0,
    (int sum, Album album) => sum + album.trackCount,
  );

  List<AudioTrack> get allTracks => List<AudioTrack>.unmodifiable(
    albums.expand((Album album) => album.tracks),
  );

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'schemaVersion': schemaVersion,
      'rootFolders': rootFolders,
      'albums': albums.map((Album a) => a.toJson()).toList(),
      'scannedAtMs': scannedAtMs,
      'cachedFiles': cachedFiles.map(
        (String k, CachedAudioFileEntry v) =>
            MapEntry<String, Object?>(k, v.toJson()),
      ),
    };
  }
}
