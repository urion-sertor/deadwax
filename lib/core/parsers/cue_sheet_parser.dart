import 'dart:convert';

import '../metadata/metadata_normalizer.dart';
import '../models/audio_track.dart';

/// Single parsed chapter/track entry inside a [CueSheet].
final class CueTrackEntry {
  const CueTrackEntry({
    required this.trackNumber,
    required this.title,
    required this.startMs,
    this.performer,
    this.fileName,
    this.pregapStartMs,
    this.endMs,
  });

  final int trackNumber;
  final String title;
  final String? performer;
  final String? fileName;

  /// Optional `INDEX 00` pregap timestamp in milliseconds.
  final int? pregapStartMs;

  /// Primary track start timestamp (`INDEX 01`, falling back to `INDEX 00`
  /// only when `INDEX 01` is omitted).
  final int startMs;

  /// Optional explicit end timestamp in milliseconds (if supplied in JSON).
  final int? endMs;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CueTrackEntry &&
        other.trackNumber == trackNumber &&
        other.title == title &&
        other.performer == performer &&
        other.fileName == fileName &&
        other.pregapStartMs == pregapStartMs &&
        other.startMs == startMs &&
        other.endMs == endMs;
  }

  @override
  int get hashCode => Object.hash(
    trackNumber,
    title,
    performer,
    fileName,
    pregapStartMs,
    startMs,
    endMs,
  );
}

/// Parsed pure-Dart representation of a `.cue` or explicit chapters sheet.
final class CueSheet {
  CueSheet({
    required List<CueTrackEntry> tracks,
    this.title,
    this.performer,
    this.year,
    this.genre,
    this.discNumber,
    this.totalDiscs,
    this.catalog,
    this.primaryFileName,
  }) : tracks = List<CueTrackEntry>.unmodifiable(tracks);

  final String? title;
  final String? performer;
  final int? year;
  final String? genre;
  final int? discNumber;
  final int? totalDiscs;
  final String? catalog;
  final String? primaryFileName;
  final List<CueTrackEntry> tracks;

  bool get isEmpty => tracks.isEmpty;
  bool get isNotEmpty => tracks.isNotEmpty;

  /// Distinct referenced audio filenames declared across `FILE` directives.
  List<String> get referencedFileNames {
    final List<String> result = <String>[];
    final Set<String> seen = <String>{};
    if (primaryFileName != null && primaryFileName!.trim().isNotEmpty) {
      final String clean = primaryFileName!.trim();
      if (seen.add(clean.toLowerCase())) {
        result.add(clean);
      }
    }
    for (final CueTrackEntry entry in tracks) {
      final String? file = entry.fileName?.trim();
      if (file != null && file.isNotEmpty && seen.add(file.toLowerCase())) {
        result.add(file);
      }
    }
    return List<String>.unmodifiable(result);
  }
}

/// Pure Dart parser for standard `.cue` sheets and explicit chapter sheets
/// (`chapters.json` / `*.chapters.json` / `chapters.txt` / `*.chapters.txt`)
/// implementing SPEC.md Rule 11.
abstract final class CueSheetParser {
  static final RegExp _fileDirectivePattern = RegExp(
    r'^FILE\s+(?:"([^"]+)"|(\S+))(?:\s+\S+)?\s*$',
    caseSensitive: false,
  );

  static final RegExp _trackDirectivePattern = RegExp(
    r'^TRACK\s+(\d{1,3})\s+(\S+)\s*$',
    caseSensitive: false,
  );

  static final RegExp _indexDirectivePattern = RegExp(
    r'^INDEX\s+(\d{1,2})\s+(\d{1,4}):(\d{1,2}):(\d{1,2})\s*$',
    caseSensitive: false,
  );

  static final RegExp _chapterTxtLinePattern = RegExp(
    r'^\[?(\d{1,3}):(\d{2})(?::(\d{2}))?(?:\.(\d{1,3}))?\]?\s*(?:[-–—|:]\s*)?(.+?)\s*$',
  );

