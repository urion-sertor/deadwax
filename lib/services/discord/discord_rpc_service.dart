import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../core/core.dart';
import 'discord_cover_service.dart';
import 'discord_ipc_transport.dart';

/// Connection lifecycle states for Windows Discord Rich Presence.
enum DiscordRpcStatus {
  disabled,
  unsupportedPlatform,
  missingClientId,
  disconnected,
  connecting,
  connected,
}

/// Immutable status snapshot exposed to the UI.
final class DiscordRpcSnapshot {
  const DiscordRpcSnapshot({
    required this.status,
    required this.enabled,
    required this.clientIdConfigured,
    required this.activeActivityType,
    required this.reconnectAttempt,
    required this.hasFallbackToPlaying,
    this.pipeName,
    this.lastEventMessage,
    this.activeLargeImageKey,
    this.activeCoverSource = DiscordCoverSource.fallback,
  });

  final DiscordRpcStatus status;
  final bool enabled;
  final bool clientIdConfigured;
  final DiscordActivityType activeActivityType;
  final int reconnectAttempt;
  final bool hasFallbackToPlaying;
  final String? pipeName;
  final String? lastEventMessage;
  final String? activeLargeImageKey;
  final DiscordCoverSource activeCoverSource;

  DiscordRpcSnapshot copyWith({
    DiscordRpcStatus? status,
    bool? enabled,
    bool? clientIdConfigured,
    DiscordActivityType? activeActivityType,
    int? reconnectAttempt,
    bool? hasFallbackToPlaying,
    String? pipeName,
    bool clearPipeName = false,
    String? lastEventMessage,
    String? activeLargeImageKey,
    bool clearActiveLargeImageKey = false,
    DiscordCoverSource? activeCoverSource,
  }) {
    return DiscordRpcSnapshot(
      status: status ?? this.status,
      enabled: enabled ?? this.enabled,
      clientIdConfigured: clientIdConfigured ?? this.clientIdConfigured,
      activeActivityType: activeActivityType ?? this.activeActivityType,
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      hasFallbackToPlaying: hasFallbackToPlaying ?? this.hasFallbackToPlaying,
      pipeName: clearPipeName ? null : (pipeName ?? this.pipeName),
      lastEventMessage: lastEventMessage ?? this.lastEventMessage,
      activeLargeImageKey: clearActiveLargeImageKey
          ? null
          : (activeLargeImageKey ?? this.activeLargeImageKey),
      activeCoverSource: activeCoverSource ?? this.activeCoverSource,
    );
  }
}

/// Contract for controlling Discord Rich Presence from the UI layer.
abstract interface class DiscordRpcController {
  Stream<DiscordRpcSnapshot> get snapshotStream;
  DiscordRpcSnapshot get currentSnapshot;

  Future<void> setEnabled(bool enabled);
  Future<void> setClientId(String? clientId);
  Future<void> setPreferredActivityType(DiscordActivityType type);
  Future<void> syncPlayback(PlaybackSnapshot playback, {bool force = false});
  Future<void> sendManualHeartbeat(PlaybackSnapshot playback);
  Future<void> clearActivity();
  Future<void> dispose();
}

