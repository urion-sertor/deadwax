import 'dart:typed_data';

/// Pixel dimensions and MIME type extracted from an image file header.
final class ImageDimensions {
  const ImageDimensions({
    required this.width,
    required this.height,
    required this.mimeType,
  });

  final int width;
  final int height;
  final String mimeType;

  int get pixelArea => width * height;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ImageDimensions &&
        other.width == width &&
        other.height == height &&
        other.mimeType == mimeType;
  }

  @override
  int get hashCode => Object.hash(width, height, mimeType);

  @override
  String toString() =>
      'ImageDimensions(${width}x$height, mimeType: $mimeType)';
}

/// Pure Dart zero-decode image header parser supporting PNG, JPEG, WebP, GIF, and BMP.
abstract final class ImageHeaderParser {
  /// Extracts dimensions and MIME type from raw image header bytes, or `null`
  /// if the bytes are truncated or unrecognized.
  static ImageDimensions? parse(Uint8List bytes) {
    if (bytes.length < 10) {
      return null;
    }
    return _tryParsePng(bytes) ??
        _tryParseJpeg(bytes) ??
        _tryParseWebp(bytes) ??
        _tryParseGif(bytes) ??
        _tryParseBmp(bytes);
  }

  static ImageDimensions? _tryParsePng(Uint8List bytes) {
    if (bytes.length < 24) {
      return null;
    }
    if (bytes[0] != 0x89 ||
        bytes[1] != 0x50 ||
        bytes[2] != 0x4E ||
        bytes[3] != 0x47 ||
        bytes[4] != 0x0D ||
        bytes[5] != 0x0A ||
        bytes[6] != 0x1A ||
        bytes[7] != 0x0A) {
      return null;
    }
    // Confirm IHDR chunk at bytes 12..15.
    if (bytes[12] != 0x49 ||
        bytes[13] != 0x48 ||
        bytes[14] != 0x44 ||
        bytes[15] != 0x52) {
      return null;
    }
    final ByteData data = ByteData.sublistView(bytes);
    final int width = data.getUint32(16);
    final int height = data.getUint32(20);
    if (width <= 0 || height <= 0) {
      return null;
    }
    return ImageDimensions(width: width, height: height, mimeType: 'image/png');
  }

  static ImageDimensions? _tryParseJpeg(Uint8List bytes) {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return null;
    }

    int offset = 2;
    while (offset + 1 < bytes.length) {
      // Find next marker prefix 0xFF.
      if (bytes[offset] != 0xFF) {
        offset++;
        continue;
      }
      while (offset < bytes.length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= bytes.length) {
        return null;
      }

      final int marker = bytes[offset];
      offset++;

      // Standalone markers without length.
      if (marker == 0x00 ||
          marker == 0x01 ||
          (marker >= 0xD0 && marker <= 0xD8)) {
        continue;
      }
      // EOI or Start of Scan: dimensions should have appeared before SOS.
      if (marker == 0xD9 || marker == 0xDA) {
        return null;
      }

      if (offset + 2 > bytes.length) {
        return null;
      }
      final int segmentLength = (bytes[offset] << 8) | bytes[offset + 1];
      if (segmentLength < 2) {
        return null;
      }

      // SOF0..SOF3, SOF5..SOF7, SOF9..SOF11, SOF13..SOF15
      final bool isSof =
          (marker >= 0xC0 && marker <= 0xC3) ||
          (marker >= 0xC5 && marker <= 0xC7) ||
          (marker >= 0xC9 && marker <= 0xCB) ||
          (marker >= 0xCD && marker <= 0xCF);
      if (isSof) {
        if (offset + 7 > bytes.length) {
          return null;
        }
        final int height = (bytes[offset + 3] << 8) | bytes[offset + 4];
        final int width = (bytes[offset + 5] << 8) | bytes[offset + 6];
        if (width <= 0 || height <= 0) {
          return null;
        }
        return ImageDimensions(
          width: width,
          height: height,
          mimeType: 'image/jpeg',
        );
      }

      offset += segmentLength;
    }
    return null;
  }

  static ImageDimensions? _tryParseWebp(Uint8List bytes) {
    if (bytes.length < 30) {
      return null;
    }
    // RIFF....WEBP
    if (bytes[0] != 0x52 ||
        bytes[1] != 0x49 ||
        bytes[2] != 0x46 ||
        bytes[3] != 0x46 ||
        bytes[8] != 0x57 ||
        bytes[9] != 0x45 ||
        bytes[10] != 0x42 ||
        bytes[11] != 0x50) {
      return null;
    }

    final String chunk = String.fromCharCodes(bytes.sublist(12, 16));
    if (chunk == 'VP8X' && bytes.length >= 30) {
      final int width = 1 + (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16));
      final int height = 1 + (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16));
      if (width > 0 && height > 0) {
        return ImageDimensions(
          width: width,
          height: height,
          mimeType: 'image/webp',
        );
      }
    } else if (chunk == 'VP8L' && bytes.length >= 25 && bytes[20] == 0x2F) {
      final int b0 = bytes[21];
      final int b1 = bytes[22];
      final int b2 = bytes[23];
      final int b3 = bytes[24];
      final int bits = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
      final int width = (bits & 0x3FFF) + 1;
      final int height = ((bits >> 14) & 0x3FFF) + 1;
      if (width > 0 && height > 0) {
        return ImageDimensions(
          width: width,
          height: height,
          mimeType: 'image/webp',
        );
      }
    } else if (chunk == 'VP8 ' &&
        bytes.length >= 30 &&
        bytes[23] == 0x9D &&
        bytes[24] == 0x01 &&
        bytes[25] == 0x2A) {
      final int width = (bytes[26] | (bytes[27] << 8)) & 0x3FFF;
      final int height = (bytes[28] | (bytes[29] << 8)) & 0x3FFF;
      if (width > 0 && height > 0) {
        return ImageDimensions(
          width: width,
          height: height,
          mimeType: 'image/webp',
        );
      }
    }
    return null;
  }

  static ImageDimensions? _tryParseGif(Uint8List bytes) {
    if (bytes.length < 10) {
      return null;
    }
    final String sig = String.fromCharCodes(bytes.sublist(0, 6));
    if (sig != 'GIF87a' && sig != 'GIF89a') {
      return null;
    }
    final int width = bytes[6] | (bytes[7] << 8);
    final int height = bytes[8] | (bytes[9] << 8);
    if (width <= 0 || height <= 0) {
      return null;
    }
    return ImageDimensions(width: width, height: height, mimeType: 'image/gif');
  }

  static ImageDimensions? _tryParseBmp(Uint8List bytes) {
    if (bytes.length < 26 || bytes[0] != 0x42 || bytes[1] != 0x4D) {
      return null;
    }
    final ByteData data = ByteData.sublistView(bytes);
    final int width = data.getInt32(18, Endian.little).abs();
    final int height = data.getInt32(22, Endian.little).abs();
    if (width <= 0 || height <= 0) {
      return null;
    }
    return ImageDimensions(width: width, height: height, mimeType: 'image/bmp');
  }
}