  /// Parses a chapter sheet automatically based on [filePath] extension.
  static CueSheet parseForPath({
    required String filePath,
    required String content,
  }) {
    final String lowerName = extractFileName(filePath).toLowerCase();
    if (lowerName.endsWith('.cue')) {
      return parseCue(content);
    }
    if (lowerName == 'chapters.json' || lowerName.endsWith('.chapters.json')) {
      return parseChaptersJson(content);
    }
    if (lowerName == 'chapters.txt' || lowerName.endsWith('.chapters.txt')) {
      return parseChaptersText(content);
    }
    return CueSheet(tracks: const <CueTrackEntry>[]);
  }

  /// Parses a standard `.cue` sheet using `INDEX 01` as track start (`INDEX 00`
  /// pregap stays outside track 01 per standard CUE semantics).
  static CueSheet parseCue(String rawContent) {
    final String cleaned = _stripUtf8Bom(rawContent);
    if (cleaned.trim().isEmpty) {
      return CueSheet(tracks: const <CueTrackEntry>[]);
    }

    String? albumTitle;
    String? albumPerformer;
    int? year;
    String? genre;
    int? discNumber;
    int? totalDiscs;
    String? catalog;
    String? primaryFileName;
    String? currentFileName;

    bool inTrack = false;
    bool currentTrackIsAudio = false;
    int? currentTrackNumber;
    String? currentTrackTitle;
    String? currentTrackPerformer;
    String? currentTrackFileName;
    int? currentIndex00Ms;
    int? currentIndex01Ms;

    final List<CueTrackEntry> entries = <CueTrackEntry>[];

    void flushCurrentTrack() {
      if (!inTrack || !currentTrackIsAudio || currentTrackNumber == null) {
        return;
      }
      final int? startMs = currentIndex01Ms ?? currentIndex00Ms;
      if (startMs == null) {
        return;
      }
      final String title =
          normalizeOptionalText(currentTrackTitle) ??
          'Track ${currentTrackNumber.toString().padLeft(2, '0')}';
      entries.add(
        CueTrackEntry(
          trackNumber: currentTrackNumber,
          title: title,
          performer: normalizeOptionalText(currentTrackPerformer),
          fileName: currentTrackFileName ?? currentFileName ?? primaryFileName,
          pregapStartMs: currentIndex00Ms,
          startMs: startMs,
        ),
      );
    }

    for (final String rawLine in cleaned.split(RegExp(r'\r?\n'))) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      final String upper = line.toUpperCase();

      if (upper.startsWith('REM ')) {
        final String remBody = line.substring(4).trim();
        final int spaceIdx = remBody.indexOf(RegExp(r'\s'));
        if (spaceIdx > 0) {
          final String remKey = remBody.substring(0, spaceIdx).toUpperCase();
          final String remVal = _unquote(remBody.substring(spaceIdx + 1));
          switch (remKey) {
            case 'DATE' || 'YEAR':
              year ??= normalizeYear(remVal);
            case 'GENRE':
              genre ??= normalizeGenre(remVal);
            case 'DISCNUMBER' || 'DISC':
              final ParsedFraction frac = parseFractionTag(remVal);
              discNumber ??= frac.index;
              totalDiscs ??= frac.total;
            case 'TOTALDISCS':
              totalDiscs ??= parseFractionTag(remVal).index;
          }
        }
        continue;
      }

      if (upper.startsWith('CATALOG ')) {
        catalog ??= normalizeOptionalText(_unquote(line.substring(8)));
        continue;
      }

      final RegExpMatch? fileMatch = _fileDirectivePattern.firstMatch(line);
      if (fileMatch != null) {
        flushCurrentTrack();
        inTrack = false;
        currentTrackIsAudio = false;
        currentTrackNumber = null;
        currentTrackTitle = null;
        currentTrackPerformer = null;
        currentTrackFileName = null;
        currentIndex00Ms = null;
        currentIndex01Ms = null;

        final String matchedFile = (fileMatch.group(1) ?? fileMatch.group(2) ?? '')
            .trim();
        if (matchedFile.isNotEmpty) {
          currentFileName = matchedFile;
          primaryFileName ??= matchedFile;
        }
        continue;
      }

      final RegExpMatch? trackMatch = _trackDirectivePattern.firstMatch(line);
      if (trackMatch != null) {
        flushCurrentTrack();
        inTrack = true;
        currentTrackNumber = int.tryParse(trackMatch.group(1)!);
        currentTrackIsAudio = trackMatch.group(2)!.toUpperCase() == 'AUDIO';
        currentTrackTitle = null;
        currentTrackPerformer = null;
        currentTrackFileName = currentFileName ?? primaryFileName;
        currentIndex00Ms = null;
        currentIndex01Ms = null;
        continue;
      }

      if (upper.startsWith('TITLE ')) {
        final String value = _unquote(line.substring(6));
        if (inTrack) {
          currentTrackTitle = value;
        } else {
          albumTitle ??= normalizeOptionalText(value);
        }
        continue;
      }

      if (upper.startsWith('PERFORMER ')) {
        final String value = _unquote(line.substring(10));
        if (inTrack) {
          currentTrackPerformer = value;
        } else {
          albumPerformer ??= normalizeOptionalText(value);
        }
        continue;
      }

      if (upper.startsWith('SONGWRITER ') && inTrack) {
        currentTrackPerformer ??= _unquote(line.substring(11));
        continue;
      }

      final RegExpMatch? indexMatch = _indexDirectivePattern.firstMatch(line);
      if (indexMatch != null && inTrack && currentTrackIsAudio) {
        final int? indexNumber = int.tryParse(indexMatch.group(1)!);
        final int? mm = int.tryParse(indexMatch.group(2)!);
        final int? ss = int.tryParse(indexMatch.group(3)!);
        final int? ff = int.tryParse(indexMatch.group(4)!);
        if (indexNumber != null && mm != null && ss != null && ff != null) {
          final int ms = cueTimeToMilliseconds(
            minutes: mm,
            seconds: ss,
            frames: ff,
          );
          if (indexNumber == 0) {
            currentIndex00Ms ??= ms;
          } else if (indexNumber == 1) {
            currentIndex01Ms = ms;
          }
        }
      }
    }

