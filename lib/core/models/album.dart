import '../artwork/artwork_resolver.dart';
import '../metadata/metadata_normalizer.dart';
import 'album_skin_id.dart';
import 'audio_track.dart';
import 'liner_note.dart';

/// Immutable ordered group of tracks belonging to a single disc of an [Album].
final class DiscGroup {
  DiscGroup({
    required this.discNumber,
    required List<AudioTrack> tracks,
  }) : tracks = List<AudioTrack>.unmodifiable(tracks);

  factory DiscGroup.fromJson(Map<String, Object?> json) {
    final List<Object?> rawTracks =
        (json['tracks'] as List<Object?>?) ?? const <Object?>[];
    return DiscGroup(
      discNumber: (json['discNumber'] as num?)?.toInt() ?? 1,
      tracks: rawTracks
          .whereType<Map<Object?, Object?>>()
          .map(
            (Map<Object?, Object?> item) => AudioTrack.fromJson(
              item.map(
                (Object? k, Object? v) => MapEntry<String, Object?>(
                  k.toString(),
                  v,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  final int discNumber;
  final List<AudioTrack> tracks;

  int get trackCount => tracks.length;

  int get totalDurationMs => tracks.fold<int>(
    0,
    (int sum, AudioTrack track) => sum + (track.durationMs ?? 0),
  );

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'discNumber': discNumber,
      'tracks': tracks.map((AudioTrack t) => t.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! DiscGroup || other.discNumber != discNumber) {
      return false;
    }
    if (other.tracks.length != tracks.length) {
      return false;
    }
    for (int i = 0; i < tracks.length; i++) {
      if (other.tracks[i] != tracks[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(discNumber, Object.hashAll(tracks));
}

/// Immutable representation of a grouped local album in Deadwax.
final class Album {
  Album({
    required this.id,
    required this.title,
    required this.artist,
    required this.folderPath,
    required List<DiscGroup> discs,
    required this.totalDiscs,
    required this.resolvedSkinId,
    this.catalogNumber,
    this.year,
    this.genre,
    this.artwork,
    List<LinerNote> linerNotes = const <LinerNote>[],
    this.isSkinOverridden = false,
  }) : discs = List<DiscGroup>.unmodifiable(discs),
       linerNotes = List<LinerNote>.unmodifiable(linerNotes);

  factory Album.fromJson(Map<String, Object?> json) {
    final List<Object?> rawDiscs =
        (json['discs'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> rawNotes =
        (json['linerNotes'] as List<Object?>?) ?? const <Object?>[];
    final Object? rawArtwork = json['artwork'];

    return Album(
      id: (json['id'] as String?) ?? '',
      catalogNumber: json['catalogNumber'] as String?,
      title: (json['title'] as String?) ?? 'Untitled Album',
      artist: (json['artist'] as String?) ?? '',
      year: (json['year'] as num?)?.toInt(),
      genre: json['genre'] as String?,
      folderPath: (json['folderPath'] as String?) ?? '',
      discs: rawDiscs
          .whereType<Map<Object?, Object?>>()
          .map(
            (Map<Object?, Object?> item) => DiscGroup.fromJson(
              item.map(
                (Object? k, Object? v) => MapEntry<String, Object?>(
                  k.toString(),
                  v,
                ),
              ),
            ),
          )
          .toList(),
      totalDiscs: (json['totalDiscs'] as num?)?.toInt() ?? 1,
      artwork: rawArtwork is Map<Object?, Object?>
          ? AlbumArtwork.fromJson(
              rawArtwork.map(
                (Object? k, Object? v) => MapEntry<String, Object?>(
                  k.toString(),
                  v,
                ),
              ),
            )
          : null,
      linerNotes: rawNotes
          .whereType<Map<Object?, Object?>>()
          .map(
            (Map<Object?, Object?> item) => LinerNote.fromJson(
              item.map(
                (Object? k, Object? v) => MapEntry<String, Object?>(
                  k.toString(),
                  v,
                ),
              ),
            ),
          )
          .toList(),
      resolvedSkinId:
          AlbumSkinId.fromId(json['resolvedSkinId'] as String?) ??
          AlbumSkinId.deadwaxCore,
      isSkinOverridden: (json['isSkinOverridden'] as bool?) ?? false,
    );
  }

  final String id;
  final String? catalogNumber;
  final String title;
  final String artist;
  final int? year;
  final String? genre;
  final String folderPath;
  final List<DiscGroup> discs;
  final int totalDiscs;
  final AlbumArtwork? artwork;
  final List<LinerNote> linerNotes;
  final AlbumSkinId resolvedSkinId;
  final bool isSkinOverridden;

  /// All tracks flattened deterministically in `(discNumber, trackNumber, filename)` order.
  List<AudioTrack> get tracks => List<AudioTrack>.unmodifiable(
    discs.expand((DiscGroup group) => group.tracks),
  );

  int get trackCount => discs.fold<int>(
    0,
    (int sum, DiscGroup group) => sum + group.trackCount,
  );

  bool get isMultiDisc => totalDiscs > 1 || discs.length > 1;

  int get totalDurationMs => discs.fold<int>(
    0,
    (int sum, DiscGroup group) => sum + group.totalDurationMs,
  );

  /// `true` when this album consists of virtual `.cue` / chapter tracks backed
  /// by a single continuous audio file on disk.
  bool get isSingleFileCueAlbum {
    final List<AudioTrack> flat = tracks;
    if (flat.isEmpty || !flat.every((AudioTrack t) => t.isVirtualChapter)) {
      return false;
    }
    final String firstPath = normalizePathSeparators(
      flat.first.filePath,
    ).toLowerCase();
    return flat.every(
      (AudioTrack t) =>
          normalizePathSeparators(t.filePath).toLowerCase() == firstPath,
    );
  }

  /// `true` when at least one track in this album comes from a `.cue` / chapter sheet.
  bool get hasVirtualChapters => tracks.any((AudioTrack t) => t.isVirtualChapter);

  bool get hasArtwork => artwork != null && artwork!.hasFile;

  bool get hasLinerNotes => linerNotes.isNotEmpty;

  Album copyWith({
    String? id,
    String? catalogNumber,
    String? title,
    String? artist,
    int? year,
    String? genre,
    String? folderPath,
    List<DiscGroup>? discs,
    int? totalDiscs,
    AlbumArtwork? artwork,
    bool clearArtwork = false,
    List<LinerNote>? linerNotes,
    AlbumSkinId? resolvedSkinId,
    bool? isSkinOverridden,
  }) {
    return Album(
      id: id ?? this.id,
      catalogNumber: catalogNumber ?? this.catalogNumber,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      year: year ?? this.year,
      genre: genre ?? this.genre,
      folderPath: folderPath ?? this.folderPath,
      discs: discs ?? this.discs,
      totalDiscs: totalDiscs ?? this.totalDiscs,
      artwork: clearArtwork ? null : (artwork ?? this.artwork),
      linerNotes: linerNotes ?? this.linerNotes,
      resolvedSkinId: resolvedSkinId ?? this.resolvedSkinId,
      isSkinOverridden: isSkinOverridden ?? this.isSkinOverridden,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      if (catalogNumber != null) 'catalogNumber': catalogNumber,
      'title': title,
      'artist': artist,
      if (year != null) 'year': year,
      if (genre != null) 'genre': genre,
      'folderPath': folderPath,
      'discs': discs.map((DiscGroup d) => d.toJson()).toList(),
      'totalDiscs': totalDiscs,
      if (artwork != null) 'artwork': artwork!.toJson(),
      'linerNotes': linerNotes.map((LinerNote n) => n.toJson()).toList(),
      'resolvedSkinId': resolvedSkinId.id,
      'isSkinOverridden': isSkinOverridden,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! Album) {
      return false;
    }
    if (other.id != id ||
        other.catalogNumber != catalogNumber ||
        other.title != title ||
        other.artist != artist ||
        other.year != year ||
        other.genre != genre ||
        other.folderPath != folderPath ||
        other.totalDiscs != totalDiscs ||
        other.artwork != artwork ||
        other.resolvedSkinId != resolvedSkinId ||
        other.isSkinOverridden != isSkinOverridden ||
        other.discs.length != discs.length ||
        other.linerNotes.length != linerNotes.length) {
      return false;
    }
    for (int i = 0; i < discs.length; i++) {
      if (other.discs[i] != discs[i]) {
        return false;
      }
    }
    for (int i = 0; i < linerNotes.length; i++) {
      if (other.linerNotes[i] != linerNotes[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    catalogNumber,
    title,
    artist,
    year,
    genre,
    folderPath,
    Object.hashAll(discs),
    totalDiscs,
    artwork,
    Object.hashAll(linerNotes),
    resolvedSkinId,
    isSkinOverridden,
  );
}
