import 'dart:convert';
import 'dart:typed_data';

import '../metadata/metadata_normalizer.dart';
import 'image_header_parser.dart';

/// Embedded cover artwork extracted from an audio file (`APIC`, `PICTURE`, `covr`).
final class EmbeddedArtworkData {
  const EmbeddedArtworkData({
    required this.bytes,
    required this.mimeType,
    this.width,
    this.height,
    this.pictureType,
  });

  final Uint8List bytes;
  final String mimeType;
  final int? width;
  final int? height;

  /// ID3v2 / FLAC picture type (`3` = Front Cover, `4` = Back Cover, `0` = Other).
  final int? pictureType;

  int get byteSize => bytes.length;

  int? get pixelArea {
    final int? w = width;
    final int? h = height;
    if (w == null || h == null || w <= 0 || h <= 0) {
      return null;
    }
    return w * h;
  }
}

/// Normalized metadata and technical properties extracted from raw audio bytes.
final class RawAudioMetadata {
  const RawAudioMetadata({
    this.title,
    this.artist,
    this.albumArtist,
    this.album,
    this.trackNumber,
    this.totalTracks,
    this.discNumber,
    this.totalDiscs,
    this.year,
    this.genre,
    this.durationMs,
    this.bitrateKbps,
    this.sampleRateHz,
    this.embeddedArtwork,
  });

  const RawAudioMetadata.empty()
    : title = null,
      artist = null,
      albumArtist = null,
      album = null,
      trackNumber = null,
      totalTracks = null,
      discNumber = null,
      totalDiscs = null,
      year = null,
      genre = null,
      durationMs = null,
      bitrateKbps = null,
      sampleRateHz = null,
      embeddedArtwork = null;

  final String? title;
  final String? artist;
  final String? albumArtist;
  final String? album;
  final int? trackNumber;
  final int? totalTracks;
  final int? discNumber;
  final int? totalDiscs;
  final int? year;
  final String? genre;
  final int? durationMs;
  final int? bitrateKbps;
  final int? sampleRateHz;
  final EmbeddedArtworkData? embeddedArtwork;

  bool get hasAnyTag =>
      title != null ||
      artist != null ||
      albumArtist != null ||
      album != null ||
      trackNumber != null ||
      discNumber != null ||
      year != null ||
      genre != null ||
      embeddedArtwork != null;

  RawAudioMetadata mergeFallback(RawAudioMetadata fallback) {
    return RawAudioMetadata(
      title: title ?? fallback.title,
      artist: artist ?? fallback.artist,
      albumArtist: albumArtist ?? fallback.albumArtist,
      album: album ?? fallback.album,
      trackNumber: trackNumber ?? fallback.trackNumber,
      totalTracks: totalTracks ?? fallback.totalTracks,
      discNumber: discNumber ?? fallback.discNumber,
      totalDiscs: totalDiscs ?? fallback.totalDiscs,
      year: year ?? fallback.year,
      genre: genre ?? fallback.genre,
      durationMs: durationMs ?? fallback.durationMs,
      bitrateKbps: bitrateKbps ?? fallback.bitrateKbps,
      sampleRateHz: sampleRateHz ?? fallback.sampleRateHz,
      embeddedArtwork: embeddedArtwork ?? fallback.embeddedArtwork,
    );
  }
}

/// Pure Dart read-only binary metadata & artwork parser supporting MP3 (ID3v2/v1),
/// FLAC, MP4/M4A/AAC/ALAC, Ogg Vorbis/Opus, and WAV.
abstract final class AudioTagParser {
  /// Parses audio tags, technical specs, and embedded cover art from [headBytes]
  /// (and optional [tailBytes] / [totalFileSizeBytes] without requiring the full
  /// file payload in memory).
  static RawAudioMetadata parse({
    required String extension,
    required Uint8List headBytes,
    Uint8List? tailBytes,
    int? totalFileSizeBytes,
  }) {
    if (headBytes.isEmpty) {
      return const RawAudioMetadata.empty();
    }

    final String ext = extension.trim().toLowerCase();
    final int fileSize = totalFileSizeBytes ?? headBytes.length;

    try {
      switch (ext) {
        case 'mp3':
          return parseMp3(
            headBytes,
            tailBytes: tailBytes,
            totalFileSizeBytes: fileSize,
          );
        case 'flac':
          return parseFlac(headBytes, totalFileSizeBytes: fileSize);
        case 'm4a' || 'mp4' || 'aac' || 'alac':
          return parseMp4(headBytes, totalFileSizeBytes: fileSize);
        case 'ogg' || 'opus':
          return parseOgg(
            headBytes,
            tailBytes: tailBytes,
            totalFileSizeBytes: fileSize,
          );
        case 'wav':
          return parseWav(
            headBytes,
            tailBytes: tailBytes,
            totalFileSizeBytes: fileSize,
          );
        default:
          // Auto-detect by magic bytes if extension is unfamiliar.
          if (_hasMagic(headBytes, 0, 'ID3')) {
            return parseMp3(
              headBytes,
              tailBytes: tailBytes,
              totalFileSizeBytes: fileSize,
            );
          }
          if (_hasMagic(headBytes, 0, 'fLaC')) {
            return parseFlac(headBytes, totalFileSizeBytes: fileSize);
          }
          if (_hasMagic(headBytes, 0, 'OggS')) {
            return parseOgg(
              headBytes,
              tailBytes: tailBytes,
              totalFileSizeBytes: fileSize,
            );
          }
          if (_hasMagic(headBytes, 0, 'RIFF')) {
            return parseWav(
              headBytes,
              tailBytes: tailBytes,
              totalFileSizeBytes: fileSize,
            );
          }
          return const RawAudioMetadata.empty();
      }
    } catch (_) {
      return const RawAudioMetadata.empty();
    }
  }

  /// Reads the full ID3v2 header size (header + tag body in bytes) if [header10]
  /// starts with `ID3`, or returns `0` if absent.
  static int peekId3v2TotalBytes(Uint8List header10) {
    if (header10.length < 10 || !_hasMagic(header10, 0, 'ID3')) {
      return 0;
    }
    final int bodySize = _readSyncsafeInt32(header10, 6);
    final bool hasFooter = (header10[5] & 0x10) != 0;
    return 10 + bodySize + (hasFooter ? 10 : 0);
  }

  // ---------------------------------------------------------------------------
  // MP3 (ID3v2.2 / v2.3 / v2.4 + ID3v1 + MPEG frame/Xing/VBRI)
  // ---------------------------------------------------------------------------