/// Resilient Windows Named Pipe Discord Rich Presence client.
///
/// Guarantees:
/// - Failures (Discord closed, pipe broken, invalid frames, missing client ID)
///   are absorbed silently and NEVER throw or block audio playback.
/// - Reconnects automatically with exponential backoff capped at 30 seconds.
/// - Defaults to `type: 2` (Listening) and automatically falls back to
///   `type: 0` (Playing) if Discord returns an IPC error on `type: 2`.
final class DiscordRpcService implements DiscordRpcController {
  DiscordRpcService({
    DiscordIpcTransport? transport,
    this.coverService,
    String? initialClientId,
    bool initialEnabled = true,
    bool? isPlatformSupported,
    this.reconnectPolicy = const DiscordReconnectPolicy(),
    DateTime Function()? clock,
    int? processId,
    this.pollInterval = const Duration(milliseconds: 500),
    this.handshakeTimeout = const Duration(seconds: 3),
  })  : _transport = transport ?? WindowsNamedPipeTransport(),
        _isPlatformSupported = isPlatformSupported ?? Platform.isWindows,
        _clock = clock ?? (() => DateTime.now().toUtc()),
        _processId = processId ?? pid,
        _clientId = _normalizeClientId(initialClientId),
        _enabled = initialEnabled {
    _snapshot = DiscordRpcSnapshot(
      status: _computeInitialStatus(),
      enabled: _enabled,
      clientIdConfigured: _clientId != null,
      activeActivityType: _activeActivityType,
      reconnectAttempt: 0,
      hasFallbackToPlaying: false,
      lastEventMessage: _initialMessage(),
    );
    _coverChangesSub = coverService?.changesStream.listen((_) {
      final PlaybackSnapshot? latest = _latestPlayback;
      if (_disposed ||
          latest == null ||
          !latest.hasTrack ||
          !latest.isPlaying ||
          _snapshot.status != DiscordRpcStatus.connected) {
        return;
      }
      final DiscordCoverResolution resolved = _resolveCoverForTrack(
        latest.track!,
      );
      // Only re-push when the resolved cover key actually changed (or when the
      // user just enabled archive lookup for an album not yet looked up),
      // preventing any feedback loop while an async lookup is in flight.
      if (resolved.largeImageKey != _lastSentLargeImageKey) {
        unawaited(syncPlayback(latest, force: true));
      } else if (resolved.isFallback &&
          coverService!.archiveLookupEnabled &&
          !coverService!.isFetchingArchiveCovers) {
        unawaited(_lookupCoverAsyncAndRepush(latest.track!));
      }
    });
  }

  final DiscordIpcTransport _transport;
  final DiscordCoverService? coverService;
  final bool _isPlatformSupported;
  final DiscordReconnectPolicy reconnectPolicy;
  final DateTime Function() _clock;
  final int _processId;
  final Duration pollInterval;
  final Duration handshakeTimeout;

  final StreamController<DiscordRpcSnapshot> _snapshotController =
      StreamController<DiscordRpcSnapshot>.broadcast();
  final DiscordIpcFrameDecoder _decoder = DiscordIpcFrameDecoder();
  StreamSubscription<void>? _coverChangesSub;

  late DiscordRpcSnapshot _snapshot;
  String? _clientId;
  bool _enabled;
  DiscordActivityType _activeActivityType = DiscordActivityType.listening;

  Timer? _pollTimer;
  Timer? _reconnectTimer;
  bool _isConnecting = false;
  bool _disposed = false;
  int _nonceCounter = 0;

  PlaybackSnapshot? _latestPlayback;
  String? _lastSentTrackId;
  String? _lastSentTrackTitle;
  String? _lastSentTrackArtist;
  String? _lastSentTrackAlbum;
  String? _lastSentLargeImageKey;
  bool? _lastSentIsPlaying;
  int? _lastSentDurationMs;
  DiscordActivityType? _lastSentActivityType;
  int? _lastSentPositionMs;
  DateTime? _lastSentAtUtc;
  String? _pendingListeningNonce;

  @override
  Stream<DiscordRpcSnapshot> get snapshotStream => _snapshotController.stream;

  @override
  DiscordRpcSnapshot get currentSnapshot => _snapshot;

  DiscordRpcStatus _computeInitialStatus() {
    if (!_isPlatformSupported) {
      return DiscordRpcStatus.unsupportedPlatform;
    }
    if (!_enabled) {
      return DiscordRpcStatus.disabled;
    }
    if (_clientId == null) {
      return DiscordRpcStatus.missingClientId;
    }
    return DiscordRpcStatus.disconnected;
  }

  String _initialMessage() {
    if (!_isPlatformSupported) {
      return 'Discord IPC disabled on non-Windows platform.';
    }
    if (!_enabled) {
      return 'Discord IPC paused by user.';
    }
    if (_clientId == null) {
      return 'Set DISCORD_APP_ID in local .env or panel to connect.';
    }
    return 'Ready to connect to Discord Named Pipe.';
  }

  /// Starts initial connection attempt if supported, enabled, and configured.
  Future<void> start() async {
    if (_disposed || !_canOperate) {
      return;
    }
    await _connectNow();
  }

  bool get _canOperate =>
      _isPlatformSupported && _enabled && _clientId != null && !_disposed;

