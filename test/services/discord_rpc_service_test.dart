import 'dart:typed_data';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeDiscordIpcTransport implements DiscordIpcTransport {
  bool pipeAvailable = true;
  bool failNextWrite = false;
  bool failNextRead = false;
  bool autoReplyReadyOnHandshake = true;
  bool rejectListeningType = false;

  bool _connected = false;
  final List<DiscordIpcFrame> sentFrames = <DiscordIpcFrame>[];
  final List<int> _incomingBytes = <int>[];

  @override
  bool get isConnected => _connected;

  @override
  String? get connectedPipeName =>
      _connected ? r'\\.\pipe\discord-ipc-0' : null;

  void enqueueIncomingFrame(DiscordIpcFrame frame) {
    _incomingBytes.addAll(DiscordIpcCodec.encode(frame));
  }

  @override
  Future<bool> connect() async {
    if (!pipeAvailable) {
      return false;
    }
    _connected = true;
    return true;
  }

  @override
  Future<void> write(Uint8List bytes) async {
    if (!_connected || failNextWrite) {
      failNextWrite = false;
      throw const DiscordPipeIOException('Simulated broken pipe on write.');
    }

    final DiscordIpcFrame frame = DiscordIpcCodec.decodeSingle(bytes);
    sentFrames.add(frame);

    if (frame.opcode == DiscordIpcOpcode.handshake &&
        autoReplyReadyOnHandshake) {
      enqueueIncomingFrame(
        const DiscordIpcFrame(
          opcode: DiscordIpcOpcode.frame,
          payload: <String, Object?>{
            'cmd': 'DISPATCH',
            'evt': 'READY',
            'data': <String, Object?>{'v': 1},
          },
        ),
      );
      return;
    }

    if (frame.opcode == DiscordIpcOpcode.frame &&
        frame.command == 'SET_ACTIVITY') {
      final Map<String, Object?>? args =
          frame.payload['args'] as Map<String, Object?>?;
      final Map<String, Object?>? activity =
          args?['activity'] as Map<String, Object?>?;

      if (rejectListeningType && activity?['type'] == 2) {
        enqueueIncomingFrame(
          DiscordIpcFrame(
            opcode: DiscordIpcOpcode.frame,
            payload: <String, Object?>{
              'cmd': 'SET_ACTIVITY',
              'evt': 'ERROR',
              'nonce': frame.nonce,
              'data': <String, Object?>{
                'code': 4000,
                'message': 'Unsupported activity type',
              },
            },
          ),
        );
      } else {
        enqueueIncomingFrame(
          DiscordIpcFrame(
            opcode: DiscordIpcOpcode.frame,
            payload: <String, Object?>{
              'cmd': 'SET_ACTIVITY',
              'nonce': frame.nonce,
              'data': activity,
            },
          ),
        );
      }
    }
  }

  @override
  Future<Uint8List> readAvailable() async {
    if (!_connected) {
      return Uint8List(0);
    }
    if (failNextRead) {
      failNextRead = false;
      throw const DiscordPipeIOException('Simulated broken pipe on peek.');
    }
    if (_incomingBytes.isEmpty) {
      return Uint8List(0);
    }
    final Uint8List out = Uint8List.fromList(_incomingBytes);
    _incomingBytes.clear();
    return out;
  }

  @override
  Future<void> close() async {
    _connected = false;
    _incomingBytes.clear();
  }
}