  static RawAudioMetadata parseMp3(
    Uint8List headBytes, {
    Uint8List? tailBytes,
    int? totalFileSizeBytes,
  }) {
    final int fileSize = totalFileSizeBytes ?? headBytes.length;
    RawAudioMetadata id3v2 = const RawAudioMetadata.empty();
    int audioStartOffset = 0;

    if (headBytes.length >= 10 && _hasMagic(headBytes, 0, 'ID3')) {
      final int tagTotalBytes = peekId3v2TotalBytes(headBytes);
      audioStartOffset = tagTotalBytes;
      id3v2 = parseId3v2(headBytes);
    }

    RawAudioMetadata id3v1 = const RawAudioMetadata.empty();
    bool hasId3v1 = false;
    final Uint8List? effectiveTail = tailBytes ??
        (headBytes.length >= 128 ? headBytes : null);
    if (effectiveTail != null && effectiveTail.length >= 128) {
      final int v1Start = effectiveTail.length - 128;
      if (_hasMagic(effectiveTail, v1Start, 'TAG')) {
        hasId3v1 = true;
        id3v1 = _parseId3v1(effectiveTail.sublist(v1Start));
      }
    }

    final ({int? durationMs, int? bitrateKbps, int? sampleRateHz}) mpegInfo =
        _parseMpegAudioHeader(
          headBytes,
          startOffset: audioStartOffset,
          totalFileSizeBytes: fileSize,
          hasId3v1Trailer: hasId3v1,
        );

    final RawAudioMetadata combined = id3v2.mergeFallback(id3v1);
    return RawAudioMetadata(
      title: combined.title,
      artist: combined.artist,
      albumArtist: combined.albumArtist,
      album: combined.album,
      trackNumber: combined.trackNumber,
      totalTracks: combined.totalTracks,
      discNumber: combined.discNumber,
      totalDiscs: combined.totalDiscs,
      year: combined.year,
      genre: combined.genre,
      durationMs: mpegInfo.durationMs,
      bitrateKbps: mpegInfo.bitrateKbps,
      sampleRateHz: mpegInfo.sampleRateHz,
      embeddedArtwork: combined.embeddedArtwork,
    );
  }

  /// Parses an ID3v2.2, ID3v2.3, or ID3v2.4 tag starting at byte 0 of [bytes].
  static RawAudioMetadata parseId3v2(Uint8List bytes) {
    if (bytes.length < 10 || !_hasMagic(bytes, 0, 'ID3')) {
      return const RawAudioMetadata.empty();
    }

    final int majorVersion = bytes[3];
    if (majorVersion < 2 || majorVersion > 4) {
      return const RawAudioMetadata.empty();
    }

    final int flags = bytes[5];
    final bool globalUnsync = (flags & 0x80) != 0;
    final bool hasExtendedHeader = (flags & 0x40) != 0;
    final int declaredTagSize = _readSyncsafeInt32(bytes, 6);
    final int availableEnd = (10 + declaredTagSize) <= bytes.length
        ? (10 + declaredTagSize)
        : bytes.length;
    if (availableEnd <= 10) {
      return const RawAudioMetadata.empty();
    }

    Uint8List body = bytes.sublist(10, availableEnd);
    if (globalUnsync && majorVersion < 4) {
      body = _deunsynchronize(body);
    }

    int pos = 0;
    if (hasExtendedHeader && body.length >= 4) {
      if (majorVersion == 3) {
        final int extSize = _readUint32BE(body, 0);
        pos += 4 + extSize;
      } else if (majorVersion == 4) {
        final int extSize = _readSyncsafeInt32(body, 0);
        pos += extSize;
      }
    }

    final Map<String, String> textFrames = <String, String>{};
    EmbeddedArtworkData? bestArtwork;

    final int headerLen = majorVersion == 2 ? 6 : 10;
    while (pos + headerLen <= body.length) {
      if (body[pos] == 0x00) {
        // Reached zero padding.
        break;
      }

      final String frameId;
      final int frameSize;
      int frameFlagsLow = 0;

      if (majorVersion == 2) {
        frameId = _decodeAscii(body, pos, 3);
        frameSize =
            (body[pos + 3] << 16) | (body[pos + 4] << 8) | body[pos + 5];
      } else {
        frameId = _decodeAscii(body, pos, 4);
        if (majorVersion == 4) {
          final int syncsafeSize = _readSyncsafeInt32(body, pos + 4);
          final int rawSize = _readUint32BE(body, pos + 4);
          // Some broken v2.4 taggers write big-endian instead of syncsafe.
          if (pos + 10 + syncsafeSize <= body.length &&
              _looksLikeFrameHeaderOrPadding(body, pos + 10 + syncsafeSize)) {
            frameSize = syncsafeSize;
          } else if (pos + 10 + rawSize <= body.length) {
            frameSize = rawSize;
          } else {
            frameSize = syncsafeSize;
          }
        } else {
          frameSize = _readUint32BE(body, pos + 4);
        }
        frameFlagsLow = body[pos + 9];
      }

      if (!_isValidId3FrameId(frameId) || frameSize <= 0) {
        break;
      }

      final int payloadStart = pos + headerLen;
      final int payloadEnd = payloadStart + frameSize;
      if (payloadEnd > body.length) {
        break;
      }

      Uint8List payload = body.sublist(payloadStart, payloadEnd);
      pos = payloadEnd;

      if (majorVersion == 4) {
        final bool frameUnsync = globalUnsync || (frameFlagsLow & 0x02) != 0;
        final bool hasDataLengthIndicator = (frameFlagsLow & 0x01) != 0;
        if (hasDataLengthIndicator && payload.length >= 4) {
          payload = payload.sublist(4);
        }
        if (frameUnsync) {
          payload = _deunsynchronize(payload);
        }
      }

      if (frameId == 'APIC') {
        final EmbeddedArtworkData? art = _parseId3Apic(payload);
        if (art != null) {
          bestArtwork = _pickBetterEmbeddedArtwork(bestArtwork, art);
        }
      } else if (frameId == 'PIC') {
        final EmbeddedArtworkData? art = _parseId3v22Pic(payload);
        if (art != null) {
          bestArtwork = _pickBetterEmbeddedArtwork(bestArtwork, art);
        }
      } else if (frameId.startsWith('T') && frameId != 'TXXX') {
        final String? decoded = _decodeId3TextFrame(payload);
        if (decoded != null) {
          textFrames[frameId] = decoded;
        }
      }
    }

    final String? title = normalizeOptionalText(
      textFrames['TIT2'] ?? textFrames['TT2'],
    );
    final String? artist = normalizeOptionalText(
      textFrames['TPE1'] ?? textFrames['TP1'],
    );
    final String? albumArtist = normalizeOptionalText(
      textFrames['TPE2'] ?? textFrames['TP2'],
    );
    final String? album = normalizeOptionalText(
      textFrames['TALB'] ?? textFrames['TAL'],
    );
    final ParsedFraction track = parseFractionTag(
      textFrames['TRCK'] ?? textFrames['TRK'],
    );
    final ParsedFraction disc = parseFractionTag(
      textFrames['TPOS'] ?? textFrames['TPA'],
    );
    final int? year = normalizeYear(
      textFrames['TDRC'] ?? textFrames['TYER'] ?? textFrames['TYE'],
    );
    final String? genre = normalizeGenre(
      textFrames['TCON'] ?? textFrames['TCO'],
    );

    return RawAudioMetadata(
      title: title,
      artist: artist,
      albumArtist: albumArtist,
      album: album,
      trackNumber: track.index,
      totalTracks: track.total,
      discNumber: disc.index,
      totalDiscs: disc.total,
      year: year,
      genre: genre,
      embeddedArtwork: bestArtwork,
    );
  }

