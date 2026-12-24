/// Supported local audio file extensions for Deadwax V1.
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

/// Supported local image extensions for album folder artwork.
const Set<String> supportedImageExtensions = <String>{
  'png',
  'jpg',
  'jpeg',
  'webp',
  'bmp',
  'gif',
};

/// Supported local liner note document extensions inside album folders.
const Set<String> supportedLinerNoteExtensions = <String>{
  'rtf',
  'txt',
  'md',
};

/// Archive and junk file extensions explicitly ignored during library scans.
const Set<String> ignoredArchiveExtensions = <String>{
  'zip',
  'rar',
  '7z',
  'tar',
  'gz',
  'bz2',
  'xz',
};

/// OS junk filenames explicitly ignored during library scans.
const Set<String> ignoredSystemFileNames = <String>{
  '.ds_store',
  'thumbs.db',
  'desktop.ini',
  '.localized',
};

/// Generic multi-disc subfolder names (e.g. `Disc 1`, `CD 2`, `Disk 01`).
final RegExp _discFolderPattern = RegExp(
  r'^(?:disc|disk|cd)[\s._-]*0*(\d{1,2})$',
  caseSensitive: false,
);

final RegExp _tagMp3PrefixPattern = RegExp(
  r'^tagmp3[_\-\s]*',
  caseSensitive: false,
);

final RegExp _discTrackPrefixPattern = RegExp(
  r'^(\d{1,2})[-.](\d{1,3})[\s._-]+(.*)$',
);

final RegExp _dTrackPrefixPattern = RegExp(
  r'^d(\d{1,2})t(\d{1,3})[\s._-]+(.*)$',
  caseSensitive: false,
);

final RegExp _trackOnlyPrefixPattern = RegExp(
  r'^(\d{1,3})[\s._-]+(.*)$',
);

final RegExp _linerNoteNoisePattern = RegExp(
  r'(?:\s*\((?:autosaved|copy|\d+)\))+$',
  caseSensitive: false,
);

final RegExp _id3v1GenrePrefixPattern = RegExp(r'^\((\d{1,3})\)\s*(.*)$');

const Set<String> _placeholderGenres = <String>{
  'unknown',
  'unknown genre',
  'none',
  'null',
  'n/a',
  'na',
  'genre',
};

