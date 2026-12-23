import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:media_kit/media_kit.dart' as mk;

import '../../core/core.dart';

/// Contract for controlling Deadwax audio playback and native gapless playlists.
abstract interface class AudioEngineController {
  Stream<PlaybackSnapshot> get snapshotStream;
  PlaybackSnapshot get currentSnapshot;

  /// Emits when the native gapless audio playlist naturally advances to a new
  /// 0-based track index without interrupting playback.
  Stream<int> get naturalTrackIndexStream => const Stream<int>.empty();

  Future<void> loadAndPlay(AudioTrack track);

  Future<void> openPlaylist(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
    Duration? initialPosition,
  }) async {
    if (tracks.isEmpty) {
      await stop();
      return;
    }
    final int clamped = initialIndex.clamp(0, tracks.length - 1);
    await loadAndPlay(tracks[clamped]);
    if (initialPosition != null && initialPosition > Duration.zero) {
      await seek(initialPosition);
    }
    if (!autoPlay) {
      await pause();
    }
  }

  Future<void> insertPlaylistTrack(int index, AudioTrack track) async {}
  Future<void> removePlaylistTrack(int index) async {}
  Future<void> movePlaylistTrack(int oldIndex, int newIndex) async {}
  Future<void> jumpToPlaylistIndex(int index, {bool autoPlay = true}) async {}
  Future<void> setRepeatMode(RepeatMode mode) async {}

  void bindQueueTransportCallbacks({
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    bool hasNext = false,
    bool hasPrevious = false,
  }) {}

  Future<void> play();
  Future<void> pause();
  Future<void> togglePlayPause();
  Future<void> seek(Duration position);
  Future<void> stop();
  Future<void> setVolume(double normalizedVolume);
  Future<void> dispose();
}

