import 'dart:convert';
import 'dart:typed_data';

import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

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

Uint8List _tinyPng(int width, int height) {
  final Uint8List bytes = Uint8List(32);
  bytes.setAll(0, const <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  bytes.setAll(12, const <int>[0x49, 0x48, 0x44, 0x52]);
  final ByteData view = ByteData.sublistView(bytes);
  view.setUint32(16, width);
  view.setUint32(20, height);
  return bytes;
}

Uint8List _buildId3Frame({
  required String id,
  required Uint8List payload,
  required int version,
}) {
  final BytesBuilder b = BytesBuilder();
  b.add(ascii.encode(id));
  b.add(version == 4 ? _syncsafe32(payload.length) : _uint32BE(payload.length));
  b.add(const <int>[0x00, 0x00]);
  b.add(payload);
  return b.toBytes();
}

Uint8List _buildId3TextPayload(String value, {int encoding = 3}) {
  final BytesBuilder b = BytesBuilder();
  b.addByte(encoding);
  if (encoding == 3) {
    b.add(utf8.encode(value));
  } else if (encoding == 0) {
    b.add(latin1.encode(value));
  } else if (encoding == 1) {
    b.add(const <int>[0xFF, 0xFE]); // UTF-16LE BOM
    for (final int unit in value.codeUnits) {
      b.addByte(unit & 0xFF);
      b.addByte((unit >> 8) & 0xFF);
    }
  }
  return b.toBytes();
}

Uint8List _buildId3ApicPayload({
  required String mime,
  required int pictureType,
  required Uint8List imageBytes,
}) {
  final BytesBuilder b = BytesBuilder();
  b.addByte(0x00); // Latin-1
  b.add(latin1.encode(mime));
  b.addByte(0x00);
  b.addByte(pictureType);
  b.addByte(0x00); // empty description
  b.add(imageBytes);
  return b.toBytes();
}

Uint8List _buildId3Tag({
  required int version,
  required List<Uint8List> frames,
}) {
  final BytesBuilder body = BytesBuilder();
  for (final Uint8List frame in frames) {
    body.add(frame);
  }
  final Uint8List bodyBytes = body.toBytes();

  final BytesBuilder tag = BytesBuilder();
  tag.add(ascii.encode('ID3'));
  tag.add(<int>[version, 0x00, 0x00]);
  tag.add(_syncsafe32(bodyBytes.length));
  tag.add(bodyBytes);
  return tag.toBytes();
}

Uint8List _buildMp4Box(String type, Uint8List payload) {
  final BytesBuilder b = BytesBuilder();
  b.add(_uint32BE(8 + payload.length));
  b.add(latin1.encode(type));
  b.add(payload);
  return b.toBytes();
}

Uint8List _buildMp4DataAtom(int dataType, Uint8List value) {
  final BytesBuilder b = BytesBuilder();
  b.add(_uint32BE(dataType));
  b.add(_uint32BE(0));
  b.add(value);
  return _buildMp4Box('data', b.toBytes());
}

void main() {
  group('AudioTagParser (pure Dart binary parsers)', () {
    test('parses ID3v2.3 frames with blank TYER/TCON normalized to null and UTF-16 text', () {
      final Uint8List png = _tinyPng(500, 500);
      final Uint8List tag = _buildId3Tag(
        version: 3,
        frames: <Uint8List>[
          _buildId3Frame(
            id: 'TIT2',
            payload: _buildId3TextPayload('Novacane', encoding: 1),
            version: 3,
          ),
          _buildId3Frame(
            id: 'TPE1',
            payload: _buildId3TextPayload('Frank Ocean', encoding: 0),
            version: 3,
          ),
          _buildId3Frame(
            id: 'TALB',
            payload: _buildId3TextPayload('nostalgia, ULTRA', encoding: 0),
            version: 3,
          ),
          _buildId3Frame(
            id: 'TYER',
            payload: _buildId3TextPayload('', encoding: 0),
            version: 3,
          ),
          _buildId3Frame(
            id: 'TCON',
            payload: _buildId3TextPayload('', encoding: 0),
            version: 3,
          ),
          _buildId3Frame(
            id: 'TRCK',
            payload: _buildId3TextPayload('3/14', encoding: 0),
            version: 3,
          ),
          _buildId3Frame(
            id: 'APIC',
            payload: _buildId3ApicPayload(
              mime: 'image/png',
              pictureType: 3,
              imageBytes: png,
            ),
            version: 3,
          ),
        ],
      );

      // Append a valid MPEG1 Layer III 192 kbps 44100 Hz frame header + Xing header (1000 frames).
      final BytesBuilder file = BytesBuilder()..add(tag);
      final Uint8List mpegFrame = Uint8List(64);
      mpegFrame[0] = 0xFF;
      mpegFrame[1] = 0xFB; // MPEG1 Layer III, no CRC
      mpegFrame[2] = 0xB0; // 192 kbps (idx 11), 44100 Hz (idx 0)
      mpegFrame[3] = 0x00; // stereo (sideInfo = 32 -> Xing at +36)
      mpegFrame.setAll(36, ascii.encode('Xing'));
      ByteData.sublistView(mpegFrame).setUint32(40, 0x01); // frames flag
      ByteData.sublistView(mpegFrame).setUint32(44, 1000); // 1000 frames
      file.add(mpegFrame);

      final Uint8List bytes = file.toBytes();
      final RawAudioMetadata meta = AudioTagParser.parse(
        extension: 'mp3',
        headBytes: bytes,
        tailBytes: bytes,
        totalFileSizeBytes: bytes.length,
      );

      expect(meta.title, equals('Novacane'));
      expect(meta.artist, equals('Frank Ocean'));
      expect(meta.album, equals('nostalgia, ULTRA'));
      expect(meta.trackNumber, equals(3));
      expect(meta.totalTracks, equals(14));
      expect(meta.year, isNull);
      expect(meta.genre, isNull);
      expect(meta.sampleRateHz, equals(44100));
      expect(meta.durationMs, equals((1000 * 1152 * 1000) ~/ 44100));
      expect(meta.embeddedArtwork, isNotNull);
      expect(meta.embeddedArtwork!.width, equals(500));
      expect(meta.embeddedArtwork!.height, equals(500));
      expect(meta.embeddedArtwork!.pictureType, equals(3));
    });

    test('parses ID3v2.4 frames including TPE2, TDRC, and inconsistent TPOS', () {
      final Uint8List tag = _buildId3Tag(
        version: 4,
        frames: <Uint8List>[
          _buildId3Frame(
            id: 'TIT2',
            payload: _buildId3TextPayload('Theme Music'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TPE1',
            payload: _buildId3TextPayload('Frank Ocean'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TPE2',
            payload: _buildId3TextPayload('Frank Ocean'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TALB',
            payload: _buildId3TextPayload('Unreleased, MISC'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TDRC',
            payload: _buildId3TextPayload('2013'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TCON',
            payload: _buildId3TextPayload('R&B/Soul'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TRCK',
            payload: _buildId3TextPayload('1'),
            version: 4,
          ),
          _buildId3Frame(
            id: 'TPOS',
            payload: _buildId3TextPayload('2/2'),
            version: 4,
          ),
        ],
      );

      final RawAudioMetadata meta = AudioTagParser.parseId3v2(tag);
      expect(meta.title, equals('Theme Music'));
      expect(meta.albumArtist, equals('Frank Ocean'));
      expect(meta.album, equals('Unreleased, MISC'));
      expect(meta.year, equals(2013));
      expect(meta.genre, equals('R&B/Soul'));
      expect(meta.discNumber, equals(2));
      expect(meta.totalDiscs, equals(2));
      expect(meta.trackNumber, equals(1));
    });

    test('parses FLAC STREAMINFO, VORBIS_COMMENT, and PICTURE blocks', () {
      final BytesBuilder flac = BytesBuilder();
      flac.add(ascii.encode('fLaC'));

      // Block 0: STREAMINFO (34 bytes, not last)
      final Uint8List streamInfo = Uint8List(34);
      // sampleRate = 44100 (0x0AC44), totalSamples = 44100 * 120 (120s)
      const int sr = 44100;
      const int samples = 44100 * 120;
      streamInfo[10] = (sr >> 12) & 0xFF;
      streamInfo[11] = (sr >> 4) & 0xFF;
      streamInfo[12] = ((sr & 0x0F) << 4) | 0x02;
      streamInfo[13] = (samples >> 32) & 0x0F;
      streamInfo[14] = (samples >> 24) & 0xFF;
      streamInfo[15] = (samples >> 16) & 0xFF;
      streamInfo[16] = (samples >> 8) & 0xFF;
      streamInfo[17] = samples & 0xFF;
      flac.add(<int>[0x00, 0x00, 0x00, 34]);
      flac.add(streamInfo);

      // Block 4: VORBIS_COMMENT
      final BytesBuilder vc = BytesBuilder();
      final Uint8List vendor = utf8.encode('deadwax');
      vc.add(_uint32LE(vendor.length));
      vc.add(vendor);
      const List<String> entries = <String>[
        'TITLE=At Your Best',
        'ARTIST=Frank Ocean',
        'ALBUMARTIST=Frank Ocean',
        'ALBUM=Endless (CDQ)',
        'TRACKNUMBER=1',
        'TRACKTOTAL=18',
        'DATE=2016',
        'GENRE=Ambient R&B',
      ];
      vc.add(_uint32LE(entries.length));
      for (final String e in entries) {
        final Uint8List encoded = utf8.encode(e);
        vc.add(_uint32LE(encoded.length));
        vc.add(encoded);
      }
      final Uint8List vcBytes = vc.toBytes();
      flac.add(<int>[
        0x04,
        (vcBytes.length >> 16) & 0xFF,
        (vcBytes.length >> 8) & 0xFF,
        vcBytes.length & 0xFF,
      ]);
      flac.add(vcBytes);

      // Block 6: PICTURE (last block: 0x86)
      final Uint8List png = _tinyPng(1000, 1000);
      final BytesBuilder pic = BytesBuilder();
      pic.add(_uint32BE(3)); // Front cover
      final Uint8List mime = ascii.encode('image/png');
      pic.add(_uint32BE(mime.length));
      pic.add(mime);
      pic.add(_uint32BE(0)); // desc len
      pic.add(_uint32BE(1000));
      pic.add(_uint32BE(1000));
      pic.add(_uint32BE(24));
      pic.add(_uint32BE(0));
      pic.add(_uint32BE(png.length));
      pic.add(png);
      final Uint8List picBytes = pic.toBytes();
      flac.add(<int>[
        0x86,
        (picBytes.length >> 16) & 0xFF,
        (picBytes.length >> 8) & 0xFF,
        picBytes.length & 0xFF,
      ]);
      flac.add(picBytes);

      final RawAudioMetadata meta = AudioTagParser.parse(
        extension: 'flac',
        headBytes: flac.toBytes(),
      );

      expect(meta.title, equals('At Your Best'));
      expect(meta.album, equals('Endless (CDQ)'));
      expect(meta.trackNumber, equals(1));
      expect(meta.totalTracks, equals(18));
      expect(meta.year, equals(2016));
      expect(meta.genre, equals('Ambient R&B'));
      expect(meta.sampleRateHz, equals(44100));
      expect(meta.durationMs, equals(120000));
      expect(meta.embeddedArtwork, isNotNull);
      expect(meta.embeddedArtwork!.width, equals(1000));
      expect(meta.embeddedArtwork!.height, equals(1000));
    });

    test('parses MP4/M4A moov mvhd duration, ilst tags, and covr artwork', () {
      final Uint8List mvhdPayload = Uint8List(24);
      final ByteData mvhdView = ByteData.sublistView(mvhdPayload);
      mvhdView.setUint32(12, 1000); // timescale
      mvhdView.setUint32(16, 185000); // 185 seconds

      final Uint8List trknVal = Uint8List(8);
      ByteData.sublistView(trknVal).setUint16(2, 4);
      ByteData.sublistView(trknVal).setUint16(4, 12);

      final Uint8List diskVal = Uint8List(6);
      ByteData.sublistView(diskVal).setUint16(2, 2);
      ByteData.sublistView(diskVal).setUint16(4, 2);

      final Uint8List png = _tinyPng(800, 800);
      final BytesBuilder ilstPayload = BytesBuilder()
        ..add(
          _buildMp4Box(
            '\u00A9nam',
            _buildMp4DataAtom(1, utf8.encode('Rushes')),
          ),
        )
        ..add(
          _buildMp4Box(
            '\u00A9ART',
            _buildMp4DataAtom(1, utf8.encode('Frank Ocean')),
          ),
        )
        ..add(
          _buildMp4Box(
            '\u00A9alb',
            _buildMp4DataAtom(1, utf8.encode('Endless')),
          ),
        )
        ..add(
          _buildMp4Box('\u00A9day', _buildMp4DataAtom(1, utf8.encode('2016'))),
        )
        ..add(_buildMp4Box('trkn', _buildMp4DataAtom(0, trknVal)))
        ..add(_buildMp4Box('disk', _buildMp4DataAtom(0, diskVal)))
        ..add(_buildMp4Box('covr', _buildMp4DataAtom(14, png)));

      final Uint8List metaPayload = Uint8List.fromList(<int>[
        0,
        0,
        0,
        0, // FullBox flags
        ..._buildMp4Box('ilst', ilstPayload.toBytes()),
      ]);
      final Uint8List udtaBox = _buildMp4Box(
        'udta',
        _buildMp4Box('meta', metaPayload),
      );
      final BytesBuilder moovPayload = BytesBuilder()
        ..add(_buildMp4Box('mvhd', mvhdPayload))
        ..add(udtaBox);
      final Uint8List mp4Bytes = _buildMp4Box('moov', moovPayload.toBytes());

      final RawAudioMetadata meta = AudioTagParser.parse(
        extension: 'm4a',
        headBytes: mp4Bytes,
      );

      expect(meta.title, equals('Rushes'));
      expect(meta.artist, equals('Frank Ocean'));
      expect(meta.album, equals('Endless'));
      expect(meta.year, equals(2016));
      expect(meta.trackNumber, equals(4));
      expect(meta.totalTracks, equals(12));
      expect(meta.discNumber, equals(2));
      expect(meta.totalDiscs, equals(2));
      expect(meta.durationMs, equals(185000));
      expect(meta.embeddedArtwork?.width, equals(800));
    });

    test('parses WAV fmt, data duration, and LIST/INFO tags', () {
      // 44100 Hz, 16-bit stereo -> byteRate = 176400 bytes/sec.
      final Uint8List fmt = Uint8List(16);
      final ByteData fmtView = ByteData.sublistView(fmt);
      fmtView.setUint16(0, 1, Endian.little); // PCM
      fmtView.setUint16(2, 2, Endian.little); // stereo
      fmtView.setUint32(4, 44100, Endian.little);
      fmtView.setUint32(8, 176400, Endian.little);
      fmtView.setUint16(12, 4, Endian.little);
      fmtView.setUint16(14, 16, Endian.little);

      final Uint8List inam = utf8.encode('Studio Demo\x00');
      final Uint8List iart = utf8.encode('Archival Artist\x00');
      final BytesBuilder infoPayload = BytesBuilder()
        ..add(ascii.encode('INFO'))
        ..add(ascii.encode('INAM'))
        ..add(_uint32LE(inam.length))
        ..add(inam)
        ..add(ascii.encode('IART'))
        ..add(_uint32LE(iart.length))
        ..add(iart);
      final Uint8List infoBytes = infoPayload.toBytes();

      final BytesBuilder wav = BytesBuilder()
        ..add(ascii.encode('RIFF'))
        ..add(_uint32LE(1000))
        ..add(ascii.encode('WAVE'))
        ..add(ascii.encode('fmt '))
        ..add(_uint32LE(fmt.length))
        ..add(fmt)
        ..add(ascii.encode('LIST'))
        ..add(_uint32LE(infoBytes.length))
        ..add(infoBytes)
        ..add(ascii.encode('data'))
        ..add(_uint32LE(176400 * 10)); // 10 seconds

      final RawAudioMetadata meta = AudioTagParser.parse(
        extension: 'wav',
        headBytes: wav.toBytes(),
      );

      expect(meta.title, equals('Studio Demo'));
      expect(meta.artist, equals('Archival Artist'));
      expect(meta.sampleRateHz, equals(44100));
      expect(meta.durationMs, equals(10000));
      expect(meta.bitrateKbps, equals(1411));
    });

    test('parses Ogg Opus OpusHead, OpusTags, and last granule duration', () {
      Uint8List buildOggPage(Uint8List packet, int granulePos) {
        final BytesBuilder p = BytesBuilder();
        p.add(ascii.encode('OggS'));
        p.addByte(0); // version
        p.addByte(0); // header type
        final Uint8List gran = Uint8List(8);
        ByteData.sublistView(gran).setInt64(0, granulePos, Endian.little);
        p.add(gran);
        p.add(Uint8List(12)); // serial, seq, crc
        p.addByte(1); // 1 segment (<255)
        p.addByte(packet.length);
        p.add(packet);
        return p.toBytes();
      }

      final Uint8List opusHead = Uint8List(19);
      opusHead.setAll(0, ascii.encode('OpusHead'));
      opusHead[8] = 1;
      opusHead[9] = 2;
      ByteData.sublistView(opusHead).setUint16(10, 312, Endian.little);

      final BytesBuilder tags = BytesBuilder()..add(ascii.encode('OpusTags'));
      final Uint8List vendor = utf8.encode('libopus');
      tags.add(_uint32LE(vendor.length));
      tags.add(vendor);
      tags.add(_uint32LE(2));
      for (final String kv in const <String>[
        'TITLE=Opus Test',
        'ARTIST=Test Artist',
      ]) {
        final Uint8List enc = utf8.encode(kv);
        tags.add(_uint32LE(enc.length));
        tags.add(enc);
      }

      final BytesBuilder ogg = BytesBuilder()
        ..add(buildOggPage(opusHead, 0))
        ..add(buildOggPage(tags.toBytes(), 0))
        ..add(buildOggPage(Uint8List(10), 48000 * 5 + 312)); // 5 seconds

      final Uint8List bytes = ogg.toBytes();
      final RawAudioMetadata meta = AudioTagParser.parse(
        extension: 'opus',
        headBytes: bytes,
        tailBytes: bytes,
      );

      expect(meta.title, equals('Opus Test'));
      expect(meta.artist, equals('Test Artist'));
      expect(meta.sampleRateHz, equals(48000));
      expect(meta.durationMs, equals(5000));
    });
  });
}
