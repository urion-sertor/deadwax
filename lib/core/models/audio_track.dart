import 'dart:convert';

import '../metadata/metadata_normalizer.dart';

/// Alias matching SPEC.md domain terminology while keeping S-01 compatibility.
typedef Track = AudioTrack;

/// Immutable representation of a local audio track in Deadwax.
final class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.filePath,
    required this.title,
    required this.artist,
    required this.album,
    this.albumArtist,
    this.discNumber,
    this.totalDiscs,
    this.trackNumber,
    this.totalTracks,
    this.year,
    this.genre,
    this.durationMs,
    this.formatLabel,
    this.bitrateKbps,
    this.sampleRateHz,
    this.fileSizeBytes,
    this.modifiedAtMs,
    this.artworkPath,
    this.lyricsPath,
    this.chapterStartMs,
    this.chapterEndMs,
    this.cueSheetPath,
    this.isAvailable = true,
  });

  /// Creates an [AudioTrack] directly from a local file path for quick playback.
  factory AudioTrack.fromFilePath(
    String filePath, {
    String? title,
    String? artist,
    String? albumArtist,
    String? album,
    int? discNumber,
    int? totalDiscs,
    int? trackNumber,
    int? totalTracks,
    int? year,
    String? genre,
    int? durationMs,
    int? bitrateKbps,
    int? sampleRateHz,
    int? fileSizeBytes,
    int? modifiedAtMs,
    String? artworkPath,
    String? lyricsPath,
    int? chapterStartMs,
    int? chapterEndMs,
    String? cueSheetPath,
    bool isAvailable = true,
  }) {
    final String normalizedPath = filePath.trim();
    final ParsedFileNameHints hints = parseFileNameHints(normalizedPath);
    final String resolvedTitle =
        normalizeOptionalText(title) ?? hints.title;
    final String resolvedArtist = normalizeOptionalText(artist) ?? '';
    final String? resolvedAlbumArtist = normalizeOptionalText(albumArtist);
    final String resolvedAlbum =
        normalizeOptionalText(album) ??
        (deriveAlbumNameFromFilePath(normalizedPath) ?? '');
    final String? ext = extractLowercaseExtension(normalizedPath);

    return AudioTrack(
      id: normalizedPath,
      filePath: normalizedPath,
      title: resolvedTitle,
      artist: resolvedArtist,
      album: resolvedAlbum,
      albumArtist: resolvedAlbumArtist,
      discNumber: discNumber ?? hints.discNumber,
      totalDiscs: totalDiscs,
      trackNumber: trackNumber ?? hints.trackNumber,
      totalTracks: totalTracks,
      year: year,
      genre: normalizeGenre(genre),
      durationMs: durationMs,
      formatLabel: ext?.toUpperCase(),
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
      fileSizeBytes: fileSizeBytes,
      modifiedAtMs: modifiedAtMs,
      artworkPath: normalizeOptionalText(artworkPath),
      lyricsPath: normalizeOptionalText(lyricsPath),
      chapterStartMs: chapterStartMs,
      chapterEndMs: chapterEndMs,
      cueSheetPath: normalizeOptionalText(cueSheetPath),
      isAvailable: isAvailable,
    );
  }

  /// Deserializes an [AudioTrack] from the local JSON library index cache.
  factory AudioTrack.fromJson(Map<String, Object?> json) {
    final String filePath = (json['filePath'] as String?) ?? '';
    return AudioTrack(
      id: (json['id'] as String?) ?? filePath,
      filePath: filePath,
      title: (json['title'] as String?) ?? deriveTitleFromFilePath(filePath),
      artist: (json['artist'] as String?) ?? '',
      album: (json['album'] as String?) ?? '',
      albumArtist: json['albumArtist'] as String?,
      discNumber: (json['discNumber'] as num?)?.toInt(),
      totalDiscs: (json['totalDiscs'] as num?)?.toInt(),
      trackNumber: (json['trackNumber'] as num?)?.toInt(),
      totalTracks: (json['totalTracks'] as num?)?.toInt(),
      year: (json['year'] as num?)?.toInt(),
      genre: json['genre'] as String?,
      durationMs: (json['durationMs'] as num?)?.toInt(),
      formatLabel: json['formatLabel'] as String?,
      bitrateKbps: (json['bitrateKbps'] as num?)?.toInt(),
      sampleRateHz: (json['sampleRateHz'] as num?)?.toInt(),
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
      modifiedAtMs: (json['modifiedAtMs'] as num?)?.toInt(),
      artworkPath: json['artworkPath'] as String?,
      lyricsPath: json['lyricsPath'] as String?,
      chapterStartMs: (json['chapterStartMs'] as num?)?.toInt(),
      chapterEndMs: (json['chapterEndMs'] as num?)?.toInt(),
      cueSheetPath: json['cueSheetPath'] as String?,
      isAvailable: (json['isAvailable'] as bool?) ?? true,
    );
  }

  final String id;
  final String filePath;
  final String title;
  final String artist;
  final String album;
  final String? albumArtist;
  final int? discNumber;
  final int? totalDiscs;
  final int? trackNumber;
  final int? totalTracks;
  final int? year;
  final String? genre;
  final int? durationMs;
  final String? formatLabel;
  final int? bitrateKbps;
  final int? sampleRateHz;
  final int? fileSizeBytes;
  final int? modifiedAtMs;
  final String? artworkPath;
  final String? lyricsPath;

  /// Inclusive chapter start offset in milliseconds inside [filePath] when this
  /// track is a virtual chapter parsed from a `.cue` / chapters sheet.
  final int? chapterStartMs;

  /// Exclusive chapter end offset in milliseconds inside [filePath] (or `null`
  /// for the final chapter when total source duration is not yet known).
  final int? chapterEndMs;

  /// Local path of the `.cue` or chapter sheet file that generated this track.
  final String? cueSheetPath;

  final bool isAvailable;

  /// `true` when this track represents a virtual chapter slice inside a larger
  /// continuous audio file (SPEC.md Rule 11).
  bool get isVirtualChapter => chapterStartMs != null;

  /// Non-negative start offset inside [filePath] (`0` for standalone files).
  int get effectiveChapterStartMs =>
      (chapterStartMs != null && chapterStartMs! > 0) ? chapterStartMs! : 0;

  /// Effective playback duration in milliseconds for this track or chapter.
  int? get effectiveChapterDurationMs {
    if (chapterStartMs != null &&
        chapterEndMs != null &&
        chapterEndMs! > chapterStartMs!) {
      return chapterEndMs! - chapterStartMs!;
    }
    return durationMs;
  }

  /// Effective artist name for album-level grouping (`albumArtist` -> `artist`).
  String get effectiveAlbumArtist =>
      normalizeOptionalText(albumArtist) ?? normalizeOptionalText(artist) ?? '';

  /// Lowercase filename helper used for deterministic sorting.
  String get fileName => extractFileName(filePath);

  AudioTrack copyWith({
    String? id,
    String? filePath,
    String? title,
    String? artist,
    String? album,
    String? albumArtist,
    bool clearAlbumArtist = false,
    int? discNumber,
    bool clearDiscNumber = false,
    int? totalDiscs,
    bool clearTotalDiscs = false,
    int? trackNumber,
    bool clearTrackNumber = false,
    int? totalTracks,
    bool clearTotalTracks = false,
    int? year,
    bool clearYear = false,
    String? genre,
    bool clearGenre = false,
    int? durationMs,
    String? formatLabel,
    int? bitrateKbps,
    int? sampleRateHz,
    int? fileSizeBytes,
    int? modifiedAtMs,
    String? artworkPath,
    bool clearArtworkPath = false,
    String? lyricsPath,
    bool clearLyricsPath = false,
    int? chapterStartMs,
    bool clearChapterStartMs = false,
    int? chapterEndMs,
    bool clearChapterEndMs = false,
    String? cueSheetPath,
    bool clearCueSheetPath = false,
    bool? isAvailable,
  }) {
    return AudioTrack(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumArtist: clearAlbumArtist ? null : (albumArtist ?? this.albumArtist),
      discNumber: clearDiscNumber ? null : (discNumber ?? this.discNumber),
      totalDiscs: clearTotalDiscs ? null : (totalDiscs ?? this.totalDiscs),
      trackNumber: clearTrackNumber ? null : (trackNumber ?? this.trackNumber),
      totalTracks: clearTotalTracks ? null : (totalTracks ?? this.totalTracks),
      year: clearYear ? null : (year ?? this.year),
      genre: clearGenre ? null : (genre ?? this.genre),
      durationMs: durationMs ?? this.durationMs,
      formatLabel: formatLabel ?? this.formatLabel,
      bitrateKbps: bitrateKbps ?? this.bitrateKbps,
      sampleRateHz: sampleRateHz ?? this.sampleRateHz,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      modifiedAtMs: modifiedAtMs ?? this.modifiedAtMs,
      artworkPath: clearArtworkPath ? null : (artworkPath ?? this.artworkPath),
      lyricsPath: clearLyricsPath ? null : (lyricsPath ?? this.lyricsPath),
      chapterStartMs: clearChapterStartMs
          ? null
          : (chapterStartMs ?? this.chapterStartMs),
      chapterEndMs: clearChapterEndMs
          ? null
          : (chapterEndMs ?? this.chapterEndMs),
      cueSheetPath: clearCueSheetPath
          ? null
          : (cueSheetPath ?? this.cueSheetPath),
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }

  /// Returns a copy enriched with embedded audio tags (e.g. from libmpv or binary parser).
  ///
  /// Empty or whitespace-only tags are normalized to `null` and never overwrite
  /// existing values with blank strings, `0`, `1970`, or `"Unknown Genre"`.
  AudioTrack applyRawMetadata(Map<String, String> rawTags) {
    if (rawTags.isEmpty) {
      return this;
    }

    final Map<String, String> normalized = <String, String>{};
    for (final MapEntry<String, String> entry in rawTags.entries) {
      final String key = entry.key.trim().toLowerCase();
      final String? value = normalizeOptionalText(entry.value);
      if (key.isNotEmpty && value != null) {
        normalized[key] = value;
      }
    }

    final String? tagTitle = normalized['title'] ?? normalized['tit2'];
    final String? tagAlbumArtist =
        normalized['album_artist'] ??
        normalized['albumartist'] ??
        normalized['tpe2'];
    final String? tagArtist =
        normalized['artist'] ??
        normalized['tpe1'] ??
        tagAlbumArtist ??
        normalized['performer'];
    final String? tagAlbum = normalized['album'] ?? normalized['talb'];

    final ParsedFraction trackFrac = parseFractionTag(
      normalized['track'] ?? normalized['tracknumber'] ?? normalized['trck'],
    );
    final ParsedFraction discFrac = parseFractionTag(
      normalized['disc'] ?? normalized['discnumber'] ?? normalized['tpos'],
    );
    final int? explicitTrackTotal = parseFractionTag(
      normalized['tracktotal'] ?? normalized['totaltracks'],
    ).index;
    final int? explicitDiscTotal = parseFractionTag(
      normalized['disctotal'] ?? normalized['totaldiscs'],
    ).index;

    final int? tagYear = normalizeYear(
      normalized['date'] ??
          normalized['year'] ??
          normalized['tdrc'] ??
          normalized['tyer'],
    );
    final String? tagGenre = normalizeGenre(
      normalized['genre'] ?? normalized['tcon'],
    );

    return copyWith(
      title: tagTitle ?? title,
      artist: tagArtist ?? artist,
      album: tagAlbum ?? album,
      albumArtist: tagAlbumArtist ?? albumArtist,
      discNumber: discFrac.index ?? discNumber,
      totalDiscs: explicitDiscTotal ?? discFrac.total ?? totalDiscs,
      trackNumber: trackFrac.index ?? trackNumber,
      totalTracks: explicitTrackTotal ?? trackFrac.total ?? totalTracks,
      year: tagYear ?? year,
      genre: tagGenre ?? genre,
    );
  }

  /// Parses a JSON object returned by libmpv's `metadata` property into string tags.
  static Map<String, String> parseMetadataJson(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const <String, String>{};
    }
    try {
      final Object? decoded = jsonDecode(trimmed);
      if (decoded is! Map<Object?, Object?>) {
        return const <String, String>{};
      }
      final Map<String, String> tags = <String, String>{};
      for (final MapEntry<Object?, Object?> entry in decoded.entries) {
        final String key = entry.key.toString().trim();
        final Object? rawValue = entry.value;
        if (key.isEmpty || rawValue == null) {
          continue;
        }
        final String? value = normalizeOptionalText(rawValue.toString());
        if (value != null) {
          tags[key] = value;
        }
      }
      return tags;
    } on FormatException {
      return const <String, String>{};
    }
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'filePath': filePath,
      'title': title,
      'artist': artist,
      'album': album,
      if (albumArtist != null) 'albumArtist': albumArtist,
      if (discNumber != null) 'discNumber': discNumber,
      if (totalDiscs != null) 'totalDiscs': totalDiscs,
      if (trackNumber != null) 'trackNumber': trackNumber,
      if (totalTracks != null) 'totalTracks': totalTracks,
      if (year != null) 'year': year,
      if (genre != null) 'genre': genre,
      if (durationMs != null) 'durationMs': durationMs,
      if (formatLabel != null) 'formatLabel': formatLabel,
      if (bitrateKbps != null) 'bitrateKbps': bitrateKbps,
      if (sampleRateHz != null) 'sampleRateHz': sampleRateHz,
      if (fileSizeBytes != null) 'fileSizeBytes': fileSizeBytes,
      if (modifiedAtMs != null) 'modifiedAtMs': modifiedAtMs,
      if (artworkPath != null) 'artworkPath': artworkPath,
      if (lyricsPath != null) 'lyricsPath': lyricsPath,
      if (chapterStartMs != null) 'chapterStartMs': chapterStartMs,
      if (chapterEndMs != null) 'chapterEndMs': chapterEndMs,
      if (cueSheetPath != null) 'cueSheetPath': cueSheetPath,
      'isAvailable': isAvailable,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AudioTrack &&
        other.id == id &&
        other.filePath == filePath &&
        other.title == title &&
        other.artist == artist &&
        other.album == album &&
        other.albumArtist == albumArtist &&
        other.discNumber == discNumber &&
        other.totalDiscs == totalDiscs &&
        other.trackNumber == trackNumber &&
        other.totalTracks == totalTracks &&
        other.year == year &&
        other.genre == genre &&
        other.durationMs == durationMs &&
        other.formatLabel == formatLabel &&
        other.bitrateKbps == bitrateKbps &&
        other.sampleRateHz == sampleRateHz &&
        other.fileSizeBytes == fileSizeBytes &&
        other.modifiedAtMs == modifiedAtMs &&
        other.artworkPath == artworkPath &&
        other.lyricsPath == lyricsPath &&
        other.chapterStartMs == chapterStartMs &&
        other.chapterEndMs == chapterEndMs &&
        other.cueSheetPath == cueSheetPath &&
        other.isAvailable == isAvailable;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    id,
    filePath,
    title,
    artist,
    album,
    albumArtist,
    discNumber,
    totalDiscs,
    trackNumber,
    totalTracks,
    year,
    genre,
    durationMs,
    formatLabel,
    bitrateKbps,
    sampleRateHz,
    fileSizeBytes,
    modifiedAtMs,
    artworkPath,
    lyricsPath,
    chapterStartMs,
    chapterEndMs,
    cueSheetPath,
    isAvailable,
  ]);
}