    flushCurrentTrack();

    return CueSheet(
      title: albumTitle,
      performer: albumPerformer,
      year: year,
      genre: genre,
      discNumber: discNumber,
      totalDiscs: totalDiscs,
      catalog: catalog,
      primaryFileName: primaryFileName,
      tracks: entries,
    );
  }

  /// Parses an explicit JSON chapter sheet (`chapters.json` / `*.chapters.json`).
  static CueSheet parseChaptersJson(String rawContent) {
    final String cleaned = _stripUtf8Bom(rawContent).trim();
    if (cleaned.isEmpty) {
      return CueSheet(tracks: const <CueTrackEntry>[]);
    }

    Object? decoded;
    try {
      decoded = jsonDecode(cleaned);
    } on FormatException {
      return CueSheet(tracks: const <CueTrackEntry>[]);
    }

    String? albumTitle;
    String? albumPerformer;
    int? year;
    String? genre;
    String? primaryFile;
    List<Object?> rawChapters;

    if (decoded is List<Object?>) {
      rawChapters = decoded;
    } else if (decoded is Map<Object?, Object?>) {
      albumTitle = normalizeOptionalText(
        (decoded['album'] ?? decoded['title'])?.toString(),
      );
      albumPerformer = normalizeOptionalText(
        (decoded['artist'] ?? decoded['performer'])?.toString(),
      );
      year = normalizeYear((decoded['year'] ?? decoded['date'])?.toString());
      genre = normalizeGenre(decoded['genre']?.toString());
      primaryFile = normalizeOptionalText(
        (decoded['file'] ?? decoded['audioFile'])?.toString(),
      );
      final Object? listObj = decoded['chapters'] ?? decoded['tracks'];
      rawChapters = listObj is List<Object?> ? listObj : const <Object?>[];
    } else {
      return CueSheet(tracks: const <CueTrackEntry>[]);
    }

    final List<CueTrackEntry> entries = <CueTrackEntry>[];
    int seq = 0;
    for (final Object? item in rawChapters) {
      if (item is! Map<Object?, Object?>) {
        continue;
      }
      final int? startMs = _parseFlexibleTimestampMs(
        item['startMs'] ?? item['start_ms'] ?? item['start'] ?? item['time'],
      );
      if (startMs == null) {
        continue;
      }
      seq++;
      final int trackNo = (item['track'] as num?)?.toInt() ??
          (item['trackNumber'] as num?)?.toInt() ??
          seq;
      final String title =
          normalizeOptionalText(item['title']?.toString()) ??
          'Chapter ${trackNo.toString().padLeft(2, '0')}';
      final int? endMs = _parseFlexibleTimestampMs(
        item['endMs'] ?? item['end_ms'] ?? item['end'],
      );
      entries.add(
        CueTrackEntry(
          trackNumber: trackNo > 0 ? trackNo : seq,
          title: title,
          performer: normalizeOptionalText(
            (item['artist'] ?? item['performer'])?.toString(),
          ),
          fileName:
              normalizeOptionalText(item['file']?.toString()) ?? primaryFile,
          startMs: startMs,
          endMs: endMs,
        ),
      );
    }

    entries.sort((CueTrackEntry a, CueTrackEntry b) {
      final int cmp = a.startMs.compareTo(b.startMs);
      return cmp != 0 ? cmp : a.trackNumber.compareTo(b.trackNumber);
    });

    return CueSheet(
      title: albumTitle,
      performer: albumPerformer,
      year: year,
      genre: genre,
      primaryFileName: primaryFile,
      tracks: entries,
    );
  }

  /// Parses an explicit plain-text chapters list (`chapters.txt` / `*.chapters.txt`)
  /// with lines like `00:28 Device Control` or `0:06:11 - Alabama`.
  static CueSheet parseChaptersText(String rawContent) {
    final String cleaned = _stripUtf8Bom(rawContent);
    if (cleaned.trim().isEmpty) {
      return CueSheet(tracks: const <CueTrackEntry>[]);
    }

    final List<CueTrackEntry> entries = <CueTrackEntry>[];
    int seq = 0;

    for (final String rawLine in cleaned.split(RegExp(r'\r?\n'))) {
      final String line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) {
        continue;
      }
      final RegExpMatch? match = _chapterTxtLinePattern.firstMatch(line);
      if (match == null) {
        continue;
      }

      final int a = int.parse(match.group(1)!);
      final int b = int.parse(match.group(2)!);
      final String? cRaw = match.group(3);
      final String? fracRaw = match.group(4);
      final String? title = normalizeOptionalText(match.group(5));
      if (title == null) {
        continue;
      }

      final int totalSeconds = cRaw != null
          ? (a * 3600) + (b * 60) + int.parse(cRaw)
          : (a * 60) + b;
      int fractionMs = 0;
      if (fracRaw != null) {
        if (fracRaw.length == 1) {
          fractionMs = int.parse(fracRaw) * 100;
        } else if (fracRaw.length == 2) {
          fractionMs = int.parse(fracRaw) * 10;
        } else {
          fractionMs = int.parse(fracRaw.substring(0, 3));
        }
      }

      seq++;
      entries.add(
        CueTrackEntry(
          trackNumber: seq,
          title: title,
          startMs: (totalSeconds * 1000) + fractionMs,
        ),
      );
    }

    entries.sort((CueTrackEntry a, CueTrackEntry b) {
      final int cmp = a.startMs.compareTo(b.startMs);
      return cmp != 0 ? cmp : a.trackNumber.compareTo(b.trackNumber);
    });

    return CueSheet(tracks: entries);
  }

  /// Converts standard CUE `MM:SS:FF` (75 CD frames per second) to milliseconds.
  static int cueTimeToMilliseconds({
    required int minutes,
    required int seconds,
    required int frames,
  }) {
    final int safeMin = minutes < 0 ? 0 : minutes;
    final int safeSec = seconds < 0 ? 0 : seconds;
    final int safeFrames = frames < 0 ? 0 : (frames > 74 ? 74 : frames);
    return ((safeMin * 60 + safeSec) * 1000) +
        ((safeFrames * 1000) / 75).round();
  }

  /// Matches a cue-referenced filename against audio file paths in the same
  /// directory, handling case differences, fullwidth/ASCII punctuation (such as
  /// `：` vs `:`), transcoded extensions (`.wav` -> `.flac`/`.mp3`), and
  /// single-audio-file folder fallbacks.
  static String? matchReferencedAudioPath({
    required String? referencedFileName,
    required List<String> availableAudioPaths,
    bool allowSingleFileFallback = true,
  }) {
    if (availableAudioPaths.isEmpty) {
      return null;
    }

    final String? targetName = referencedFileName != null
        ? extractFileName(referencedFileName).trim()
        : null;

    if (targetName != null && targetName.isNotEmpty) {
      final String targetLower = targetName.toLowerCase();
      for (final String path in availableAudioPaths) {
        if (extractFileName(path).toLowerCase() == targetLower) {
          return path;
        }
      }

      final String targetNormalized = _normalizeLooseFileName(targetName);
      for (final String path in availableAudioPaths) {
        if (_normalizeLooseFileName(extractFileName(path)) ==
            targetNormalized) {
          return path;
        }
      }

      final String targetStem = _normalizeLooseFileName(
        extractFileStem(targetName),
      );
      if (targetStem.isNotEmpty) {
        for (final String path in availableAudioPaths) {
          if (_normalizeLooseFileName(extractFileStem(path)) == targetStem) {
            return path;
          }
        }
      }
    }

    if (allowSingleFileFallback && availableAudioPaths.length == 1) {
      return availableAudioPaths.first;
    }
    return null;
  }

  /// Expands [sheet] into deterministic virtual [AudioTrack] chapter entries
  /// linked to [sourceTrack] (or per-file tracks resolved via
  /// [resolveTrackForFileName]).
  static List<AudioTrack> buildVirtualTracks({
    required CueSheet sheet,
    required String cueSheetPath,
    required AudioTrack sourceTrack,
    AudioTrack? Function(String? referencedFileName)? resolveTrackForFileName,
  }) {
    if (sheet.isEmpty) {
      return const <AudioTrack>[];
    }

    final List<({CueTrackEntry entry, AudioTrack source})> paired =
        <({CueTrackEntry entry, AudioTrack source})>[];

    for (final CueTrackEntry entry in sheet.tracks) {
      final AudioTrack? target = resolveTrackForFileName != null
          ? resolveTrackForFileName(entry.fileName ?? sheet.primaryFileName)
          : sourceTrack;
      if (target == null) {
        continue;
      }
      paired.add((entry: entry, source: target));
    }

    if (paired.isEmpty) {
      return const <AudioTrack>[];
    }

    final String? sheetAlbumTitle =
        normalizeOptionalText(sheet.title) ??
        normalizeOptionalText(sourceTrack.album) ??
        deriveAlbumNameFromFilePath(sourceTrack.filePath);
    final String resolvedAlbumTitle = sheetAlbumTitle ?? 'Untitled Album';
    final String resolvedAlbumArtist =
        normalizeOptionalText(sheet.performer) ??
        normalizeOptionalText(sourceTrack.albumArtist) ??
        normalizeOptionalText(sourceTrack.artist) ??
        '';
    final int? resolvedYear = sheet.year ?? sourceTrack.year;
    final String? resolvedGenre = sheet.genre ?? sourceTrack.genre;
    final int resolvedDisc = sheet.discNumber ?? sourceTrack.discNumber ?? 1;
    final int? resolvedTotalDiscs = sheet.totalDiscs ?? sourceTrack.totalDiscs;
    final int totalTracks = paired.length;

    final List<AudioTrack> out = <AudioTrack>[];
    for (int i = 0; i < paired.length; i++) {
      final CueTrackEntry entry = paired[i].entry;
      final AudioTrack src = paired[i].source;
      final int startMs = entry.startMs < 0 ? 0 : entry.startMs;

      // Determine chapter end timestamp:
      // 1. Explicit `endMs` if provided (JSON chapters) and > startMs.
      // 2. Next chapter's `startMs` when backed by the same physical file.
      // 3. Physical audio file total duration (when known and > startMs).
      int? endMs;
      if (entry.endMs != null && entry.endMs! > startMs) {
        endMs = entry.endMs;
      } else if (i + 1 < paired.length &&
          normalizePathSeparators(paired[i + 1].source.filePath).toLowerCase() ==
              normalizePathSeparators(src.filePath).toLowerCase() &&
          paired[i + 1].entry.startMs > startMs) {
        endMs = paired[i + 1].entry.startMs;
      } else if (src.durationMs != null && src.durationMs! > startMs) {
        endMs = src.durationMs;
      }

      final int? chapterDurationMs =
          (endMs != null && endMs > startMs) ? (endMs - startMs) : null;

      final String chapterArtist =
          normalizeOptionalText(entry.performer) ?? resolvedAlbumArtist;
      final String trackId =
          '${src.filePath}#ch-${entry.trackNumber.toString().padLeft(2, '0')}-$startMs';

      out.add(
        AudioTrack(
          id: trackId,
          filePath: src.filePath,
          title: entry.title,
          artist: chapterArtist,
          album: resolvedAlbumTitle,
          albumArtist: resolvedAlbumArtist.isNotEmpty
              ? resolvedAlbumArtist
              : null,
          discNumber: resolvedDisc,
          totalDiscs: resolvedTotalDiscs,
          trackNumber: entry.trackNumber,
          totalTracks: totalTracks,
          year: resolvedYear,
          genre: resolvedGenre,
          durationMs: chapterDurationMs,
          formatLabel: src.formatLabel,
          bitrateKbps: src.bitrateKbps,
          sampleRateHz: src.sampleRateHz,
          fileSizeBytes: src.fileSizeBytes,
          modifiedAtMs: src.modifiedAtMs,
          artworkPath: src.artworkPath,
          lyricsPath: src.lyricsPath,
          chapterStartMs: startMs,
          chapterEndMs: endMs,
          cueSheetPath: cueSheetPath,
          isAvailable: src.isAvailable,
        ),
      );
    }

    return List<AudioTrack>.unmodifiable(out);
  }

  /// Finds the 0-based index of the chapter containing [filePositionMs] inside
  /// an ordered list of virtual [chapters] sharing one physical audio stream.
  ///
  /// Returns `0` when [filePositionMs] falls before the first chapter's start
  /// (e.g., inside `INDEX 00` pregap), or `-1` when [chapters] is empty.
  static int findChapterIndexAtPosition(
    List<AudioTrack> chapters,
    int filePositionMs,
  ) {
    if (chapters.isEmpty) {
      return -1;
    }
    int matched = 0;
    for (int i = 0; i < chapters.length; i++) {
      final AudioTrack ch = chapters[i];
      final int start = ch.effectiveChapterStartMs;
      final int? end = ch.chapterEndMs;
      if (filePositionMs < start) {
        return i == 0 ? 0 : i - 1;
      }
      if (end == null || filePositionMs < end) {
        return i;
      }
      matched = i;
    }
    return matched;
  }

  static int? _parseFlexibleTimestampMs(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is num) {
      final int val = raw.round();
      return val >= 0 ? val : null;
    }
    final String text = raw.toString().trim();
    if (text.isEmpty) {
      return null;
    }
    final int? plainInt = int.tryParse(text);
    if (plainInt != null && plainInt >= 0) {
      return plainInt;
    }
    final RegExpMatch? match = RegExp(
      r'^(\d{1,3}):(\d{2})(?::(\d{2}))?(?:\.(\d{1,3}))?$',
    ).firstMatch(text);
    if (match == null) {
      return null;
    }
    final int a = int.parse(match.group(1)!);
    final int b = int.parse(match.group(2)!);
    final String? cRaw = match.group(3);
    final String? fracRaw = match.group(4);
    final int totalSeconds = cRaw != null
        ? (a * 3600) + (b * 60) + int.parse(cRaw)
        : (a * 60) + b;
    int fracMs = 0;
    if (fracRaw != null) {
      if (fracRaw.length == 1) {
        fracMs = int.parse(fracRaw) * 100;
      } else if (fracRaw.length == 2) {
        fracMs = int.parse(fracRaw) * 10;
      } else {
        fracMs = int.parse(fracRaw.substring(0, 3));
      }
    }
    return (totalSeconds * 1000) + fracMs;
  }

  static String _stripUtf8Bom(String input) {
    if (input.isNotEmpty && input.codeUnitAt(0) == 0xFEFF) {
      return input.substring(1);
    }
    return input;
  }

  static String _unquote(String raw) {
    String value = raw.trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    return value.replaceAll(r'\"', '"').trim();
  }

  static String _normalizeLooseFileName(String raw) {
    return raw
        .trim()
        .toLowerCase()
        // Normalize fullwidth / typographic punctuation common in YouTube/macOS filenames.
        .replaceAll('：', ':')
        .replaceAll('？', '?')
        .replaceAll('＂', '"')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll(RegExp(r'\s+'), ' ');
  }
}

