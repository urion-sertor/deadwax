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

/// Window presentation state reported by the native Windows host window.
final class DesktopWindowState {
  const DesktopWindowState({
    this.isMaximized = false,
    this.isHidden = false,
  });

  final bool isMaximized;
  final bool isHidden;

  DesktopWindowState copyWith({
    bool? isMaximized,
    bool? isHidden,
  }) {
    return DesktopWindowState(
      isMaximized: isMaximized ?? this.isMaximized,
      isHidden: isHidden ?? this.isHidden,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DesktopWindowState &&
        other.isMaximized == isMaximized &&
        other.isHidden == isHidden;
  }

  @override
  int get hashCode => Object.hash(isMaximized, isHidden);
}

/// Live Windows desktop integration snapshot (install directory + shortcuts).
final class DesktopIntegrationState {
  const DesktopIntegrationState({
    this.installDir = '',
    this.hasDesktopShortcut = false,
    this.hasStartMenuShortcut = false,
  });

  factory DesktopIntegrationState.fromRawMap(Map<Object?, Object?> raw) {
    return DesktopIntegrationState(
      installDir: raw['installDir'] is String
          ? (raw['installDir']! as String).trim()
          : '',
      hasDesktopShortcut: raw['hasDesktopShortcut'] == true,
      hasStartMenuShortcut: raw['hasStartMenuShortcut'] == true,
    );
  }

  final String installDir;
  final bool hasDesktopShortcut;
  final bool hasStartMenuShortcut;

  @override
  bool operator ==(Object other) {
    return other is DesktopIntegrationState &&
        other.installDir == installDir &&
        other.hasDesktopShortcut == hasDesktopShortcut &&
        other.hasStartMenuShortcut == hasStartMenuShortcut;
  }

  @override
  int get hashCode =>
      Object.hash(installDir, hasDesktopShortcut, hasStartMenuShortcut);
}

/// Transport abstraction over the Windows native `MethodChannel` so
/// [DesktopTrayService] can be unit-tested without a Win32 host window.
abstract interface class DesktopShellTransport {
  void setCommandHandler(void Function(String command)? handler);
  void setWindowStateHandler(void Function(Map<Object?, Object?> state)? handler);
  Future<Object?> invoke(String method, [Object? arguments]);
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
  void Function(String command)? _commandHandler;
  void Function(Map<Object?, Object?> state)? _windowStateHandler;

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method == 'onDesktopCommand') {
      final Object? raw = call.arguments;
      if (raw is String && _commandHandler != null) {
        _commandHandler!(raw);
      }
    } else if (call.method == 'onWindowStateChanged') {
      final Object? raw = call.arguments;
      if (raw is Map<Object?, Object?> && _windowStateHandler != null) {
        _windowStateHandler!(raw);
      }
    }
    return null;
  }

  @override
  void setCommandHandler(void Function(String command)? handler) {
    _commandHandler = handler;
  }

  @override
  void setWindowStateHandler(
    void Function(Map<Object?, Object?> state)? handler,
  ) {
    _windowStateHandler = handler;
  }

  @override
  Future<Object?> invoke(String method, [Object? arguments]) async {
    return _channel.invokeMethod<Object?>(method, arguments);
  }
}

