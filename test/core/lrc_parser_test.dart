import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LrcParser (SPEC Rule 5)', () {
    test('parses [mm:ss.xx] and [mm:ss.xxx], expands multi-timestamps, sorts chronologically, and ignores headers', () {
      const String sampleLrc = '''
[ar:Example Artist]
[ti:Example Song]
[al:Example Album]
[by:Deadwax]
[00:25.125]Second verse line
[00:12.00][01:05.50]Repeated chorus line
[00:05.5]Opening line
[00:12.00]
''';

      final LrcDocument doc = LrcParser.parse(sampleLrc);

      expect(doc.isSynced, isTrue);
      expect(doc.artist, equals('Example Artist'));
      expect(doc.title, equals('Example Song'));
      expect(doc.album, equals('Example Album'));
      expect(doc.author, equals('Deadwax'));
      expect(doc.offsetMs, equals(0));
      expect(
        doc.lines,
        equals(const <LrcLine>[
          LrcLine(timestampMs: 5500, text: 'Opening line'),
          LrcLine(timestampMs: 12000, text: 'Repeated chorus line'),
          LrcLine(timestampMs: 25125, text: 'Second verse line'),
          LrcLine(timestampMs: 65500, text: 'Repeated chorus line'),
        ]),
      );
    });

    test('applies positive and negative [offset:] tags in milliseconds and clamps at 0', () {
      const String positiveOffset = '''
[offset:+500]
[00:00.20]Very early line
[00:10.00]Shifted earlier
''';
      final LrcDocument earlier = LrcParser.parse(positiveOffset);
      expect(earlier.offsetMs, equals(500));
      expect(earlier.lines[0].timestampMs, equals(0));
      expect(earlier.lines[1].timestampMs, equals(9500));

      const String negativeOffset = '''
[offset:-750]
[00:10.00]Shifted later
''';
      final LrcDocument later = LrcParser.parse(negativeOffset);
      expect(later.offsetMs, equals(-750));
      expect(later.lines[0].timestampMs, equals(10750));
    });

    test('strips enhanced inline word timestamps and handles UTF-8 BOM', () {
      const String enhanced =
          '\uFEFF[00:08.00]<00:08.00>Word <00:08.50>by <00:09.00>word';
      final LrcDocument doc = LrcParser.parse(enhanced);
      expect(doc.lines.length, equals(1));
      expect(doc.lines.first.timestampMs, equals(8000));
      expect(doc.lines.first.text, equals('Word by word'));
    });

    test('finds active lyric line index accurately via binary search', () {
      final LrcDocument doc = LrcParser.parse('''
[00:05.00]Line 0
[00:10.00]Line 1
[00:20.00]Line 2
''');

      expect(doc.activeLineIndexAt(0), equals(-1));
      expect(doc.activeLineIndexAt(4999), equals(-1));
      expect(doc.activeLineIndexAt(5000), equals(0));
      expect(doc.activeLineIndexAt(9999), equals(0));
      expect(doc.activeLineIndexAt(10000), equals(1));
      expect(doc.activeLineIndexAt(19999), equals(1));
      expect(doc.activeLineIndexAt(20000), equals(2));
      expect(doc.activeLineIndexAt(99999), equals(2));
    });

    test('parses static plain text lyrics cleanly as unsynced', () {
      final LrcDocument doc = LrcParser.parsePlainText(
        '\nFirst line\nSecond line\n\n',
      );
      expect(doc.isSynced, isFalse);
      expect(doc.lines.length, equals(2));
      expect(doc.lines[0].text, equals('First line'));
      expect(doc.lines[1].text, equals('Second line'));
      expect(doc.activeLineIndexAt(10000), equals(-1));
    });
  });
}