  static RawAudioMetadata _parseId3v1(Uint8List block128) {
    if (block128.length < 128 || !_hasMagic(block128, 0, 'TAG')) {
      return const RawAudioMetadata.empty();
    }
    final String? title = normalizeOptionalText(
      latin1.decode(block128.sublist(3, 33)),
    );
    final String? artist = normalizeOptionalText(
      latin1.decode(block128.sublist(33, 63)),
    );
    final String? album = normalizeOptionalText(
      latin1.decode(block128.sublist(63, 93)),
    );
    final int? year = normalizeYear(latin1.decode(block128.sublist(93, 97)));
    int? trackNumber;
    if (block128[125] == 0 && block128[126] > 0) {
      trackNumber = block128[126];
    }
    final int genreCode = block128[127];
    final String? genre = genreCode < 255
        ? normalizeGenre(genreCode.toString())
        : null;

    return RawAudioMetadata(
      title: title,
      artist: artist,
      album: album,
      trackNumber: trackNumber,
      year: year,
      genre: genre,
    );
  }

  static EmbeddedArtworkData? _parseId3Apic(Uint8List payload) {
    if (payload.length < 6) {
      return null;
    }
    final int encoding = payload[0];
    int pos = 1;

    // Null-terminated ASCII MIME type.
    final int mimeEnd = _indexOfByte(payload, 0x00, pos);
    if (mimeEnd < 0 || mimeEnd + 2 >= payload.length) {
      return null;
    }
    String mime = latin1.decode(payload.sublist(pos, mimeEnd)).trim();
    pos = mimeEnd + 1;

    final int pictureType = payload[pos];
    pos += 1;

    // Skip null-terminated description according to encoding.
    final int descEnd = _findStringTerminatorEnd(payload, pos, encoding);
    if (descEnd < 0 || descEnd >= payload.length) {
      return null;
    }

    final Uint8List imgBytes = payload.sublist(descEnd);
    if (imgBytes.isEmpty) {
      return null;
    }
    final ImageDimensions? dims = ImageHeaderParser.parse(imgBytes);
    if (mime.isEmpty || mime == 'image/' || mime == '-->') {
      mime = dims?.mimeType ?? 'image/jpeg';
    } else if (!mime.contains('/')) {
      mime = 'image/${mime.toLowerCase()}';
    }

    return EmbeddedArtworkData(
      bytes: imgBytes,
      mimeType: mime.toLowerCase(),
      width: dims?.width,
      height: dims?.height,
      pictureType: pictureType,
    );
  }

  static EmbeddedArtworkData? _parseId3v22Pic(Uint8List payload) {
    if (payload.length < 7) {
      return null;
    }
    final int encoding = payload[0];
    final String format = latin1
        .decode(payload.sublist(1, 4))
        .trim()
        .toLowerCase();
    final int pictureType = payload[4];
    final int descEnd = _findStringTerminatorEnd(payload, 5, encoding);
    if (descEnd < 0 || descEnd >= payload.length) {
      return null;
    }
    final Uint8List imgBytes = payload.sublist(descEnd);
    if (imgBytes.isEmpty) {
      return null;
    }
    final ImageDimensions? dims = ImageHeaderParser.parse(imgBytes);
    final String mime =
        dims?.mimeType ??
        (format == 'png' ? 'image/png' : 'image/jpeg');

    return EmbeddedArtworkData(
      bytes: imgBytes,
      mimeType: mime,
      width: dims?.width,
      height: dims?.height,
      pictureType: pictureType,
    );
  }

  static ({int? durationMs, int? bitrateKbps, int? sampleRateHz})
  _parseMpegAudioHeader(
    Uint8List bytes, {
    required int startOffset,
    required int totalFileSizeBytes,
    required bool hasId3v1Trailer,
  }) {
    if (startOffset < 0 || startOffset + 4 > bytes.length) {
      return (durationMs: null, bitrateKbps: null, sampleRateHz: null);
    }

    final int scanLimit = (startOffset + 16384) < bytes.length - 4
        ? (startOffset + 16384)
        : bytes.length - 4;

    for (int offset = startOffset; offset <= scanLimit; offset++) {
      if (bytes[offset] != 0xFF || (bytes[offset + 1] & 0xE0) != 0xE0) {
        continue;
      }

      final int b1 = bytes[offset + 1];
      final int b2 = bytes[offset + 2];
      final int b3 = bytes[offset + 3];

      final int versionBits = (b1 >> 3) & 0x03;
      final int layerBits = (b1 >> 1) & 0x03;
      final int bitrateIndex = (b2 >> 4) & 0x0F;
      final int sampleRateIndex = (b2 >> 2) & 0x03;
      final int channelMode = (b3 >> 6) & 0x03;

      if (versionBits == 1 ||
          layerBits == 0 ||
          bitrateIndex == 0 ||
          bitrateIndex == 15 ||
          sampleRateIndex == 3) {
        continue;
      }

      final bool isMpeg1 = versionBits == 3;
      final bool isMpeg2 = versionBits == 2;
      final int? sampleRate = _mpegSampleRate(versionBits, sampleRateIndex);
      final int? frameBitrate = _mpegBitrateKbps(
        isMpeg1: isMpeg1,
        layerBits: layerBits,
        bitrateIndex: bitrateIndex,
      );
      if (sampleRate == null || frameBitrate == null) {
        continue;
      }

      final int samplesPerFrame = layerBits == 3
          ? 384
          : (layerBits == 2 ? 1152 : (isMpeg1 ? 1152 : 576));

      // Check for Xing / Info VBR header inside Layer III frame.
      final int sideInfoSize = isMpeg1
          ? (channelMode == 3 ? 17 : 32)
          : (channelMode == 3 ? 9 : 17);
      final int xingOffset = offset + 4 + sideInfoSize;
      if (xingOffset + 12 <= bytes.length &&
          (_hasMagic(bytes, xingOffset, 'Xing') ||
              _hasMagic(bytes, xingOffset, 'Info'))) {
        final int xingFlags = _readUint32BE(bytes, xingOffset + 4);
        int cursor = xingOffset + 8;
        int? totalFrames;
        int? totalAudioBytes;
        if ((xingFlags & 0x01) != 0 && cursor + 4 <= bytes.length) {
          totalFrames = _readUint32BE(bytes, cursor);
          cursor += 4;
        }
        if ((xingFlags & 0x02) != 0 && cursor + 4 <= bytes.length) {
          totalAudioBytes = _readUint32BE(bytes, cursor);
        }
        if (totalFrames != null && totalFrames > 0) {
          final int durationMs =
              ((totalFrames * samplesPerFrame) * 1000) ~/ sampleRate;
          final int avgBitrate = (totalAudioBytes != null && durationMs > 0)
              ? (totalAudioBytes * 8) ~/ durationMs
              : frameBitrate;
          return (
            durationMs: durationMs,
            bitrateKbps: avgBitrate,
            sampleRateHz: sampleRate,
          );
        }
      }

      // Check for VBRI header at offset + 36.
      final int vbriOffset = offset + 36;
      if (vbriOffset + 18 <= bytes.length &&
          _hasMagic(bytes, vbriOffset, 'VBRI')) {
        final int totalAudioBytes = _readUint32BE(bytes, vbriOffset + 10);
        final int totalFrames = _readUint32BE(bytes, vbriOffset + 14);
        if (totalFrames > 0) {
          final int durationMs =
              ((totalFrames * samplesPerFrame) * 1000) ~/ sampleRate;
          final int avgBitrate = durationMs > 0
              ? (totalAudioBytes * 8) ~/ durationMs
              : frameBitrate;
          return (
            durationMs: durationMs,
            bitrateKbps: avgBitrate,
            sampleRateHz: sampleRate,
          );
        }
      }

      // CBR fallback using total file size minus tags.
      final int trailerBytes = hasId3v1Trailer ? 128 : 0;
      final int audioBytes = totalFileSizeBytes - offset - trailerBytes;
      final int? durationMs = (audioBytes > 0 && frameBitrate > 0)
          ? (audioBytes * 8) ~/ frameBitrate
          : null;
      return (
        durationMs: durationMs,
        bitrateKbps: isMpeg2 || isMpeg1 || versionBits == 0
            ? frameBitrate
            : null,
        sampleRateHz: sampleRate,
      );
    }

    return (durationMs: null, bitrateKbps: null, sampleRateHz: null);
  }