  void _emit(DiscordRpcSnapshot next) {
    if (_disposed) {
      return;
    }
    _snapshot = next;
    _snapshotController.add(next);
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (_disposed || _enabled == enabled) {
      return;
    }
    _enabled = enabled;
    if (!_isPlatformSupported) {
      _emit(_snapshot.copyWith(enabled: enabled));
      return;
    }

    if (!enabled) {
      await _disconnectAndStopTimers(
        clearRemoteActivity: true,
        nextStatus: DiscordRpcStatus.disabled,
        message: 'Discord IPC disabled.',
      );
      return;
    }

    if (_clientId == null) {
      _emit(
        _snapshot.copyWith(
          enabled: true,
          status: DiscordRpcStatus.missingClientId,
          lastEventMessage: 'Set DISCORD_APP_ID to connect.',
        ),
      );
      return;
    }

    _emit(
      _snapshot.copyWith(
        enabled: true,
        status: DiscordRpcStatus.disconnected,
        reconnectAttempt: 0,
      ),
    );
    await _connectNow();
  }

  @override
  Future<void> setClientId(String? clientId) async {
    if (_disposed) {
      return;
    }
    final String? normalized = _normalizeClientId(clientId);
    _clientId = normalized;

    if (!_isPlatformSupported) {
      _emit(_snapshot.copyWith(clientIdConfigured: normalized != null));
      return;
    }

    await _disconnectAndStopTimers(
      clearRemoteActivity: true,
      nextStatus: !_enabled
          ? DiscordRpcStatus.disabled
          : (normalized == null
              ? DiscordRpcStatus.missingClientId
              : DiscordRpcStatus.disconnected),
      message: normalized == null
          ? 'DISCORD_APP_ID cleared.'
          : 'DISCORD_APP_ID updated; connecting...',
    );

    if (_canOperate) {
      await _connectNow();
    }
  }

  @override
  Future<void> setPreferredActivityType(DiscordActivityType type) async {
    if (_disposed) {
      return;
    }
    _activeActivityType = type;
    _emit(
      _snapshot.copyWith(
        activeActivityType: type,
        hasFallbackToPlaying: false,
        lastEventMessage: 'Activity mode set to type ${type.wireValue}.',
      ),
    );
    if (_latestPlayback != null && _latestPlayback!.hasTrack) {
      await syncPlayback(_latestPlayback!, force: true);
    }
  }

  @override
  Future<void> syncPlayback(
    PlaybackSnapshot playback, {
    bool force = false,
  }) async {
    if (_disposed) {
      return;
    }
    _latestPlayback = playback;

    if (!_canOperate) {
      return;
    }

    if (_snapshot.status != DiscordRpcStatus.connected) {
      if (playback.isPlaying && !_isConnecting && _reconnectTimer == null) {
        await _connectNow();
      }
      return;
    }

    final AudioTrack? track = playback.track;
    if (track == null || !playback.isPlaying) {
      if (force || _lastSentTrackId != null) {
        await clearActivity();
      }
      return;
    }

    if (!force && !_shouldPushUpdate(playback)) {
      return;
    }

    await _sendActivityForPlayback(playback);
  }

  @override
  Future<void> sendManualHeartbeat(PlaybackSnapshot playback) async {
    if (_disposed || !_canOperate) {
      return;
    }

    _latestPlayback = playback;

    if (!playback.isPlaying || !playback.hasTrack) {
      await clearActivity();
      return;
    }

    if (_snapshot.status != DiscordRpcStatus.connected) {
      await _connectNow();
      if (_snapshot.status != DiscordRpcStatus.connected) {
        return;
      }
    }

    await _sendActivityForPlayback(playback);
  }