/// Windows Desktop System Tray, frameless window chrome controller, close-to-tray
/// policy, and hardware media key adapter.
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
    _transport?.setWindowStateHandler(_handleRawWindowState);
  }

  final bool _isSupported;
  final DesktopShellTransport? _transport;
  final StreamController<DesktopShellCommand> _commandController =
      StreamController<DesktopShellCommand>.broadcast();
  final StreamController<DesktopWindowState> _windowStateController =
      StreamController<DesktopWindowState>.broadcast();

  DesktopWindowState _windowState = const DesktopWindowState();
  String? _lastSyncedSignature;
  bool _disposed = false;

  bool get isSupported => _isSupported;
  DesktopWindowState get currentWindowState => _windowState;

  Stream<DesktopShellCommand> get commandStream => _commandController.stream;
  Stream<DesktopWindowState> get windowStateStream =>
      _windowStateController.stream;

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

  void _handleRawWindowState(Map<Object?, Object?> raw) {
    if (_disposed) {
      return;
    }
    final DesktopWindowState next = DesktopWindowState(
      isMaximized: raw['isMaximized'] == true,
      isHidden: raw['isHidden'] == true,
    );
    if (next != _windowState) {
      _windowState = next;
      _windowStateController.add(next);
    }
  }

  /// Queries the initial native window maximized/hidden state.
  Future<DesktopWindowState> queryWindowState() async {
    if (_disposed || !_isSupported || _transport == null) {
      return _windowState;
    }
    try {
      final Object? raw = await _transport.invoke('getWindowState');
      if (raw is Map<Object?, Object?>) {
        _handleRawWindowState(raw);
      }
    } catch (_) {}
    return _windowState;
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

  /// Initiates a native Win32 Aero-Snap titlebar drag from the current pointer.
  Future<void> startWindowDrag() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('startWindowDrag');
    } catch (_) {}
  }

  /// Initiates a native top-edge resize (`top`, `topLeft`, or `topRight`).
  Future<void> startWindowResize(String edge) async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('startWindowResize', edge);
    } catch (_) {}
  }

  /// Minimizes the main Windows window to the taskbar.
  Future<void> minimizeWindow() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('minimizeWindow');
    } catch (_) {}
  }

  /// Toggles between maximized and restored state on Windows Desktop.
  Future<void> toggleMaximizeWindow() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('toggleMaximizeWindow');
    } catch (_) {}
  }

  /// Closes the window via `WM_CLOSE`, honoring the user's close-to-tray policy.
  Future<void> closeWindow() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('closeWindow');
    } catch (_) {}
  }

  /// Queries the active executable install directory and Desktop / Start Menu
  /// shortcut status on Windows.
  Future<DesktopIntegrationState> queryDesktopIntegration() async {
    if (_disposed || !_isSupported || _transport == null) {
      return const DesktopIntegrationState();
    }
    try {
      final Object? raw = await _transport.invoke('getDesktopIntegrationState');
      if (raw is Map<Object?, Object?>) {
        return DesktopIntegrationState.fromRawMap(raw);
      }
    } catch (_) {}
    return const DesktopIntegrationState();
  }

  /// Creates or removes the Windows Desktop shortcut (`Deadwax.lnk`).
  Future<DesktopIntegrationState> setDesktopShortcut({
    required bool enabled,
  }) async {
    if (_disposed || !_isSupported || _transport == null) {
      return const DesktopIntegrationState();
    }
    try {
      final Object? raw = await _transport.invoke(
        'setDesktopShortcut',
        enabled,
      );
      if (raw is Map<Object?, Object?>) {
        return DesktopIntegrationState.fromRawMap(raw);
      }
    } catch (_) {}
    return const DesktopIntegrationState();
  }

  /// Creates or removes the Windows Start Menu shortcut (`Deadwax.lnk`).
  Future<DesktopIntegrationState> setStartMenuShortcut({
    required bool enabled,
  }) async {
    if (_disposed || !_isSupported || _transport == null) {
      return const DesktopIntegrationState();
    }
    try {
      final Object? raw = await _transport.invoke(
        'setStartMenuShortcut',
        enabled,
      );
      if (raw is Map<Object?, Object?>) {
        return DesktopIntegrationState.fromRawMap(raw);
      }
    } catch (_) {}
    return const DesktopIntegrationState();
  }

  /// Opens the current Windows installation directory in File Explorer.
  Future<void> openInstallDirectory() async {
    if (_disposed || !_isSupported || _transport == null) {
      return;
    }
    try {
      await _transport.invoke('openInstallDirectory');
    } catch (_) {}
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
    _transport?.setWindowStateHandler(null);
    await _commandController.close();
    await _windowStateController.close();
  }
}
