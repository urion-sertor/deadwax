import 'dart:convert';

/// Supported audio file extensions for Deadwax V1 playback.
const Set<String> supportedAudioExtensions = <String>{
  'mp3',
  'flac',
  'wav',
  'm4a',
  'aac',
  'ogg',
  'opus',
  'alac',
};

/// Returns the lowercase extension without a leading dot, or `null` if absent.
String? extractLowercaseExtension(String filePath) {
  final String fileName = extractFileName(filePath);
  final int dotIndex = fileName.lastIndexOf('.');
  if (dotIndex <= 0 || dotIndex == fileName.length - 1) {
    return null;
  }
  return fileName.substring(dotIndex + 1).toLowerCase();
}

/// Returns `true` when [filePath] has a supported V1 audio file extension.
bool isSupportedAudioPath(String filePath) {
  final String? ext = extractLowercaseExtension(filePath);
  return ext != null && supportedAudioExtensions.contains(ext);
}

/// Extracts the final path segment for both Windows (`\`) and POSIX (`/`) paths.
String extractFileName(String filePath) {
  final String trimmed = filePath.trim();
  if (trimmed.isEmpty) {
    return '';
  }
  final int slashIndex = trimmed.lastIndexOf('/');
  final int backslashIndex = trimmed.lastIndexOf(r'\');
  final int splitIndex = slashIndex > backslashIndex
      ? slashIndex
      : backslashIndex;
  if (splitIndex < 0) {
    return trimmed;
  }
  return trimmed.substring(splitIndex + 1);
}

/// Derives a readable track title from a raw audio filename when tags are absent.
String deriveTitleFromFilePath(String filePath) {
  final String fileName = extractFileName(filePath);
  if (fileName.isEmpty) {
    return 'Untitled Track';
  }

  final int dotIndex = fileName.lastIndexOf('.');
  String stem = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;

  // Strip common dirty download/ripper prefixes such as `tagmp3_`.
  stem = stem.replaceFirst(RegExp(r'^tagmp3[_\-\s]*', caseSensitive: false), '');

  // Strip leading disc-track or track numbering (`1-01 `, `01-`, `01. `, `01 `).
  stem = stem.replaceFirst(RegExp(r'^\d{1,2}[-.]\d{1,3}[\s._-]+'), '');
  stem = stem.replaceFirst(RegExp(r'^\d{1,3}[\s._-]+'), '');

  // Normalize underscores/hyphens used as word separators in slugified names.
  final bool hasSpaces = stem.contains(' ');
  if (!hasSpaces && (stem.contains('-') || stem.contains('_'))) {
    stem = stem.replaceAll(RegExp(r'[-_]+'), ' ');
  } else {
    stem = stem.replaceAll('_', "'");
  }

  stem = stem.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (stem.isEmpty) {
    return fileName;
  }

  // Title-case only if the entire derived stem is lowercase.
  final bool isAllLower = stem == stem.toLowerCase();
  if (!isAllLower) {
    return stem;
  }

  return stem
      .split(' ')
      .map((String word) {
        if (word.isEmpty) {
          return word;
        }
        return word[0].toUpperCase() + word.substring(1);
      })
      .join(' ');
}

/// Immutable representation of a local audio track in Deadwax.
final class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.filePath,
    required this.title,
    required this.artist,
    required this.album,
    this.durationMs,
    this.formatLabel,
  });

  /// Creates an [AudioTrack] directly from a local file path for quick playback.
  factory AudioTrack.fromFilePath(
    String filePath, {
    String? title,
    String? artist,
    String? album,
    int? durationMs,
  }) {
    final String normalizedPath = filePath.trim();
    final String resolvedTitle =
        (title != null && title.trim().isNotEmpty)
            ? title.trim()
            : deriveTitleFromFilePath(normalizedPath);
    final String resolvedArtist =
        (artist != null && artist.trim().isNotEmpty) ? artist.trim() : '';
    final String resolvedAlbum =
        (album != null && album.trim().isNotEmpty)
            ? album.trim()
            : (_deriveParentFolderName(normalizedPath) ?? '');
    final String? ext = extractLowercaseExtension(normalizedPath);

    return AudioTrack(
      id: normalizedPath,
      filePath: normalizedPath,
      title: resolvedTitle,
      artist: resolvedArtist,
      album: resolvedAlbum,
      durationMs: durationMs,
      formatLabel: ext?.toUpperCase(),
    );
  }

  final String id;
  final String filePath;
  final String title;
  final String artist;
  final String album;
  final int? durationMs;
  final String? formatLabel;

  AudioTrack copyWith({
    String? id,
    String? filePath,
    String? title,
    String? artist,
    String? album,
    int? durationMs,
    String? formatLabel,
  }) {
    return AudioTrack(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      durationMs: durationMs ?? this.durationMs,
      formatLabel: formatLabel ?? this.formatLabel,
    );
  }

  /// Returns a copy enriched with embedded audio tags (e.g. from libmpv).
  ///
  /// Empty or whitespace-only tags are normalized to `null` and never overwrite
  /// existing values with blank strings or placeholders.
  AudioTrack applyRawMetadata(Map<String, String> rawTags) {
    if (rawTags.isEmpty) {
      return this;
    }

    final Map<String, String> normalized = <String, String>{};
    for (final MapEntry<String, String> entry in rawTags.entries) {
      final String key = entry.key.trim().toLowerCase();
      final String value = entry.value.trim();
      if (key.isNotEmpty && value.isNotEmpty) {
        normalized[key] = value;
      }
    }

    final String? tagTitle = normalized['title'];
    final String? tagArtist = normalized['artist'] ??
        normalized['album_artist'] ??
        normalized['albumartist'] ??
        normalized['performer'];
    final String? tagAlbum = normalized['album'];

    return copyWith(
      title: tagTitle ?? title,
      artist: tagArtist ?? artist,
      album: tagAlbum ?? album,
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
        final String value = rawValue.toString().trim();
        if (value.isNotEmpty) {
          tags[key] = value;
        }
      }
      return tags;
    } on FormatException {
      return const <String, String>{};
    }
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
        other.durationMs == durationMs &&
        other.formatLabel == formatLabel;
  }

  @override
  int get hashCode => Object.hash(
        id,
        filePath,
        title,
        artist,
        album,
        durationMs,
        formatLabel,
      );

  static String? _deriveParentFolderName(String filePath) {
    final String normalized = filePath.replaceAll(r'\', '/');
    final List<String> segments = normalized
        .split('/')
        .where((String segment) => segment.isNotEmpty)
        .toList();
    if (segments.length < 2) {
      return null;
    }
    final String parent = segments[segments.length - 2].trim();
    if (parent.isEmpty || parent.endsWith(':')) {
      return null;
    }
    return parent;
  }
}