/// Decision produced by [VirtualChapterPlaybackMath] when a physical audio
/// stream crosses a virtual chapter's end timestamp.
enum ChapterBoundaryAction {
  stayInChapter,
  gaplessAdvance,
  jumpToIndex,
  repeatCurrentChapter,
  completeQueue,
}

/// Immutable result of evaluating a virtual chapter boundary crossing.
final class ChapterBoundaryEvaluation {
  const ChapterBoundaryEvaluation({
    required this.action,
    required this.targetIndex,
    required this.chapterPositionMs,
    required this.chapterDurationMs,
  });

  final ChapterBoundaryAction action;
  final int targetIndex;
  final int chapterPositionMs;
  final int chapterDurationMs;
}

/// Pure Dart chapter playback math backing true zero-sample gapless `.cue`
/// playback across sequential chapters, shuffle, repeat modes, and seeks.
abstract final class VirtualChapterPlaybackMath {
  static const int contiguousToleranceMs = 300;

  /// Resolves the playback duration (ms) of [track], falling back to
  /// [physicalFileDurationMs] minus `chapterStartMs` for open-ended final chapters.
  static int resolveChapterDurationMs(
    AudioTrack track, {
    int physicalFileDurationMs = 0,
  }) {
    if (!track.isVirtualChapter) {
      return physicalFileDurationMs > 0
          ? physicalFileDurationMs
          : (track.durationMs ?? 0);
    }
    final int start = track.effectiveChapterStartMs;
    if (track.chapterEndMs != null && track.chapterEndMs! > start) {
      return track.chapterEndMs! - start;
    }
    if (physicalFileDurationMs > start) {
      return physicalFileDurationMs - start;
    }
    return track.durationMs ?? 0;
  }