/// Standard ID3v1 numeric genre lookup table (0..147, plus common Winamp codes).
const Map<int, String> _id3v1Genres = <int, String>{
  0: 'Blues',
  1: 'Classic Rock',
  2: 'Country',
  3: 'Dance',
  4: 'Disco',
  5: 'Funk',
  6: 'Grunge',
  7: 'Hip-Hop',
  8: 'Jazz',
  9: 'Metal',
  10: 'New Age',
  11: 'Oldies',
  12: 'Other',
  13: 'Pop',
  14: 'R&B',
  15: 'Rap',
  16: 'Reggae',
  17: 'Rock',
  18: 'Techno',
  19: 'Industrial',
  20: 'Alternative',
  21: 'Ska',
  22: 'Death Metal',
  23: 'Pranks',
  24: 'Soundtrack',
  25: 'Euro-Techno',
  26: 'Ambient',
  27: 'Trip-Hop',
  28: 'Vocal',
  29: 'Jazz+Funk',
  30: 'Fusion',
  31: 'Trance',
  32: 'Classical',
  33: 'Instrumental',
  34: 'Acid',
  35: 'House',
  36: 'Game',
  37: 'Sound Clip',
  38: 'Gospel',
  39: 'Noise',
  40: 'Alternative Rock',
  41: 'Bass',
  42: 'Soul',
  43: 'Punk',
  44: 'Space',
  45: 'Meditative',
  46: 'Instrumental Pop',
  47: 'Instrumental Rock',
  48: 'Ethnic',
  49: 'Gothic',
  50: 'Darkwave',
  51: 'Techno-Industrial',
  52: 'Electronic',
  53: 'Pop-Folk',
  54: 'Eurodance',
  55: 'Dream',
  56: 'Southern Rock',
  57: 'Comedy',
  58: 'Cult',
  59: 'Gangsta',
  60: 'Top 40',
  61: 'Christian Rap',
  62: 'Pop/Funk',
  63: 'Jungle',
  64: 'Native American',
  65: 'Cabaret',
  66: 'New Wave',
  67: 'Psychedelic',
  68: 'Rave',
  69: 'Showtunes',
  70: 'Trailer',
  71: 'Lo-Fi',
  72: 'Tribal',
  73: 'Acid Punk',
  74: 'Acid Jazz',
  75: 'Polka',
  76: 'Retro',
  77: 'Musical',
  78: 'Rock & Roll',
  79: 'Hard Rock',
  80: 'Folk',
  81: 'Folk-Rock',
  82: 'National Folk',
  83: 'Swing',
  84: 'Fast Fusion',
  85: 'Bebop',
  86: 'Latin',
  87: 'Revival',
  88: 'Celtic',
  89: 'Bluegrass',
  90: 'Avantgarde',
  91: 'Gothic Rock',
  92: 'Progressive Rock',
  93: 'Psychedelic Rock',
  94: 'Symphonic Rock',
  95: 'Slow Rock',
  96: 'Big Band',
  97: 'Chorus',
  98: 'Easy Listening',
  99: 'Acoustic',
  100: 'Humour',
  101: 'Speech',
  102: 'Chanson',
  103: 'Opera',
  104: 'Chamber Music',
  105: 'Sonata',
  106: 'Symphony',
  107: 'Booty Bass',
  108: 'Primus',
  109: 'Porn Groove',
  110: 'Satire',
  111: 'Slow Jam',
  112: 'Club',
  113: 'Tango',
  114: 'Samba',
  115: 'Folklore',
  116: 'Ballad',
  117: 'Power Ballad',
  118: 'Rhythmic Soul',
  119: 'Freestyle',
  120: 'Duet',
  121: 'Punk Rock',
  122: 'Drum Solo',
  123: 'A Cappella',
  124: 'Euro-House',
  125: 'Dance Hall',
  131: 'Indie',
  132: 'BritPop',
  136: 'Christian Gangsta Rap',
  137: 'Heavy Metal',
  138: 'Black Metal',
  142: 'Jpop',
  143: 'Synthpop',
  145: 'Art Rock',
  146: 'Baroque',
  147: 'Bhangra',
};

/// Parsed integer pair from tags like `TRCK` (`3/14`) or `TPOS` (`1/1`, `2/2`).
final class ParsedFraction {
  const ParsedFraction({
    this.index,
    this.total,
  });

  final int? index;
  final int? total;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ParsedFraction &&
        other.index == index &&
        other.total == total;
  }

  @override
  int get hashCode => Object.hash(index, total);

  @override
  String toString() => 'ParsedFraction(index: $index, total: $total)';
}

/// Hints derived strictly from an audio filename without reading audio tags.
final class ParsedFileNameHints {
  const ParsedFileNameHints({
    required this.title,
    this.discNumber,
    this.trackNumber,
  });

  final String title;
  final int? discNumber;
  final int? trackNumber;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ParsedFileNameHints &&
        other.title == title &&
        other.discNumber == discNumber &&
        other.trackNumber == trackNumber;
  }

  @override
  int get hashCode => Object.hash(title, discNumber, trackNumber);

  @override
  String toString() =>
      'ParsedFileNameHints(title: "$title", disc: $discNumber, track: $trackNumber)';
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

/// Extracts the filename without its final extension.
String extractFileStem(String filePath) {
  final String fileName = extractFileName(filePath);
  if (fileName.isEmpty) {
    return '';
  }
  final int dotIndex = fileName.lastIndexOf('.');
  if (dotIndex <= 0) {
    return fileName;
  }
  return fileName.substring(0, dotIndex);
}

/// Returns the lowercase extension without a leading dot, or `null` if absent.
String? extractLowercaseExtension(String filePath) {
  final String fileName = extractFileName(filePath);
  final int dotIndex = fileName.lastIndexOf('.');
  if (dotIndex <= 0 || dotIndex == fileName.length - 1) {
    return null;
  }
  return fileName.substring(dotIndex + 1).toLowerCase();
}

/// Returns `true` when [filePath] is a junk OS file, AppleDouble file, or archive.
bool isIgnoredFilePath(String filePath) {
  final String fileName = extractFileName(filePath);
  if (fileName.isEmpty) {
    return true;
  }
  final String lowerName = fileName.toLowerCase();
  if (ignoredSystemFileNames.contains(lowerName) || lowerName.startsWith('._')) {
    return true;
  }
  final String? ext = extractLowercaseExtension(fileName);
  return ext != null && ignoredArchiveExtensions.contains(ext);
}

