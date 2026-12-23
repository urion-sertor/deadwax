import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../core/core.dart';

/// Commands emitted from the Windows native System Tray menu or hardware media keys.
enum DesktopShellCommand {
  togglePlayPause,
  play,
  pause,
  nextTrack,
  previousTrack,
  requestQuit,
}

/// Transport abstraction over the Windows native `MethodChannel` so
/// [DesktopTrayService] can be unit-tested without a Win32 host window.
abstract interface class DesktopShellTransport {
  void setCommandHandler(void Function(String command)? handler);
  Future<void> invoke(String method, [Object? arguments]);
}

final class MethodChannelDesktopShellTransport
    implements DesktopShellTransport {
  MethodChannelDesktopShellTransport({
    MethodChannel? channel,
  }) : _channel =
           channel ?? const MethodChannel('dev.deadwax.deadwax/desktop_shell') {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  void Function(String command)? _handler;

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method == 'onDesktopCommand') {
      final Object? raw = call.arguments;
      if (raw is String && _handler != null) {
        _handler!(raw);
      }
    }
    return null;
  }

  @override
  void setCommandHandler(void Function(String command)? handler) {
    _handler = handler;
  }

  @override
  Future<void> invoke(String method, [Object? arguments]) async {
    await _channel.invokeMethod<Object?>(method, arguments);
  }
}

/// Windows Desktop System Tray, window chrome theme, close-to-tray policy, and
/// hardware media key adapter.
///
/// Silently acts as a no-op on Android and non-Windows platforms.
final class DesktopTrayService {
  DesktopTrayService({
    DesktopShellTransport? transport,
    bool? isSupportedPlatform,
  }) : _isSupported = isSupportedPlatform ?? Platform.isWindows,
       _transport =
           transport ??
           ((isSupportedPlatform ?? Platform.isWindows)
               ? MethodChannelDesktopShellTransport()
               : null) {
    _transport?.setCommandHandler(_handleRawCommand);
  }

  final bool _isSupported;
  final DesktopShellTransport? _transport;
  final StreamController<DesktopShellCommand> _commandController =
      StreamController<DesktopShellCommand>.broadcast();

  String? _lastSyncedSignature;
  bool _disposed = false;

  bool get isSupported => _isSupported;

  Stream<DesktopShellCommand> get commandStream => _commandController.stream;

  void _handleRawCommand(String raw) {
    if (_disposed) {
      return;
    }
    final DesktopShellCommand? cmd = switch (raw) {
      'togglePlayPause' => DesktopShellCommand.togglePlayPause,
      'play' => DesktopShellCommand.play,
      'pause' => DesktopShellCommand.pause,
      'nextTrack' => DesktopShellCommand.nextTrack,
      'previousTrack' => DesktopShellCommand.previousTrack,
      'requestQuit' => DesktopShellCommand.requestQuit,
      _ => null,
    };
    if (cmd != null) {
      _commandController.add(cmd);
    }
  }

  /// Synchronizes native System Tray tooltip, localized menu labels, enabled
  /// actions, and close-to-tray behavior.
  Future<void> syncState({
    required PlaybackSnapshot playback,
    required PlaybackQueueState queue,
    required AppStrings strings,
    required bool closeToTray,
  }) async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    final AudioTrack? track = playback.track ?? queue.currentTrack;
    final String tooltip = track != null
        ? (track.artist.trim().isNotEmpty
              ? 'Deadwax — ${track.title} · ${track.artist}'
              : 'Deadwax — ${track.title}')
        : 'Deadwax';
    final String trackHeader = track != null
        ? (track.artist.trim().isNotEmpty
              ? '${track.title} — ${track.artist}'
              : track.title)
        : '';

    final String playPauseLabel = playback.isPlaying
        ? strings.trayPause
        : strings.trayPlay;
    final bool hasTrack = track != null;
    final bool canSkipNext = queue.hasNext;
    final bool canSkipPrevious = queue.hasPrevious || hasTrack;

    // Deduplicate strictly so playback position ticks NEVER spam Win32
    // Shell_NotifyIconW (which synchronously blocks on explorer.exe).
    final String signature =
        '$tooltip|$trackHeader|$playPauseLabel|${strings.trayNext}|'
        '${strings.trayPrevious}|${strings.trayOpen}|${strings.trayQuit}|'
        '$closeToTray|$hasTrack|$canSkipNext|$canSkipPrevious';
    if (signature == _lastSyncedSignature) {
      return;
    }
    _lastSyncedSignature = signature;

    try {
      await _transport.invoke('configureTray', <String, Object?>{
        'tooltip': tooltip,
        'trackHeader': trackHeader,
        'playPauseLabel': playPauseLabel,
        'nextLabel': strings.trayNext,
        'previousLabel': strings.trayPrevious,
        'openLabel': strings.trayOpen,
        'quitLabel': strings.trayQuit,
        'closeToTray': closeToTray,
        'hasTrack': hasTrack,
        'canSkipNext': canSkipNext,
        'canSkipPrevious': canSkipPrevious,
      });
    } catch (_) {
      // Never block or fail audio playback if native shell channel is absent.
    }
  }

  /// Updates the native Win32 titlebar dark/light DWM attribute.
  Future<void> setWindowTheme({required bool isDark}) async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('setWindowTheme', isDark);
    } catch (_) {}
  }

  /// Hides the main window into the Windows System Tray while keeping audio alive.
  Future<void> hideToTray() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('hideToTray');
    } catch (_) {}
  }

  /// Restores and focuses the main Deadwax window from the System Tray.
  Future<void> restoreFromTray() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('restoreFromTray');
    } catch (_) {}
  }

  /// Removes the tray icon and closes the native Windows process cleanly.
  Future<void> quitApplication() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('quitApplication');
    } catch (_) {}
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _transport?.setCommandHandler(null);
    await _commandController.close();
  }
}