/// Cross-platform gapless audio engine backed by `media_kit` (`libmpv`) with
/// `audio_service` + `audio_session` integration on Android for background,
/// notification, lockscreen, and Bluetooth AVRCP playback controls.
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
    await service._configureNativeGaplessAndMetadata();
    if (Platform.isAndroid) {
      await service._configureAndroidAudioSession();
    }
    return service;
  }

  final mk.Player _player;
  final _DeadwaxAudioHandler? _audioHandler;
  StreamSubscription<void>? _becomingNoisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;

  final StreamController<PlaybackSnapshot> _snapshotController =
      StreamController<PlaybackSnapshot>.broadcast();
  final StreamController<int> _naturalIndexController =
      StreamController<int>.broadcast();
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];

  final List<AudioTrack> _playlistTracks = <AudioTrack>[];
  int _activePlaylistIndex = -1;
  int _playlistMutationDepth = 0;
  Duration? _pendingInitialSeek;
  DateTime? _seekGuardUntil;
  int? _seekGuardTargetMs;
  DateTime? _lastPositionEmitAt;

  PlaybackSnapshot _snapshot = const PlaybackSnapshot.idle();
  bool _disposed = false;

  @override
  Stream<PlaybackSnapshot> get snapshotStream => _snapshotController.stream;

  @override
  PlaybackSnapshot get currentSnapshot => _snapshot;

  @override
  Stream<int> get naturalTrackIndexStream => _naturalIndexController.stream;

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

  Future<void> _configureNativeGaplessAndMetadata() async {
    final mk.PlatformPlayer? platform = _player.platform;
    if (platform is! mk.NativePlayer) {
      return;
    }
    try {
      // Disable network/disk stream cache (which breaks backward seeking on
      // Android where `/tmp` is non-writable) so libmpv seeks local audio
      // files directly via instant file descriptors.
      await platform.setProperty('cache', 'no');
      await platform.setProperty('cache-on-disk', 'no');
      await platform.setProperty('demuxer-seekable-cache', 'no');
      await platform.setProperty('hr-seek', 'yes');
      await platform.setProperty('gapless-audio', 'yes');
      await platform.setProperty('prefetch-playlist', 'yes');
    } catch (_) {
      // Best-effort mpv property tuning; standard playback proceeds either way.
    }
    try {
      await platform.observeProperty('metadata', (String rawJson) async {
        _applyNativeMetadataJson(rawJson);
      });
    } catch (_) {
      // Metadata observation is best-effort; playback still works via tags/filename.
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
      if (_activePlaylistIndex >= 0 &&
          _activePlaylistIndex < _playlistTracks.length &&
          _playlistTracks[_activePlaylistIndex].id == current.id) {
        _playlistTracks[_activePlaylistIndex] = updated;
      }
      _emit(_snapshot.copyWith(track: updated));
    }
  }

  void _bindPlayerStreams() {
    _subscriptions.add(
      _player.stream.playlist.listen((mk.Playlist playlist) {
        if (_disposed || _playlistMutationDepth > 0) {
          return;
        }
        final int idx = playlist.index;
        if (idx < 0 ||
            idx >= _playlistTracks.length ||
            idx == _activePlaylistIndex) {
          return;
        }
        _activePlaylistIndex = idx;
        final AudioTrack nextTrack = _playlistTracks[idx];
        _emit(
          _snapshot.copyWith(
            track: nextTrack,
            positionMs: 0,
            durationMs: nextTrack.durationMs ?? 0,
            clearError: true,
          ),
        );
        _naturalIndexController.add(idx);
        unawaited(_refreshNativeMetadata());
      }),
    );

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
        if (_pendingInitialSeek != null) {
          return;
        }
        final int incomingMs = position.inMilliseconds;
        final DateTime now = DateTime.now();
        final DateTime? guardUntil = _seekGuardUntil;
        final int? guardTarget = _seekGuardTargetMs;
        if (guardUntil != null && guardTarget != null) {
          if (now.isBefore(guardUntil)) {
            if ((incomingMs - guardTarget).abs() > 1200) {
              return;
            }
          }
          _seekGuardUntil = null;
          _seekGuardTargetMs = null;
        }
        // Throttle high-frequency libmpv position ticks to ~5 Hz (200ms) so
        // desktop & mobile UI stay silky smooth with minimal CPU overhead.
        final DateTime? lastEmit = _lastPositionEmitAt;
        if (lastEmit != null &&
            now.difference(lastEmit) < const Duration(milliseconds: 200) &&
            (incomingMs - _snapshot.positionMs).abs() < 1000) {
          return;
        }
        _lastPositionEmitAt = now;
        _emit(_snapshot.copyWith(positionMs: incomingMs));
      }),
    );

    _subscriptions.add(
      _player.stream.duration.listen((Duration duration) {
        final int durationMs = duration.inMilliseconds;
        final AudioTrack? track = _snapshot.track;
        _emit(
          _snapshot.copyWith(
            durationMs: durationMs,
            track: track?.copyWith(
              durationMs: durationMs > 0 ? durationMs : track.durationMs,
            ),
          ),
        );
        if (durationMs > 0) {
          final Duration? pendingSeek = _pendingInitialSeek;
          if (pendingSeek != null) {
            _pendingInitialSeek = null;
            final int clampedMs = pendingSeek.inMilliseconds.clamp(
              0,
              durationMs,
            );
            unawaited(_player.seek(Duration(milliseconds: clampedMs)));
            _emit(_snapshot.copyWith(positionMs: clampedMs));
          }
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
  void bindQueueTransportCallbacks({
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    bool hasNext = false,
    bool hasPrevious = false,
  }) {
    _audioHandler?.updateTransportCallbacks(
      onSkipNext: onSkipNext,
      onSkipPrevious: onSkipPrevious,
      hasNext: hasNext,
      hasPrevious: hasPrevious,
    );
    _audioHandler?.syncFromSnapshot(_snapshot);
  }

  @override
  Future<void> loadAndPlay(AudioTrack track) async {
    await openPlaylist(<AudioTrack>[track]);
  }

  @override
  Future<void> openPlaylist(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
    Duration? initialPosition,
  }) async {
    if (_disposed) {
      return;
    }
    if (tracks.isEmpty) {
      await stop();
      return;
    }

    final int targetIndex = initialIndex.clamp(0, tracks.length - 1);
    final AudioTrack targetTrack = tracks[targetIndex];

    final bool isContentUri = targetTrack.filePath.startsWith('content://');
    if (!isContentUri && !isSupportedAudioPath(targetTrack.filePath)) {
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          track: targetTrack,
          errorMessage: 'Unsupported audio format: ${targetTrack.filePath}',
        ),
      );
      return;
    }

    if (!isContentUri) {
      final File file = File(targetTrack.filePath);
      if (!await file.exists()) {
        _emit(
          _snapshot.copyWith(
            status: PlaybackStatus.error,
            track: targetTrack,
            positionMs: 0,
            durationMs: 0,
            errorMessage: 'File not found on disk: ${targetTrack.filePath}',
          ),
        );
        return;
      }
    }

    final int initialPosMs = initialPosition != null &&
            initialPosition > Duration.zero
        ? initialPosition.inMilliseconds
        : 0;
    _pendingInitialSeek = initialPosMs > 0
        ? Duration(milliseconds: initialPosMs)
        : null;

    _playlistTracks
      ..clear()
      ..addAll(tracks);
    _activePlaylistIndex = targetIndex;

    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.loading : PlaybackStatus.paused,
        track: targetTrack,
        positionMs: initialPosMs,
        durationMs: targetTrack.durationMs ?? 0,
        clearError: true,
      ),
    );

    _playlistMutationDepth++;
    try {
      if (Platform.isAndroid && autoPlay) {
        final AudioSession session = await AudioSession.instance;
        await session.setActive(true);
      }
      final mk.Playlist mkPlaylist = mk.Playlist(
        tracks.map((AudioTrack t) => mk.Media(t.filePath)).toList(),
        index: targetIndex,
      );
      await _player.open(mkPlaylist, play: autoPlay);
      unawaited(_refreshNativeMetadata());
    } catch (error) {
      _pendingInitialSeek = null;
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          errorMessage: error.toString(),
        ),
      );
    } finally {
      _playlistMutationDepth--;
    }
  }

  @override
  Future<void> insertPlaylistTrack(int index, AudioTrack track) async {
    if (_disposed) {
      return;
    }
    if (_playlistTracks.isEmpty) {
      await openPlaylist(<AudioTrack>[track], autoPlay: false);
      return;
    }

    final int clampedIndex = index.clamp(0, _playlistTracks.length);
    final int appendedIndex = _playlistTracks.length;
    _playlistTracks.insert(clampedIndex, track);
    if (clampedIndex <= _activePlaylistIndex) {
      _activePlaylistIndex += 1;
    }

    _playlistMutationDepth++;
    try {
      await _player.add(mk.Media(track.filePath));
      if (clampedIndex < appendedIndex) {
        await _player.move(appendedIndex, clampedIndex);
      }
    } finally {
      _playlistMutationDepth--;
    }
  }

  @override
  Future<void> removePlaylistTrack(int index) async {
    if (_disposed || index < 0 || index >= _playlistTracks.length) {
      return;
    }
    _playlistTracks.removeAt(index);
    if (_playlistTracks.isEmpty) {
      _activePlaylistIndex = -1;
      await stop();
      return;
    }
    if (index < _activePlaylistIndex) {
      _activePlaylistIndex -= 1;
    } else if (index == _activePlaylistIndex) {
      _activePlaylistIndex = _activePlaylistIndex.clamp(
        0,
        _playlistTracks.length - 1,
      );
    }

    _playlistMutationDepth++;
    try {
      await _player.remove(index);
    } finally {
      _playlistMutationDepth--;
    }
  }

  @override
  Future<void> movePlaylistTrack(int oldIndex, int newIndex) async {
    if (_disposed ||
        oldIndex < 0 ||
        oldIndex >= _playlistTracks.length ||
        newIndex < 0 ||
        newIndex >= _playlistTracks.length ||
        oldIndex == newIndex) {
      return;
    }

    final String? activeId =
        (_activePlaylistIndex >= 0 &&
            _activePlaylistIndex < _playlistTracks.length)
        ? _playlistTracks[_activePlaylistIndex].id
        : null;

    final AudioTrack moved = _playlistTracks.removeAt(oldIndex);
    _playlistTracks.insert(newIndex, moved);

    if (activeId != null) {
      if (_activePlaylistIndex == oldIndex) {
        _activePlaylistIndex = newIndex;
      } else if (oldIndex < _activePlaylistIndex &&
          newIndex >= _activePlaylistIndex) {
        _activePlaylistIndex -= 1;
      } else if (oldIndex > _activePlaylistIndex &&
          newIndex <= _activePlaylistIndex) {
        _activePlaylistIndex += 1;
      }
    }

    // Both libmpv `playlist-move` and media_kit's SplayTreeMap insert BEFORE
    // `to`, so moving downward (`oldIndex < newIndex`) requires `newIndex + 1`.
    final int mpvTarget = oldIndex < newIndex ? newIndex + 1 : newIndex;

    _playlistMutationDepth++;
    try {
      await _player.move(oldIndex, mpvTarget);
    } finally {
      _playlistMutationDepth--;
    }
  }

  @override
  Future<void> jumpToPlaylistIndex(int index, {bool autoPlay = true}) async {
    if (_disposed || index < 0 || index >= _playlistTracks.length) {
      return;
    }
    final AudioTrack target = _playlistTracks[index];
    final bool isContentUri = target.filePath.startsWith('content://');
    if (!isContentUri && !await File(target.filePath).exists()) {
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          track: target,
          positionMs: 0,
          durationMs: 0,
          errorMessage: 'File not found on disk: ${target.filePath}',
        ),
      );
      return;
    }

    _pendingInitialSeek = null;
    _activePlaylistIndex = index;
    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.loading : PlaybackStatus.paused,
        track: target,
        positionMs: 0,
        durationMs: target.durationMs ?? 0,
        clearError: true,
      ),
    );

    _playlistMutationDepth++;
    try {
      if (Platform.isAndroid && autoPlay) {
        final AudioSession session = await AudioSession.instance;
        await session.setActive(true);
      }
      await _player.jump(index);
      if (!autoPlay) {
        await _player.pause();
      }
      unawaited(_refreshNativeMetadata());
    } finally {
      _playlistMutationDepth--;
    }
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    if (_disposed) {
      return;
    }
    final mk.PlaylistMode playlistMode = switch (mode) {
      RepeatMode.off => mk.PlaylistMode.none,
      RepeatMode.all => mk.PlaylistMode.loop,
      RepeatMode.one => mk.PlaylistMode.single,
    };
    await _player.setPlaylistMode(playlistMode);
  }

  @override
  Future<void> play() async {
    if (_disposed || _snapshot.track == null) {
      return;
    }
    if (Platform.isAndroid) {
      final AudioSession session = await AudioSession.instance;
      await session.setActive(true);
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
    _pendingInitialSeek = null;
    final int maxMs = _snapshot.durationMs > 0
        ? _snapshot.durationMs
        : (_snapshot.track?.durationMs ?? position.inMilliseconds);
    final int targetMs = position.inMilliseconds.clamp(
      0,
      maxMs > 0 ? maxMs : position.inMilliseconds,
    );

    _seekGuardTargetMs = targetMs;
    _seekGuardUntil = DateTime.now().add(const Duration(milliseconds: 450));
    _lastPositionEmitAt = DateTime.now();
    _emit(_snapshot.copyWith(positionMs: targetMs));

    final mk.PlatformPlayer? platform = _player.platform;
    if (platform is mk.NativePlayer) {
      try {
        await platform.command(<String>[
          'seek',
          (targetMs / 1000.0).toStringAsFixed(3),
          'absolute+exact',
        ]);
        return;
      } catch (_) {
        // Fall back to standard media_kit seek below.
      }
    }
    await _player.seek(Duration(milliseconds: targetMs));
  }

  @override
  Future<void> stop() async {
    if (_disposed) {
      return;
    }
    _pendingInitialSeek = null;
    _playlistTracks.clear();
    _activePlaylistIndex = -1;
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
    await _naturalIndexController.close();
    await _snapshotController.close();
  }
}