/// Returns `true` when [filePath] has a supported V1 audio file extension.
bool isSupportedAudioPath(String filePath) {
  if (isIgnoredFilePath(filePath)) {
    return false;
  }
  final String? ext = extractLowercaseExtension(filePath);
  return ext != null && supportedAudioExtensions.contains(ext);
}

/// Returns `true` when [filePath] is a supported album artwork image file.
bool isSupportedImagePath(String filePath) {
  if (isIgnoredFilePath(filePath)) {
    return false;
  }
  final String? ext = extractLowercaseExtension(filePath);
  return ext != null && supportedImageExtensions.contains(ext);
}

/// Returns `true` when [filePath] is a synchronized `.lrc` lyrics file.
bool isSupportedLrcPath(String filePath) {
  if (isIgnoredFilePath(filePath)) {
    return false;
  }
  return extractLowercaseExtension(filePath) == 'lrc';
}

/// Returns `true` when [filePath] is a standard `.cue` sheet file.
bool isSupportedCuePath(String filePath) {
  if (isIgnoredFilePath(filePath)) {
    return false;
  }
  return extractLowercaseExtension(filePath) == 'cue';
}

/// Returns `true` when [filePath] is a supported chapter sheet file:
/// - Standard `.cue` sheets
/// - Explicit `chapters.json` / `*.chapters.json`
/// - Explicit `chapters.txt` / `*.chapters.txt`
///
/// Explicit naming guarantees normal `.txt` liner notes or static lyrics are
/// never misclassified as chapter sheets.
bool isSupportedChapterSheetPath(String filePath) {
  if (isIgnoredFilePath(filePath)) {
    return false;
  }
  final String lowerName = extractFileName(filePath).toLowerCase();
  if (lowerName.endsWith('.cue')) {
    return lowerName.length > 4;
  }
  return lowerName == 'chapters.json' ||
      lowerName.endsWith('.chapters.json') ||
      lowerName == 'chapters.txt' ||
      lowerName.endsWith('.chapters.txt');
}

/// Returns `true` when [filePath] is a supported album liner note document.
bool isSupportedLinerNotePath(String filePath) {
  if (isIgnoredFilePath(filePath) || isSupportedChapterSheetPath(filePath)) {
    return false;
  }
  final String? ext = extractLowercaseExtension(filePath);
  return ext != null && supportedLinerNoteExtensions.contains(ext);
}