  /// Resolves the physical stream end offset (ms) of [track], or `null` when
  /// unknown or non-virtual.
  static int? resolveChapterEndMs(
    AudioTrack track, {
    int physicalFileDurationMs = 0,
  }) {
    if (!track.isVirtualChapter) {
      return null;
    }
    final int start = track.effectiveChapterStartMs;
    if (track.chapterEndMs != null && track.chapterEndMs! > start) {
      return track.chapterEndMs;
    }
    if (physicalFileDurationMs > start) {
      return physicalFileDurationMs;
    }
    return null;
  }

  /// Converts a chapter-relative seek position (ms) into the exact physical
  /// stream position (ms) inside [track.filePath].
  static int toPhysicalPositionMs(
    AudioTrack track, {
    required int chapterRelativeMs,
    int physicalFileDurationMs = 0,
  }) {
    final int safeRelative = chapterRelativeMs < 0 ? 0 : chapterRelativeMs;
    if (!track.isVirtualChapter) {
      if (physicalFileDurationMs > 0 && safeRelative > physicalFileDurationMs) {
        return physicalFileDurationMs;
      }
      return safeRelative;
    }
    final int start = track.effectiveChapterStartMs;
    final int duration = resolveChapterDurationMs(
      track,
      physicalFileDurationMs: physicalFileDurationMs,
    );
    final int clampedRel = duration > 0
        ? safeRelative.clamp(0, duration)
        : safeRelative;
    return start + clampedRel;
  }

