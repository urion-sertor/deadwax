import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _RecordingShellTransport implements DesktopShellTransport {
  void Function(String command)? handler;
  final List<({String method, Object? args})> calls =
      <({String method, Object? args})>[];

  @override
  void setCommandHandler(void Function(String command)? nextHandler) {
    handler = nextHandler;
  }

  @override
  Future<void> invoke(String method, [Object? arguments]) async {
    calls.add((method: method, args: arguments));
  }
}

void main() {
  group('DesktopTrayService', () {
    test('synchronizes localized menu labels, tooltip, and emits native tray/media commands', () async {
      final _RecordingShellTransport transport = _RecordingShellTransport();
      final DesktopTrayService tray = DesktopTrayService(
        transport: transport,
        isSupportedPlatform: true,
      );
      addTearDown(tray.dispose);

      final List<DesktopShellCommand> received = <DesktopShellCommand>[];
      final sub = tray.commandStream.listen(received.add);
      addTearDown(sub.cancel);

      final AudioTrack track = AudioTrack.fromFilePath(
        r'F:\Music\nostalgia, ULTRA\03 Novacane.mp3',
        title: 'Novacane',
        artist: 'Frank Ocean',
        album: 'nostalgia, ULTRA',
      );
      final PlaybackQueueController queue = PlaybackQueueController()
        ..setQueue(<AudioTrack>[track]);

      await tray.syncState(
        playback: PlaybackSnapshot(
          status: PlaybackStatus.playing,
          track: track,
          positionMs: 12000,
          durationMs: 302000,
          volume: 0.9,
        ),
        queue: queue.state,
        strings: AppStrings.of(AppLocale.es),
        closeToTray: true,
      );

      expect(transport.calls.single.method, equals('configureTray'));
      final Map<String, Object?> payload =
          transport.calls.single.args! as Map<String, Object?>;
      expect(payload['tooltip'], equals('Deadwax — Novacane · Frank Ocean'));
      expect(payload['playPauseLabel'], equals('Pausar'));
      expect(payload['quitLabel'], equals('Salir'));
      expect(payload['closeToTray'], isTrue);

      // Identical metadata with a different playback position must NOT spam
      // the native Win32 tray channel (prevents blocking on explorer.exe).
      await tray.syncState(
        playback: PlaybackSnapshot(
          status: PlaybackStatus.playing,
          track: track,
          positionMs: 12250,
          durationMs: 302000,
          volume: 0.9,
        ),
        queue: queue.state,
        strings: AppStrings.of(AppLocale.es),
        closeToTray: true,
      );
      expect(transport.calls.length, equals(1));

      transport.handler?.call('togglePlayPause');
      transport.handler?.call('nextTrack');
      transport.handler?.call('requestQuit');
      await Future<void>.delayed(Duration.zero);

      expect(
        received,
        equals(<DesktopShellCommand>[
          DesktopShellCommand.togglePlayPause,
          DesktopShellCommand.nextTrack,
          DesktopShellCommand.requestQuit,
        ]),
      );
    });
  });
}