  // ---------------------------------------------------------------------------
  // FLAC (`fLaC` STREAMINFO + VORBIS_COMMENT + PICTURE)
  // ---------------------------------------------------------------------------

  static RawAudioMetadata parseFlac(
    Uint8List bytes, {
    int? totalFileSizeBytes,
  }) {
    if (bytes.length < 8 || !_hasMagic(bytes, 0, 'fLaC')) {
      return const RawAudioMetadata.empty();
    }

    int pos = 4;
    int? sampleRateHz;
    int? durationMs;
    int? bitrateKbps;
    final Map<String, String> comments = <String, String>{};
    EmbeddedArtworkData? bestArtwork;

    while (pos + 4 <= bytes.length) {
      final int headerByte = bytes[pos];
      final bool isLast = (headerByte & 0x80) != 0;
      final int blockType = headerByte & 0x7F;
      final int blockLen =
          (bytes[pos + 1] << 16) | (bytes[pos + 2] << 8) | bytes[pos + 3];
      final int blockStart = pos + 4;
      final int blockEnd = blockStart + blockLen;
      if (blockEnd > bytes.length) {
        break;
      }

      if (blockType == 0 && blockLen >= 18) {
        // STREAMINFO: bytes 10..17 pack sampleRate(20), channels(3), bps(5), totalSamples(36).
        final int b10 = bytes[blockStart + 10];
        final int b11 = bytes[blockStart + 11];
        final int b12 = bytes[blockStart + 12];
        final int b13 = bytes[blockStart + 13];
        final int b14 = bytes[blockStart + 14];
        final int b15 = bytes[blockStart + 15];
        final int b16 = bytes[blockStart + 16];
        final int b17 = bytes[blockStart + 17];

        final int sr = (b10 << 12) | (b11 << 4) | (b12 >> 4);
        final int totalSamples =
            ((b13 & 0x0F) << 32) |
            (b14 << 24) |
            (b15 << 16) |
            (b16 << 8) |
            b17;

        if (sr > 0) {
          sampleRateHz = sr;
          if (totalSamples > 0) {
            durationMs = (totalSamples * 1000) ~/ sr;
            if (totalFileSizeBytes != null &&
                durationMs > 0 &&
                totalFileSizeBytes > blockEnd) {
              bitrateKbps = ((totalFileSizeBytes - blockEnd) * 8) ~/ durationMs;
            }
          }
        }
      } else if (blockType == 4) {
        _parseVorbisComments(
          bytes.sublist(blockStart, blockEnd),
          comments,
          onEmbeddedPicture: (EmbeddedArtworkData art) {
            bestArtwork = _pickBetterEmbeddedArtwork(bestArtwork, art);
          },
        );
      } else if (blockType == 6) {
        final EmbeddedArtworkData? art = _parseFlacPictureBlock(
          bytes.sublist(blockStart, blockEnd),
        );
        if (art != null) {
          bestArtwork = _pickBetterEmbeddedArtwork(bestArtwork, art);
        }
      }

      pos = blockEnd;
      if (isLast) {
        break;
      }
    }

    return _metadataFromVorbisComments(
      comments,
      durationMs: durationMs,
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
      embeddedArtwork: bestArtwork,
    );
  }

  // ---------------------------------------------------------------------------
  // MP4 / M4A / AAC / ALAC (ISOBMFF `moov` / `mvhd` / `ilst`)
  // ---------------------------------------------------------------------------

  static RawAudioMetadata parseMp4(
    Uint8List bytes, {
    int? totalFileSizeBytes,
  }) {
    if (bytes.length < 8) {
      return const RawAudioMetadata.empty();
    }

    int offset = 0;
    while (offset + 8 <= bytes.length) {
      final ({int boxSize, int headerSize, String type})? box = _readMp4BoxHeader(
        bytes,
        offset,
      );
      if (box == null) {
        break;
      }
      final int boxEnd = offset + box.boxSize;
      if (box.type == 'moov') {
        final int clampedEnd = boxEnd <= bytes.length ? boxEnd : bytes.length;
        return parseMp4Moov(
          bytes.sublist(offset + box.headerSize, clampedEnd),
          totalFileSizeBytes: totalFileSizeBytes,
        );
      }
      if (boxEnd <= offset || boxEnd > bytes.length) {
        break;
      }
      offset = boxEnd;
    }

    return const RawAudioMetadata.empty();
  }

