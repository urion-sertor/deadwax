import 'dart:convert';
import 'dart:typed_data';

/// Binary wire opcodes defined by the local Discord IPC protocol.
enum DiscordIpcOpcode {
  handshake(0),
  frame(1),
  close(2),
  ping(3),
  pong(4);

  const DiscordIpcOpcode(this.wireValue);

  final int wireValue;

  static DiscordIpcOpcode? fromWireValue(int value) {
    for (final DiscordIpcOpcode opcode in values) {
      if (opcode.wireValue == value) {
        return opcode;
      }
    }
    return null;
  }
}

/// Decoded Discord IPC frame containing an opcode and JSON object payload.
final class DiscordIpcFrame {
  const DiscordIpcFrame({
    required this.opcode,
    required this.payload,
  });

  final DiscordIpcOpcode opcode;
  final Map<String, Object?> payload;

  String? get command => payload['cmd'] as String?;
  String? get event => payload['evt'] as String?;
  String? get nonce => payload['nonce'] as String?;
  bool get isErrorEvent => event == 'ERROR';
}

/// Thrown when a Discord IPC binary frame is malformed or violates bounds.
final class DiscordIpcFormatException implements FormatException {
  const DiscordIpcFormatException(this.message);

  @override
  final String message;

  @override
  int? get offset => null;

  @override
  Object? get source => null;

  @override
  String toString() => 'DiscordIpcFormatException: $message';
}

/// Pure encoder/decoder for Discord IPC binary frames.
///
/// Wire format: `[uint32 LE opcode][uint32 LE payloadLength][UTF-8 JSON bytes]`.
abstract final class DiscordIpcCodec {
  static const int headerByteLength = 8;
  static const int maxPayloadBytes = 1024 * 1024;

  static Uint8List encode(DiscordIpcFrame frame) {
    final List<int> bodyBytes = utf8.encode(jsonEncode(frame.payload));
    if (bodyBytes.length > maxPayloadBytes) {
      throw DiscordIpcFormatException(
        'Payload size ${bodyBytes.length} exceeds max $maxPayloadBytes bytes.',
      );
    }

    final Uint8List buffer = Uint8List(headerByteLength + bodyBytes.length);
    final ByteData header = ByteData.sublistView(buffer, 0, headerByteLength);
    header.setUint32(0, frame.opcode.wireValue, Endian.little);
    header.setUint32(4, bodyBytes.length, Endian.little);
    buffer.setRange(headerByteLength, buffer.length, bodyBytes);
    return buffer;
  }

  static Uint8List encodeHandshake(
    String clientId, {
    int version = 1,
  }) {
    final String trimmedId = clientId.trim();
    if (trimmedId.isEmpty) {
      throw const DiscordIpcFormatException(
        'Discord client ID must not be empty.',
      );
    }
    return encode(
      DiscordIpcFrame(
        opcode: DiscordIpcOpcode.handshake,
        payload: <String, Object?>{
          'v': version,
          'client_id': trimmedId,
        },
      ),
    );
  }

  static Uint8List encodeFramePayload(Map<String, Object?> payload) {
    return encode(
      DiscordIpcFrame(
        opcode: DiscordIpcOpcode.frame,
        payload: payload,
      ),
    );
  }

  static Uint8List encodePong(Map<String, Object?> payload) {
    return encode(
      DiscordIpcFrame(
        opcode: DiscordIpcOpcode.pong,
        payload: payload,
      ),
    );
  }

  /// Decodes a single complete binary frame from [bytes].
  static DiscordIpcFrame decodeSingle(Uint8List bytes) {
    if (bytes.length < headerByteLength) {
      throw DiscordIpcFormatException(
        'Frame too short: expected at least $headerByteLength bytes, got ${bytes.length}.',
      );
    }
    final ByteData header = ByteData.sublistView(bytes, 0, headerByteLength);
    final int rawOpcode = header.getUint32(0, Endian.little);
    final int payloadLength = header.getUint32(4, Endian.little);
    final DiscordIpcOpcode? opcode = DiscordIpcOpcode.fromWireValue(rawOpcode);
    if (opcode == null) {
      throw DiscordIpcFormatException('Unknown Discord IPC opcode: $rawOpcode.');
    }
    if (payloadLength > maxPayloadBytes) {
      throw DiscordIpcFormatException(
        'Declared payload length $payloadLength exceeds max $maxPayloadBytes bytes.',
      );
    }
    final int expectedLength = headerByteLength + payloadLength;
    if (bytes.length != expectedLength) {
      throw DiscordIpcFormatException(
        'Expected exact frame length $expectedLength bytes, got ${bytes.length}.',
      );
    }
    return _decodeBody(
      opcode: opcode,
      bodyBytes: Uint8List.sublistView(bytes, headerByteLength, expectedLength),
    );
  }

