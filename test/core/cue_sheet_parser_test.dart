import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Chapter sheet path classification', () {
    test('recognizes .cue and explicit chapters.json / chapters.txt without colliding with liner notes', () {
      expect(isSupportedCuePath('/music/Endless/Endless.cue'), isTrue);
      expect(isSupportedCuePath('/music/Endless/ENDLESS.CUE'), isTrue);
      expect(isSupportedCuePath('/music/Endless/notes.txt'), isFalse);

      expect(isSupportedChapterSheetPath('/music/Endless/Endless.cue'), isTrue);
      expect(
        isSupportedChapterSheetPath('/music/Endless/chapters.json'),
        isTrue,
      );
      expect(
        isSupportedChapterSheetPath('/music/Endless/album.chapters.json'),
        isTrue,
      );
      expect(
        isSupportedChapterSheetPath('/music/Endless/chapters.txt'),
        isTrue,
      );
      expect(
        isSupportedChapterSheetPath('/music/Endless/mix.chapters.txt'),
        isTrue,
      );

      // Normal liner notes / static lyrics must NEVER be treated as chapter sheets.
      expect(
        isSupportedChapterSheetPath('/music/nu/the thank yous.rtf'),
        isFalse,
      );
      expect(
        isSupportedChapterSheetPath('/music/nu/liner_notes.txt'),
        isFalse,
      );
      expect(
        isSupportedChapterSheetPath('/music/nu/01-novacane.txt'),
        isFalse,
      );

      // And chapter files must NEVER be treated as album liner notes.
      expect(isSupportedLinerNotePath('/music/Endless/chapters.txt'), isFalse);
      expect(
        isSupportedLinerNotePath('/music/Endless/album.chapters.txt'),
        isFalse,
      );
      expect(isSupportedLinerNotePath('/music/Endless/Endless.cue'), isFalse);
      expect(isSupportedLinerNotePath('/music/nu/liner_notes.txt'), isTrue);
      expect(
        isSupportedLinerNotePath('/music/nu/the thank yous.rtf'),
        isTrue,
      );
    });
  });

  group('CueSheetParser.parseCue', () {
    test('parses standard CUE with INDEX 00 pregap vs INDEX 01 start, REM tags, and CD frames', () {
      const String cueText = '\uFEFF'
          'REM GENRE "R&B/Soul"\n'
          'REM DATE 2016\n'
          'PERFORMER "Frank Ocean"\n'
          'TITLE "Endless"\n'
          'FILE "FRANK OCEAN - ENDLESS： VISUAL ALBUM [2018].mp3" MP3\n'
          '  TRACK 01 AUDIO\n'
          '    TITLE "Device Control"\n'
          '    PERFORMER "Frank Ocean"\n'
          '    INDEX 00 00:00:00\n'
          '    INDEX 01 00:28:00\n'
          '  TRACK 02 AUDIO\n'
          '    TITLE "At Your Best (You Are Love)"\n'
          '    PERFORMER "Frank Ocean"\n'
          '    INDEX 01 00:51:00\n'
          '  TRACK 03 AUDIO\n'
          '    TITLE "Alabama"\n'
          '    INDEX 01 06:11:37\n'
          '  TRACK 04 MODE1/2352\n'
          '    TITLE "Data Track Ignored"\n'
          '    INDEX 01 10:00:00\n'
          '  TRACK 05 AUDIO\n'
          '    TITLE "Device Control (Reprise)"\n'
          '    INDEX 01 38:43:00\n';

      final CueSheet sheet = CueSheetParser.parseCue(cueText);

      expect(sheet.title, equals('Endless'));
      expect(sheet.performer, equals('Frank Ocean'));
      expect(sheet.year, equals(2016));
      expect(sheet.genre, equals('R&B/Soul'));
      expect(
        sheet.primaryFileName,
        equals('FRANK OCEAN - ENDLESS： VISUAL ALBUM [2018].mp3'),
      );
      expect(sheet.tracks.length, equals(4));

      // Track 01 starts at INDEX 01 (00:28), leaving INDEX 00 (00:00) outside.
      expect(sheet.tracks[0].trackNumber, equals(1));
      expect(sheet.tracks[0].title, equals('Device Control'));
      expect(sheet.tracks[0].pregapStartMs, equals(0));
      expect(sheet.tracks[0].startMs, equals(28000));

      expect(sheet.tracks[1].trackNumber, equals(2));
      expect(sheet.tracks[1].startMs, equals(51000));

      // 06:11:37 -> 371000 + round(37 * 1000 / 75) = 371493 ms.
      expect(sheet.tracks[2].trackNumber, equals(3));
      expect(sheet.tracks[2].startMs, equals(371493));
      expect(sheet.tracks[2].performer, isNull);

      // Non-AUDIO MODE1 track was ignored; track 05 preserved.
      expect(sheet.tracks[3].trackNumber, equals(5));
      expect(sheet.tracks[3].title, equals('Device Control (Reprise)'));
      expect(sheet.tracks[3].startMs, equals((38 * 60 + 43) * 1000));
    });

    test('supports cues over 60 minutes (e.g. 74:12:00) and falls back to INDEX 00 if INDEX 01 absent', () {
      const String cueText = '''
TITLE "Long Live Set"
FILE "set.flac" WAVE
  TRACK 01 AUDIO
    TITLE "Intro"
    INDEX 00 00:00:00
  TRACK 02 AUDIO
    TITLE "Encore"
    INDEX 01 74:12:15
''';
      final CueSheet sheet = CueSheetParser.parseCue(cueText);
      expect(sheet.tracks.length, equals(2));
      expect(sheet.tracks[0].startMs, equals(0));
      expect(sheet.tracks[1].startMs, equals((74 * 60 + 12) * 1000 + 200));
    });
  });

  group('CueSheetParser.matchReferencedAudioPath & buildVirtualTracks', () {
    test('matches exact, fullwidth-colon variant, transcoded extension, and single-file fallback', () {
      const List<String> files = <String>[
        r'F:\Music\Endless\FRANK OCEAN - ENDLESS： VISUAL ALBUM [2018].mp3',
      ];

      expect(
        CueSheetParser.matchReferencedAudioPath(
          referencedFileName: 'FRANK OCEAN - ENDLESS： VISUAL ALBUM [2018].mp3',
          availableAudioPaths: files,
        ),
        equals(files.first),
      );

      // ASCII colon vs fullwidth colon in filename.
      expect(
        CueSheetParser.matchReferencedAudioPath(
          referencedFileName: 'FRANK OCEAN - ENDLESS: VISUAL ALBUM [2018].mp3',
          availableAudioPaths: files,
        ),
        equals(files.first),
      );

      // Transcoded extension (.wav referenced in cue, .flac on disk).
      const List<String> multiFiles = <String>[
        '/music/Album/SideA.flac',
        '/music/Album/SideB.flac',
      ];
      expect(
        CueSheetParser.matchReferencedAudioPath(
          referencedFileName: 'SideB.wav',
          availableAudioPaths: multiFiles,
          allowSingleFileFallback: false,
        ),
        equals('/music/Album/SideB.flac'),
      );

      // Single-file fallback when filename was renamed by user.
      expect(
        CueSheetParser.matchReferencedAudioPath(
          referencedFileName: 'original_rip.wav',
          availableAudioPaths: files,
        ),
        equals(files.first),
      );
    });

    test('expands virtual tracks with exact (startMs, endMs) ranges and groups into one Endless album', () {
      const String cueText = '''
REM GENRE "R&B/Soul"
REM DATE 2016
PERFORMER "Frank Ocean"
TITLE "Endless"
FILE "endless.mp3" MP3
  TRACK 01 AUDIO
    TITLE "Device Control"
    INDEX 00 00:00:00
    INDEX 01 00:28:00
  TRACK 02 AUDIO
    TITLE "At Your Best (You Are Love)"
    INDEX 01 00:51:00
  TRACK 03 AUDIO
    TITLE "Device Control (Reprise)"
    INDEX 01 38:43:00
''';
      final CueSheet sheet = CueSheetParser.parseCue(cueText);
      const AudioTrack source = AudioTrack(
        id: r'F:\Music\Endless\endless.mp3',
        filePath: r'F:\Music\Endless\endless.mp3',
        title: 'FRANK OCEAN - ENDLESS',
        artist: '',
        album: 'Endless',
        durationMs: 2752000, // 45:52
        formatLabel: 'MP3',
        bitrateKbps: 210,
        sampleRateHz: 44100,
      );

      final List<AudioTrack> virtualTracks = CueSheetParser.buildVirtualTracks(
        sheet: sheet,
        cueSheetPath: r'F:\Music\Endless\Endless.cue',
        sourceTrack: source,
      );

      expect(virtualTracks.length, equals(3));

      expect(virtualTracks[0].isVirtualChapter, isTrue);
      expect(virtualTracks[0].chapterStartMs, equals(28000));
      expect(virtualTracks[0].chapterEndMs, equals(51000));
      expect(virtualTracks[0].durationMs, equals(23000));
      expect(virtualTracks[0].effectiveChapterDurationMs, equals(23000));
      expect(virtualTracks[0].formatLabel, equals('MP3'));
      expect(virtualTracks[0].bitrateKbps, equals(210));

      expect(virtualTracks[1].chapterStartMs, equals(51000));
      expect(virtualTracks[1].chapterEndMs, equals(2323000));
      expect(virtualTracks[1].durationMs, equals(2272000));

      expect(virtualTracks[2].chapterStartMs, equals(2323000));
      expect(virtualTracks[2].chapterEndMs, equals(2752000));
      expect(virtualTracks[2].durationMs, equals(429000));

      // All virtual track IDs must be unique even though they share filePath.
      expect(
        virtualTracks.map((AudioTrack t) => t.id).toSet().length,
        equals(3),
      );

      // Grouping through AlbumGrouper creates exactly 1 album resolved to Endless skin.
      final List<Album> albums = AlbumGrouper.group(
        tracks: virtualTracks
            .map(
              (AudioTrack t) => ScannedTrackInput(
                track: t,
                albumFolderPath: r'F:\Music\Endless',
              ),
            )
            .toList(),
      );

      expect(albums.length, equals(1));
      expect(albums.first.title, equals('Endless'));
      expect(albums.first.artist, equals('Frank Ocean'));
      expect(albums.first.resolvedSkinId, equals(AlbumSkinId.endless));
      expect(albums.first.isSingleFileCueAlbum, isTrue);
      expect(albums.first.trackCount, equals(3));

      // Chapter index lookup by raw file position.
      expect(
        CueSheetParser.findChapterIndexAtPosition(virtualTracks, 5000),
        equals(0),
      );
      expect(
        CueSheetParser.findChapterIndexAtPosition(virtualTracks, 28000),
        equals(0),
      );
      expect(
        CueSheetParser.findChapterIndexAtPosition(virtualTracks, 51000),
        equals(1),
      );
      expect(
        CueSheetParser.findChapterIndexAtPosition(virtualTracks, 2323000),
        equals(2),
      );
      expect(
        CueSheetParser.findChapterIndexAtPosition(virtualTracks, 2900000),
        equals(2),
      );
    });
  });

  group('CueSheetParser explicit JSON & TXT chapter sheets', () {
    test('parses chapters.json with numeric ms and mm:ss strings', () {
      const String jsonContent = '''
{
  "title": "Endless",
  "artist": "Frank Ocean",
  "year": 2016,
  "file": "endless.flac",
  "chapters": [
    { "track": 1, "title": "Device Control", "start": "00:28" },
    { "track": 2, "title": "At Your Best", "startMs": 51000 },
    { "track": 3, "title": "Alabama", "start": "0:06:11.5" }
  ]
}
''';
      final CueSheet sheet = CueSheetParser.parseForPath(
        filePath: '/music/Endless/chapters.json',
        content: jsonContent,
      );
      expect(sheet.title, equals('Endless'));
      expect(sheet.performer, equals('Frank Ocean'));
      expect(sheet.year, equals(2016));
      expect(sheet.tracks.length, equals(3));
      expect(sheet.tracks[0].startMs, equals(28000));
      expect(sheet.tracks[1].startMs, equals(51000));
      expect(sheet.tracks[2].startMs, equals(371500));
    });

    test('parses chapters.txt with mm:ss and hh:mm:ss timestamps', () {
      const String txtContent = '''
# Comment line
00:28 Device Control
00:51 - At Your Best (You Are Love)
[06:11] Alabama
01:02:05 Outro
''';
      final CueSheet sheet = CueSheetParser.parseForPath(
        filePath: '/music/Endless/album.chapters.txt',
        content: txtContent,
      );
      expect(sheet.tracks.length, equals(4));
      expect(sheet.tracks[0].title, equals('Device Control'));
      expect(sheet.tracks[0].startMs, equals(28000));
      expect(sheet.tracks[1].title, equals('At Your Best (You Are Love)'));
      expect(sheet.tracks[1].startMs, equals(51000));
      expect(sheet.tracks[2].title, equals('Alabama'));
      expect(sheet.tracks[2].startMs, equals(371000));
      expect(sheet.tracks[3].title, equals('Outro'));
      expect(sheet.tracks[3].startMs, equals(3725000));
    });
  });

  group('VirtualChapterPlaybackMath (gapless chapter transitions)', () {
    const AudioTrack ch1 = AudioTrack(
      id: '/music/Endless/endless.mp3#ch-01-28000',
      filePath: '/music/Endless/endless.mp3',
      title: 'Device Control',
      artist: 'Frank Ocean',
      album: 'Endless',
      trackNumber: 1,
      durationMs: 23000,
      chapterStartMs: 28000,
      chapterEndMs: 51000,
    );
    const AudioTrack ch2 = AudioTrack(
      id: '/music/Endless/endless.mp3#ch-02-51000',
      filePath: '/music/Endless/endless.mp3',
      title: 'At Your Best',
      artist: 'Frank Ocean',
      album: 'Endless',
      trackNumber: 2,
      durationMs: 320000,
      chapterStartMs: 51000,
      chapterEndMs: 371000,
    );
    const AudioTrack ch3 = AudioTrack(
      id: '/music/Endless/endless.mp3#ch-03-371000',
      filePath: '/music/Endless/endless.mp3',
      title: 'Alabama',
      artist: 'Frank Ocean',
      album: 'Endless',
      trackNumber: 3,
      chapterStartMs: 371000,
    );
    const AudioTrack external = AudioTrack(
      id: '/music/nu/novacane.mp3',
      filePath: '/music/nu/novacane.mp3',
      title: 'Novacane',
      artist: 'Frank Ocean',
      album: 'nostalgia, ULTRA',
      durationMs: 302000,
    );

    test('triggers zero-seek gaplessAdvance when crossing contiguous same-file chapter boundary', () {
      const List<AudioTrack> playlist = <AudioTrack>[ch1, ch2, ch3];

      // Inside chapter 1 at 40s physical -> 12s chapter-relative.
      final ChapterBoundaryEvaluation inside =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: playlist,
            activeIndex: 0,
            physicalPositionMs: 40000,
            physicalFileDurationMs: 455000,
            repeatModeId: 'off',
          );
      expect(inside.action, equals(ChapterBoundaryAction.stayInChapter));
      expect(inside.chapterPositionMs, equals(12000));
      expect(inside.chapterDurationMs, equals(23000));

      // Crosses 51s physical -> gaplessAdvance to ch2 with 0.1s relative!
      final ChapterBoundaryEvaluation cross =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: playlist,
            activeIndex: 0,
            physicalPositionMs: 51100,
            physicalFileDurationMs: 455000,
            repeatModeId: 'off',
          );
      expect(cross.action, equals(ChapterBoundaryAction.gaplessAdvance));
      expect(cross.targetIndex, equals(1));
      expect(cross.chapterPositionMs, equals(100));
      expect(cross.chapterDurationMs, equals(320000));
    });

    test('triggers jumpToIndex on non-contiguous shuffle or external queued track, repeatCurrentChapter on repeat-one, and completeQueue at end', () {
      // Shuffled order: ch1 followed by ch3 (not contiguous) -> jumpToIndex.
      final ChapterBoundaryEvaluation shuffled =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: const <AudioTrack>[ch1, ch3],
            activeIndex: 0,
            physicalPositionMs: 51050,
            physicalFileDurationMs: 455000,
            repeatModeId: 'off',
          );
      expect(shuffled.action, equals(ChapterBoundaryAction.jumpToIndex));
      expect(shuffled.targetIndex, equals(1));

      // External queued track after ch1 -> jumpToIndex.
      final ChapterBoundaryEvaluation mixed =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: const <AudioTrack>[ch1, external],
            activeIndex: 0,
            physicalPositionMs: 51050,
            physicalFileDurationMs: 455000,
            repeatModeId: 'off',
          );
      expect(mixed.action, equals(ChapterBoundaryAction.jumpToIndex));
      expect(mixed.targetIndex, equals(1));

      // Repeat One loops back to chapter start.
      final ChapterBoundaryEvaluation repeatOne =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: const <AudioTrack>[ch1, ch2],
            activeIndex: 0,
            physicalPositionMs: 51050,
            physicalFileDurationMs: 455000,
            repeatModeId: 'one',
          );
      expect(
        repeatOne.action,
        equals(ChapterBoundaryAction.repeatCurrentChapter),
      );
      expect(repeatOne.targetIndex, equals(0));

      // Open-ended final chapter uses physicalFileDurationMs and wraps on repeat-all.
      final ChapterBoundaryEvaluation wrapAll =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: const <AudioTrack>[ch1, ch2, ch3],
            activeIndex: 2,
            physicalPositionMs: 455000,
            physicalFileDurationMs: 455000,
            repeatModeId: 'all',
          );
      expect(wrapAll.action, equals(ChapterBoundaryAction.jumpToIndex));
      expect(wrapAll.targetIndex, equals(0));

      // Repeat off at end completes queue.
      final ChapterBoundaryEvaluation endQueue =
          VirtualChapterPlaybackMath.evaluatePositionTick(
            playlist: const <AudioTrack>[ch1, ch2, ch3],
            activeIndex: 2,
            physicalPositionMs: 455000,
            physicalFileDurationMs: 455000,
            repeatModeId: 'off',
          );
      expect(endQueue.action, equals(ChapterBoundaryAction.completeQueue));
    });

    test('converts chapter-relative seeks to clamped physical offsets', () {
      expect(
        VirtualChapterPlaybackMath.toPhysicalPositionMs(
          ch1,
          chapterRelativeMs: 10000,
          physicalFileDurationMs: 455000,
        ),
        equals(38000),
      );
      // Clamped at chapter end.
      expect(
        VirtualChapterPlaybackMath.toPhysicalPositionMs(
          ch1,
          chapterRelativeMs: 999999,
          physicalFileDurationMs: 455000,
        ),
        equals(51000),
      );
    });
  });
}
