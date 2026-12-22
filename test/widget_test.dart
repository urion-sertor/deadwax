import 'dart:async';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/main.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeAudioController implements AudioEngineController {
  final StreamController<PlaybackSnapshot> _controller =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot.idle();

  @override
  Stream<PlaybackSnapshot> get snapshotStream => _controller.stream;

  @override
  PlaybackSnapshot get currentSnapshot => _snapshot;

  @override
  Future<void> loadAndPlay(AudioTrack track) async {
    _emit(
      _snapshot.copyWith(
        status: PlaybackStatus.playing,
        track: track,
        positionMs: 15000,
        durationMs: 240000,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_snapshot.track != null) {
      _emit(_snapshot.copyWith(status: PlaybackStatus.playing));
    }
  }

  @override
  Future<void> pause() async {
    if (_snapshot.track != null) {
      _emit(_snapshot.copyWith(status: PlaybackStatus.paused));
    }
  }

  @override
  Future<void> togglePlayPause() async {
    if (_snapshot.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    _emit(_snapshot.copyWith(positionMs: position.inMilliseconds));
  }

  @override
  Future<void> stop() async {
    _emit(const PlaybackSnapshot.idle());
  }

  @override
  Future<void> setVolume(double normalizedVolume) async {
    _emit(_snapshot.copyWith(volume: normalizedVolume));
  }

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    _controller.add(next);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

final class _FakeDiscordController implements DiscordRpcController {
  _FakeDiscordController({
    required bool supported,
  }) : _snapshot = DiscordRpcSnapshot(
          status: supported
              ? DiscordRpcStatus.connected
              : DiscordRpcStatus.unsupportedPlatform,
          enabled: true,
          clientIdConfigured: true,
          activeActivityType: DiscordActivityType.listening,
          reconnectAttempt: 0,
          hasFallbackToPlaying: false,
          pipeName: supported ? r'\\.\pipe\discord-ipc-0' : null,
          lastEventMessage: supported ? 'Connected (READY).' : 'Windows only.',
        );

  final StreamController<DiscordRpcSnapshot> _controller =
      StreamController<DiscordRpcSnapshot>.broadcast();
  DiscordRpcSnapshot _snapshot;
  int syncCount = 0;

  @override
  Stream<DiscordRpcSnapshot> get snapshotStream => _controller.stream;

  @override
  DiscordRpcSnapshot get currentSnapshot => _snapshot;

  @override
  Future<void> setEnabled(bool enabled) async {
    _snapshot = _snapshot.copyWith(
      enabled: enabled,
      status: enabled ? DiscordRpcStatus.connected : DiscordRpcStatus.disabled,
    );
    _controller.add(_snapshot);
  }

  @override
  Future<void> setClientId(String? clientId) async {
    final bool configured = clientId != null && clientId.trim().isNotEmpty;
    _snapshot = _snapshot.copyWith(
      clientIdConfigured: configured,
      status: configured
          ? DiscordRpcStatus.connected
          : DiscordRpcStatus.missingClientId,
    );
    _controller.add(_snapshot);
  }

  @override
  Future<void> setPreferredActivityType(DiscordActivityType type) async {
    _snapshot = _snapshot.copyWith(activeActivityType: type);
    _controller.add(_snapshot);
  }

  @override
  Future<void> syncPlayback(PlaybackSnapshot playback, {bool force = false}) async {
    syncCount += 1;
  }

  @override
  Future<void> sendManualHeartbeat(PlaybackSnapshot playback) async {
    syncCount += 1;
  }

  @override
  Future<void> clearActivity() async {}

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

void main() {
  testWidgets(
    'Desktop layout renders cleanly, loads long track titles, and switches EN/ES',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final _FakeAudioController audio = _FakeAudioController();
      final _FakeDiscordController discord = _FakeDiscordController(
        supported: true,
      );

      await tester.pumpWidget(
        DeadwaxApp(
          audioController: audio,
          discordController: discord,
          isDesktopPlatform: true,
          platformSummary: 'WINDOWS · LIBMPV',
          initialLocale: AppLocale.en,
          initialDiscordClientId: '1234567890',
          onPickAudioFile: () async =>
              r'C:\Music\unreleased, MISC\2-08 Hero (feat. Mick Jones, Paul Simonon & Diplo).mp3',
        ),
      );

      expect(find.text('DEADWAX'), findsOneWidget);
      expect(find.text('PICK LOCAL AUDIO FILE'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pick-audio-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Hero (feat. Mick Jones, Paul Simonon & Diplo)'),
        findsOneWidget,
      );
      expect(discord.syncCount, greaterThanOrEqualTo(1));

      await tester.tap(find.byKey(const Key('locale-toggle-button')));
      await tester.pumpAndSettle();

      expect(find.text('SELECCIONAR ARCHIVO LOCAL'), findsOneWidget);
      expect(find.text('ES'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Android narrow 360px layout renders without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final _FakeAudioController audio = _FakeAudioController();
      final _FakeDiscordController discord = _FakeDiscordController(
        supported: false,
      );

      await tester.pumpWidget(
        DeadwaxApp(
          audioController: audio,
          discordController: discord,
          isDesktopPlatform: false,
          platformSummary: 'ANDROID · AUDIO_SERVICE',
          initialLocale: AppLocale.es,
          onPickAudioFile: () async =>
              '/storage/emulated/0/Music/unreleased, MISC/1-10 Analog 2 (feat. Tyler, the Creator & Syd).mp3',
        ),
      );

      await tester.tap(find.byKey(const Key('pick-audio-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Analog 2 (feat. Tyler, the Creator & Syd)'),
        findsOneWidget,
      );
      expect(find.text('SOLO WINDOWS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