void main() {
  const AudioTrack track = AudioTrack(
    id: 'track-1',
    filePath: r'C:\Music\nostalgia, ULTRA\tagmp3_03-novacane.mp3',
    title: 'Novacane',
    artist: 'Frank Ocean',
    album: 'nostalgia, ULTRA',
    durationMs: 302000,
    formatLabel: 'MP3',
  );

  const PlaybackSnapshot playingSnapshot = PlaybackSnapshot(
    status: PlaybackStatus.playing,
    track: track,
    positionMs: 12000,
    durationMs: 302000,
    volume: 1.0,
  );

  group('DiscordRpcService resilience and protocol', () {
    test('completes handshake and sends type 2 Listening SET_ACTIVITY', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        processId: 9001,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 500),
      );
      addTearDown(service.dispose);

      await service.start();
      expect(service.currentSnapshot.status, equals(DiscordRpcStatus.connected));
      expect(
        service.currentSnapshot.pipeName,
        equals(r'\\.\pipe\discord-ipc-0'),
      );

      await service.syncPlayback(playingSnapshot);

      expect(transport.sentFrames.length, equals(2));
      expect(transport.sentFrames[0].opcode, equals(DiscordIpcOpcode.handshake));
      expect(transport.sentFrames[1].command, equals('SET_ACTIVITY'));

      final Map<String, Object?> args =
          transport.sentFrames[1].payload['args']! as Map<String, Object?>;
      final Map<String, Object?> activity =
          args['activity']! as Map<String, Object?>;
      expect(activity['type'], equals(2));
      expect(activity['details'], equals('Novacane'));
      expect(activity['state'], equals('Frank Ocean'));
      expect(activity.containsKey('timestamps'), isTrue);
      final Map<String, Object?> assets =
          activity['assets']! as Map<String, Object?>;
      expect(assets['large_text'], equals('nostalgia, ULTRA'));
    });

    test('pushes updated presence when embedded audio tags resolve after track open', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 500),
      );
      addTearDown(service.dispose);

      await service.start();
      final AudioTrack beforeTags = AudioTrack.fromFilePath(
        r'C:\Music\nostalgia, ULTRA\tagmp3_04-we-all-try.mp3',
      );
      await service.syncPlayback(
        PlaybackSnapshot(
          status: PlaybackStatus.playing,
          track: beforeTags,
          positionMs: 1000,
          durationMs: 172000,
          volume: 1.0,
        ),
      );

      final AudioTrack afterTags = beforeTags.applyRawMetadata(
        const <String, String>{
          'title': 'We All Try',
          'artist': 'Frank Ocean',
          'album': 'nostalgia, ULTRA',
        },
      );
      await service.syncPlayback(
        PlaybackSnapshot(
          status: PlaybackStatus.playing,
          track: afterTags,
          positionMs: 1500,
          durationMs: 172000,
          volume: 1.0,
        ),
      );

      final Map<String, Object?> args =
          transport.sentFrames.last.payload['args']! as Map<String, Object?>;
      final Map<String, Object?> activity =
          args['activity']! as Map<String, Object?>;
      expect(activity['details'], equals('We All Try'));
      expect(activity['state'], equals('Frank Ocean'));
      final Map<String, Object?> assets =
          activity['assets']! as Map<String, Object?>;
      expect(assets['large_text'], equals('nostalgia, ULTRA'));
    });

    test('falls back automatically from type 2 to type 0 if Discord rejects type 2', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport()
        ..rejectListeningType = true;
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 500),
      );
      addTearDown(service.dispose);

      await service.start();
      await service.syncPlayback(playingSnapshot);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        service.currentSnapshot.activeActivityType,
        equals(DiscordActivityType.playing),
      );
      expect(service.currentSnapshot.hasFallbackToPlaying, isTrue);

      final List<DiscordIpcFrame> activityFrames = transport.sentFrames
          .where((DiscordIpcFrame frame) => frame.command == 'SET_ACTIVITY')
          .toList();
      expect(activityFrames.length, greaterThanOrEqualTo(2));

      final Map<String, Object?> retryArgs =
          activityFrames.last.payload['args']! as Map<String, Object?>;
      final Map<String, Object?> retryActivity =
          retryArgs['activity']! as Map<String, Object?>;
      expect(retryActivity['type'], equals(0));
    });

    test('absorbs Discord closed error silently and reconnects when pipe appears', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport()
        ..pipeAvailable = false;
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        reconnectPolicy: const DiscordReconnectPolicy(
          initialDelayMs: 30,
          maxDelayMs: 60,
        ),
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 200),
      );
      addTearDown(service.dispose);

      await service.start();
      expect(
        service.currentSnapshot.status,
        equals(DiscordRpcStatus.disconnected),
      );
      expect(service.currentSnapshot.reconnectAttempt, equals(1));

      transport.pipeAvailable = true;
      await Future<void>.delayed(const Duration(milliseconds: 90));

      expect(service.currentSnapshot.status, equals(DiscordRpcStatus.connected));
      expect(service.currentSnapshot.reconnectAttempt, equals(0));
    });

    test('recovers silently when Discord closes mid-session without throwing', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        reconnectPolicy: const DiscordReconnectPolicy(
          initialDelayMs: 250,
          maxDelayMs: 500,
        ),
        pollInterval: const Duration(milliseconds: 15),
        handshakeTimeout: const Duration(milliseconds: 200),
      );
      addTearDown(service.dispose);

      await service.start();
      expect(service.currentSnapshot.status, equals(DiscordRpcStatus.connected));

      transport.failNextWrite = true;
      transport.pipeAvailable = false;

      await service.syncPlayback(playingSnapshot);
      expect(
        service.currentSnapshot.status,
        equals(DiscordRpcStatus.disconnected),
      );
      expect(service.currentSnapshot.pipeName, isNull);
    });

    test('clears Rich Presence completely on pause, stop, completion, or disable', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 300),
      );
      addTearDown(service.dispose);

      await service.start();
      await service.syncPlayback(playingSnapshot);
      expect(transport.sentFrames.last.command, equals('SET_ACTIVITY'));

      await service.syncPlayback(
        playingSnapshot.copyWith(status: PlaybackStatus.paused),
      );

      final Map<String, Object?> pauseArgs =
          transport.sentFrames.last.payload['args']! as Map<String, Object?>;
      expect(pauseArgs['activity'], isNull);

      // Resume playing -> activity is published again with timestamps.
      await service.syncPlayback(playingSnapshot);
      final Map<String, Object?> resumeArgs =
          transport.sentFrames.last.payload['args']! as Map<String, Object?>;
      final Map<String, Object?> resumeActivity =
          resumeArgs['activity']! as Map<String, Object?>;
      expect(resumeActivity.containsKey('timestamps'), isTrue);

      // Track completes -> presence cleared again.
      await service.syncPlayback(
        playingSnapshot.copyWith(status: PlaybackStatus.completed),
      );
      final Map<String, Object?> completedArgs =
          transport.sentFrames.last.payload['args']! as Map<String, Object?>;
      expect(completedArgs['activity'], isNull);

      await service.setEnabled(false);
      expect(service.currentSnapshot.status, equals(DiscordRpcStatus.disabled));
    });

    test('does not publish Rich Presence when connecting while paused or idle', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 300),
      );
      addTearDown(service.dispose);

      await service.syncPlayback(
        playingSnapshot.copyWith(status: PlaybackStatus.paused),
      );
      await service.start();

      // Only the handshake frame should have been sent; no SET_ACTIVITY.
      expect(transport.sentFrames.length, equals(1));
      expect(transport.sentFrames.first.opcode, equals(DiscordIpcOpcode.handshake));
    });

    test('responds to Discord PING opcode with PONG opcode', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 300),
      );
      addTearDown(service.dispose);

      await service.start();
      transport.enqueueIncomingFrame(
        const DiscordIpcFrame(
          opcode: DiscordIpcOpcode.ping,
          payload: <String, Object?>{'nonce': 'ping-1'},
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(
        transport.sentFrames.any(
          (DiscordIpcFrame f) => f.opcode == DiscordIpcOpcode.pong,
        ),
        isTrue,
      );
    });

    test('stays unsupportedPlatform and never connects on non-Windows', () async {
      final _FakeDiscordIpcTransport transport = _FakeDiscordIpcTransport();
      final DiscordRpcService service = DiscordRpcService(
        transport: transport,
        initialClientId: '1234567890',
        isPlatformSupported: false,
      );
      addTearDown(service.dispose);

      await service.start();
      await service.syncPlayback(playingSnapshot);

      expect(
        service.currentSnapshot.status,
        equals(DiscordRpcStatus.unsupportedPlatform),
      );
      expect(transport.sentFrames, isEmpty);
    });
  });
}
