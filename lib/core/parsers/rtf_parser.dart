import 'dart:convert';

final class _RtfGroupState {
  _RtfGroupState({
    required this.skipGroup,
    required this.ucCount,
  });

  bool skipGroup;
  int ucCount;

  _RtfGroupState clone() => _RtfGroupState(
    skipGroup: skipGroup,
    ucCount: ucCount,
  );
}

/// Pure Dart RTF-to-plain-text extractor for album Liner Notes (SPEC.md Rule 6).
///
/// Strips metadata destinations (`{\fonttbl...}`, `{\colortbl...}`, `{\*\...}`),
/// control words (`\pard`, `\fs26`, `\cf0`), and decodes line breaks, Unicode
/// escapes (`\uN`), and Windows-1252 / UTF-8 hexadecimal escapes (`\'xx`).
abstract final class RtfParser {
  static const Set<String> _ignoredDestinations = <String>{
    'fonttbl',
    'colortbl',
    'expandedcolortbl',
    'stylesheet',
    'info',
    'pict',
    'object',
    'objdata',
    'header',
    'headerl',
    'headerr',
    'headerf',
    'footer',
    'footerl',
    'footerr',
    'footerf',
    'footnote',
    'listtable',
    'listoverridetable',
    'revtbl',
    'rsidtbl',
    'generator',
    'mmathpr',
    'xmlnstbl',
    'themedata',
    'colorschememapping',
    'datastore',
    'latentstyles',
    'fldinst',
    'panose',
    'blipuid',
    'author',
    'operator',
    'title',
    'subject',
    'company',
  };

  /// Windows-1252 mapping for bytes `0x80..0x9F`.
  static const List<int> _cp1252HighTable = <int>[
    0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021,
    0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
    0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
  ];

