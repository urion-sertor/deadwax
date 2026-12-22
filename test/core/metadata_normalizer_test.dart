import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('File filtering and ignored artifacts (SPEC Rule 1)', () {
    test('ignores archives, OS junk files, and macOS AppleDouble files', () {
      const List<String> ignored = <String>[
        r'C:\Music\nostalgia, ULTRA.zip',
        r'C:\Music\archive.rar',
        r'C:\Music\backup.7z',
        '/music/.DS_Store',
        r'C:\Music\Thumbs.db',
        r'C:\Music\desktop.ini',
        '/music/._01-track.mp3',
        '',
      ];

      for (final String path in ignored) {
        expect(isIgnoredFilePath(path), isTrue, reason: 'Should ignore: $path');
        expect(
          isSupportedAudioPath(path),
          isFalse,
          reason: 'Ignored file must not be audio: $path',
        );
      }
    });

    test('identifies supported image, lyrics, and liner note extensions', () {
      expect(isSupportedImagePath('/album/nostalcover.png'), isTrue);
      expect(isSupportedImagePath('/album/COVER.JPG'), isTrue);
      expect(isSupportedImagePath('/album/front.webp'), isTrue);
      expect(isSupportedImagePath('/album/track.mp3'), isFalse);

      expect(isSupportedLrcPath('/album/01-intro.lrc'), isTrue);
      expect(isSupportedLrcPath('/album/01-intro.LRC'), isTrue);
      expect(isSupportedLrcPath('/album/01-intro.txt'), isFalse);

      expect(
        isSupportedLinerNotePath('/album/the thank yous (Autosaved) (1).rtf'),
        isTrue,
      );
      expect(isSupportedLinerNotePath('/album/credits.md'), isTrue);
      expect(isSupportedLinerNotePath('/album/notes.txt'), isTrue);
      expect(isSupportedLinerNotePath('/album/archive.zip'), isFalse);
    });
  });

  group('Empty & dirty metadata normalization (SPEC Rule 2)', () {
    test('normalizes blank TYER/TDRC to null and never 0 or fabricated 1970', () {
      expect(normalizeYear(null), isNull);
      expect(normalizeYear(''), isNull);
      expect(normalizeYear('   '), isNull);
      expect(normalizeYear('\u0000'), isNull);
      expect(normalizeYear('0'), isNull);
      expect(normalizeYear('0000'), isNull);
      expect(normalizeYear('invalid'), isNull);

      expect(normalizeYear('2011'), equals(2011));
      expect(normalizeYear('2013-07-10'), equals(2013));
      expect(normalizeYear('2016/08/19'), equals(2016));
      expect(normalizeYear('1970'), equals(1970));
    });

    test('normalizes blank or placeholder TCON to null and decodes ID3v1 codes', () {
      expect(normalizeGenre(null), isNull);
      expect(normalizeGenre(''), isNull);
      expect(normalizeGenre('   '), isNull);
      expect(normalizeGenre('Unknown Genre'), isNull);
      expect(normalizeGenre('unknown'), isNull);
      expect(normalizeGenre('None'), isNull);
      expect(normalizeGenre('255'), isNull);

      expect(normalizeGenre('R&B/Soul'), equals('R&B/Soul'));
      expect(normalizeGenre('(14)'), equals('R&B'));
      expect(normalizeGenre('(17)Rock'), equals('Rock'));
      expect(normalizeGenre('(14) R&B/Soul'), equals('R&B/Soul'));
      expect(normalizeGenre('17'), equals('Rock'));
      expect(normalizeGenre('(RX)'), equals('Remix'));
    });

    test('parses TRCK and TPOS fraction formats cleanly', () {
      expect(
        parseFractionTag('1/1'),
        equals(const ParsedFraction(index: 1, total: 1)),
      );
      expect(
        parseFractionTag('2/2'),
        equals(const ParsedFraction(index: 2, total: 2)),
      );
      expect(
        parseFractionTag('03/14'),
        equals(const ParsedFraction(index: 3, total: 14)),
      );
      expect(
        parseFractionTag('2 of 3'),
        equals(const ParsedFraction(index: 2, total: 3)),
      );
      expect(
        parseFractionTag('7'),
        equals(const ParsedFraction(index: 7)),
      );
      expect(parseFractionTag('0/0'), equals(const ParsedFraction()));
      expect(parseFractionTag(''), equals(const ParsedFraction()));
    });

    test('AudioTrack.applyRawMetadata normalizes empty TYER/TCON to null', () {
      final AudioTrack base = AudioTrack.fromFilePath(
        r'C:\Music\nostalgia, ULTRA\tagmp3_01-street-fighter.mp3',
      );
      final AudioTrack enriched = base.applyRawMetadata(const <String, String>{
        'TIT2': 'Street Fighter',
        'TPE1': 'Frank Ocean',
        'TALB': 'nostalgia, ULTRA',
        'TYER': '',
        'TCON': '',
        'TRCK': '1',
      });

      expect(enriched.title, equals('Street Fighter'));
      expect(enriched.artist, equals('Frank Ocean'));
      expect(enriched.album, equals('nostalgia, ULTRA'));
      expect(enriched.trackNumber, equals(1));
      expect(enriched.year, isNull);
      expect(enriched.genre, isNull);
    });
  });

  group('Filename and folder hints (SPEC Rules 2 & 3)', () {
    test('extracts disc and track numbers without stripping numeric titles like "4 Tears"', () {
      final ParsedFileNameHints fourTears = parseFileNameHints(
        r'C:\Music\unreleased, MISC\1-08 4 Tears.mp3',
      );
      expect(fourTears.discNumber, equals(1));
      expect(fourTears.trackNumber, equals(8));
      expect(fourTears.title, equals('4 Tears'));

      final ParsedFileNameHints disc2 = parseFileNameHints(
        r'C:\Music\unreleased, MISC\2-18 At Your Best (You Are Love).mp3',
      );
      expect(disc2.discNumber, equals(2));
      expect(disc2.trackNumber, equals(18));
      expect(disc2.title, equals('At Your Best (You Are Love)'));

      final ParsedFileNameHints tagmp3 = parseFileNameHints(
        r'C:\Music\nostalgia, ULTRA\tagmp3_03-novacane.mp3',
      );
      expect(tagmp3.discNumber, isNull);
      expect(tagmp3.trackNumber, equals(3));
      expect(tagmp3.title, equals('Novacane'));
    });

    test('detects multi-disc subfolders and collapses album folder path', () {
      expect(detectDiscNumberFromFolderName('Disc 1'), equals(1));
      expect(detectDiscNumberFromFolderName('CD 02'), equals(2));
      expect(detectDiscNumberFromFolderName('Disk2'), equals(2));
      expect(detectDiscNumberFromFolderName('nostalgia, ULTRA'), isNull);

      expect(
        deriveAlbumFolderPath('/music/Double Album/Disc 2/01 Intro.flac'),
        equals('/music/Double Album'),
      );
      expect(
        deriveAlbumNameFromFilePath('/music/Double Album/Disc 2/01 Intro.flac'),
        equals('Double Album'),
      );
      final ParsedFileNameHints fromDiscSubfolder = parseFileNameHints(
        '/music/Double Album/CD 2/04 Finale.flac',
      );
      expect(fromDiscSubfolder.discNumber, equals(2));
      expect(fromDiscSubfolder.trackNumber, equals(4));
      expect(fromDiscSubfolder.title, equals('Finale'));
    });

    test('cleans autosaved liner note filenames into readable titles', () {
      expect(
        deriveLinerNoteTitle(
          r'C:\Music\nostalgia, ULTRA\the thank yous (Autosaved) (1).rtf',
        ),
        equals('the thank yous'),
      );
      expect(
        deriveLinerNoteTitle('/music/Album/Liner Notes.md'),
        equals('Liner Notes'),
      );
    });
  });
}