/// Bridges Android system media notifications, lockscreen controls, cover art,
/// and Bluetooth AVRCP commands into Deadwax's audio & queue controllers.
final class _DeadwaxAudioHandler extends BaseAudioHandler with SeekHandler {
  _DeadwaxAudioHandler({
    required this.player,
  });

  final mk.Player player;
  String? _lastMediaItemKey;
  Future<void> Function()? _onSkipNext;
  Future<void> Function()? _onSkipPrevious;
  bool _hasNext = false;
  bool _hasPrevious = false;

  void updateTransportCallbacks({
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    required bool hasNext,
    required bool hasPrevious,
  }) {
    _onSkipNext = onSkipNext;
    _onSkipPrevious = onSkipPrevious;
    _hasNext = hasNext;
    _hasPrevious = hasPrevious;
  }

  void syncFromSnapshot(PlaybackSnapshot snapshot) {
    final AudioTrack? track = snapshot.track;
    if (track != null) {
      final String artKey = track.artworkPath ?? '';
      final String itemKey =
          '${track.id}|${track.title}|${track.artist}|${track.album}|${snapshot.durationMs}|$artKey';
      if (itemKey != _lastMediaItemKey) {
        _lastMediaItemKey = itemKey;
        Uri? artUri;
        if (track.artworkPath != null && track.artworkPath!.trim().isNotEmpty) {
          final File artFile = File(track.artworkPath!);
          if (artFile.existsSync()) {
            artUri = Uri.file(artFile.path);
          }
        }
        mediaItem.add(
          MediaItem(
            id: track.id,
            title: track.title,
            artist: track.artist.isNotEmpty ? track.artist : null,
            album: track.album.isNotEmpty ? track.album : null,
            artUri: artUri,
            duration: snapshot.durationMs > 0
                ? Duration(milliseconds: snapshot.durationMs)
                : (track.durationMs != null && track.durationMs! > 0
                      ? Duration(milliseconds: track.durationMs!)
                      : null),
          ),
        );
      }
    }

    final AudioProcessingState processingState = switch (snapshot.status) {
      PlaybackStatus.idle => AudioProcessingState.idle,
      PlaybackStatus.loading => AudioProcessingState.loading,
      PlaybackStatus.playing ||
      PlaybackStatus.paused => AudioProcessingState.ready,
      PlaybackStatus.completed => AudioProcessingState.completed,
      PlaybackStatus.error => AudioProcessingState.error,
    };

    final List<MediaControl> controls = <MediaControl>[
      if (_hasPrevious || snapshot.hasTrack) MediaControl.skipToPrevious,
      if (snapshot.isPlaying) MediaControl.pause else MediaControl.play,
      if (_hasNext) MediaControl.skipToNext,
    ];
    final List<int> compactIndices = List<int>.generate(
      controls.length,
      (int i) => i,
    );

    playbackState.add(
      PlaybackState(
        controls: controls,
        systemActions: <MediaAction>{
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.playPause,
          if (_hasPrevious || snapshot.hasTrack) MediaAction.skipToPrevious,
          if (_hasNext) MediaAction.skipToNext,
        },
        androidCompactActionIndices: compactIndices,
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
  Future<void> skipToNext() async {
    if (_onSkipNext != null) {
      await _onSkipNext!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_onSkipPrevious != null) {
      await _onSkipPrevious!();
    }
  }

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
}