  /// Parses the interior payload of an ISOBMFF `moov` box (useful when `moov`
  /// is located at the end of a large M4A/ALAC file after `mdat`).
  static RawAudioMetadata parseMp4Moov(
    Uint8List moovPayload, {
    int? totalFileSizeBytes,
  }) {
    int? durationMs;
    int? sampleRateHz;
    String? title;
    String? artist;
    String? albumArtist;
    String? album;
    int? trackNumber;
    int? totalTracks;
    int? discNumber;
    int? totalDiscs;
    int? year;
    String? genre;
    EmbeddedArtworkData? bestArtwork;

    void walkContainer(Uint8List data, int start, int end, {int depth = 0}) {
      if (depth > 8) {
        return;
      }
      int pos = start;
      while (pos + 8 <= end) {
        final ({int boxSize, int headerSize, String type})? box =
            _readMp4BoxHeader(data, pos);
        if (box == null) {
          break;
        }
        final int bodyStart = pos + box.headerSize;
        final int boxEnd = (pos + box.boxSize) <= end
            ? (pos + box.boxSize)
            : end;
        if (boxEnd <= bodyStart) {
          break;
        }

        switch (box.type) {
          case 'mvhd':
            final int version = data[bodyStart];
            if (version == 0 && bodyStart + 20 <= boxEnd) {
              final int timescale = _readUint32BE(data, bodyStart + 12);
              final int duration = _readUint32BE(data, bodyStart + 16);
              if (timescale > 0 && duration > 0) {
                durationMs = (duration * 1000) ~/ timescale;
              }
            } else if (version == 1 && bodyStart + 32 <= boxEnd) {
              final int timescale = _readUint32BE(data, bodyStart + 20);
              final int duration = _readUint64BE(data, bodyStart + 24);
              if (timescale > 0 && duration > 0) {
                durationMs = (duration * 1000) ~/ timescale;
              }
            }
          case 'mdhd':
            final int version = data[bodyStart];
            if (version == 0 && bodyStart + 16 <= boxEnd) {
              final int ts = _readUint32BE(data, bodyStart + 12);
              if (ts >= 8000 && ts <= 384000) {
                sampleRateHz ??= ts;
              }
            } else if (version == 1 && bodyStart + 24 <= boxEnd) {
              final int ts = _readUint32BE(data, bodyStart + 20);
              if (ts >= 8000 && ts <= 384000) {
                sampleRateHz ??= ts;
              }
            }
          case 'trak' || 'mdia' || 'udta':
            walkContainer(data, bodyStart, boxEnd, depth: depth + 1);
          case 'meta':
            // FullBox: 4-byte version/flags precedes child atoms.
            if (bodyStart + 4 < boxEnd) {
              walkContainer(data, bodyStart + 4, boxEnd, depth: depth + 1);
            }
          case 'ilst':
            _parseMp4Ilst(
              data,
              bodyStart,
              boxEnd,
              onTag: (String atomType, Uint8List valueBytes, int dataType) {
                switch (atomType) {
                  case '\u00A9nam':
                    title ??= normalizeOptionalText(
                      utf8.decode(valueBytes, allowMalformed: true),
                    );
                  case '\u00A9ART':
                    artist ??= normalizeOptionalText(
                      utf8.decode(valueBytes, allowMalformed: true),
                    );
                  case 'aART':
                    albumArtist ??= normalizeOptionalText(
                      utf8.decode(valueBytes, allowMalformed: true),
                    );
                  case '\u00A9alb':
                    album ??= normalizeOptionalText(
                      utf8.decode(valueBytes, allowMalformed: true),
                    );
                  case '\u00A9day':
                    year ??= normalizeYear(
                      utf8.decode(valueBytes, allowMalformed: true),
                    );
                  case '\u00A9gen':
                    genre ??= normalizeGenre(
                      utf8.decode(valueBytes, allowMalformed: true),
                    );
                  case 'gnre':
                    if (valueBytes.length >= 2) {
                      final int code = _readUint16BE(valueBytes, 0);
                      if (code > 0) {
                        genre ??= normalizeGenre((code - 1).toString());
                      }
                    }
                  case 'trkn':
                    if (valueBytes.length >= 4) {
                      final int idx = _readUint16BE(valueBytes, 2);
                      if (idx > 0) {
                        trackNumber ??= idx;
                      }
                      if (valueBytes.length >= 6) {
                        final int total = _readUint16BE(valueBytes, 4);
                        if (total > 0) {
                          totalTracks ??= total;
                        }
                      }
                    }
                  case 'disk':
                    if (valueBytes.length >= 4) {
                      final int idx = _readUint16BE(valueBytes, 2);
                      if (idx > 0) {
                        discNumber ??= idx;
                      }
                      if (valueBytes.length >= 6) {
                        final int total = _readUint16BE(valueBytes, 4);
                        if (total > 0) {
                          totalDiscs ??= total;
                        }
                      }
                    }
                  case 'covr':
                    if (valueBytes.isNotEmpty) {
                      final ImageDimensions? dims = ImageHeaderParser.parse(
                        valueBytes,
                      );
                      final String mime =
                          dims?.mimeType ??
                          (dataType == 14 ? 'image/png' : 'image/jpeg');
                      final EmbeddedArtworkData art = EmbeddedArtworkData(
                        bytes: valueBytes,
                        mimeType: mime,
                        width: dims?.width,
                        height: dims?.height,
                        pictureType: 3,
                      );
                      bestArtwork = _pickBetterEmbeddedArtwork(
                        bestArtwork,
                        art,
                      );
                    }
                }
              },
            );
        }

        pos = boxEnd;
      }
    }

    walkContainer(moovPayload, 0, moovPayload.length);

    final int? bitrateKbps =
        (totalFileSizeBytes != null &&
            durationMs != null &&
            durationMs! > 0)
        ? (totalFileSizeBytes * 8) ~/ durationMs!
        : null;

    return RawAudioMetadata(
      title: title,
      artist: artist,
      albumArtist: albumArtist,
      album: album,
      trackNumber: trackNumber,
      totalTracks: totalTracks,
      discNumber: discNumber,
      totalDiscs: totalDiscs,
      year: year,
      genre: genre,
      durationMs: durationMs,
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
      embeddedArtwork: bestArtwork,
    );
  }

  static void _parseMp4Ilst(
    Uint8List data,
    int start,
    int end, {
    required void Function(
      String atomType,
      Uint8List valueBytes,
      int dataType,
    )
    onTag,
  }) {
    int pos = start;
    while (pos + 8 <= end) {
      final ({int boxSize, int headerSize, String type})? itemBox =
          _readMp4BoxHeader(data, pos);
      if (itemBox == null) {
        break;
      }
      final int itemStart = pos + itemBox.headerSize;
      final int itemEnd = (pos + itemBox.boxSize) <= end
          ? (pos + itemBox.boxSize)
          : end;

      int childPos = itemStart;
      while (childPos + 8 <= itemEnd) {
        final ({int boxSize, int headerSize, String type})? dataBox =
            _readMp4BoxHeader(data, childPos);
        if (dataBox == null) {
          break;
        }
        final int dataStart = childPos + dataBox.headerSize;
        final int dataEnd = (childPos + dataBox.boxSize) <= itemEnd
            ? (childPos + dataBox.boxSize)
            : itemEnd;
        if (dataBox.type == 'data' && dataStart + 8 <= dataEnd) {
          final int dataType = _readUint32BE(data, dataStart) & 0x00FFFFFF;
          final Uint8List value = data.sublist(dataStart + 8, dataEnd);
          onTag(itemBox.type, value, dataType);
        }
        if (dataEnd <= childPos) {
          break;
        }
        childPos = dataEnd;
      }

      if (itemEnd <= pos) {
        break;
      }
      pos = itemEnd;
    }
  }

  // ---------------------------------------------------------------------------
  // Ogg Vorbis & Ogg Opus
  // ---------------------------------------------------------------------------

  static RawAudioMetadata parseOgg(
    Uint8List headBytes, {
    Uint8List? tailBytes,
    int? totalFileSizeBytes,
  }) {
    if (headBytes.length < 27 || !_hasMagic(headBytes, 0, 'OggS')) {
      return const RawAudioMetadata.empty();
    }

    final List<Uint8List> packets = _extractOggPackets(headBytes, maxPackets: 4);
    if (packets.isEmpty) {
      return const RawAudioMetadata.empty();
    }

    int? sampleRateHz;
    int preSkip = 0;
    bool isOpus = false;
    final Map<String, String> comments = <String, String>{};
    EmbeddedArtworkData? bestArtwork;

    for (final Uint8List packet in packets) {
      if (packet.length >= 19 && _hasMagic(packet, 0, 'OpusHead')) {
        isOpus = true;
        preSkip = _readUint16LE(packet, 10);
        sampleRateHz = 48000;
      } else if (packet.length > 8 && _hasMagic(packet, 0, 'OpusTags')) {
        _parseVorbisComments(
          packet.sublist(8),
          comments,
          onEmbeddedPicture: (EmbeddedArtworkData art) {
            bestArtwork = _pickBetterEmbeddedArtwork(bestArtwork, art);
          },
        );
      } else if (packet.length >= 16 &&
          packet[0] == 0x01 &&
          _hasMagic(packet, 1, 'vorbis')) {
        final int sr = _readUint32LE(packet, 12);
        if (sr > 0) {
          sampleRateHz = sr;
        }
      } else if (packet.length > 7 &&
          packet[0] == 0x03 &&
          _hasMagic(packet, 1, 'vorbis')) {
        _parseVorbisComments(
          packet.sublist(7),
          comments,
          onEmbeddedPicture: (EmbeddedArtworkData art) {
            bestArtwork = _pickBetterEmbeddedArtwork(bestArtwork, art);
          },
        );
      }
    }

    int? durationMs;
    final Uint8List granuleSource = tailBytes ?? headBytes;
    final int? lastGranule = _findLastOggGranulePosition(granuleSource);
    if (lastGranule != null && lastGranule > 0 && sampleRateHz != null) {
      final int effectiveSamples = isOpus
          ? (lastGranule - preSkip)
          : lastGranule;
      if (effectiveSamples > 0) {
        durationMs = (effectiveSamples * 1000) ~/ sampleRateHz;
      }
    }

    final int? bitrateKbps =
        (totalFileSizeBytes != null &&
            durationMs != null &&
            durationMs > 0)
        ? (totalFileSizeBytes * 8) ~/ durationMs
        : null;

    return _metadataFromVorbisComments(
      comments,
      durationMs: durationMs,
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
      embeddedArtwork: bestArtwork,
    );
  }

