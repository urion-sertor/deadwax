import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:media_kit/media_kit.dart' as mk;

import '../../core/core.dart';

/// Contract for controlling Deadwax audio playback from the UI layer.
abstract interface class AudioEngineController {
  Stream<PlaybackSnapshot> get snapshotStream;
  PlaybackSnapshot get currentSnapshot;

  Future<void> loadAndPlay(AudioTrack track);
  Future<void> play();
  Future<void> pause();
  Future<void> togglePlayPause();
  Future<void> seek(Duration position);
  Future<void> stop();
  Future<void> setVolume(double normalizedVolume);
  Future<void> dispose();
}

/// Cross-platform audio engine backed by `media_kit` (`libmpv`) with
/// `audio_service` + `audio_session` integration on Android for background,
/// notification, lockscreen, and Bluetooth playback controls.
final class MediaKitAudioEngineService implements AudioEngineController {
  MediaKitAudioEngineService._(
    this._player,
    this._audioHandler,
  ) {
    _bindPlayerStreams();
  }

  /// Creates and initializes the audio engine for the current platform.
  ///
  /// Requires `MediaKit.ensureInitialized()` to have been called at startup.
  static Future<MediaKitAudioEngineService> create() async {
    final mk.Player player = mk.Player(
      configuration: const mk.PlayerConfiguration(
        title: 'Deadwax',
      ),
    );

    _DeadwaxAudioHandler? audioHandler;

    if (Platform.isAndroid) {
      audioHandler = await AudioService.init<_DeadwaxAudioHandler>(
        builder: () => _DeadwaxAudioHandler(player: player),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'dev.deadwax.deadwax.channel.audio',
          androidNotificationChannelName: 'Deadwax Playback',
          androidNotificationOngoing: true,
        ),
      );
    }

