import 'dart:convert';
import 'dart:typed_data';

import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DiscordIpcCodec', () {
    test('encodes little-endian header using UTF-8 byte length for multibyte text', () {
      final Map<String, Object?> payload = <String, Object?>{
        'cmd': 'SET_ACTIVITY',
        'state': 'Frank Ocean — Canción',
      };
      final Uint8List encoded = DiscordIpcCodec.encodeFramePayload(payload);

      final List<int> expectedBody = utf8.encode(jsonEncode(payload));
      expect(expectedBody.length, greaterThan(jsonEncode(payload).length));

      final ByteData header = ByteData.sublistView(encoded, 0, 8);
      expect(header.getUint32(0, Endian.little), equals(1));
      expect(header.getUint32(4, Endian.little), equals(expectedBody.length));
      expect(encoded.length, equals(8 + expectedBody.length));

      final DiscordIpcFrame decoded = DiscordIpcCodec.decodeSingle(encoded);
      expect(decoded.opcode, equals(DiscordIpcOpcode.frame));
      expect(decoded.payload['state'], equals('Frank Ocean — Canción'));
    });

    test('encodes handshake frame with opcode 0 and rejects blank clientId', () {
      final Uint8List handshake = DiscordIpcCodec.encodeHandshake('1234567890');
      final DiscordIpcFrame decoded = DiscordIpcCodec.decodeSingle(handshake);

      expect(decoded.opcode, equals(DiscordIpcOpcode.handshake));
      expect(decoded.payload['v'], equals(1));
      expect(decoded.payload['client_id'], equals('1234567890'));

      expect(
        () => DiscordIpcCodec.encodeHandshake('   '),
        throwsA(isA<DiscordIpcFormatException>()),
      );
    });

    test('rejects truncated, unknown-opcode, or non-object JSON frames', () {
      expect(
        () => DiscordIpcCodec.decodeSingle(Uint8List.fromList(<int>[0, 1, 2])),
        throwsA(isA<DiscordIpcFormatException>()),
      );

      final Uint8List badOpcode = Uint8List(10);
      ByteData.sublistView(badOpcode)
        ..setUint32(0, 99, Endian.little)
        ..setUint32(4, 2, Endian.little);
      badOpcode[8] = 0x7b; // {
      badOpcode[9] = 0x7d; // }

      expect(
        () => DiscordIpcCodec.decodeSingle(badOpcode),
        throwsA(isA<DiscordIpcFormatException>()),
      );

      final Uint8List arrayBody = Uint8List(10);
      ByteData.sublistView(arrayBody)
        ..setUint32(0, 1, Endian.little)
        ..setUint32(4, 2, Endian.little);
      arrayBody[8] = 0x5b; // [
      arrayBody[9] = 0x5d; // ]

      expect(
        () => DiscordIpcCodec.decodeSingle(arrayBody),
        throwsA(isA<DiscordIpcFormatException>()),
      );
    });
  });

  group('DiscordIpcFrameDecoder', () {
    test('reassembles byte-by-byte fragmented frames and coalesced multi-frames', () {
      final Uint8List frame1 = DiscordIpcCodec.encode(
        const DiscordIpcFrame(
          opcode: DiscordIpcOpcode.frame,
          payload: <String, Object?>{'cmd': 'DISPATCH', 'evt': 'READY'},
        ),
      );
      final Uint8List frame2 = DiscordIpcCodec.encode(
        const DiscordIpcFrame(
          opcode: DiscordIpcOpcode.ping,
          payload: <String, Object?>{'seq': 42},
        ),
      );

      final DiscordIpcFrameDecoder decoder = DiscordIpcFrameDecoder();
      final Uint8List combined = Uint8List.fromList(<int>[...frame1, ...frame2]);

      final List<DiscordIpcFrame> drained = <DiscordIpcFrame>[];
      for (int i = 0; i < combined.length; i++) {
        decoder.addBytes(<int>[combined[i]]);
        drained.addAll(decoder.drainFrames());
      }

      expect(drained.length, equals(2));
      expect(drained[0].event, equals('READY'));
      expect(drained[1].opcode, equals(DiscordIpcOpcode.ping));
      expect(drained[1].payload['seq'], equals(42));
      expect(decoder.bufferedByteCount, equals(0));
    });

    test('guards against oversized frame length declarations', () {
      final Uint8List oversizedHeader = Uint8List(8);
      ByteData.sublistView(oversizedHeader)
        ..setUint32(0, 1, Endian.little)
        ..setUint32(4, DiscordIpcCodec.maxPayloadBytes + 1, Endian.little);

      final DiscordIpcFrameDecoder decoder = DiscordIpcFrameDecoder();
      decoder.addBytes(oversizedHeader);

      expect(
        decoder.drainFrames,
        throwsA(isA<DiscordIpcFormatException>()),
      );
      expect(decoder.bufferedByteCount, equals(0));
    });
  });

  group('DiscordReconnectPolicy', () {
    test('doubles delay exponentially and caps strictly at 30 seconds', () {
      const DiscordReconnectPolicy policy = DiscordReconnectPolicy();

      expect(policy.delayForAttempt(0), equals(const Duration(seconds: 2)));
      expect(policy.delayForAttempt(1), equals(const Duration(seconds: 2)));
      expect(policy.delayForAttempt(2), equals(const Duration(seconds: 4)));
      expect(policy.delayForAttempt(3), equals(const Duration(seconds: 8)));
      expect(policy.delayForAttempt(4), equals(const Duration(seconds: 16)));
      expect(policy.delayForAttempt(5), equals(const Duration(seconds: 30)));
      expect(policy.delayForAttempt(100), equals(const Duration(seconds: 30)));
    });
  });
}
