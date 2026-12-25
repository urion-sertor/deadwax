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
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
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
          androidNotificationIcon: 'drawable/ic_stat_deadwax',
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
  int _jumpGeneration = 0;
  RepeatMode _repeatMode = RepeatMode.off;
  bool _virtualModeActive = false;
  String? _loadedPhysicalFilePath;
  int _physicalDurationMs = 0;
  bool _pendingAutoPlayAfterSeek = false;
  bool _isTransitioningChapter = false;
  Duration? _pendingInitialSeek;
  DateTime? _seekGuardUntil;
  int? _seekGuardTargetMs;
  DateTime? _lastPositionEmitAt;
  double? _preDuckVolume;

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
      if (event.begin) {
        if (event.type == AudioInterruptionType.duck) {
          _preDuckVolume ??= _snapshot.volume;
          unawaited(_player.setVolume((_snapshot.volume * 0.25).clamp(0.05, 1.0) * 100.0));
        } else if (event.type == AudioInterruptionType.pause ||
            event.type == AudioInterruptionType.unknown) {
          unawaited(_player.pause());
        }
      } else if (event.type == AudioInterruptionType.duck &&
          _preDuckVolume != null) {
        final double restored = _preDuckVolume!;
        _preDuckVolume = null;
        unawaited(_player.setVolume(restored * 100.0));
      }
    });
  }

  Future<void> _configureNativeGaplessAndMetadata() async {
    final mk.PlatformPlayer? platform = _player.platform;
    if (platform is! mk.NativePlayer) {
      return;
    }
    try {
      // Disable video pipelines & cover-art framebuffers so libmpv never
      // allocates software video decoders for embedded APIC artwork.
      await platform.setProperty('vid', 'no');
      await platform.setProperty('audio-display', 'no');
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
    if (current == null || current.isVirtualChapter) {
      // Container-level metadata from libmpv belongs to the entire file, never
      // to an individual `.cue` chapter track.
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
        if (_disposed || _playlistMutationDepth > 0 || _virtualModeActive) {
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
        if (_snapshot.track == null || _pendingAutoPlayAfterSeek) {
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
        if (_pendingInitialSeek != null || _isTransitioningChapter) {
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

        if (_virtualModeActive &&
            _activePlaylistIndex >= 0 &&
            _activePlaylistIndex < _playlistTracks.length) {
          final ChapterBoundaryEvaluation eval =
              VirtualChapterPlaybackMath.evaluatePositionTick(
                playlist: _playlistTracks,
                activeIndex: _activePlaylistIndex,
                physicalPositionMs: incomingMs,
                physicalFileDurationMs: _physicalDurationMs,
                repeatModeId: _repeatMode.id,
              );

          switch (eval.action) {
            case ChapterBoundaryAction.stayInChapter:
              final DateTime? lastEmit = _lastPositionEmitAt;
              if (lastEmit != null &&
                  now.difference(lastEmit) < const Duration(milliseconds: 200) &&
                  (eval.chapterPositionMs - _snapshot.positionMs).abs() < 1000) {
                return;
              }
              _lastPositionEmitAt = now;
              _emit(
                _snapshot.copyWith(
                  positionMs: eval.chapterPositionMs,
                  durationMs: eval.chapterDurationMs > 0
                      ? eval.chapterDurationMs
                      : _snapshot.durationMs,
                ),
              );
              return;

            case ChapterBoundaryAction.gaplessAdvance:
              // True zero-sample gapless advance: keep libmpv streaming
              // continuously without seeking or reopening the audio file!
              _activePlaylistIndex = eval.targetIndex;
              final AudioTrack nextTrack = _playlistTracks[eval.targetIndex];
              _lastPositionEmitAt = now;
              _emit(
                _snapshot.copyWith(
                  track: nextTrack,
                  positionMs: eval.chapterPositionMs,
                  durationMs: eval.chapterDurationMs,
                  clearError: true,
                ),
                forceAndroidMediaSync: true,
              );
              _naturalIndexController.add(eval.targetIndex);
              return;

            case ChapterBoundaryAction.repeatCurrentChapter:
              unawaited(_repeatActiveVirtualChapter());
              return;

            case ChapterBoundaryAction.jumpToIndex:
              unawaited(_advanceVirtualToNonContiguousIndex(eval.targetIndex));
              return;

            case ChapterBoundaryAction.completeQueue:
              unawaited(_completeVirtualQueue(eval.chapterDurationMs));
              return;
          }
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
        if (durationMs > 0) {
          _physicalDurationMs = durationMs;
        }

        final AudioTrack? track = _snapshot.track;
        if (_virtualModeActive && track != null && track.isVirtualChapter) {
          final int chapterDur =
              VirtualChapterPlaybackMath.resolveChapterDurationMs(
                track,
                physicalFileDurationMs: _physicalDurationMs,
              );
          final AudioTrack updatedTrack =
              (track.chapterEndMs == null &&
                  _physicalDurationMs > track.effectiveChapterStartMs)
              ? track.copyWith(
                  chapterEndMs: _physicalDurationMs,
                  durationMs: chapterDur,
                )
              : track;
          if (_activePlaylistIndex >= 0 &&
              _activePlaylistIndex < _playlistTracks.length &&
              _playlistTracks[_activePlaylistIndex].id == updatedTrack.id) {
            _playlistTracks[_activePlaylistIndex] = updatedTrack;
          }
          _emit(
            _snapshot.copyWith(
              durationMs: chapterDur > 0 ? chapterDur : _snapshot.durationMs,
              track: updatedTrack,
            ),
          );
          if (durationMs > 0 && _pendingInitialSeek != null) {
            unawaited(_applyPendingInitialSeek(durationMs));
          }
          return;
        }

        _emit(
          _snapshot.copyWith(
            durationMs: durationMs,
            track: track?.copyWith(
              durationMs: durationMs > 0 ? durationMs : track.durationMs,
            ),
          ),
        );
        if (durationMs > 0) {
          if (_pendingInitialSeek != null) {
            unawaited(_applyPendingInitialSeek(durationMs));
          }
          unawaited(_refreshNativeMetadata());
        }
      }),
    );

    _subscriptions.add(
      _player.stream.completed.listen((bool completed) {
        if (!completed || _snapshot.track == null) {
          return;
        }
        if (_virtualModeActive) {
          unawaited(_handleVirtualPhysicalEof());
          return;
        }
        _emit(
          _snapshot.copyWith(
            status: PlaybackStatus.completed,
            positionMs: _snapshot.durationMs,
          ),
        );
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

  void _emit(PlaybackSnapshot next, {bool forceAndroidMediaSync = false}) {
    if (_disposed) {
      return;
    }
    _snapshot = next;
    _snapshotController.add(next);
    _audioHandler?.syncFromSnapshot(
      next,
      forceStateUpdate: forceAndroidMediaSync,
    );
  }

  @override
  void bindQueueTransportCallbacks({
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    bool hasNext = false,
    bool hasPrevious = false,
  }) {
    _audioHandler?.updateTransportCallbacks(
      onPlay: onPlay ?? play,
      onPause: onPause ?? pause,
      onSkipNext: onSkipNext,
      onSkipPrevious: onSkipPrevious,
      onSeek: seek,
      hasNext: hasNext,
      hasPrevious: hasPrevious,
    );
    _audioHandler?.syncFromSnapshot(_snapshot, forceStateUpdate: true);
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

    final int gen = ++_jumpGeneration;
    _playlistTracks
      ..clear()
      ..addAll(tracks);
    _activePlaylistIndex = targetIndex;
    _virtualModeActive = tracks.any((AudioTrack t) => t.isVirtualChapter);

    if (_virtualModeActive) {
      await _openVirtualModeIndex(
        targetIndex,
        autoPlay: autoPlay,
        chapterOffsetMs: initialPosMs,
        generation: gen,
      );
      return;
    }

    _loadedPhysicalFilePath = null;
    _physicalDurationMs = 0;
    _pendingAutoPlayAfterSeek = false;
    _pendingInitialSeek = initialPosMs > 0
        ? Duration(milliseconds: initialPosMs)
        : null;

    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused,
        track: targetTrack,
        positionMs: initialPosMs,
        durationMs: targetTrack.durationMs ?? 0,
        clearError: true,
      ),
      forceAndroidMediaSync: true,
    );

    _playlistMutationDepth++;
    try {
      if (Platform.isAndroid && autoPlay) {
        final AudioSession session = await AudioSession.instance;
        await session.setActive(true);
      }
      if (gen != _jumpGeneration || _disposed) {
        return;
      }
      final mk.Playlist mkPlaylist = mk.Playlist(
        tracks.map((AudioTrack t) => mk.Media(t.filePath)).toList(),
        index: targetIndex,
      );
      await _player.open(mkPlaylist, play: autoPlay);
      await _applyNativeRepeatMode(_repeatMode);
      if (gen != _jumpGeneration || _disposed) {
        return;
      }
      if (autoPlay && !_player.state.playing) {
        await _player.play();
      } else if (!autoPlay && _player.state.playing) {
        await _player.pause();
      }
      final PlaybackStatus reconciled = _player.state.playing
          ? PlaybackStatus.playing
          : PlaybackStatus.paused;
      if (_snapshot.status != reconciled) {
        _emit(
          _snapshot.copyWith(status: reconciled, clearError: true),
          forceAndroidMediaSync: true,
        );
      }
      unawaited(_refreshNativeMetadata());
    } catch (error) {
      _pendingInitialSeek = null;
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          errorMessage: error.toString(),
        ),
        forceAndroidMediaSync: true,
      );
    } finally {
      _playlistMutationDepth--;
    }
  }

  Future<void> _openVirtualModeIndex(
    int index, {
    required bool autoPlay,
    required int chapterOffsetMs,
    required int generation,
  }) async {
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
        forceAndroidMediaSync: true,
      );
      return;
    }

    _activePlaylistIndex = index;
    final bool samePhysicalLoaded =
        _loadedPhysicalFilePath != null &&
        normalizePathSeparators(_loadedPhysicalFilePath!).toLowerCase() ==
            normalizePathSeparators(target.filePath).toLowerCase();

    final int effectivePhysicalDur = samePhysicalLoaded
        ? _physicalDurationMs
        : (target.isVirtualChapter ? 0 : (target.durationMs ?? 0));
    final int chapterDuration =
        VirtualChapterPlaybackMath.resolveChapterDurationMs(
          target,
          physicalFileDurationMs: effectivePhysicalDur,
        );
    final int physicalTargetMs = VirtualChapterPlaybackMath.toPhysicalPositionMs(
      target,
      chapterRelativeMs: chapterOffsetMs,
      physicalFileDurationMs: effectivePhysicalDur,
    );

    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused,
        track: target,
        positionMs: chapterOffsetMs,
        durationMs: chapterDuration,
        clearError: true,
      ),
      forceAndroidMediaSync: true,
    );

    _isTransitioningChapter = true;
    _playlistMutationDepth++;
    try {
      if (Platform.isAndroid && autoPlay) {
        final AudioSession session = await AudioSession.instance;
        await session.setActive(true);
      }
      if (generation != _jumpGeneration || _disposed) {
        return;
      }

      if (samePhysicalLoaded) {
        _pendingInitialSeek = null;
        _pendingAutoPlayAfterSeek = false;
        _seekGuardTargetMs = physicalTargetMs;
        _seekGuardUntil = DateTime.now().add(const Duration(milliseconds: 500));
        _lastPositionEmitAt = DateTime.now();
        await _seekPhysicalExact(physicalTargetMs);
        if (generation != _jumpGeneration || _disposed) {
          return;
        }
        if (autoPlay && !_player.state.playing) {
          await _player.play();
        } else if (!autoPlay && _player.state.playing) {
          await _player.pause();
        }
        return;
      }

      _loadedPhysicalFilePath = target.filePath;
      _physicalDurationMs = 0;
      await _player.setPlaylistMode(mk.PlaylistMode.none);

      if (physicalTargetMs > 0) {
        // Open paused first so seeking to `INDEX 01` (e.g. 00:28) or mid-stream
        // chapters never plays a blip of 00:00 before seeking!
        _pendingInitialSeek = Duration(milliseconds: physicalTargetMs);
        _pendingAutoPlayAfterSeek = autoPlay;
        await _player.open(mk.Media(target.filePath), play: false);
        if (generation != _jumpGeneration || _disposed) {
          return;
        }
        final int knownDur = _player.state.duration.inMilliseconds;
        if (knownDur > 0 && _pendingInitialSeek != null) {
          _physicalDurationMs = knownDur;
          await _applyPendingInitialSeek(knownDur);
        }
      } else {
        _pendingInitialSeek = null;
        _pendingAutoPlayAfterSeek = false;
        await _player.open(mk.Media(target.filePath), play: autoPlay);
        if (generation != _jumpGeneration || _disposed) {
          return;
        }
        if (autoPlay && !_player.state.playing) {
          await _player.play();
        } else if (!autoPlay && _player.state.playing) {
          await _player.pause();
        }
      }
      if (!target.isVirtualChapter) {
        unawaited(_refreshNativeMetadata());
      }
    } catch (error) {
      _pendingInitialSeek = null;
      _pendingAutoPlayAfterSeek = false;
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.error,
          errorMessage: error.toString(),
        ),
        forceAndroidMediaSync: true,
      );
    } finally {
      _playlistMutationDepth--;
      _isTransitioningChapter = false;
    }
  }

  Future<void> _applyPendingInitialSeek(int physicalDurationMs) async {
    final Duration? pending = _pendingInitialSeek;
    if (pending == null || _disposed) {
      return;
    }
    _pendingInitialSeek = null;
    final bool shouldPlay = _pendingAutoPlayAfterSeek;
    _pendingAutoPlayAfterSeek = false;

    final int clampedPhysical = pending.inMilliseconds.clamp(
      0,
      physicalDurationMs,
    );
    _seekGuardTargetMs = clampedPhysical;
    _seekGuardUntil = DateTime.now().add(const Duration(milliseconds: 500));
    _lastPositionEmitAt = DateTime.now();

    await _seekPhysicalExact(clampedPhysical);
    if (_disposed) {
      return;
    }

    final AudioTrack? track = _snapshot.track;
    final int reportedPos = (track != null && track.isVirtualChapter)
        ? VirtualChapterPlaybackMath.toChapterRelativePositionMs(
            track,
            physicalPositionMs: clampedPhysical,
            physicalFileDurationMs: physicalDurationMs,
          )
        : clampedPhysical;
    _emit(
      _snapshot.copyWith(
        positionMs: reportedPos,
        status: shouldPlay ? PlaybackStatus.playing : _snapshot.status,
      ),
      forceAndroidMediaSync: true,
    );

    if (shouldPlay && !_player.state.playing) {
      await _player.play();
    }
  }

  Future<void> _repeatActiveVirtualChapter() async {
    if (_disposed ||
        _isTransitioningChapter ||
        _activePlaylistIndex < 0 ||
        _activePlaylistIndex >= _playlistTracks.length) {
      return;
    }
    _isTransitioningChapter = true;
    try {
      final AudioTrack current = _playlistTracks[_activePlaylistIndex];
      final int startPhysical = current.effectiveChapterStartMs;
      _seekGuardTargetMs = startPhysical;
      _seekGuardUntil = DateTime.now().add(const Duration(milliseconds: 500));
      _lastPositionEmitAt = DateTime.now();
      await _seekPhysicalExact(startPhysical);
      if (!_player.state.playing) {
        await _player.play();
      }
      _emit(_snapshot.copyWith(positionMs: 0), forceAndroidMediaSync: true);
    } finally {
      _isTransitioningChapter = false;
    }
  }

  Future<void> _advanceVirtualToNonContiguousIndex(int targetIndex) async {
    if (_disposed ||
        _isTransitioningChapter ||
        targetIndex < 0 ||
        targetIndex >= _playlistTracks.length) {
      return;
    }
    final int gen = ++_jumpGeneration;
    _naturalIndexController.add(targetIndex);
    await _openVirtualModeIndex(
      targetIndex,
      autoPlay: true,
      chapterOffsetMs: 0,
      generation: gen,
    );
  }

  Future<void> _completeVirtualQueue(int finalDurationMs) async {
    if (_disposed || _isTransitioningChapter) {
      return;
    }
    _isTransitioningChapter = true;
    try {
      await _player.pause();
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.completed,
          positionMs: finalDurationMs,
        ),
        forceAndroidMediaSync: true,
      );
    } finally {
      _isTransitioningChapter = false;
    }
  }

  Future<void> _handleVirtualPhysicalEof() async {
    if (_disposed ||
        _isTransitioningChapter ||
        _activePlaylistIndex < 0 ||
        _activePlaylistIndex >= _playlistTracks.length) {
      return;
    }
    if (_repeatMode == RepeatMode.one) {
      await _repeatActiveVirtualChapter();
      return;
    }
    int? nextIdx;
    if (_activePlaylistIndex + 1 < _playlistTracks.length) {
      nextIdx = _activePlaylistIndex + 1;
    } else if (_repeatMode == RepeatMode.all && _playlistTracks.isNotEmpty) {
      nextIdx = 0;
    }
    if (nextIdx != null) {
      await _advanceVirtualToNonContiguousIndex(nextIdx);
    } else {
      _emit(
        _snapshot.copyWith(
          status: PlaybackStatus.completed,
          positionMs: _snapshot.durationMs,
        ),
        forceAndroidMediaSync: true,
      );
    }
  }

  Future<void> _seekPhysicalExact(int physicalTargetMs) async {
    final mk.PlatformPlayer? platform = _player.platform;
    if (platform is mk.NativePlayer) {
      try {
        await platform.command(<String>[
          'seek',
          (physicalTargetMs / 1000.0).toStringAsFixed(3),
          'absolute+exact',
        ]);
        return;
      } catch (_) {
        // Fall back to standard media_kit seek below.
      }
    }
    await _player.seek(Duration(milliseconds: physicalTargetMs));
  }

  Future<void> _promoteToVirtualModePreservingActive() async {
    if (_virtualModeActive) {
      return;
    }
    _virtualModeActive = true;
    final AudioTrack? active =
        (_activePlaylistIndex >= 0 &&
            _activePlaylistIndex < _playlistTracks.length)
        ? _playlistTracks[_activePlaylistIndex]
        : null;
    _loadedPhysicalFilePath = active?.filePath;
    final int curCount = _player.state.playlist.medias.length;
    final int curIdx = _player.state.playlist.index;
    _playlistMutationDepth++;
    try {
      await _player.setPlaylistMode(mk.PlaylistMode.none);
      for (int i = curCount - 1; i > curIdx; i--) {
        await _player.remove(i);
      }
      for (int i = curIdx - 1; i >= 0; i--) {
        await _player.remove(i);
      }
    } catch (_) {
      // Best-effort trim of native playlist items around active track.
    } finally {
      _playlistMutationDepth--;
    }
  }

  Future<void> _applyNativeRepeatMode(RepeatMode mode) async {
    final mk.PlaylistMode playlistMode = switch (mode) {
      RepeatMode.off => mk.PlaylistMode.none,
      RepeatMode.all => mk.PlaylistMode.loop,
      RepeatMode.one => mk.PlaylistMode.single,
    };
    await _player.setPlaylistMode(playlistMode);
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

    if (!_virtualModeActive && track.isVirtualChapter) {
      await _promoteToVirtualModePreservingActive();
    }

    final int clampedIndex = index.clamp(0, _playlistTracks.length);
    final int appendedIndex = _playlistTracks.length;
    _playlistTracks.insert(clampedIndex, track);
    if (clampedIndex <= _activePlaylistIndex) {
      _activePlaylistIndex += 1;
    }

    if (_virtualModeActive) {
      return;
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

    if (_virtualModeActive) {
      return;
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

    if (_virtualModeActive) {
      return;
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
    if (_virtualModeActive) {
      final int gen = ++_jumpGeneration;
      await _openVirtualModeIndex(
        index,
        autoPlay: autoPlay,
        chapterOffsetMs: 0,
        generation: gen,
      );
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

    final int gen = ++_jumpGeneration;
    _pendingInitialSeek = null;
    _activePlaylistIndex = index;
    // Never downgrade an actively playing playlist jump to `loading`: if
    // libmpv is already playing, `stream.playing` will not re-emit `true`,
    // which previously left status stuck in `loading` and broke Pause.
    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused,
        track: target,
        positionMs: 0,
        durationMs: target.durationMs ?? 0,
        clearError: true,
      ),
      forceAndroidMediaSync: true,
    );

    _playlistMutationDepth++;
    try {
      if (Platform.isAndroid && autoPlay) {
        final AudioSession session = await AudioSession.instance;
        await session.setActive(true);
      }
      if (gen != _jumpGeneration || _disposed) {
        return;
      }
      await _player.jump(index);
      if (gen != _jumpGeneration || _disposed) {
        return;
      }
      if (autoPlay && !_player.state.playing) {
        await _player.play();
      } else if (!autoPlay && _player.state.playing) {
        await _player.pause();
      }
      if (gen != _jumpGeneration || _disposed) {
        return;
      }
      final PlaybackStatus reconciled = _player.state.playing
          ? PlaybackStatus.playing
          : PlaybackStatus.paused;
      if (_snapshot.status != reconciled) {
        _emit(
          _snapshot.copyWith(status: reconciled, clearError: true),
          forceAndroidMediaSync: true,
        );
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
    _repeatMode = mode;
    if (_virtualModeActive) {
      await _player.setPlaylistMode(mk.PlaylistMode.none);
      return;
    }
    await _applyNativeRepeatMode(mode);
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
      final AudioTrack track = _snapshot.track!;
      if (_virtualModeActive && track.isVirtualChapter) {
        await _seekPhysicalExact(track.effectiveChapterStartMs);
      } else {
        await _player.seek(Duration.zero);
      }
    }
    await _player.play();
    if (!_disposed &&
        _snapshot.track != null &&
        _player.state.playing &&
        _snapshot.status != PlaybackStatus.playing) {
      _emit(
        _snapshot.copyWith(status: PlaybackStatus.playing, clearError: true),
        forceAndroidMediaSync: true,
      );
    }
  }

  @override
  Future<void> pause() async {
    if (_disposed) {
      return;
    }
    await _player.pause();
    if (!_disposed &&
        _snapshot.track != null &&
        !_player.state.playing &&
        _snapshot.status != PlaybackStatus.paused) {
      _emit(
        _snapshot.copyWith(status: PlaybackStatus.paused, clearError: true),
        forceAndroidMediaSync: true,
      );
    }
  }

  @override
  Future<void> togglePlayPause() async {
    // Trust live libmpv playing state first so play/pause can never get stuck
    // out of sync after rapid track skips.
    if (_player.state.playing) {
      await pause();
    } else if (_snapshot.isPlaying) {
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
    _pendingAutoPlayAfterSeek = false;
    final AudioTrack track = _snapshot.track!;
    final int maxMs = _snapshot.durationMs > 0
        ? _snapshot.durationMs
        : (track.effectiveChapterDurationMs ?? position.inMilliseconds);
    final int clampedUpper = (maxMs > 500) ? (maxMs - 150) : maxMs;
    final int targetChapterMs = position.inMilliseconds.clamp(
      0,
      clampedUpper > 0 ? clampedUpper : position.inMilliseconds,
    );
    final int physicalTargetMs = (_virtualModeActive && track.isVirtualChapter)
        ? VirtualChapterPlaybackMath.toPhysicalPositionMs(
            track,
            chapterRelativeMs: targetChapterMs,
            physicalFileDurationMs: _physicalDurationMs,
          )
        : targetChapterMs;

    _seekGuardTargetMs = physicalTargetMs;
    _seekGuardUntil = DateTime.now().add(const Duration(milliseconds: 450));
    _lastPositionEmitAt = DateTime.now();
    _emit(
      _snapshot.copyWith(positionMs: targetChapterMs),
      forceAndroidMediaSync: true,
    );

    await _seekPhysicalExact(physicalTargetMs);
  }

  @override
  Future<void> stop() async {
    if (_disposed) {
      return;
    }
    _pendingInitialSeek = null;
    _pendingAutoPlayAfterSeek = false;
    _virtualModeActive = false;
    _loadedPhysicalFilePath = null;
    _physicalDurationMs = 0;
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
  PlaybackStatus? _lastSyncedStatus;
  String? _lastSyncedTrackId;
  bool? _lastSyncedHasNext;
  bool? _lastSyncedHasPrevious;
  Future<void> Function()? _onPlay;
  Future<void> Function()? _onPause;
  Future<void> Function()? _onSkipNext;
  Future<void> Function()? _onSkipPrevious;
  Future<void> Function(Duration position)? _onSeek;
  bool _hasNext = false;
  bool _hasPrevious = false;

  void updateTransportCallbacks({
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    Future<void> Function(Duration position)? onSeek,
    required bool hasNext,
    required bool hasPrevious,
  }) {
    _onPlay = onPlay;
    _onPause = onPause;
    _onSkipNext = onSkipNext;
    _onSkipPrevious = onSkipPrevious;
    _onSeek = onSeek;
    _hasNext = hasNext;
    _hasPrevious = hasPrevious;
  }

  void syncFromSnapshot(
    PlaybackSnapshot snapshot, {
    bool forceStateUpdate = false,
  }) {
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

    // Android's MediaSession extrapolates playback position automatically from
    // `(updatePosition, speed)`; skip redundant 5 Hz position-tick broadcasts
    // so the background media service stays lightweight and OEM-friendly.
    final bool stateChanged =
        forceStateUpdate ||
        snapshot.status != _lastSyncedStatus ||
        track?.id != _lastSyncedTrackId ||
        _hasNext != _lastSyncedHasNext ||
        _hasPrevious != _lastSyncedHasPrevious;
    if (!stateChanged) {
      return;
    }

    _lastSyncedStatus = snapshot.status;
    _lastSyncedTrackId = track?.id;
    _lastSyncedHasNext = _hasNext;
    _lastSyncedHasPrevious = _hasPrevious;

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
        speed: snapshot.isPlaying ? 1.0 : 0.0,
        updatePosition: Duration(milliseconds: snapshot.positionMs),
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_onPlay != null) {
      await _onPlay!();
    } else {
      await player.play();
    }
  }

  @override
  Future<void> pause() async {
    if (_onPause != null) {
      await _onPause!();
    } else {
      await player.pause();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (_onSeek != null) {
      await _onSeek!(position);
    } else {
      await player.seek(position);
    }
  }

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