  static List<Uint8List> _extractOggPackets(
    Uint8List bytes, {
    required int maxPackets,
  }) {
    final List<Uint8List> packets = <Uint8List>[];
    final BytesBuilder currentPacket = BytesBuilder(copy: false);
    int pos = 0;

    while (pos + 27 <= bytes.length && packets.length < maxPackets) {
      if (!_hasMagic(bytes, pos, 'OggS')) {
        break;
      }
      final int pageSegments = bytes[pos + 26];
      final int tableStart = pos + 27;
      final int dataStart = tableStart + pageSegments;
      if (dataStart > bytes.length) {
        break;
      }

      int cursor = dataStart;
      for (int s = 0; s < pageSegments; s++) {
        final int segLen = bytes[tableStart + s];
        if (cursor + segLen > bytes.length) {
          return packets;
        }
        if (segLen > 0) {
          currentPacket.add(bytes.sublist(cursor, cursor + segLen));
          cursor += segLen;
        }
        if (segLen < 255) {
          packets.add(currentPacket.takeBytes());
          if (packets.length >= maxPackets) {
            return packets;
          }
        }
      }
      pos = cursor;
    }

    return packets;
  }

  static int? _findLastOggGranulePosition(Uint8List bytes) {
    int? lastGranule;
    for (int i = bytes.length - 27; i >= 0; i--) {
      if (bytes[i] == 0x4F &&
          bytes[i + 1] == 0x67 &&
          bytes[i + 2] == 0x67 &&
          bytes[i + 3] == 0x53) {
        final int granule = _readInt64LE(bytes, i + 6);
        if (granule >= 0) {
          lastGranule = granule;
          break;
        }
      }
    }
    return lastGranule;
  }

  // ---------------------------------------------------------------------------
  // WAV (`RIFF....WAVE` `fmt `, `data`, `LIST/INFO`, `id3 `)
  // ---------------------------------------------------------------------------

  static RawAudioMetadata parseWav(
    Uint8List headBytes, {
    Uint8List? tailBytes,
    int? totalFileSizeBytes,
  }) {
    if (headBytes.length < 12 ||
        !_hasMagic(headBytes, 0, 'RIFF') ||
        !_hasMagic(headBytes, 8, 'WAVE')) {
      return const RawAudioMetadata.empty();
    }

    int? sampleRateHz;
    int? byteRate;
    int? dataChunkSize;
    final Map<String, String> infoTags = <String, String>{};
    RawAudioMetadata id3Metadata = const RawAudioMetadata.empty();

    void scanChunks(Uint8List buffer, int startOffset) {
      int pos = startOffset;
      while (pos + 8 <= buffer.length) {
        final String chunkId = _decodeAscii(buffer, pos, 4);
        final int chunkSize = _readUint32LE(buffer, pos + 4);
        final int bodyStart = pos + 8;
        final int bodyEnd = bodyStart + chunkSize;
        final int paddedNext = bodyEnd + (chunkSize.isOdd ? 1 : 0);

        if (chunkId == 'fmt ' && bodyStart + 16 <= buffer.length) {
          sampleRateHz = _readUint32LE(buffer, bodyStart + 4);
          byteRate = _readUint32LE(buffer, bodyStart + 8);
        } else if (chunkId == 'data') {
          dataChunkSize = chunkSize;
        } else if (chunkId == 'LIST' &&
            bodyStart + 4 <= buffer.length &&
            _hasMagic(buffer, bodyStart, 'INFO')) {
          final int infoEnd = bodyEnd <= buffer.length ? bodyEnd : buffer.length;
          int infoPos = bodyStart + 4;
          while (infoPos + 8 <= infoEnd) {
            final String subId = _decodeAscii(buffer, infoPos, 4);
            final int subSize = _readUint32LE(buffer, infoPos + 4);
            final int subStart = infoPos + 8;
            final int subEnd = subStart + subSize;
            if (subEnd > infoEnd) {
              break;
            }
            final String? value = normalizeOptionalText(
              utf8.decode(
                buffer.sublist(subStart, subEnd),
                allowMalformed: true,
              ),
            );
            if (value != null) {
              infoTags[subId] = value;
            }
            infoPos = subEnd + (subSize.isOdd ? 1 : 0);
          }
        } else if ((chunkId == 'id3 ' || chunkId == 'ID3 ') &&
            bodyEnd <= buffer.length) {
          id3Metadata = parseId3v2(buffer.sublist(bodyStart, bodyEnd));
        }

        if (paddedNext <= pos || paddedNext > buffer.length) {
          break;
        }
        pos = paddedNext;
      }
    }

    scanChunks(headBytes, 12);

    // Check trailing chunks after `data` when tailBytes are provided separately.
    if (tailBytes != null && !identical(tailBytes, headBytes)) {
      final int id3Index = _findAsciiSequence(tailBytes, 'ID3');
      if (id3Index >= 0 && !id3Metadata.hasAnyTag) {
        id3Metadata = parseId3v2(tailBytes.sublist(id3Index));
      }
      final int listIndex = _findAsciiSequence(tailBytes, 'LIST');
      if (listIndex >= 0 && infoTags.isEmpty) {
        scanChunks(tailBytes, listIndex);
      }
    }

    int? durationMs;
    int? bitrateKbps;
    if (byteRate != null && byteRate! > 0) {
      bitrateKbps = (byteRate! * 8) ~/ 1000;
      final int effectiveDataSize =
          dataChunkSize ??
          ((totalFileSizeBytes != null && totalFileSizeBytes > 44)
              ? totalFileSizeBytes - 44
              : 0);
      if (effectiveDataSize > 0) {
        durationMs = (effectiveDataSize * 1000) ~/ byteRate!;
      }
    }

    final ParsedFraction track = parseFractionTag(infoTags['ITRK']);
    final RawAudioMetadata infoMeta = RawAudioMetadata(
      title: normalizeOptionalText(infoTags['INAM']),
      artist: normalizeOptionalText(infoTags['IART']),
      album: normalizeOptionalText(infoTags['IPRD']),
      trackNumber: track.index,
      totalTracks: track.total,
      year: normalizeYear(infoTags['ICRD']),
      genre: normalizeGenre(infoTags['IGNR']),
      durationMs: durationMs,
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
    );

    return id3Metadata.mergeFallback(infoMeta);
  }

