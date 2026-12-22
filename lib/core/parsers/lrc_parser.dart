/// A single synchronized or static lyric line parsed from an `.lrc` or `.txt` file.
final class LrcLine {
  const LrcLine({
    required this.timestampMs,
    required this.text,
  });

  final int timestampMs;
  final String text;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is LrcLine &&
        other.timestampMs == timestampMs &&
        other.text == text;
  }

  @override
  int get hashCode => Object.hash(timestampMs, text);

  @override
  String toString() => 'LrcLine(timestampMs: $timestampMs, text: "$text")';
}

/// Parsed lyric document supporting synchronized `.lrc` and plain `.txt` lyrics.
final class LrcDocument {
  LrcDocument({
    required List<LrcLine> lines,
    this.title,
    this.artist,
    this.album,
    this.author,
    this.offsetMs = 0,
    this.isSynced = true,
  }) : lines = List<LrcLine>.unmodifiable(lines);

  factory LrcDocument.empty() => LrcDocument(
    lines: const <LrcLine>[],
    isSynced: false,
  );

  final List<LrcLine> lines;
  final String? title;
  final String? artist;
  final String? album;
  final String? author;
  final int offsetMs;
  final bool isSynced;

  bool get isEmpty => lines.isEmpty;
  bool get isNotEmpty => lines.isNotEmpty;

  /// Returns the index of the active lyric line at [positionMs], or `-1` if
  /// lyrics are unsynced, empty, or playback has not reached the first line.
  int activeLineIndexAt(int positionMs) {
    if (!isSynced || lines.isEmpty || positionMs < lines.first.timestampMs) {
      return -1;
    }

    int low = 0;
    int high = lines.length - 1;
    int result = 0;
    while (low <= high) {
      final int mid = (low + high) >>> 1;
      if (lines[mid].timestampMs <= positionMs) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }
}

final class _IndexedLrcEntry {
  const _IndexedLrcEntry({
    required this.timestampMs,
    required this.order,
    required this.text,
  });

  final int timestampMs;
  final int order;
  final String text;
}

/// Pure Dart parser for synchronized `.lrc` and static `.txt` lyrics (SPEC.md Rule 5).
abstract final class LrcParser {
  static final RegExp _timestampPattern = RegExp(
    r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );

  static final RegExp _headerTagPattern = RegExp(
    r'^\[([a-zA-Z]+):(.*)\]$',
  );

  static final RegExp _enhancedInlineTimestampPattern = RegExp(
    r'<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>',
  );

