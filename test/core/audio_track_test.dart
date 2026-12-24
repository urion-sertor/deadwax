import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isSupportedAudioPath', () {
    test('accepts all V1 audio formats regardless of case', () {
      const List<String> validPaths = <String>[
        r'C:\Music\track.mp3',
        r'C:\Music\track.FLAC',
        '/storage/emulated/0/Music/song.wav',
        '/music/album/01.m4a',
        'demo.aac',
        'live.ogg',
        'stream.OPUS',
        'master.alac',
      ];

      for (final String path in validPaths) {
        expect(isSupportedAudioPath(path), isTrue, reason: 'Expected valid: $path');
      }
    });

    test('rejects unsupported archives, images, docs, and malformed paths', () {
      const List<String> invalidPaths = <String>[
        r'C:\Music\nostalgia, ULTRA.zip',
        r'C:\Music\the thank yous.rtf',
        r'C:\Music\01.lrc',
        r'C:\Music\nostalcover.png',
        '.DS_Store',
        '.mp3',
        'no_extension',
        '',
        '   ',
      ];

      for (final String path in invalidPaths) {
        expect(isSupportedAudioPath(path), isFalse, reason: 'Expected invalid: $path');
      }
    });
  });

  group('deriveTitleFromFilePath & AudioTrack.fromFilePath', () {
    test('strips tagmp3_ prefix, track numbering, and slug separators', () {
      expect(
        deriveTitleFromFilePath(
          r'C:\Music\nostalgia, ULTRA\tagmp3_01-street-fighter.mp3',
        ),
        equals('Street Fighter'),
      );
      expect(
        deriveTitleFromFilePath(
          r'C:\Music\nostalgia, ULTRA\tagmp3_05-bitches-talkin_.mp3',
        ),
        equals('Bitches Talkin'),
      );
    });

    test('strips disc-track numbering while preserving mixed case and apostrophes', () {
      expect(
        deriveTitleFromFilePath(
          r'C:\Music\unreleased, MISC\1-01 Rocket Love.mp3',
        ),
        equals('Rocket Love'),
      );
      expect(
        deriveTitleFromFilePath(
          r'C:\Music\unreleased, MISC\1-12 Pyrite (Fool_s Gold).mp3',
        ),
        equals("Pyrite (Fool's Gold)"),
      );
      expect(
        deriveTitleFromFilePath(
          '/music/unreleased, MISC/2-08 Hero (feat. Mick Jones, Paul Simonon & Diplo).mp3',
        ),
        equals('Hero (feat. Mick Jones, Paul Simonon & Diplo)'),
      );
    });

    test('derives album name from parent folder and uppercase format label', () {
      final AudioTrack track = AudioTrack.fromFilePath(
        r'C:\Music\nostalgia, ULTRA\tagmp3_03-novacane.flac',
      );

      expect(track.title, equals('Novacane'));
      expect(track.artist, isEmpty);
      expect(track.album, equals('nostalgia, ULTRA'));
      expect(track.formatLabel, equals('FLAC'));
    });

    test('parses libmpv metadata JSON and enriches track ignoring blank tags', () {
      final AudioTrack base = AudioTrack.fromFilePath(
        r'C:\Music\nostalgia, ULTRA\tagmp3_04-we-all-try.mp3',
      );

      final Map<String, String> tags = AudioTrack.parseMetadataJson(
        '{"TITLE":"We All Try","ARTIST":"Frank Ocean","ALBUM":"nostalgia, ULTRA","GENRE":"   "}',
      );
      final AudioTrack enriched = base.applyRawMetadata(tags);

      expect(enriched.title, equals('We All Try'));
      expect(enriched.artist, equals('Frank Ocean'));
      expect(enriched.album, equals('nostalgia, ULTRA'));
      expect(AudioTrack.parseMetadataJson('not-json'), isEmpty);
    });
  });

  group('formatDurationMs & PlaybackSnapshot', () {
    test('formats durations cleanly with tabular padding and clamps negatives', () {
      expect(formatDurationMs(-5000), equals('00:00'));
      expect(formatDurationMs(0), equals('00:00'));
      expect(formatDurationMs(9500), equals('00:09'));
      expect(formatDurationMs(114000), equals('01:54'));
      expect(formatDurationMs(3661000), equals('1:01:01'));
    });

    test('computes clamped progress safely when duration is zero or exceeded', () {
      const PlaybackSnapshot idle = PlaybackSnapshot.idle();
      expect(idle.progress, equals(0.0));

      final PlaybackSnapshot overflow = idle.copyWith(
        positionMs: 5000,
        durationMs: 3000,
      );
      expect(overflow.progress, equals(1.0));

      final PlaybackSnapshot halfway = idle.copyWith(
        positionMs: 1500,
        durationMs: 3000,
      );
      expect(halfway.progress, closeTo(0.5, 0.0001));
    });

    test('round-trips virtual chapter fields in AudioTrack JSON serialization', () {
      const AudioTrack chapter = AudioTrack(
        id: '/music/Endless/endless.mp3#ch-02-51000',
        filePath: '/music/Endless/endless.mp3',
        title: 'At Your Best (You Are Love)',
        artist: 'Frank Ocean',
        album: 'Endless',
        trackNumber: 2,
        totalTracks: 21,
        durationMs: 320000,
        chapterStartMs: 51000,
        chapterEndMs: 371000,
        cueSheetPath: '/music/Endless/Endless.cue',
      );

      expect(chapter.isVirtualChapter, isTrue);
      expect(chapter.effectiveChapterStartMs, equals(51000));
      expect(chapter.effectiveChapterDurationMs, equals(320000));

      final AudioTrack decoded = AudioTrack.fromJson(chapter.toJson());
      expect(decoded, equals(chapter));
      expect(decoded.hashCode, equals(chapter.hashCode));
    });
  });
}