  /// Converts a raw physical stream position (ms) into a clamped chapter-relative
  /// position (ms) for UI progress bars, lyrics, lockscreen, and Discord RPC.
  static int toChapterRelativePositionMs(
    AudioTrack track, {
    required int physicalPositionMs,
    int physicalFileDurationMs = 0,
  }) {
    if (!track.isVirtualChapter) {
      return physicalPositionMs < 0 ? 0 : physicalPositionMs;
    }
    final int start = track.effectiveChapterStartMs;
    final int duration = resolveChapterDurationMs(
      track,
      physicalFileDurationMs: physicalFileDurationMs,
    );
    final int rel = physicalPositionMs - start;
    if (rel <= 0) {
      return 0;
    }
    if (duration > 0 && rel > duration) {
      return duration;
    }
    return rel;
  }

  /// Returns `true` when [next] immediately follows [current] inside the exact
  /// same continuous physical audio file with no gap, enabling zero-seek
  /// hardware-level gapless advancement.
  static bool areContiguousInSameFile(
    AudioTrack current,
    AudioTrack next, {
    int physicalFileDurationMs = 0,
  }) {
    if (!current.isVirtualChapter || !next.isVirtualChapter) {
      return false;
    }
    final String pathA = normalizePathSeparators(current.filePath).toLowerCase();
    final String pathB = normalizePathSeparators(next.filePath).toLowerCase();
    if (pathA != pathB) {
      return false;
    }
    final int? currentEnd = resolveChapterEndMs(
      current,
      physicalFileDurationMs: physicalFileDurationMs,
    );
    if (currentEnd == null) {
      return false;
    }
    return (next.effectiveChapterStartMs - currentEnd).abs() <=
        contiguousToleranceMs;
  }