  /// Parses `.lrc` content into a chronologically ordered [LrcDocument].
  ///
  /// Standard LRC `[offset:+/-ms]` semantics are applied: positive offset shifts
  /// lyrics earlier (`effectiveMs = max(0, rawMs - offsetMs)`), while negative
  /// offset delays them.
  static LrcDocument parse(String rawContent) {
    final String cleaned = _stripBom(rawContent);
    if (cleaned.trim().isEmpty) {
      return LrcDocument.empty();
    }

    final List<String> rawLines = cleaned.split(RegExp(r'\r?\n|\r'));

    String? title;
    String? artist;
    String? album;
    String? author;
    int offsetMs = 0;

    // Pass 1: collect metadata headers so [offset:] applies even if declared later.
    for (final String rawLine in rawLines) {
      final String trimmed = rawLine.trim();
      if (trimmed.isEmpty || _timestampPattern.hasMatch(trimmed)) {
        continue;
      }
      final RegExpMatch? headerMatch = _headerTagPattern.firstMatch(trimmed);
      if (headerMatch == null) {
        continue;
      }
      final String tag = headerMatch.group(1)!.toLowerCase();
      final String value = headerMatch.group(2)!.trim();
      if (value.isEmpty) {
        continue;
      }
      switch (tag) {
        case 'ti':
          title = value;
        case 'ar':
          artist = value;
        case 'al':
          album = value;
        case 'by':
          author = value;
        case 'offset':
          final int? parsedOffset = int.tryParse(value);
          if (parsedOffset != null) {
            offsetMs = parsedOffset;
          }
      }
    }

    // Pass 2: collect all timestamped lyric entries.
    final List<_IndexedLrcEntry> entries = <_IndexedLrcEntry>[];
    int orderCounter = 0;

    for (final String rawLine in rawLines) {
      final String trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      final List<RegExpMatch> matches = _timestampPattern
          .allMatches(trimmed)
          .toList();
      if (matches.isEmpty) {
        continue;
      }

      // Remove all timestamp tags from the line to isolate the lyric text.
      final String text = trimmed
          .replaceAll(_timestampPattern, '')
          .replaceAll(_enhancedInlineTimestampPattern, '')
          .trim();
      if (text.isEmpty) {
        continue;
      }

      for (final RegExpMatch match in matches) {
        final int minutes = int.parse(match.group(1)!);
        final int seconds = int.parse(match.group(2)!);
        final String? rawFraction = match.group(3);
        final int fractionMs = _parseFractionMs(rawFraction);

        final int rawTimestampMs = (minutes * 60 + seconds) * 1000 + fractionMs;
        final int adjustedMs = rawTimestampMs - offsetMs;
        final int clampedMs = adjustedMs < 0 ? 0 : adjustedMs;

        entries.add(
          _IndexedLrcEntry(
            timestampMs: clampedMs,
            order: orderCounter++,
            text: text,
          ),
        );
      }
    }

    if (entries.isEmpty) {
      // Fallback to static plain text if the file contains non-header lyrics.
      final List<String> plainLines = rawLines
          .map((String l) => l.trim())
          .where(
            (String l) => l.isNotEmpty && !_headerTagPattern.hasMatch(l),
          )
          .toList();
      if (plainLines.isEmpty) {
        return LrcDocument(
          lines: const <LrcLine>[],
          title: title,
          artist: artist,
          album: album,
          author: author,
          offsetMs: offsetMs,
          isSynced: false,
        );
      }
      return LrcDocument(
        lines: plainLines
            .map((String line) => LrcLine(timestampMs: 0, text: line))
            .toList(),
        title: title,
        artist: artist,
        album: album,
        author: author,
        offsetMs: offsetMs,
        isSynced: false,
      );
    }

    entries.sort((_IndexedLrcEntry a, _IndexedLrcEntry b) {
      final int tsCompare = a.timestampMs.compareTo(b.timestampMs);
      if (tsCompare != 0) {
        return tsCompare;
      }
      return a.order.compareTo(b.order);
    });

    return LrcDocument(
      lines: entries
          .map(
            (_IndexedLrcEntry entry) => LrcLine(
              timestampMs: entry.timestampMs,
              text: entry.text,
            ),
          )
          .toList(),
      title: title,
      artist: artist,
      album: album,
      author: author,
      offsetMs: offsetMs,
    );
  }

  /// Parses static `.txt` lyrics into an unsynced [LrcDocument].
  static LrcDocument parsePlainText(String rawContent) {
    final String cleaned = _stripBom(rawContent);
    if (cleaned.trim().isEmpty) {
      return LrcDocument.empty();
    }

    final List<String> rawLines = cleaned.split(RegExp(r'\r?\n|\r'));
    int start = 0;
    int end = rawLines.length - 1;
    while (start <= end && rawLines[start].trim().isEmpty) {
      start++;
    }
    while (end >= start && rawLines[end].trim().isEmpty) {
      end--;
    }

    final List<LrcLine> lines = <LrcLine>[];
    for (int i = start; i <= end; i++) {
      lines.add(LrcLine(timestampMs: 0, text: rawLines[i].trimRight()));
    }

    return LrcDocument(
      lines: lines,
      isSynced: false,
    );
  }

  static int _parseFractionMs(String? rawFraction) {
    if (rawFraction == null || rawFraction.isEmpty) {
      return 0;
    }
    final int value = int.parse(rawFraction);
    return switch (rawFraction.length) {
      1 => value * 100,
      2 => value * 10,
      _ => value,
    };
  }

  static String _stripBom(String content) {
    if (content.startsWith('\uFEFF')) {
      return content.substring(1);
    }
    return content;
  }
}