/// Normalizes directory separators to `/` and trims trailing slashes.
String normalizePathSeparators(String path) {
  String normalized = path.trim().replaceAll(r'\', '/');
  while (normalized.length > 1 &&
      normalized.endsWith('/') &&
      !normalized.endsWith(':/')) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  return normalized;
}

/// Returns the parent directory path (normalized with `/`), or `''` if none.
String extractParentDirectoryPath(String filePath) {
  final String normalized = normalizePathSeparators(filePath);
  final int slashIndex = normalized.lastIndexOf('/');
  if (slashIndex <= 0) {
    return '';
  }
  return normalized.substring(0, slashIndex);
}

/// Detects a disc number from a folder name such as `Disc 1`, `CD 2`, `Disk 03`.
int? detectDiscNumberFromFolderName(String folderName) {
  final RegExpMatch? match = _discFolderPattern.firstMatch(folderName.trim());
  if (match == null) {
    return null;
  }
  final int? parsed = int.tryParse(match.group(1)!);
  if (parsed == null || parsed <= 0) {
    return null;
  }
  return parsed;
}

/// Derives the logical album folder path, collapsing `Disc 1` / `CD 2` subfolders.
String deriveAlbumFolderPath(String filePath) {
  final String parentDir = extractParentDirectoryPath(filePath);
  if (parentDir.isEmpty) {
    return '';
  }
  final String parentName = extractFileName(parentDir);
  if (detectDiscNumberFromFolderName(parentName) != null) {
    final String grandParent = extractParentDirectoryPath(parentDir);
    if (grandParent.isNotEmpty) {
      return grandParent;
    }
  }
  return parentDir;
}

/// Derives a fallback album title from parent folder names, skipping disc subfolders.
String? deriveAlbumNameFromFilePath(String filePath) {
  final String normalized = normalizePathSeparators(filePath);
  final List<String> segments = normalized
      .split('/')
      .where((String segment) => segment.isNotEmpty)
      .toList();
  if (segments.length < 2) {
    return null;
  }

  for (int i = segments.length - 2; i >= 0; i--) {
    final String candidate = segments[i].trim();
    if (candidate.isEmpty || candidate.endsWith(':')) {
      return null;
    }
    if (detectDiscNumberFromFolderName(candidate) != null) {
      continue;
    }
    return candidate;
  }
  return null;
}

/// Parses disc number, track number, and clean title hints from an audio filename.
ParsedFileNameHints parseFileNameHints(String filePath) {
  final String fileName = extractFileName(filePath);
  if (fileName.isEmpty) {
    return const ParsedFileNameHints(title: 'Untitled Track');
  }

  final int dotIndex = fileName.lastIndexOf('.');
  String stem = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;

  // Strip dirty download/ripper prefixes such as `tagmp3_`.
  stem = stem.replaceFirst(_tagMp3PrefixPattern, '');

  int? discNumber;
  int? trackNumber;

  final RegExpMatch? discTrackMatch = _discTrackPrefixPattern.firstMatch(stem);
  if (discTrackMatch != null) {
    final int? parsedDisc = int.tryParse(discTrackMatch.group(1)!);
    final int? parsedTrack = int.tryParse(discTrackMatch.group(2)!);
    final String remainder = discTrackMatch.group(3)!.trim();
    if (remainder.isNotEmpty) {
      discNumber = (parsedDisc != null && parsedDisc > 0) ? parsedDisc : null;
      trackNumber = (parsedTrack != null && parsedTrack > 0)
          ? parsedTrack
          : null;
      stem = remainder;
    }
  } else {
    final RegExpMatch? dTrackMatch = _dTrackPrefixPattern.firstMatch(stem);
    if (dTrackMatch != null) {
      final int? parsedDisc = int.tryParse(dTrackMatch.group(1)!);
      final int? parsedTrack = int.tryParse(dTrackMatch.group(2)!);
      final String remainder = dTrackMatch.group(3)!.trim();
      if (remainder.isNotEmpty) {
        discNumber = (parsedDisc != null && parsedDisc > 0) ? parsedDisc : null;
        trackNumber = (parsedTrack != null && parsedTrack > 0)
            ? parsedTrack
            : null;
        stem = remainder;
      }
    } else {
      final RegExpMatch? trackMatch = _trackOnlyPrefixPattern.firstMatch(stem);
      if (trackMatch != null) {
        final int? parsedTrack = int.tryParse(trackMatch.group(1)!);
        final String remainder = trackMatch.group(2)!.trim();
        if (remainder.isNotEmpty) {
          trackNumber = (parsedTrack != null && parsedTrack > 0)
              ? parsedTrack
              : null;
          stem = remainder;
        }
      }
    }
  }

  // Fallback disc hint from immediate parent folder (e.g. `Album/Disc 2/01.mp3`).
  if (discNumber == null) {
    final String parentDir = extractParentDirectoryPath(filePath);
    if (parentDir.isNotEmpty) {
      discNumber = detectDiscNumberFromFolderName(extractFileName(parentDir));
    }
  }

  // Normalize underscores/hyphens used as word separators in slugified names.
  final bool hasSpaces = stem.contains(' ');
  if (!hasSpaces && (stem.contains('-') || stem.contains('_'))) {
    stem = stem.replaceAll(RegExp(r'[-_]+'), ' ');
  } else {
    stem = stem.replaceAll('_', "'");
  }

  stem = stem.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (stem.isEmpty) {
    return ParsedFileNameHints(
      title: fileName,
      discNumber: discNumber,
      trackNumber: trackNumber,
    );
  }

  // Title-case only if the entire derived stem is lowercase.
  final bool isAllLower = stem == stem.toLowerCase();
  final String cleanTitle = isAllLower
      ? stem
            .split(' ')
            .map((String word) {
              if (word.isEmpty) {
                return word;
              }
              return word[0].toUpperCase() + word.substring(1);
            })
            .join(' ')
      : stem;

  return ParsedFileNameHints(
    title: cleanTitle,
    discNumber: discNumber,
    trackNumber: trackNumber,
  );
}

/// Derives a readable track title from a raw audio filename when tags are absent.
String deriveTitleFromFilePath(String filePath) {
  return parseFileNameHints(filePath).title;
}

/// Derives a clean liner note display title from its filename.
///
/// Example: `the thank yous (Autosaved) (1).rtf` -> `the thank yous`.
String deriveLinerNoteTitle(String filePath) {
  final String stem = extractFileStem(filePath).trim();
  if (stem.isEmpty) {
    return 'Liner Notes';
  }
  final String cleaned = stem
      .replaceFirst(_linerNoteNoisePattern, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? stem : cleaned;
}

/// Normalizes an optional metadata string, returning `null` when empty or NUL.
String? normalizeOptionalText(String? raw) {
  if (raw == null) {
    return null;
  }
  final String cleaned = raw
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? null : cleaned;
}

/// Normalizes a year/date tag (`TYER`, `TDRC`, `DATE`) to a 4-digit year or `null`.
///
/// Empty strings, `0`, `0000`, and malformed dates always return `null`
/// (never `0` or a fabricated `1970`).
int? normalizeYear(String? raw) {
  final String? cleaned = normalizeOptionalText(raw);
  if (cleaned == null) {
    return null;
  }
  final RegExpMatch? match = RegExp(
    r'(?:^|\D)(\d{4})(?:$|\D)',
  ).firstMatch(cleaned);
  if (match == null) {
    return null;
  }
  final int? year = int.tryParse(match.group(1)!);
  if (year == null || year < 1850 || year > 2199) {
    return null;
  }
  return year;
}

/// Normalizes a genre tag (`TCON`, `GENRE`), decoding ID3v1 numeric codes and
/// returning `null` for blank or placeholder values.
String? normalizeGenre(String? raw) {
  final String? cleaned = normalizeOptionalText(raw);
  if (cleaned == null) {
    return null;
  }

  String candidate = cleaned;
  final RegExpMatch? prefixMatch = _id3v1GenrePrefixPattern.firstMatch(
    candidate,
  );
  if (prefixMatch != null) {
    final int? code = int.tryParse(prefixMatch.group(1)!);
    final String trailing = prefixMatch.group(2)!.trim();
    if (trailing.isNotEmpty) {
      candidate = trailing;
    } else if (code != null && _id3v1Genres.containsKey(code)) {
      candidate = _id3v1Genres[code]!;
    } else {
      return null;
    }
  } else if (candidate == '(RX)') {
    candidate = 'Remix';
  } else if (candidate == '(CR)') {
    candidate = 'Cover';
  } else if (RegExp(r'^\d{1,3}$').hasMatch(candidate)) {
    final int? code = int.tryParse(candidate);
    if (code == null || !_id3v1Genres.containsKey(code)) {
      return null;
    }
    candidate = _id3v1Genres[code]!;
  }

  final String lower = candidate.toLowerCase();
  if (_placeholderGenres.contains(lower)) {
    return null;
  }
  return candidate;
}

/// Parses fraction-like metadata tags such as `1/1`, `2/2`, `03/14`, or `2 of 3`.
ParsedFraction parseFractionTag(String? raw) {
  final String? cleaned = normalizeOptionalText(raw);
  if (cleaned == null) {
    return const ParsedFraction();
  }

  final RegExpMatch? pairMatch = RegExp(
    r'^0*(\d{1,4})\s*(?:/|of)\s*0*(\d{1,4})$',
    caseSensitive: false,
  ).firstMatch(cleaned);
  if (pairMatch != null) {
    final int? rawIndex = int.tryParse(pairMatch.group(1)!);
    final int? rawTotal = int.tryParse(pairMatch.group(2)!);
    return ParsedFraction(
      index: (rawIndex != null && rawIndex > 0) ? rawIndex : null,
      total: (rawTotal != null && rawTotal > 0) ? rawTotal : null,
    );
  }

  final RegExpMatch? singleMatch = RegExp(r'^0*(\d{1,4})$').firstMatch(cleaned);
  if (singleMatch != null) {
    final int? rawIndex = int.tryParse(singleMatch.group(1)!);
    return ParsedFraction(
      index: (rawIndex != null && rawIndex > 0) ? rawIndex : null,
    );
  }

  return const ParsedFraction();
}