  /// Evaluates a live [physicalPositionMs] tick for [activeIndex] inside
  /// [playlist] under [repeatModeId] (`'off'`, `'all'`, `'one'`).
  static ChapterBoundaryEvaluation evaluatePositionTick({
    required List<AudioTrack> playlist,
    required int activeIndex,
    required int physicalPositionMs,
    required int physicalFileDurationMs,
    required String repeatModeId,
  }) {
    final AudioTrack current = playlist[activeIndex];
    final int chapterDuration = resolveChapterDurationMs(
      current,
      physicalFileDurationMs: physicalFileDurationMs,
    );
    final int? chapterEnd = resolveChapterEndMs(
      current,
      physicalFileDurationMs: physicalFileDurationMs,
    );

    if (!current.isVirtualChapter ||
        chapterEnd == null ||
        physicalPositionMs < chapterEnd) {
      return ChapterBoundaryEvaluation(
        action: ChapterBoundaryAction.stayInChapter,
        targetIndex: activeIndex,
        chapterPositionMs: toChapterRelativePositionMs(
          current,
          physicalPositionMs: physicalPositionMs,
          physicalFileDurationMs: physicalFileDurationMs,
        ),
        chapterDurationMs: chapterDuration,
      );
    }

    if (repeatModeId == 'one') {
      return ChapterBoundaryEvaluation(
        action: ChapterBoundaryAction.repeatCurrentChapter,
        targetIndex: activeIndex,
        chapterPositionMs: 0,
        chapterDurationMs: chapterDuration,
      );
    }

    int? nextIndex;
    if (activeIndex + 1 < playlist.length) {
      nextIndex = activeIndex + 1;
    } else if (repeatModeId == 'all' && playlist.isNotEmpty) {
      nextIndex = 0;
    }

    if (nextIndex == null) {
      return ChapterBoundaryEvaluation(
        action: ChapterBoundaryAction.completeQueue,
        targetIndex: activeIndex,
        chapterPositionMs: chapterDuration,
        chapterDurationMs: chapterDuration,
      );
    }

    final AudioTrack nextTrack = playlist[nextIndex];
    if (areContiguousInSameFile(
      current,
      nextTrack,
      physicalFileDurationMs: physicalFileDurationMs,
    )) {
      final int nextDuration = resolveChapterDurationMs(
        nextTrack,
        physicalFileDurationMs: physicalFileDurationMs,
      );
      return ChapterBoundaryEvaluation(
        action: ChapterBoundaryAction.gaplessAdvance,
        targetIndex: nextIndex,
        chapterPositionMs: toChapterRelativePositionMs(
          nextTrack,
          physicalPositionMs: physicalPositionMs,
          physicalFileDurationMs: physicalFileDurationMs,
        ),
        chapterDurationMs: nextDuration,
      );
    }

    final int nextDuration = resolveChapterDurationMs(
      nextTrack,
      physicalFileDurationMs:
          normalizePathSeparators(nextTrack.filePath).toLowerCase() ==
              normalizePathSeparators(current.filePath).toLowerCase()
          ? physicalFileDurationMs
          : 0,
    );
    return ChapterBoundaryEvaluation(
      action: ChapterBoundaryAction.jumpToIndex,
      targetIndex: nextIndex,
      chapterPositionMs: 0,
      chapterDurationMs: nextDuration,
    );
  }
}