    final MediaKitAudioEngineService service = MediaKitAudioEngineService._(
      player,
      audioHandler,
    );
    await service._observeNativeMetadata();
    if (Platform.isAndroid) {
      await service._configureAndroidAudioSession();
    }
    return service;
  }

  final mk.Player _player;
  final _DeadwaxAudioHandler? _audioHandler;
  StreamSubscription<void>? _becomingNoisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;

  Future<void> _configureAndroidAudioSession() async {
    final AudioSession session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _becomingNoisySub = session.becomingNoisyEventStream.listen((_) {
      unawaited(_player.pause());
    });
    _interruptionSub = session.interruptionEventStream.listen((
      AudioInterruptionEvent event,
    ) {
      if (event.begin &&
          (event.type == AudioInterruptionType.pause ||
              event.type == AudioInterruptionType.unknown)) {
        unawaited(_player.pause());
      }
    });
  }

  final StreamController<PlaybackSnapshot> _snapshotController =
      StreamController<PlaybackSnapshot>.broadcast();
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];

  PlaybackSnapshot _snapshot = const PlaybackSnapshot.idle();
  bool _disposed = false;

  @override
  Stream<PlaybackSnapshot> get snapshotStream => _snapshotController.stream;

  @override
  PlaybackSnapshot get currentSnapshot => _snapshot;

  Future<void> _observeNativeMetadata() async {
    final mk.PlatformPlayer? platform = _player.platform;
    if (platform is! mk.NativePlayer) {
      return;
    }
    try {
      await platform.observeProperty('metadata', (String rawJson) async {
        _applyNativeMetadataJson(rawJson);
      });
    } catch (_) {
      // Metadata observation is best-effort; playback still works via filename.
    }
  }

  Future<void> _refreshNativeMetadata() async {
    if (_disposed) {
      return;
    }
    final mk.PlatformPlayer? platform = _player.platform;
    if (platform is! mk.NativePlayer) {
      return;
    }
    try {
      final String rawJson = await platform.getProperty('metadata');
      _applyNativeMetadataJson(rawJson);
    } catch (_) {
      // Best-effort metadata query.
    }
  }

  void _applyNativeMetadataJson(String rawJson) {
    if (_disposed) {
      return;
    }
    final AudioTrack? current = _snapshot.track;
    if (current == null) {
      return;
    }
    final Map<String, String> tags = AudioTrack.parseMetadataJson(rawJson);
    if (tags.isEmpty) {
      return;
    }
    final AudioTrack updated = current.applyRawMetadata(tags);
    if (updated != current) {
      _emit(_snapshot.copyWith(track: updated));
    }
  }

  void _bindPlayerStreams() {
    _subscriptions.add(
      _player.stream.playing.listen((bool isPlaying) {
        if (_snapshot.track == null) {
          return;
        }
        final PlaybackStatus nextStatus = isPlaying
            ? PlaybackStatus.playing
            : (_snapshot.status == PlaybackStatus.completed
                ? PlaybackStatus.completed
                : PlaybackStatus.paused);
        _emit(_snapshot.copyWith(status: nextStatus, clearError: true));
      }),
    );

    _subscriptions.add(
      _player.stream.position.listen((Duration position) {
        _emit(_snapshot.copyWith(positionMs: position.inMilliseconds));
      }),
    );

    _subscriptions.add(
      _player.stream.duration.listen((Duration duration) {
        final int durationMs = duration.inMilliseconds;
        final AudioTrack? track = _snapshot.track;
        _emit(
          _snapshot.copyWith(
            durationMs: durationMs,
            track: track?.copyWith(durationMs: durationMs),
          ),
        );
        if (durationMs > 0) {
          unawaited(_refreshNativeMetadata());
        }
      }),
    );

    _subscriptions.add(
      _player.stream.completed.listen((bool completed) {
        if (completed && _snapshot.track != null) {
          _emit(
            _snapshot.copyWith(
              status: PlaybackStatus.completed,
              positionMs: _snapshot.durationMs,
            ),
          );
        }
      }),
    );

    _subscriptions.add(
      _player.stream.volume.listen((double rawVolume) {
        final double normalized = (rawVolume / 100.0).clamp(0.0, 1.0);
        _emit(_snapshot.copyWith(volume: normalized));
      }),
    );

    _subscriptions.add(
      _player.stream.error.listen((String message) {
        if (message.trim().isEmpty) {
          return;
        }
        _emit(
          _snapshot.copyWith(
            status: PlaybackStatus.error,
            errorMessage: message,
          ),
        );
      }),
    );
  }

  void _emit(PlaybackSnapshot next) {
    if (_disposed) {
      return;
    }
    _snapshot = next;
    _snapshotController.add(next);
    _audioHandler?.syncFromSnapshot(next);
  }

  @override
  Future<void> loadAndPlay(AudioTrack track) async {
    if (_disposed) {
      return;
    }

    final bool isContentUri = track.filePath.startsWith('content://');
    if (!isContentUri && !isSupportedAudioPath(track.filePath)) {
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          track: track,
          errorMessage: 'Unsupported audio format: ${track.filePath}',
        ),
      );
      return;
    }

    if (!isContentUri) {
      final File file = File(track.filePath);
      if (!await file.exists()) {
        _emit(
          _snapshot.copyWith(
            status: PlaybackStatus.error,
            track: track,
            positionMs: 0,
            durationMs: 0,
            errorMessage: 'File not found on disk: ${track.filePath}',
          ),
        );
        return;
      }
    }

    _emit(
      _snapshot.copyWith(
        status: PlaybackStatus.loading,
        track: track,
        positionMs: 0,
        durationMs: track.durationMs ?? 0,
        clearError: true,
      ),
    );

    try {
      if (Platform.isAndroid) {
        final AudioSession session = await AudioSession.instance;
        await session.setActive(true);
      }
      await _player.open(mk.Media(track.filePath));
      unawaited(_refreshNativeMetadata());
    } catch (error) {
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          errorMessage: error.toString(),
        ),
      );
    }
  }

  @override
  Future<void> play() async {
    if (_disposed || _snapshot.track == null) {
      return;
    }
    if (_snapshot.status == PlaybackStatus.completed) {
      await _player.seek(Duration.zero);
    }
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_disposed) {
      return;
    }
    await _player.pause();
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
    if (_disposed || _snapshot.track == null) {
      return;
    }
    final int targetMs = position.inMilliseconds.clamp(
      0,
      _snapshot.durationMs > 0 ? _snapshot.durationMs : position.inMilliseconds,
    );
    await _player.seek(Duration(milliseconds: targetMs));
    _emit(_snapshot.copyWith(positionMs: targetMs));
  }

  @override
  Future<void> stop() async {
    if (_disposed) {
      return;
    }
    await _player.stop();
    _emit(
      const PlaybackSnapshot.idle().copyWith(
        volume: _snapshot.volume,
      ),
    );
  }

  @override
  Future<void> setVolume(double normalizedVolume) async {
    if (_disposed) {
      return;
    }
    final double clamped = normalizedVolume.clamp(0.0, 1.0);
    await _player.setVolume(clamped * 100.0);
    _emit(_snapshot.copyWith(volume: clamped));
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final StreamSubscription<Object?> sub in _subscriptions) {
      await sub.cancel();
    }
    await _becomingNoisySub?.cancel();
    await _interruptionSub?.cancel();
    await _audioHandler?.stop();
    await _player.dispose();
    await _snapshotController.close();
  }
}

/// Bridges Android system media notifications, lockscreen controls, and
/// Bluetooth AVRCP commands directly into the `media_kit` [Player].
final class _DeadwaxAudioHandler extends BaseAudioHandler with SeekHandler {
  _DeadwaxAudioHandler({
    required this.player,
  });

  final mk.Player player;
  String? _lastMediaItemKey;

  void syncFromSnapshot(PlaybackSnapshot snapshot) {
    final AudioTrack? track = snapshot.track;
    if (track != null) {
      final String itemKey =
          '${track.id}|${track.title}|${track.artist}|${track.album}|${snapshot.durationMs}';
      if (itemKey != _lastMediaItemKey) {
        _lastMediaItemKey = itemKey;
        mediaItem.add(
          MediaItem(
            id: track.id,
            title: track.title,
            artist: track.artist,
            album: track.album,
            duration: snapshot.durationMs > 0
                ? Duration(milliseconds: snapshot.durationMs)
                : null,
          ),
        );
      }
    }

    final AudioProcessingState processingState = switch (snapshot.status) {
      PlaybackStatus.idle => AudioProcessingState.idle,
      PlaybackStatus.loading => AudioProcessingState.loading,
      PlaybackStatus.playing || PlaybackStatus.paused =>
        AudioProcessingState.ready,
      PlaybackStatus.completed => AudioProcessingState.completed,
      PlaybackStatus.error => AudioProcessingState.error,
    };

    playbackState.add(
      PlaybackState(
        controls: <MediaControl>[
          if (snapshot.isPlaying) MediaControl.pause else MediaControl.play,
        ],
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const <int>[0],
        processingState: processingState,
        playing: snapshot.isPlaying,
        updatePosition: Duration(milliseconds: snapshot.positionMs),
      ),
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
}
