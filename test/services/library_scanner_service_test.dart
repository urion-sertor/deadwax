import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Uint8List _uint32BE(int value) {
  final Uint8List out = Uint8List(4);
  ByteData.sublistView(out).setUint32(0, value);
  return out;
}

Uint8List _uint32LE(int value) {
  final Uint8List out = Uint8List(4);
  ByteData.sublistView(out).setUint32(0, value, Endian.little);
  return out;
}

Uint8List _syncsafe32(int value) {
  return Uint8List.fromList(<int>[
    (value >> 21) & 0x7F,
    (value >> 14) & 0x7F,
    (value >> 7) & 0x7F,
    value & 0x7F,
  ]);
}

Uint8List _syntheticPng(int width, int height, {int extraPadBytes = 64}) {
  final Uint8List bytes = Uint8List(24 + extraPadBytes);
  bytes.setAll(0, const <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  bytes.setAll(12, const <int>[0x49, 0x48, 0x44, 0x52]);
  final ByteData view = ByteData.sublistView(bytes);
  view.setUint32(16, width);
  view.setUint32(20, height);
  return bytes;
}

Uint8List _id3Frame({
  required String id,
  required Uint8List payload,
  required int version,
}) {
  final BytesBuilder b = BytesBuilder()
    ..add(ascii.encode(id))
    ..add(version == 4 ? _syncsafe32(payload.length) : _uint32BE(payload.length))
    ..add(const <int>[0x00, 0x00])
    ..add(payload);
  return b.toBytes();
}

Uint8List _id3Text(String value) {
  final BytesBuilder b = BytesBuilder()
    ..addByte(3) // UTF-8
    ..add(utf8.encode(value));
  return b.toBytes();
}

Uint8List _id3Apic(Uint8List pngBytes) {
  final BytesBuilder b = BytesBuilder()
    ..addByte(0)
    ..add(latin1.encode('image/png'))
    ..addByte(0)
    ..addByte(3) // Front cover
    ..addByte(0)
    ..add(pngBytes);
  return b.toBytes();
}

Uint8List _syntheticMp3({
  required int id3Version,
  required Map<String, String> textFrames,
  Uint8List? apicPng,
}) {
  final BytesBuilder body = BytesBuilder();
  for (final MapEntry<String, String> entry in textFrames.entries) {
    body.add(
      _id3Frame(
        id: entry.key,
        payload: _id3Text(entry.value),
        version: id3Version,
      ),
    );
  }
  if (apicPng != null) {
    body.add(
      _id3Frame(
        id: 'APIC',
        payload: _id3Apic(apicPng),
        version: id3Version,
      ),
    );
  }
  final Uint8List bodyBytes = body.toBytes();

  final BytesBuilder out = BytesBuilder()
    ..add(ascii.encode('ID3'))
    ..add(<int>[id3Version, 0x00, 0x00])
    ..add(_syncsafe32(bodyBytes.length))
    ..add(bodyBytes);

  // Append one MPEG1 Layer III 192 kbps 44100 Hz header + Xing (500 frames).
  final Uint8List frame = Uint8List(128);
  frame[0] = 0xFF;
  frame[1] = 0xFB;
  frame[2] = 0xB0;
  frame[3] = 0x00;
  frame.setAll(36, ascii.encode('Xing'));
  ByteData.sublistView(frame).setUint32(40, 0x01);
  ByteData.sublistView(frame).setUint32(44, 500);
  out.add(frame);
  return out.toBytes();
}

Uint8List _mp4Box(String type, Uint8List payload) {
  final BytesBuilder b = BytesBuilder()
    ..add(_uint32BE(8 + payload.length))
    ..add(latin1.encode(type))
    ..add(payload);
  return b.toBytes();
}

Uint8List _mp4DataAtom(int dataType, Uint8List value) {
  final BytesBuilder b = BytesBuilder()
    ..add(_uint32BE(dataType))
    ..add(_uint32BE(0))
    ..add(value);
  return _mp4Box('data', b.toBytes());
}

/// Builds an M4A where `moov` sits AFTER a large `mdat` payload, verifying
/// RandomAccessFile box skipping without loading media payload into memory.
Uint8List _syntheticM4aWithTrailingMoov({
  required String title,
  required String artist,
  required String album,
}) {
  final Uint8List ftyp = _mp4Box('ftyp', ascii.encode('M4A \x00\x00\x00\x00M4A '));
  final Uint8List mdat = _mp4Box('mdat', Uint8List(4096));

  final Uint8List mvhd = Uint8List(24);
  ByteData.sublistView(mvhd).setUint32(12, 1000);
  ByteData.sublistView(mvhd).setUint32(16, 142000);

  final BytesBuilder ilst = BytesBuilder()
    ..add(_mp4Box('\u00A9nam', _mp4DataAtom(1, utf8.encode(title))))
    ..add(_mp4Box('\u00A9ART', _mp4DataAtom(1, utf8.encode(artist))))
    ..add(_mp4Box('\u00A9alb', _mp4DataAtom(1, utf8.encode(album))));

  final Uint8List meta = _mp4Box(
    'meta',
    Uint8List.fromList(<int>[0, 0, 0, 0, ..._mp4Box('ilst', ilst.toBytes())]),
  );
  final Uint8List moov = _mp4Box(
    'moov',
    (BytesBuilder()
          ..add(_mp4Box('mvhd', mvhd))
          ..add(_mp4Box('udta', meta)))
        .toBytes(),
  );

  return (BytesBuilder()
        ..add(ftyp)
        ..add(mdat)
        ..add(moov))
      .toBytes();
}

void main() {
  late Directory tempRoot;
  late Directory musicDir;
  late Directory cacheDir;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('deadwax_s02_test_');
    musicDir = Directory(p.join(tempRoot.path, 'music'))..createSync();
    cacheDir = Directory(p.join(tempRoot.path, 'cache'))..createSync();
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('LibraryScannerService & LibraryIndexStore', () {
    test('scans nested folders, ignores archives/junk, resolves HD cover vs APIC, parses .rtf/.lrc, and groups multi-disc TPOS', () async {
      // Junk files & empty directory at root (must produce 0 ghost albums).
      await File(p.join(musicDir.path, 'archive.zip')).writeAsBytes(<int>[1, 2]);
      await File(p.join(musicDir.path, '.DS_Store')).writeAsString('junk');
      await File(p.join(musicDir.path, 'Thumbs.db')).writeAsString('junk');
      await Directory(p.join(musicDir.path, 'EmptyFolder')).create();

      // Album 1: nested `nostalgia, ULTRA/nostalgia, ULTRA/` with HD folder PNG,
      // low-res APIC, blank TYER/TCON, .rtf liner note placed in outer wrapper
      // folder, and paired .lrc.
      final Directory nuOuterDir = Directory(
        p.join(musicDir.path, 'nostalgia, ULTRA'),
      )..createSync(recursive: true);
      final Directory nuDir = Directory(
        p.join(nuOuterDir.path, 'nostalgia, ULTRA'),
      )..createSync(recursive: true);

      final Uint8List smallApic = _syntheticPng(400, 400);
      final Uint8List hdCover = _syntheticPng(1417, 1417, extraPadBytes: 2048);
      await File(p.join(nuDir.path, 'nostalcover.png')).writeAsBytes(hdCover);
      await File(
        p.join(nuOuterDir.path, 'the thank yous (Autosaved) (1).rtf'),
      ).writeAsString(
        r'{\rtf1\ansi\ansicpg1252'
        r'{\fonttbl\f0\fnil OratorStd;}'
        r'{\colortbl;\red255\green255\blue255;}'
        r'\pard\f0\fs26 \cf0 Synthetic liner note appreciation text. }',
      );
      await File(p.join(nuDir.path, 'tagmp3_01-street-fighter.mp3')).writeAsBytes(
        _syntheticMp3(
          id3Version: 3,
          textFrames: const <String, String>{
            'TIT2': 'Street Fighter',
            'TPE1': 'Frank Ocean',
            'TALB': 'nostalgia, ULTRA',
            'TYER': '',
            'TCON': '',
            'TRCK': '1',
          },
          apicPng: smallApic,
        ),
      );
      await File(p.join(nuDir.path, 'tagmp3_03-novacane.mp3')).writeAsBytes(
        _syntheticMp3(
          id3Version: 3,
          textFrames: const <String, String>{
            'TIT2': 'Novacane',
            'TPE1': 'Frank Ocean',
            'TALB': 'nostalgia, ULTRA',
            'TYER': '',
            'TCON': '',
            'TRCK': '3',
          },
          apicPng: smallApic,
        ),
      );
      await File(p.join(nuDir.path, 'tagmp3_03-novacane.lrc')).writeAsString(
        '[ti:Novacane]\n[00:10.00]Synthetic synchronized line\n',
      );

      // Album 2: `unreleased, MISC/unreleased, MISC/` with inconsistent TPOS (1/1 + 2/2)
      // and embedded APIC only (no folder cover).
      final Directory umDir = Directory(
        p.join(musicDir.path, 'unreleased, MISC', 'unreleased, MISC'),
      )..createSync(recursive: true);

      final Uint8List embeddedCover = _syntheticPng(
        1000,
        1000,
        extraPadBytes: 1024,
      );
      await File(p.join(umDir.path, '1-01 Rocket Love.mp3')).writeAsBytes(
        _syntheticMp3(
          id3Version: 4,
          textFrames: const <String, String>{
            'TIT2': 'Rocket Love',
            'TPE1': 'Frank Ocean',
            'TPE2': 'Frank Ocean',
            'TALB': 'Unreleased, MISC',
            'TDRC': '2013',
            'TCON': 'R&B/Soul',
            'TRCK': '1',
            'TPOS': '1/1',
          },
          apicPng: embeddedCover,
        ),
      );
      await File(p.join(umDir.path, '2-01 Theme Music.mp3')).writeAsBytes(
        _syntheticMp3(
          id3Version: 4,
          textFrames: const <String, String>{
            'TIT2': 'Theme Music',
            'TPE1': 'Frank Ocean',
            'TPE2': 'Frank Ocean',
            'TALB': 'Unreleased, MISC',
            'TDRC': '2013',
            'TCON': 'R&B/Soul',
            'TRCK': '1',
            'TPOS': '2/2',
          },
          apicPng: embeddedCover,
        ),
      );

      final LibraryIndexStore store = LibraryIndexStore(
        storageDirectory: cacheDir,
      );
      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: store,
      );
      addTearDown(scanner.dispose);

      final List<LibraryScanPhase> seenPhases = <LibraryScanPhase>[];
      final sub = scanner.progressStream.listen((LibraryScanProgress p) {
        seenPhases.add(p.phase);
      });
      addTearDown(sub.cancel);

      final LibrarySnapshot snapshot = await scanner.scanFolders(<String>[
        musicDir.path,
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(scanner.currentProgress.phase, equals(LibraryScanPhase.completed));
      expect(seenPhases, contains(LibraryScanPhase.discovering));
      expect(seenPhases, contains(LibraryScanPhase.completed));
      expect(snapshot.albumCount, equals(2));
      expect(snapshot.totalTrackCount, equals(4));

      final Album nu = snapshot.albums.firstWhere(
        (Album a) => a.resolvedSkinId == AlbumSkinId.nostalgiaUltra,
      );
      expect(nu.title, equals('nostalgia, ULTRA'));
      expect(nu.year, isNull);
      expect(nu.genre, isNull);
      expect(nu.artwork?.sourceType, equals(ArtworkSourceType.folderImage));
      expect(nu.artwork?.filePath, endsWith('nostalcover.png'));
      expect(nu.artwork?.width, equals(1417));
      expect(nu.linerNotes.length, equals(1));
      expect(nu.linerNotes.first.title, equals('the thank yous'));
      expect(
        nu.linerNotes.first.plainText,
        equals('Synthetic liner note appreciation text.'),
      );

      final AudioTrack novacane = nu.tracks.firstWhere(
        (AudioTrack t) => t.title == 'Novacane',
      );
      expect(novacane.lyricsPath, isNotNull);
      final LrcDocument? lyrics = await scanner.loadTrackLyrics(novacane);
      expect(lyrics, isNotNull);
      expect(lyrics!.isSynced, isTrue);
      expect(lyrics.lines.single.text, equals('Synthetic synchronized line'));

      final Album um = snapshot.albums.firstWhere(
        (Album a) => a.resolvedSkinId == AlbumSkinId.unreleasedMisc,
      );
      expect(um.totalDiscs, equals(2));
      expect(um.isMultiDisc, isTrue);
      expect(um.discs.length, equals(2));
      expect(um.discs[0].discNumber, equals(1));
      expect(um.discs[1].discNumber, equals(2));
      expect(um.year, equals(2013));
      expect(um.genre, equals('R&B/Soul'));
      expect(um.artwork?.sourceType, equals(ArtworkSourceType.embeddedApic));
      expect(um.artwork?.filePath, isNotNull);
      expect(await File(um.artwork!.filePath!).exists(), isTrue);

      // Verify instant cold-start reload from JSON index cache.
      final LibraryScannerService coldScanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: cacheDir),
      );
      addTearDown(coldScanner.dispose);
      final LibrarySnapshot cached = await coldScanner.loadCachedLibrary();
      expect(cached.albums, equals(snapshot.albums));

      // Verify incremental re-scan preserves everything cleanly.
      final LibrarySnapshot rescanned = await coldScanner.scanFolders(<String>[
        musicDir.path,
      ]);
      expect(rescanned.albums, equals(snapshot.albums));

      // Verify manual skin override persists to disk and updates cached albums.
      final LibrarySnapshot overridden = await coldScanner.setSkinOverride(
        nu.id,
        AlbumSkinId.deadwaxCore,
      );
      final Album updatedNu = overridden.albums.firstWhere(
        (Album a) => a.id == nu.id,
      );
      expect(updatedNu.resolvedSkinId, equals(AlbumSkinId.deadwaxCore));
      expect(updatedNu.isSkinOverridden, isTrue);
    });

    test('distinguishes paired static .txt lyrics from standalone album .txt liner notes, handles trailing M4A moov, and survives deleted files', () async {
      final Directory albumDir = Directory(p.join(musicDir.path, 'Endless'))
        ..createSync(recursive: true);

      final File m4aFile = File(p.join(albumDir.path, '01 Rushes.m4a'));
      await m4aFile.writeAsBytes(
        _syntheticM4aWithTrailingMoov(
          title: 'Rushes',
          artist: 'Frank Ocean',
          album: 'Endless (CDQ)',
        ),
      );
      await File(
        p.join(albumDir.path, '01 Rushes.txt'),
      ).writeAsString('Static lyric line 1\nStatic lyric line 2\n');
      await File(
        p.join(albumDir.path, 'credits.txt'),
      ).writeAsString('Engineered at Studio B.');

      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: cacheDir),
      );
      addTearDown(scanner.dispose);

      final LibrarySnapshot snapshot = await scanner.scanFolders(<String>[
        musicDir.path,
        p.join(tempRoot.path, 'does_not_exist'),
      ]);

      expect(snapshot.albumCount, equals(1));
      final Album endless = snapshot.albums.single;
      expect(endless.resolvedSkinId, equals(AlbumSkinId.endless));
      expect(endless.tracks.single.durationMs, equals(142000));
      expect(endless.tracks.single.lyricsPath, endsWith('01 Rushes.txt'));
      expect(endless.linerNotes.length, equals(1));
      expect(endless.linerNotes.single.title, equals('credits'));

      final LrcDocument? staticLyrics = await scanner.loadTrackLyrics(
        endless.tracks.single,
      );
      expect(staticLyrics, isNotNull);
      expect(staticLyrics!.isSynced, isFalse);
      expect(staticLyrics.lines.length, equals(2));

      // SPEC Rule 10: deleting audio file on disk is detected cleanly without crash.
      expect(await scanner.checkTrackExists(endless.tracks.single), isTrue);
      await m4aFile.delete();
      expect(await scanner.checkTrackExists(endless.tracks.single), isFalse);

      // Re-scanning prunes the deleted track cleanly.
      final LibrarySnapshot afterDelete = await scanner.scanFolders(<String>[
        musicDir.path,
      ]);
      expect(afterDelete.albumCount, equals(0));
    });

    test('parses WAV files inside real directories seamlessly', () async {
      final Directory wavDir = Directory(p.join(musicDir.path, 'Sessions'))
        ..createSync(recursive: true);

      final Uint8List fmt = Uint8List(16);
      final ByteData fmtView = ByteData.sublistView(fmt);
      fmtView.setUint16(0, 1, Endian.little);
      fmtView.setUint16(2, 2, Endian.little);
      fmtView.setUint32(4, 44100, Endian.little);
      fmtView.setUint32(8, 176400, Endian.little);
      fmtView.setUint16(12, 4, Endian.little);
      fmtView.setUint16(14, 16, Endian.little);

      final Uint8List wavBytes = (BytesBuilder()
            ..add(ascii.encode('RIFF'))
            ..add(_uint32LE(36 + 176400))
            ..add(ascii.encode('WAVE'))
            ..add(ascii.encode('fmt '))
            ..add(_uint32LE(16))
            ..add(fmt)
            ..add(ascii.encode('data'))
            ..add(_uint32LE(176400))
            ..add(Uint8List(64)))
          .toBytes();

      await File(p.join(wavDir.path, '01-tape-loop.wav')).writeAsBytes(wavBytes);

      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: cacheDir),
      );
      addTearDown(scanner.dispose);

      final LibrarySnapshot snapshot = await scanner.scanFolders(<String>[
        musicDir.path,
      ]);
      expect(snapshot.albumCount, equals(1));
      expect(snapshot.albums.single.tracks.single.title, equals('Tape Loop'));
      expect(snapshot.albums.single.tracks.single.durationMs, equals(1000));
      expect(snapshot.albums.single.tracks.single.sampleRateHz, equals(44100));
    });

    test('expands single-file audio with .cue sheet into virtual chapters without duplicating raw file (SPEC Rule 11)', () async {
      final Directory endlessDir = Directory(p.join(musicDir.path, 'Endless'))
        ..createSync(recursive: true);

      // Continuous single audio file (~13s Xing synthetic MP3).
      final File audioFile = File(
        p.join(
          endlessDir.path,
          'FRANK OCEAN - ENDLESS： VISUAL ALBUM [2018].mp3',
        ),
      );
      await audioFile.writeAsBytes(
        _syntheticMp3(
          id3Version: 3,
          textFrames: const <String, String>{
            'TIT2': 'Raw Container Title',
          },
        ),
      );

      await File(p.join(endlessDir.path, 'Endless.cue')).writeAsString('''
REM GENRE "R&B/Soul"
REM DATE 2016
PERFORMER "Frank Ocean"
TITLE "Endless"
FILE "FRANK OCEAN - ENDLESS： VISUAL ALBUM [2018].mp3" MP3
  TRACK 01 AUDIO
    TITLE "Device Control"
    PERFORMER "Frank Ocean"
    INDEX 00 00:00:00
    INDEX 01 00:02:00
  TRACK 02 AUDIO
    TITLE "At Your Best (You Are Love)"
    PERFORMER "Frank Ocean"
    INDEX 01 00:05:00
  TRACK 03 AUDIO
    TITLE "Alabama"
    PERFORMER "Frank Ocean"
    INDEX 01 00:09:00
''');

      // Ensure explicit chapters.txt is NOT misclassified as a liner note.
      await File(
        p.join(endlessDir.path, 'chapters.txt'),
      ).writeAsString('00:00 Ignored Backup\n');

      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: cacheDir),
      );
      addTearDown(scanner.dispose);

      final LibrarySnapshot snapshot = await scanner.scanFolders(<String>[
        musicDir.path,
      ]);

      expect(snapshot.albumCount, equals(1));
      final Album endless = snapshot.albums.single;
      expect(endless.title, equals('Endless'));
      expect(endless.artist, equals('Frank Ocean'));
      expect(endless.year, equals(2016));
      expect(endless.genre, equals('R&B/Soul'));
      expect(endless.resolvedSkinId, equals(AlbumSkinId.endless));
      expect(endless.isSingleFileCueAlbum, isTrue);
      expect(endless.trackCount, equals(3));
      expect(endless.linerNotes, isEmpty);

      expect(endless.tracks[0].title, equals('Device Control'));
      expect(endless.tracks[0].chapterStartMs, equals(2000));
      expect(endless.tracks[0].chapterEndMs, equals(5000));
      expect(endless.tracks[0].durationMs, equals(3000));

      expect(endless.tracks[1].title, equals('At Your Best (You Are Love)'));
      expect(endless.tracks[1].chapterStartMs, equals(5000));
      expect(endless.tracks[1].chapterEndMs, equals(9000));
      expect(endless.tracks[1].durationMs, equals(4000));

      expect(endless.tracks[2].title, equals('Alabama'));
      expect(endless.tracks[2].chapterStartMs, equals(9000));
      expect(endless.tracks[2].chapterEndMs, greaterThan(9000));

      // Verify cold reload and incremental rescan preserve virtual chapters cleanly.
      final LibrarySnapshot cached = await scanner.loadCachedLibrary();
      expect(cached.albums, equals(snapshot.albums));

      final LibrarySnapshot rescanned = await scanner.scanFolders(<String>[
        musicDir.path,
      ]);
      expect(rescanned.albums, equals(snapshot.albums));
    });
  });
}