  @override
  Future<void> clearActivity() async {
    if (_disposed || !_transport.isConnected) {
      _resetSentTracking();
      return;
    }

    try {
      final String nonce = _nextNonce('clear');
      final Uint8List bytes = DiscordIpcCodec.encodeFramePayload(
        DiscordActivityPayload.buildClearActivityCommandJson(
          pid: _processId,
          nonce: nonce,
        ),
      );
      await _transport.write(bytes);
      _resetSentTracking();
      _emit(
        _snapshot.copyWith(
          lastEventMessage: 'Presence cleared on Discord.',
        ),
      );
    } catch (_) {
      await _handleConnectionDrop('Pipe write failed while clearing presence.');
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    await _coverChangesSub?.cancel();
    await _disconnectAndStopTimers(
      clearRemoteActivity: true,
      nextStatus: DiscordRpcStatus.disabled,
      message: 'Discord IPC service disposed.',
    );
    _disposed = true;
    await _snapshotController.close();
  }

  DiscordCoverResolution _resolveCoverForTrack(AudioTrack track) {
    final DiscordCoverService? service = coverService;
    if (service == null) {
      return const DiscordCoverResolution(
        largeImageKey: DiscordActivityBuilder.defaultLargeImageKey,
        source: DiscordCoverSource.fallback,
      );
    }
    return service.resolveSync(
      albumTitle: track.album,
      artist: track.effectiveAlbumArtist,
    );
  }

  Future<void> _lookupCoverAsyncAndRepush(AudioTrack track) async {
    final DiscordCoverService? service = coverService;
    if (_disposed ||
        service == null ||
        !service.archiveLookupEnabled ||
        track.album.trim().isEmpty) {
      return;
    }

    final DiscordCoverResolution lookedUp = await service.resolveAndLookup(
      albumTitle: track.album,
      artist: track.effectiveAlbumArtist,
    );
    if (_disposed || lookedUp.isFallback) {
      return;
    }

    final PlaybackSnapshot? latest = _latestPlayback;
    if (latest != null &&
        latest.isPlaying &&
        latest.track != null &&
        latest.track!.album == track.album &&
        _snapshot.status == DiscordRpcStatus.connected &&
        _lastSentLargeImageKey != lookedUp.largeImageKey) {
      await _sendActivityForPlayback(latest);
    }
  }

  bool _shouldPushUpdate(PlaybackSnapshot playback) {
    final AudioTrack? track = playback.track;
    if (track == null) {
      return false;
    }
    final DiscordCoverResolution cover = _resolveCoverForTrack(track);
    if (_lastSentTrackId != track.id ||
        _lastSentTrackTitle != track.title ||
        _lastSentTrackArtist != track.artist ||
        _lastSentTrackAlbum != track.album ||
        _lastSentLargeImageKey != cover.largeImageKey ||
        _lastSentIsPlaying != playback.isPlaying ||
        _lastSentDurationMs != playback.durationMs ||
        _lastSentActivityType != _activeActivityType) {
      return true;
    }

    if (playback.isPlaying &&
        _lastSentAtUtc != null &&
        _lastSentPositionMs != null) {
      final int elapsedMs =
          _clock().difference(_lastSentAtUtc!).inMilliseconds;
      final int expectedPositionMs = _lastSentPositionMs! + elapsedMs;
      if ((playback.positionMs - expectedPositionMs).abs() > 2000) {
        return true;
      }
    }

    return false;
  }

  Future<void> _connectNow() async {
    if (_disposed ||
        !_canOperate ||
        _isConnecting ||
        _snapshot.status == DiscordRpcStatus.connected) {
      return;
    }
    _isConnecting = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    _emit(
      _snapshot.copyWith(
        status: DiscordRpcStatus.connecting,
        lastEventMessage: 'Scanning \\\\.\\pipe\\discord-ipc-0..9...',
      ),
    );

    try {
      final bool opened = await _transport.connect();
      if (!opened) {
        _isConnecting = false;
        _scheduleReconnect(
          'Discord desktop pipe not found (Discord may be closed).',
        );
        return;
      }

      _decoder.reset();
      await _transport.write(DiscordIpcCodec.encodeHandshake(_clientId!));

      final bool ready = await _awaitReadyFrame();
      if (!ready) {
        await _transport.close();
        _isConnecting = false;
        _scheduleReconnect('Discord handshake timed out or rejected.');
        return;
      }

      _isConnecting = false;
      _emit(
        _snapshot.copyWith(
          status: DiscordRpcStatus.connected,
          pipeName: _transport.connectedPipeName,
          reconnectAttempt: 0,
          lastEventMessage:
              'Connected to ${_transport.connectedPipeName ?? 'discord-ipc'} (READY).',
        ),
      );

      _startPolling();

      if (_latestPlayback != null &&
          _latestPlayback!.hasTrack &&
          _latestPlayback!.isPlaying) {
        await _sendActivityForPlayback(_latestPlayback!);
      }
    } catch (_) {
      await _safeCloseTransport();
      _isConnecting = false;
      _scheduleReconnect('IPC handshake error; retrying with backoff.');
    }
  }

  Future<bool> _awaitReadyFrame() async {
    final DateTime deadline = _clock().add(handshakeTimeout);
    final Duration stepDelay = pollInterval < const Duration(milliseconds: 50)
        ? pollInterval
        : const Duration(milliseconds: 50);

    while (!_disposed && _clock().isBefore(deadline)) {
      final Uint8List chunk = await _transport.readAvailable();
      if (chunk.isNotEmpty) {
        _decoder.addBytes(chunk);
        final List<DiscordIpcFrame> frames = _decoder.drainFrames();
        for (final DiscordIpcFrame frame in frames) {
          if (frame.opcode == DiscordIpcOpcode.close) {
            return false;
          }
          if (frame.opcode == DiscordIpcOpcode.ping) {
            await _transport.write(DiscordIpcCodec.encodePong(frame.payload));
            continue;
          }
          if (frame.command == 'DISPATCH' && frame.event == 'READY') {
            return true;
          }
          if (frame.isErrorEvent) {
            return false;
          }
        }
      }
      await Future<void>.delayed(stepDelay);
    }

    return false;
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      unawaited(_pollIncomingFrames());
    });
  }

  Future<void> _pollIncomingFrames() async {
    if (_disposed || !_transport.isConnected) {
      return;
    }

    try {
      final Uint8List chunk = await _transport.readAvailable();
      if (chunk.isEmpty) {
        return;
      }
      _decoder.addBytes(chunk);
      final List<DiscordIpcFrame> frames = _decoder.drainFrames();
      for (final DiscordIpcFrame frame in frames) {
        await _handleIncomingFrame(frame);
      }
    } catch (_) {
      await _handleConnectionDrop('Discord pipe closed unexpectedly.');
    }
  }

  Future<void> _handleIncomingFrame(DiscordIpcFrame frame) async {
    if (frame.opcode == DiscordIpcOpcode.close) {
      await _handleConnectionDrop('Discord closed IPC connection.');
      return;
    }

    if (frame.opcode == DiscordIpcOpcode.ping) {
      await _transport.write(DiscordIpcCodec.encodePong(frame.payload));
      return;
    }

    if (frame.isErrorEvent) {
      final bool wasListeningAttempt =
          _activeActivityType == DiscordActivityType.listening &&
              (_pendingListeningNonce == null ||
                  frame.nonce == _pendingListeningNonce);

      if (wasListeningAttempt) {
        _pendingListeningNonce = null;
        _activeActivityType = DiscordActivityType.playing;
        _emit(
          _snapshot.copyWith(
            activeActivityType: DiscordActivityType.playing,
            hasFallbackToPlaying: true,
            lastEventMessage:
                'Discord rejected type 2 (Listening); switched to type 0 (Playing).',
          ),
        );
        if (_latestPlayback != null &&
            _latestPlayback!.hasTrack &&
            _latestPlayback!.isPlaying) {
          await _sendActivityForPlayback(_latestPlayback!);
        }
      } else {
        _emit(
          _snapshot.copyWith(
            lastEventMessage: 'Discord IPC returned an error event.',
          ),
        );
      }
      return;
    }

    if (frame.command == 'SET_ACTIVITY') {
      if (frame.nonce == _pendingListeningNonce) {
        _pendingListeningNonce = null;
      }
      _emit(
        _snapshot.copyWith(
          lastEventMessage:
              'SET_ACTIVITY accepted (type ${_activeActivityType.wireValue}).',
        ),
      );
    }
  }

  Future<void> _sendActivityForPlayback(PlaybackSnapshot playback) async {
    final AudioTrack? track = playback.track;
    if (track == null || !_transport.isConnected) {
      return;
    }

    try {
      final DateTime now = _clock();
      final DiscordCoverResolution cover = _resolveCoverForTrack(track);
      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: track,
        isPlaying: playback.isPlaying,
        positionMs: playback.positionMs,
        durationMs: playback.durationMs,
        nowUtc: now,
        activityType: _activeActivityType,
        largeImageKey: cover.largeImageKey,
      );

      final String nonce = _nextNonce('activity');
      if (_activeActivityType == DiscordActivityType.listening) {
        _pendingListeningNonce = nonce;
      }

      final Uint8List bytes = DiscordIpcCodec.encodeFramePayload(
        payload.toSetActivityCommandJson(
          pid: _processId,
          nonce: nonce,
        ),
      );
      await _transport.write(bytes);

      _lastSentTrackId = track.id;
      _lastSentTrackTitle = track.title;
      _lastSentTrackArtist = track.artist;
      _lastSentTrackAlbum = track.album;
      _lastSentLargeImageKey = cover.largeImageKey;
      _lastSentIsPlaying = playback.isPlaying;
      _lastSentDurationMs = playback.durationMs;
      _lastSentActivityType = _activeActivityType;
      _lastSentPositionMs = playback.positionMs;
      _lastSentAtUtc = now;

      _emit(
        _snapshot.copyWith(
          activeLargeImageKey: cover.largeImageKey,
          activeCoverSource: cover.source,
          lastEventMessage: 'Synced presence: ${track.title}',
        ),
      );

      if (cover.isFallback &&
          coverService != null &&
          coverService!.archiveLookupEnabled) {
        unawaited(_lookupCoverAsyncAndRepush(track));
      }
    } catch (_) {
      await _handleConnectionDrop('Pipe write failed during SET_ACTIVITY.');
    }
  }

  Future<void> _handleConnectionDrop(String reason) async {
    _pollTimer?.cancel();
    _pollTimer = null;
    await _safeCloseTransport();
    _resetSentTracking();
    if (_canOperate) {
      _scheduleReconnect(reason);
    }
  }

  void _scheduleReconnect(String reason) {
    if (_disposed || !_canOperate) {
      return;
    }
    final int nextAttempt = _snapshot.reconnectAttempt + 1;
    final Duration delay = reconnectPolicy.delayForAttempt(nextAttempt);
    _emit(
      _snapshot.copyWith(
        status: DiscordRpcStatus.disconnected,
        clearPipeName: true,
        reconnectAttempt: nextAttempt,
        lastEventMessage: '$reason Retry in ${delay.inSeconds}s.',
      ),
    );

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      unawaited(_connectNow());
    });
  }

  Future<void> _disconnectAndStopTimers({
    required bool clearRemoteActivity,
    required DiscordRpcStatus nextStatus,
    required String message,
  }) async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    if (clearRemoteActivity && _transport.isConnected) {
      try {
        final Uint8List bytes = DiscordIpcCodec.encodeFramePayload(
          DiscordActivityPayload.buildClearActivityCommandJson(
            pid: _processId,
            nonce: _nextNonce('shutdown'),
          ),
        );
        await _transport.write(bytes);
      } catch (_) {
        // Best-effort clear only; never throw on shutdown or disable.
      }
    }

    await _safeCloseTransport();
    _resetSentTracking();

    _emit(
      _snapshot.copyWith(
        status: nextStatus,
        enabled: _enabled,
        clientIdConfigured: _clientId != null,
        clearPipeName: true,
        reconnectAttempt: 0,
        lastEventMessage: message,
      ),
    );
  }

  Future<void> _safeCloseTransport() async {
    try {
      await _transport.close();
    } catch (_) {
      // Absorb close errors cleanly.
    }
  }

  void _resetSentTracking() {
    _lastSentTrackId = null;
    _lastSentTrackTitle = null;
    _lastSentTrackArtist = null;
    _lastSentTrackAlbum = null;
    _lastSentLargeImageKey = null;
    _lastSentIsPlaying = null;
    _lastSentDurationMs = null;
    _lastSentActivityType = null;
    _lastSentPositionMs = null;
    _lastSentAtUtc = null;
    _pendingListeningNonce = null;
  }

  String _nextNonce(String prefix) {
    _nonceCounter += 1;
    return 'deadwax-$prefix-$_nonceCounter';
  }

  static String? _normalizeClientId(String? raw) {
    if (raw == null) {
      return null;
    }
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