  static DiscordIpcFrame _decodeBody({
    required DiscordIpcOpcode opcode,
    required Uint8List bodyBytes,
  }) {
    if (bodyBytes.isEmpty) {
      return DiscordIpcFrame(
        opcode: opcode,
        payload: const <String, Object?>{},
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bodyBytes));
    } on FormatException catch (error) {
      throw DiscordIpcFormatException('Invalid JSON/UTF-8 payload: $error');
    }

    if (decoded is! Map<Object?, Object?>) {
      throw const DiscordIpcFormatException(
        'Discord IPC payload must be a JSON object.',
      );
    }

    final Map<String, Object?> typedPayload = <String, Object?>{};
    for (final MapEntry<Object?, Object?> entry in decoded.entries) {
      typedPayload[entry.key.toString()] = entry.value;
    }

    return DiscordIpcFrame(
      opcode: opcode,
      payload: typedPayload,
    );
  }
}

/// Incremental streaming decoder for chunked or coalesced Discord IPC pipe reads.
final class DiscordIpcFrameDecoder {
  final List<int> _buffer = <int>[];

  int get bufferedByteCount => _buffer.length;

  void addBytes(List<int> chunk) {
    if (chunk.isEmpty) {
      return;
    }
    _buffer.addAll(chunk);
  }

  void reset() {
    _buffer.clear();
  }

  /// Extracts all complete frames currently buffered, preserving trailing fragments.
  List<DiscordIpcFrame> drainFrames() {
    final List<DiscordIpcFrame> frames = <DiscordIpcFrame>[];

    while (_buffer.length >= DiscordIpcCodec.headerByteLength) {
      final Uint8List headerBytes = Uint8List.fromList(
        _buffer.sublist(0, DiscordIpcCodec.headerByteLength),
      );
      final ByteData header = ByteData.sublistView(headerBytes);
      final int rawOpcode = header.getUint32(0, Endian.little);
      final int payloadLength = header.getUint32(4, Endian.little);

      final DiscordIpcOpcode? opcode = DiscordIpcOpcode.fromWireValue(rawOpcode);
      if (opcode == null) {
        _buffer.clear();
        throw DiscordIpcFormatException(
          'Unknown Discord IPC opcode: $rawOpcode.',
        );
      }
      if (payloadLength > DiscordIpcCodec.maxPayloadBytes) {
        _buffer.clear();
        throw DiscordIpcFormatException(
          'Declared payload length $payloadLength exceeds max ${DiscordIpcCodec.maxPayloadBytes} bytes.',
        );
      }

      final int totalLength = DiscordIpcCodec.headerByteLength + payloadLength;
      if (_buffer.length < totalLength) {
        break;
      }

      final Uint8List frameBytes = Uint8List.fromList(
        _buffer.sublist(0, totalLength),
      );
      _buffer.removeRange(0, totalLength);
      frames.add(DiscordIpcCodec.decodeSingle(frameBytes));
    }

    return frames;
  }
}

/// Exponential backoff schedule capped at 30 seconds (SPEC.md section 5).
final class DiscordReconnectPolicy {
  const DiscordReconnectPolicy({
    this.initialDelayMs = 2000,
    this.maxDelayMs = 30000,
  });

  final int initialDelayMs;
  final int maxDelayMs;

  Duration delayForAttempt(int attempt) {
    if (attempt <= 1) {
      return Duration(milliseconds: initialDelayMs);
    }

    int delay = initialDelayMs;
    for (int step = 1; step < attempt; step++) {
      if (delay >= maxDelayMs) {
        return Duration(milliseconds: maxDelayMs);
      }
      delay *= 2;
    }

    return Duration(milliseconds: delay > maxDelayMs ? maxDelayMs : delay);
  }
}