  /// Extracts clean, readable plain text from an RTF document string.
  ///
  /// If [rawContent] does not start with an RTF header (`{\rtf`), it is
  /// returned cleanly normalized as plain text.
  static String toPlainText(String rawContent) {
    String source = rawContent;
    if (source.startsWith('\uFEFF')) {
      source = source.substring(1);
    }
    final String trimmedStart = source.trimLeft();
    if (trimmedStart.isEmpty) {
      return '';
    }
    if (!trimmedStart.startsWith(r'{\rtf')) {
      return _normalizeOutput(source);
    }

    final StringBuffer out = StringBuffer();
    final List<_RtfGroupState> stack = <_RtfGroupState>[
      _RtfGroupState(skipGroup: false, ucCount: 1),
    ];

    int codePage = 1252;
    int i = 0;
    final int len = source.length;
    final List<int> pendingHexBytes = <int>[];

    void flushHexBytes() {
      if (pendingHexBytes.isEmpty) {
        return;
      }
      if (!stack.last.skipGroup) {
        if (codePage == 65001) {
          out.write(utf8.decode(pendingHexBytes, allowMalformed: true));
        } else {
          for (final int byte in pendingHexBytes) {
            out.writeCharCode(_decodeCp1252(byte));
          }
        }
      }
      pendingHexBytes.clear();
    }

    while (i < len) {
      final int unit = source.codeUnitAt(i);

      if (unit == 0x7B /* { */) {
        flushHexBytes();
        stack.add(stack.last.clone());
        i++;
        continue;
      }

      if (unit == 0x7D /* } */) {
        flushHexBytes();
        if (stack.length > 1) {
          stack.removeLast();
        }
        i++;
        continue;
      }

      if (unit == 0x0D /* \r */ || unit == 0x0A /* \n */) {
        // Unescaped CR/LF inside RTF source is layout noise, not a line break.
        flushHexBytes();
        i++;
        continue;
      }

      if (unit == 0x5C /* \ */) {
        if (i + 1 >= len) {
          break;
        }
        final int next = source.codeUnitAt(i + 1);

        // Hex escape: \'xx (collect consecutive bytes for CP1252 or UTF-8).
        if (next == 0x27 /* ' */) {
          if (i + 3 < len) {
            final int? byte = int.tryParse(
              source.substring(i + 2, i + 4),
              radix: 16,
            );
            if (byte != null) {
              pendingHexBytes.add(byte);
              i += 4;
              continue;
            }
          }
          i += 2;
          continue;
        }

        flushHexBytes();

        // Escaped literal characters: \\, \{, \}
        if (next == 0x5C || next == 0x7B || next == 0x7D) {
          if (!stack.last.skipGroup) {
            out.writeCharCode(next);
          }
          i += 2;
          continue;
        }

        // Ignorable destination marker: \*
        if (next == 0x2A /* * */) {
          stack.last.skipGroup = true;
          i += 2;
          continue;
        }

        // Escaped newline (`\<CR>` or `\<LF>`) acts as `\par`.
        if (next == 0x0D || next == 0x0A) {
          if (!stack.last.skipGroup) {
            out.write('\n');
          }
          i += 2;
          if (next == 0x0D && i < len && source.codeUnitAt(i) == 0x0A) {
            i++;
          }
          continue;
        }

        // Non-breaking space (`\~`), non-breaking hyphen (`\_`), soft hyphen (`\-`).
        if (next == 0x7E /* ~ */) {
          if (!stack.last.skipGroup) {
            out.write(' ');
          }
          i += 2;
          continue;
        }
        if (next == 0x5F /* _ */) {
          if (!stack.last.skipGroup) {
            out.write('-');
          }
          i += 2;
          continue;
        }
        if (next == 0x2D /* - */) {
          i += 2;
          continue;
        }

        // Control word: \[a-zA-Z]+(-?[0-9]+)?[ ]?
        if (_isAsciiLetter(next)) {
          final int wordStart = i + 1;
          int cursor = wordStart;
          while (cursor < len && _isAsciiLetter(source.codeUnitAt(cursor))) {
            cursor++;
          }
          final String word = source.substring(wordStart, cursor).toLowerCase();

          int? param;
          final int paramStart = cursor;
          if (cursor < len && source.codeUnitAt(cursor) == 0x2D /* - */) {
            cursor++;
          }
          final int digitsStart = cursor;
          while (cursor < len && _isAsciiDigit(source.codeUnitAt(cursor))) {
            cursor++;
          }
          if (cursor > digitsStart) {
            param = int.tryParse(source.substring(paramStart, cursor));
          } else {
            cursor = paramStart;
          }

          // Consume single optional space delimiter after control word.
          if (cursor < len && source.codeUnitAt(cursor) == 0x20 /* space */) {
            cursor++;
          }

          i = cursor;

          if (_ignoredDestinations.contains(word)) {
            stack.last.skipGroup = true;
            continue;
          }

          switch (word) {
            case 'ansicpg':
              if (param != null && param > 0) {
                codePage = param;
              }
            case 'uc':
              if (param != null && param >= 0) {
                stack.last.ucCount = param;
              }
            case 'u':
              if (param != null) {
                if (!stack.last.skipGroup) {
                  final int codeUnit = param < 0 ? param + 65536 : param;
                  if (codeUnit > 0 && codeUnit <= 0x10FFFF) {
                    out.writeCharCode(codeUnit);
                  }
                }
                i = _skipFallbackChars(source, i, stack.last.ucCount);
              }
            case 'par' || 'line':
              if (!stack.last.skipGroup) {
                out.write('\n');
              }
            case 'tab':
              if (!stack.last.skipGroup) {
                out.write('\t');
              }
            case 'emdash':
              if (!stack.last.skipGroup) {
                out.write('—');
              }
            case 'endash':
              if (!stack.last.skipGroup) {
                out.write('–');
              }
            case 'lquote' || 'rquote':
              if (!stack.last.skipGroup) {
                out.write("'");
              }
            case 'ldblquote' || 'rdblquote':
              if (!stack.last.skipGroup) {
                out.write('"');
              }
            case 'bullet':
              if (!stack.last.skipGroup) {
                out.write('•');
              }
            default:
              // Styling/layout control words are intentionally discarded.
              break;
          }
          continue;
        }

        // Unknown control symbol: skip both backslash and symbol.
        i += 2;
        continue;
      }

      flushHexBytes();
      if (!stack.last.skipGroup) {
        out.writeCharCode(unit);
      }
      i++;
    }

    flushHexBytes();
    return _normalizeOutput(out.toString());
  }

  static int _skipFallbackChars(String source, int startIndex, int count) {
    int cursor = startIndex;
    int remaining = count;
    final int len = source.length;
    while (remaining > 0 && cursor < len) {
      final int ch = source.codeUnitAt(cursor);
      if (ch == 0x7B /* { */ || ch == 0x7D /* } */) {
        break;
      }
      if (ch == 0x5C /* \ */ &&
          cursor + 3 < len &&
          source.codeUnitAt(cursor + 1) == 0x27 /* ' */) {
        cursor += 4;
      } else {
        cursor++;
      }
      remaining--;
    }
    return cursor;
  }

  static int _decodeCp1252(int byte) {
    if (byte >= 0x80 && byte <= 0x9F) {
      return _cp1252HighTable[byte - 0x80];
    }
    return byte;
  }

  static bool _isAsciiLetter(int codeUnit) =>
      (codeUnit >= 0x41 && codeUnit <= 0x5A) ||
      (codeUnit >= 0x61 && codeUnit <= 0x7A);

  static bool _isAsciiDigit(int codeUnit) =>
      codeUnit >= 0x30 && codeUnit <= 0x39;

  static String _normalizeOutput(String raw) {
    final String normalizedLineBreaks = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final List<String> lines = normalizedLineBreaks
        .split('\n')
        .map((String line) => line.replaceFirst(RegExp(r'[ \t]+$'), ''))
        .toList();
    return lines
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }
}
