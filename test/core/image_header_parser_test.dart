import 'dart:typed_data';

import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _buildPngHeader(int width, int height) {
  final Uint8List bytes = Uint8List(24);
  bytes.setAll(0, const <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  bytes.setAll(12, const <int>[0x49, 0x48, 0x44, 0x52]); // IHDR
  final ByteData view = ByteData.sublistView(bytes);
  view.setUint32(16, width);
  view.setUint32(20, height);
  return bytes;
}

Uint8List _buildJpegHeader(int width, int height) {
  final BytesBuilder b = BytesBuilder();
  b.add(const <int>[0xFF, 0xD8]); // SOI
  // APP0 dummy segment (length = 6)
  b.add(const <int>[0xFF, 0xE0, 0x00, 0x06, 0x4A, 0x46, 0x49, 0x46]);
  // SOF0 segment: precision=8, height, width, components=3
  b.add(const <int>[
    0xFF,
    0xC0,
    0x00,
    0x0B,
    0x08,
    0x00,
    0x00,
    0x00,
    0x00,
    0x03,
    0x01,
    0x11,
    0x00,
  ]);
  final Uint8List out = b.toBytes();
  final ByteData view = ByteData.sublistView(out);
  view.setUint16(15, height);
  view.setUint16(17, width);
  return out;
}

Uint8List _buildWebpVp8xHeader(int width, int height) {
  final Uint8List bytes = Uint8List(30);
  bytes.setAll(0, 'RIFF'.codeUnits);
  bytes.setAll(8, 'WEBP'.codeUnits);
  bytes.setAll(12, 'VP8X'.codeUnits);
  final int w = width - 1;
  final int h = height - 1;
  bytes[24] = w & 0xFF;
  bytes[25] = (w >> 8) & 0xFF;
  bytes[26] = (w >> 16) & 0xFF;
  bytes[27] = h & 0xFF;
  bytes[28] = (h >> 8) & 0xFF;
  bytes[29] = (h >> 16) & 0xFF;
  return bytes;
}

void main() {
  group('ImageHeaderParser', () {
    test('parses PNG, JPEG, and WebP header dimensions without decoding pixels', () {
      expect(
        ImageHeaderParser.parse(_buildPngHeader(1417, 1417)),
        equals(
          const ImageDimensions(
            width: 1417,
            height: 1417,
            mimeType: 'image/png',
          ),
        ),
      );
      expect(
        ImageHeaderParser.parse(_buildJpegHeader(600, 600)),
        equals(
          const ImageDimensions(
            width: 600,
            height: 600,
            mimeType: 'image/jpeg',
          ),
        ),
      );
      expect(
        ImageHeaderParser.parse(_buildWebpVp8xHeader(1200, 1200)),
        equals(
          const ImageDimensions(
            width: 1200,
            height: 1200,
            mimeType: 'image/webp',
          ),
        ),
      );
    });

    test('returns null cleanly on empty or invalid image bytes', () {
      expect(ImageHeaderParser.parse(Uint8List(0)), isNull);
      expect(ImageHeaderParser.parse(Uint8List.fromList(<int>[1, 2, 3])), isNull);
      expect(
        ImageHeaderParser.parse(Uint8List.fromList('not an image file'.codeUnits)),
        isNull,
      );
    });
  });
}
