import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _RecordingShellTransport implements DesktopShellTransport {
  void Function(String command)? handler;
  void Function(Map<Object?, Object?> state)? windowStateHandler;
  Map<Object?, Object?>? nextWindowStateReply;
  Map<Object?, Object?>? nextIntegrationReply;
  final List<({String method, Object? args})> calls =
      <({String method, Object? args})>[];

  @override
  void setCommandHandler(void Function(String command)? nextHandler) {
    handler = nextHandler;
  }

  @override
  void setWindowStateHandler(
    void Function(Map<Object?, Object?> state)? nextHandler,
  ) {
    windowStateHandler = nextHandler;
  }

  @override
  Future<Object?> invoke(String method, [Object? arguments]) async {
    calls.add((method: method, args: arguments));
    if (method == 'getWindowState') {
      return nextWindowStateReply;
    }
    if (method == 'getDesktopIntegrationState' ||
        method == 'setDesktopShortcut' ||
        method == 'setStartMenuShortcut') {
      return nextIntegrationReply;
    }
    return null;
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

    test('forwards frameless window controls and syncs maximized/hidden window state', () async {
      final _RecordingShellTransport transport = _RecordingShellTransport();
      transport.nextWindowStateReply = <Object?, Object?>{
        'isMaximized': true,
        'isHidden': false,
      };
      final DesktopTrayService tray = DesktopTrayService(
        transport: transport,
        isSupportedPlatform: true,
      );
      addTearDown(tray.dispose);

      final List<DesktopWindowState> states = <DesktopWindowState>[];
      final sub = tray.windowStateStream.listen(states.add);
      addTearDown(sub.cancel);

      final DesktopWindowState queried = await tray.queryWindowState();
      expect(queried.isMaximized, isTrue);
      expect(queried.isHidden, isFalse);

      await tray.startWindowDrag();
      await tray.startWindowResize('top');
      await tray.minimizeWindow();
      await tray.toggleMaximizeWindow();
      await tray.closeWindow();

      expect(
        transport.calls.map((c) => c.method).toList(),
        equals(<String>[
          'getWindowState',
          'startWindowDrag',
          'startWindowResize',
          'minimizeWindow',
          'toggleMaximizeWindow',
          'closeWindow',
        ]),
      );
      expect(transport.calls[2].args, equals('top'));

      transport.windowStateHandler?.call(<Object?, Object?>{
        'isMaximized': false,
        'isHidden': true,
      });
      await Future<void>.delayed(Duration.zero);

      expect(tray.currentWindowState.isMaximized, isFalse);
      expect(tray.currentWindowState.isHidden, isTrue);
      expect(states.length, equals(2));
    });

    test('manages Windows Desktop & Start Menu shortcuts and install directory queries', () async {
      final _RecordingShellTransport transport = _RecordingShellTransport();
      transport.nextIntegrationReply = <Object?, Object?>{
        'installDir': r'C:\Users\demo\AppData\Local\Programs\Deadwax',
        'hasDesktopShortcut': true,
        'hasStartMenuShortcut': false,
      };
      final DesktopTrayService tray = DesktopTrayService(
        transport: transport,
        isSupportedPlatform: true,
      );
      addTearDown(tray.dispose);

      final DesktopIntegrationState initial =
          await tray.queryDesktopIntegration();
      expect(
        initial.installDir,
        equals(r'C:\Users\demo\AppData\Local\Programs\Deadwax'),
      );
      expect(initial.hasDesktopShortcut, isTrue);
      expect(initial.hasStartMenuShortcut, isFalse);

      transport.nextIntegrationReply = <Object?, Object?>{
        'installDir': r'C:\Users\demo\AppData\Local\Programs\Deadwax',
        'hasDesktopShortcut': false,
        'hasStartMenuShortcut': true,
      };
      final DesktopIntegrationState updatedDesktop =
          await tray.setDesktopShortcut(enabled: false);
      expect(updatedDesktop.hasDesktopShortcut, isFalse);

      final DesktopIntegrationState updatedStart =
          await tray.setStartMenuShortcut(enabled: true);
      expect(updatedStart.hasStartMenuShortcut, isTrue);

      await tray.openInstallDirectory();
      expect(
        transport.calls.map((c) => c.method).toList(),
        equals(<String>[
          'getDesktopIntegrationState',
          'setDesktopShortcut',
          'setStartMenuShortcut',
          'openInstallDirectory',
        ]),
      );
    });
  });
}