  // ---------------------------------------------------------------------------
  // Shared Vorbis Comment & FLAC Picture helpers
  // ---------------------------------------------------------------------------

  static void _parseVorbisComments(
    Uint8List block,
    Map<String, String> outComments, {
    void Function(EmbeddedArtworkData art)? onEmbeddedPicture,
  }) {
    if (block.length < 8) {
      return;
    }
    final int vendorLen = _readUint32LE(block, 0);
    int pos = 4 + vendorLen;
    if (pos + 4 > block.length) {
      return;
    }
    final int commentCount = _readUint32LE(block, pos);
    pos += 4;

    for (int i = 0; i < commentCount; i++) {
      if (pos + 4 > block.length) {
        break;
      }
      final int len = _readUint32LE(block, pos);
      pos += 4;
      if (pos + len > block.length) {
        break;
      }
      final String entry = utf8.decode(
        block.sublist(pos, pos + len),
        allowMalformed: true,
      );
      pos += len;

      final int eq = entry.indexOf('=');
      if (eq <= 0) {
        continue;
      }
      final String key = entry.substring(0, eq).trim().toUpperCase();
      final String rawValue = entry.substring(eq + 1);

      if (key == 'METADATA_BLOCK_PICTURE' && onEmbeddedPicture != null) {
        try {
          final Uint8List decoded = base64.decode(rawValue.trim());
          final EmbeddedArtworkData? art = _parseFlacPictureBlock(decoded);
          if (art != null) {
            onEmbeddedPicture(art);
          }
        } catch (_) {
          // Ignore malformed embedded base64 artwork.
        }
        continue;
      }

      final String? value = normalizeOptionalText(rawValue);
      if (value != null && !outComments.containsKey(key)) {
        outComments[key] = value;
      }
    }
  }

  static EmbeddedArtworkData? _parseFlacPictureBlock(Uint8List block) {
    if (block.length < 32) {
      return null;
    }
    int pos = 0;
    final int pictureType = _readUint32BE(block, pos);
    pos += 4;

    final int mimeLen = _readUint32BE(block, pos);
    pos += 4;
    if (pos + mimeLen + 4 > block.length) {
      return null;
    }
    String mime = latin1.decode(block.sublist(pos, pos + mimeLen)).trim();
    pos += mimeLen;

    final int descLen = _readUint32BE(block, pos);
    pos += 4 + descLen;
    if (pos + 20 > block.length) {
      return null;
    }

    final int declaredWidth = _readUint32BE(block, pos);
    final int declaredHeight = _readUint32BE(block, pos + 4);
    // Skip color depth (4) and indexed colors (4).
    pos += 16;

    final int dataLen = _readUint32BE(block, pos);
    pos += 4;
    if (dataLen <= 0 || pos + dataLen > block.length) {
      return null;
    }

    final Uint8List imgBytes = block.sublist(pos, pos + dataLen);
    final ImageDimensions? dims = ImageHeaderParser.parse(imgBytes);
    final int? width = dims?.width ?? (declaredWidth > 0 ? declaredWidth : null);
    final int? height =
        dims?.height ?? (declaredHeight > 0 ? declaredHeight : null);
    if (mime.isEmpty || !mime.contains('/')) {
      mime = dims?.mimeType ?? 'image/jpeg';
    }

    return EmbeddedArtworkData(
      bytes: imgBytes,
      mimeType: mime.toLowerCase(),
      width: width,
      height: height,
      pictureType: pictureType,
    );
  }

  static RawAudioMetadata _metadataFromVorbisComments(
    Map<String, String> comments, {
    int? durationMs,
    int? bitrateKbps,
    int? sampleRateHz,
    EmbeddedArtworkData? embeddedArtwork,
  }) {
    final ParsedFraction track = parseFractionTag(
      comments['TRACKNUMBER'] ?? comments['TRACK'],
    );
    final int? explicitTrackTotal = parseFractionTag(
      comments['TRACKTOTAL'] ?? comments['TOTALTRACKS'],
    ).index;

    final ParsedFraction disc = parseFractionTag(
      comments['DISCNUMBER'] ?? comments['DISC'],
    );
    final int? explicitDiscTotal = parseFractionTag(
      comments['DISCTOTAL'] ?? comments['TOTALDISCS'],
    ).index;

    return RawAudioMetadata(
      title: normalizeOptionalText(comments['TITLE']),
      artist: normalizeOptionalText(comments['ARTIST']),
      albumArtist: normalizeOptionalText(
        comments['ALBUMARTIST'] ?? comments['ALBUM_ARTIST'],
      ),
      album: normalizeOptionalText(comments['ALBUM']),
      trackNumber: track.index,
      totalTracks: explicitTrackTotal ?? track.total,
      discNumber: disc.index,
      totalDiscs: explicitDiscTotal ?? disc.total,
      year: normalizeYear(comments['DATE'] ?? comments['YEAR']),
      genre: normalizeGenre(comments['GENRE']),
      durationMs: durationMs,
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
      embeddedArtwork: embeddedArtwork,
    );
  }

  // ---------------------------------------------------------------------------
  // Low-level decoding & binary helpers
  // ---------------------------------------------------------------------------

  static EmbeddedArtworkData _pickBetterEmbeddedArtwork(
    EmbeddedArtworkData? current,
    EmbeddedArtworkData candidate,
  ) {
    if (current == null) {
      return candidate;
    }
    final int currentTier = current.pictureType == 3
        ? 3
        : ((current.pictureType == null || current.pictureType == 0) ? 2 : 1);
    final int candidateTier = candidate.pictureType == 3
        ? 3
        : ((candidate.pictureType == null || candidate.pictureType == 0)
              ? 2
              : 1);
    if (candidateTier != currentTier) {
      return candidateTier > currentTier ? candidate : current;
    }
    final int? curArea = current.pixelArea;
    final int? candArea = candidate.pixelArea;
    if (curArea != null && candArea != null && curArea != candArea) {
      return candArea > curArea ? candidate : current;
    }
    return candidate.byteSize > current.byteSize ? candidate : current;
  }

  static String? _decodeId3TextFrame(Uint8List payload) {
    if (payload.isEmpty) {
      return null;
    }
    final int encoding = payload[0];
    final Uint8List raw = payload.sublist(1);
    if (raw.isEmpty) {
      return null;
    }

    final String decoded = switch (encoding) {
      0 => _stripNullTerminatedLatin1(raw),
      1 => _decodeUtf16WithBom(raw),
      2 => _decodeUtf16(raw, bigEndian: true),
      3 => _stripNullTerminatedUtf8(raw),
      _ => _stripNullTerminatedUtf8(raw),
    };
    return normalizeOptionalText(decoded);
  }

  static String _stripNullTerminatedLatin1(Uint8List bytes) {
    final int nul = _indexOfByte(bytes, 0x00, 0);
    final Uint8List slice = nul >= 0 ? bytes.sublist(0, nul) : bytes;
    return latin1.decode(slice);
  }

  static String _stripNullTerminatedUtf8(Uint8List bytes) {
    final int nul = _indexOfByte(bytes, 0x00, 0);
    final Uint8List slice = nul >= 0 ? bytes.sublist(0, nul) : bytes;
    return utf8.decode(slice, allowMalformed: true);
  }

  static String _decodeUtf16WithBom(Uint8List bytes) {
    if (bytes.length < 2) {
      return '';
    }
    if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _decodeUtf16(bytes.sublist(2), bigEndian: true);
    }
    if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _decodeUtf16(bytes.sublist(2), bigEndian: false);
    }
    return _decodeUtf16(bytes, bigEndian: false);
  }

  static String _decodeUtf16(Uint8List bytes, {required bool bigEndian}) {
    final List<int> codeUnits = <int>[];
    for (int i = 0; i + 1 < bytes.length; i += 2) {
      final int unit = bigEndian
          ? ((bytes[i] << 8) | bytes[i + 1])
          : (bytes[i] | (bytes[i + 1] << 8));
      if (unit == 0x0000) {
        break;
      }
      codeUnits.add(unit);
    }
    return String.fromCharCodes(codeUnits);
  }

  static int _findStringTerminatorEnd(
    Uint8List bytes,
    int start,
    int encoding,
  ) {
    if (encoding == 1 || encoding == 2) {
      for (int i = start; i + 1 < bytes.length; i += 2) {
        if (bytes[i] == 0x00 && bytes[i + 1] == 0x00) {
          return i + 2;
        }
      }
      return -1;
    }
    final int nul = _indexOfByte(bytes, 0x00, start);
    return nul >= 0 ? nul + 1 : -1;
  }

  static Uint8List _deunsynchronize(Uint8List bytes) {
    final BytesBuilder builder = BytesBuilder(copy: false);
    int i = 0;
    while (i < bytes.length) {
      builder.addByte(bytes[i]);
      if (bytes[i] == 0xFF && i + 1 < bytes.length && bytes[i + 1] == 0x00) {
        i += 2;
      } else {
        i += 1;
      }
    }
    return builder.takeBytes();
  }

  static bool _isValidId3FrameId(String id) {
    if (id.length != 3 && id.length != 4) {
      return false;
    }
    for (int i = 0; i < id.length; i++) {
      final int ch = id.codeUnitAt(i);
      final bool isUpper = ch >= 0x41 && ch <= 0x5A;
      final bool isDigit = ch >= 0x30 && ch <= 0x39;
      if (!isUpper && !isDigit) {
        return false;
      }
    }
    return true;
  }

  static bool _looksLikeFrameHeaderOrPadding(Uint8List body, int offset) {
    if (offset >= body.length) {
      return true;
    }
    if (body[offset] == 0x00) {
      return true;
    }
    if (offset + 4 > body.length) {
      return false;
    }
    return _isValidId3FrameId(_decodeAscii(body, offset, 4));
  }

  static ({int boxSize, int headerSize, String type})? _readMp4BoxHeader(
    Uint8List bytes,
    int offset,
  ) {
    if (offset + 8 > bytes.length) {
      return null;
    }
    int size = _readUint32BE(bytes, offset);
    final String type = latin1.decode(bytes.sublist(offset + 4, offset + 8));
    int headerSize = 8;
    if (size == 1) {
      if (offset + 16 > bytes.length) {
        return null;
      }
      size = _readUint64BE(bytes, offset + 8);
      headerSize = 16;
    } else if (size == 0) {
      size = bytes.length - offset;
    }
    if (size < headerSize) {
      return null;
    }
    return (boxSize: size, headerSize: headerSize, type: type);
  }

  static int? _mpegSampleRate(int versionBits, int sampleRateIndex) {
    const List<int> mpeg1 = <int>[44100, 48000, 32000];
    const List<int> mpeg2 = <int>[22050, 24000, 16000];
    const List<int> mpeg25 = <int>[11025, 12000, 8000];
    if (sampleRateIndex < 0 || sampleRateIndex > 2) {
      return null;
    }
    return switch (versionBits) {
      3 => mpeg1[sampleRateIndex],
      2 => mpeg2[sampleRateIndex],
      0 => mpeg25[sampleRateIndex],
      _ => null,
    };
  }

  static int? _mpegBitrateKbps({
    required bool isMpeg1,
    required int layerBits,
    required int bitrateIndex,
  }) {
    if (bitrateIndex <= 0 || bitrateIndex >= 15) {
      return null;
    }
    const List<int> v1L1 = <int>[
      0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448,
    ];
    const List<int> v1L2 = <int>[
      0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384,
    ];
    const List<int> v1L3 = <int>[
      0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320,
    ];
    const List<int> v2L1 = <int>[
      0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256,
    ];
    const List<int> v2L23 = <int>[
      0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160,
    ];

    if (isMpeg1) {
      return switch (layerBits) {
        3 => v1L1[bitrateIndex],
        2 => v1L2[bitrateIndex],
        1 => v1L3[bitrateIndex],
        _ => null,
      };
    }
    return switch (layerBits) {
      3 => v2L1[bitrateIndex],
      2 || 1 => v2L23[bitrateIndex],
      _ => null,
    };
  }

  static bool _hasMagic(Uint8List bytes, int offset, String ascii) {
    if (offset < 0 || offset + ascii.length > bytes.length) {
      return false;
    }
    for (int i = 0; i < ascii.length; i++) {
      if (bytes[offset + i] != ascii.codeUnitAt(i)) {
        return false;
      }
    }
    return true;
  }

  static int _findAsciiSequence(Uint8List bytes, String ascii) {
    final int len = ascii.length;
    if (bytes.length < len) {
      return -1;
    }
    for (int i = 0; i <= bytes.length - len; i++) {
      if (_hasMagic(bytes, i, ascii)) {
        return i;
      }
    }
    return -1;
  }

  static String _decodeAscii(Uint8List bytes, int offset, int length) {
    return String.fromCharCodes(bytes.sublist(offset, offset + length));
  }

  static int _indexOfByte(Uint8List bytes, int target, int start) {
    for (int i = start; i < bytes.length; i++) {
      if (bytes[i] == target) {
        return i;
      }
    }
    return -1;
  }

  static int _readSyncsafeInt32(Uint8List bytes, int offset) {
    return ((bytes[offset] & 0x7F) << 21) |
        ((bytes[offset + 1] & 0x7F) << 14) |
        ((bytes[offset + 2] & 0x7F) << 7) |
        (bytes[offset + 3] & 0x7F);
  }

  static int _readUint16BE(Uint8List bytes, int offset) =>
      (bytes[offset] << 8) | bytes[offset + 1];

  static int _readUint16LE(Uint8List bytes, int offset) =>
      bytes[offset] | (bytes[offset + 1] << 8);

  static int _readUint32BE(Uint8List bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];

  static int _readUint32LE(Uint8List bytes, int offset) =>
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);

  static int _readUint64BE(Uint8List bytes, int offset) {
    final int high = _readUint32BE(bytes, offset);
    final int low = _readUint32BE(bytes, offset + 4);
    return (high << 32) | low;
  }

  static int _readInt64LE(Uint8List bytes, int offset) {
    final ByteData view = ByteData.sublistView(bytes, offset, offset + 8);
    return view.getInt64(0, Endian.little);
  }
}
