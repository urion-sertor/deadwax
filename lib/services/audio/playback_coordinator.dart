import 'dart:async';

import '../../core/core.dart';
import '../discord/discord_rpc_service.dart';
import '../library/library_scanner_service.dart';
import '../storage/settings_storage_service.dart';
import 'audio_engine_service.dart';

/// Immutable combined view-model state emitted by [PlaybackCoordinator].
final class PlaybackCoordinatorState {
  const PlaybackCoordinatorState({
    required this.playback,
    required this.queue,
    this.activeLyrics,
    this.isLoadingLyrics = false,
    this.unavailableTrackPath,
  });

  final PlaybackSnapshot playback;
  final PlaybackQueueState queue;
  final LrcDocument? activeLyrics;
  final bool isLoadingLyrics;

  /// Non-null when an indexed file was missing on disk (SPEC.md Rule 10),
  /// enabling a discreet inline banner without crashing or blocking playback.
  final String? unavailableTrackPath;

  bool get hasUnavailableWarning =>
      unavailableTrackPath != null && unavailableTrackPath!.isNotEmpty;

  PlaybackCoordinatorState copyWith({
    PlaybackSnapshot? playback,
    PlaybackQueueState? queue,
    LrcDocument? activeLyrics,
    bool clearLyrics = false,
    bool? isLoadingLyrics,
    String? unavailableTrackPath,
    bool clearUnavailableWarning = false,
  }) {
    return PlaybackCoordinatorState(
      playback: playback ?? this.playback,
      queue: queue ?? this.queue,
      activeLyrics: clearLyrics ? null : (activeLyrics ?? this.activeLyrics),
      isLoadingLyrics: isLoadingLyrics ?? this.isLoadingLyrics,
      unavailableTrackPath: clearUnavailableWarning
          ? null
          : (unavailableTrackPath ?? this.unavailableTrackPath),
    );
  }
}

/// High-level playback & queue coordinator uniting:
/// - Pure Dart [PlaybackQueueController] (Up Next, shuffle, repeat, `<3s` rule, missing files)
/// - Native gapless [AudioEngineController] (`media_kit` / `libmpv` + Android `audio_service`)
/// - Automatic local `.lrc` / `.txt` lyrics loading via [LibraryScannerService]
/// - Debounced session persistence via [SettingsStorageService]
/// - Resilient [DiscordRpcController] activity sync.
final class PlaybackCoordinator {
  PlaybackCoordinator({
    required AudioEngineController audioController,
    required DiscordRpcController discordController,
    required LibraryScannerService scannerService,
    required SettingsStorageService storageService,
    PlaybackQueueController? queueController,
    this.positionSaveInterval = const Duration(seconds: 5),
    Future<bool> Function(AudioTrack track)? trackExistsChecker,
  }) : _audio = audioController,
       _discord = discordController,
       _scanner = scannerService,
       _storage = storageService,
       _queue = queueController ?? PlaybackQueueController(),
       _checkExists = trackExistsChecker {
    _state = PlaybackCoordinatorState(
      playback: _audio.currentSnapshot,
      queue: _queue.state,
    );
    _bindStreams();
    _syncAndroidTransportCallbacks();
  }

  final AudioEngineController _audio;
  final DiscordRpcController _discord;
  final LibraryScannerService _scanner;
  final SettingsStorageService _storage;
  final PlaybackQueueController _queue;
  final Duration positionSaveInterval;
  final Future<bool> Function(AudioTrack track)? _checkExists;

  final StreamController<PlaybackCoordinatorState> _stateController =
      StreamController<PlaybackCoordinatorState>.broadcast();

  StreamSubscription<PlaybackSnapshot>? _playbackSub;
  StreamSubscription<int>? _naturalIndexSub;
  DateTime? _lastPeriodicSaveAt;
  String? _loadedLyricsForTrackId;
  String? _loadedLyricsPath;
  bool _nativePlaylistLoaded = false;
  int _navigationEpoch = 0;
  bool _disposed = false;

  late PlaybackCoordinatorState _state;

  PlaybackCoordinatorState get state => _state;
  Stream<PlaybackCoordinatorState> get stateStream => _stateController.stream;

  void _bindStreams() {
    _playbackSub = _audio.snapshotStream.listen(_handlePlaybackSnapshot);
    _naturalIndexSub = _audio.naturalTrackIndexStream.listen(
      _handleNaturalPlaylistAdvance,
    );
  }

  void _emit(PlaybackCoordinatorState next) {
    if (_disposed) {
      return;
    }
    _state = next;
    _stateController.add(next);
  }

  void _syncAndroidTransportCallbacks() {
    _audio.bindQueueTransportCallbacks(
      onPlay: play,
      onPause: pause,
      onSkipNext: skipNext,
      onSkipPrevious: skipPrevious,
      hasNext: _queue.state.hasNext,
      hasPrevious: _queue.state.hasPrevious || _queue.state.currentTrack != null,
    );
  }

  Future<bool> _doesTrackExist(AudioTrack track) async {
    if (_checkExists != null) {
      return _checkExists(track);
    }
    return _scanner.checkTrackExists(track);
  }

  void _handleNaturalPlaylistAdvance(int nextIndex) {
    if (_disposed) {
      return;
    }
    final PlaybackQueueState updatedQueue = _queue.syncNaturalAdvanceToIndex(
      nextIndex,
    );
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updatedQueue));

    final AudioTrack? track = updatedQueue.currentTrack;
    if (track != null) {
      unawaited(_ensureLyricsLoaded(track));
      if (!track.isAvailable) {
        unawaited(_handleMissingTrackDuringPlayback(track));
      } else {
        unawaited(_verifyNaturalTrackExists(track));
      }
    }
    unawaited(persistSessionNow(positionOverrideMs: 0));
  }

  Future<void> _verifyNaturalTrackExists(AudioTrack track) async {
    if (!await _doesTrackExist(track)) {
      await _handleMissingTrackDuringPlayback(track);
    }
  }

  void _handlePlaybackSnapshot(PlaybackSnapshot snapshot) {
    if (_disposed) {
      return;
    }

    final PlaybackStatus prevStatus = _state.playback.status;
    _emit(_state.copyWith(playback: snapshot));
    unawaited(_discord.syncPlayback(snapshot));

    final AudioTrack? activeTrack = snapshot.track;
    if (activeTrack != null &&
        (activeTrack.id != _loadedLyricsForTrackId ||
            activeTrack.lyricsPath != _loadedLyricsPath)) {
      unawaited(_ensureLyricsLoaded(activeTrack));
    }

    // Handle missing-file error emitted by AudioEngineController (SPEC Rule 10).
    if (snapshot.status == PlaybackStatus.error &&
        activeTrack != null &&
        (snapshot.errorMessage?.contains('File not found') ?? false)) {
      unawaited(_handleMissingTrackDuringPlayback(activeTrack));
      return;
    }

    // Fallback auto-advance for single-track / non-playlist AudioEngine fakes.
    if (snapshot.status == PlaybackStatus.completed &&
        prevStatus != PlaybackStatus.completed &&
        !_nativePlaylistLoaded) {
      unawaited(_advanceOnFallbackCompletion());
      return;
    }

    // Persist session immediately on pause/completed, or periodically while playing.
    if (snapshot.status == PlaybackStatus.paused &&
        prevStatus == PlaybackStatus.playing) {
      unawaited(persistSessionNow());
    } else if (snapshot.isPlaying) {
      final DateTime now = DateTime.now();
      if (_lastPeriodicSaveAt == null ||
          now.difference(_lastPeriodicSaveAt!) >= positionSaveInterval) {
        _lastPeriodicSaveAt = now;
        unawaited(persistSessionNow());
      }
    }
  }

  Future<void> _advanceOnFallbackCompletion() async {
    final QueueNavigationResult res = _queue.next(isAutoAdvance: true);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: res.state));
    if (res.action == QueueAction.playTrack && res.track != null) {
      await _openFullQueueInEngine(autoPlay: true);
    } else if (res.action == QueueAction.restartCurrent && res.track != null) {
      await _audio.seek(Duration.zero);
      await _audio.play();
    }
  }

  /// Restores a previously saved [PlaybackSessionSnapshot] on cold startup,
  /// preparing the active track paused at its saved timestamp.
  Future<void> restoreSession(PlaybackSessionSnapshot session) async {
    if (_disposed || !session.hasActiveTrack) {
      return;
    }
    final PlaybackQueueState restoredQueue = _queue.restoreState(
      session.queueState,
    );
    await _audio.setRepeatMode(restoredQueue.repeatMode);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: restoredQueue));

    final AudioTrack? current = restoredQueue.currentTrack;
    if (current == null) {
      return;
    }

    if (!await _doesTrackExist(current)) {
      final PlaybackQueueState unavailableQueue = _queue.markTrackUnavailable(
        current.filePath,
      );
      _emit(
        _state.copyWith(
          queue: unavailableQueue,
          unavailableTrackPath: current.filePath,
        ),
      );
      return;
    }

    await _ensureLyricsLoaded(current);
    _nativePlaylistLoaded = true;
    await _audio.openPlaylist(
      restoredQueue.tracks,
      initialIndex: restoredQueue.currentIndex ?? 0,
      autoPlay: false,
      initialPosition: Duration(milliseconds: session.positionMs),
    );
  }

  /// Replaces the queue with all tracks of [album] and starts gapless playback.
  Future<void> playAlbum(
    Album album, {
    int startTrackIndex = 0,
    bool shuffle = false,
  }) async {
    await playTracks(
      album.tracks,
      startIndex: startTrackIndex,
      shuffle: shuffle,
      contextTitle: album.title,
    );
  }

  /// Replaces the queue with [tracks] starting at [startIndex] and plays.
  Future<void> playTracks(
    List<AudioTrack> tracks, {
    int startIndex = 0,
    bool? shuffle,
    String? contextTitle,
  }) async {
    if (_disposed) {
      return;
    }
    final int epoch = ++_navigationEpoch;
    final QueueNavigationResult result = _queue.setQueue(
      tracks,
      startIndex: startIndex,
      shuffle: shuffle,
      contextTitle: contextTitle,
    );
    _syncAndroidTransportCallbacks();
    _emit(
      _state.copyWith(
        queue: result.state,
        clearUnavailableWarning: true,
      ),
    );

    if (result.action == QueueAction.stop || result.track == null) {
      _nativePlaylistLoaded = false;
      await _audio.stop();
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      await persistSessionNow(positionOverrideMs: 0);
      return;
    }

    await _audio.setRepeatMode(result.state.repeatMode);
    if (epoch != _navigationEpoch || _disposed) {
      return;
    }
    await _openFullQueueInEngine(autoPlay: true);
    if (epoch != _navigationEpoch || _disposed) {
      return;
    }
    await persistSessionNow(positionOverrideMs: 0);
  }

  /// Inserts [track] immediately after the currently playing track (*Play Next*)
  /// without interrupting active audio playback.
  Future<void> playNext(AudioTrack track) async {
    if (_disposed) {
      return;
    }
    final bool wasEmpty = _queue.state.isEmpty;
    final int insertIndex = (_queue.state.currentIndex ?? -1) + 1;
    final PlaybackQueueState updated = _queue.playNext(track);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));

    if (wasEmpty || !_nativePlaylistLoaded) {
      await _openFullQueueInEngine(autoPlay: true);
    } else {
      await _audio.insertPlaylistTrack(insertIndex, track);
    }
    await persistSessionNow();
  }

  /// Appends [track] to the user's *Next in Queue* block (Spotify behavior:
  /// plays FIFO after current track and prior user-queued tracks, ahead of
  /// remaining album tracks) without interrupting active audio playback.
  Future<void> addToQueue(AudioTrack track) async {
    if (_disposed) {
      return;
    }
    final bool wasEmpty = _queue.state.isEmpty;
    final int insertIndex = _queue.state.userQueueInsertionIndex;
    final PlaybackQueueState updated = _queue.addToQueue(track);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));

    if (wasEmpty || !_nativePlaylistLoaded) {
      await _openFullQueueInEngine(autoPlay: false);
    } else {
      await _audio.insertPlaylistTrack(insertIndex, track);
    }
    await persistSessionNow();
  }

  /// Appends all tracks of [album] into *Next in Queue* ahead of current album.
  Future<void> addAlbumToQueue(Album album) async {
    for (final AudioTrack track in album.tracks) {
      await addToQueue(track);
    }
  }

  /// Clears ONLY the user-added *Next in Queue* entries (Spotify's Clear
  /// button), leaving the active track and remaining *Next from: Album* intact.
  Future<void> clearUserQueue() async {
    final int userCount = _queue.state.userQueueEntries.length;
    if (_disposed || userCount == 0) {
      return;
    }
    final int start = _queue.state.userQueueStartIndex;
    final PlaybackQueueState updated = _queue.clearUserQueue();
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));

    if (_nativePlaylistLoaded) {
      for (int i = start + userCount - 1; i >= start; i--) {
        await _audio.removePlaylistTrack(i);
      }
    }
    await persistSessionNow();
  }

  /// Reorders the queue entry from [oldIndex] to [newIndex] (0-based final
  /// destination) seamlessly without interrupting active playback.
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (_disposed ||
        oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= _queue.state.length ||
        newIndex < 0 ||
        newIndex >= _queue.state.length) {
      return;
    }
    final PlaybackQueueState updated = _queue.reorder(oldIndex, newIndex);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));

    if (_nativePlaylistLoaded) {
      await _audio.movePlaylistTrack(oldIndex, newIndex);
    }
    await persistSessionNow();
  }

  /// Removes the queue entry at [index]. Removing a non-playing entry leaves
  /// current playback completely uninterrupted.
  Future<void> removeQueueAt(int index) async {
    if (_disposed || index < 0 || index >= _queue.state.length) {
      return;
    }
    final bool removingActive = index == _queue.state.currentIndex;
    final QueueNavigationResult res = _queue.removeAt(index);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: res.state));

    if (res.action == QueueAction.stop || res.state.isEmpty) {
      _nativePlaylistLoaded = false;
      await _audio.stop();
      _emit(_state.copyWith(clearLyrics: true));
      await persistSessionNow(positionOverrideMs: 0);
      return;
    }

    if (!removingActive && _nativePlaylistLoaded) {
      await _audio.removePlaylistTrack(index);
      await persistSessionNow();
      return;
    }

    // Active track was removed -> open/jump to the newly active track.
    await _openFullQueueInEngine(autoPlay: _state.playback.isPlaying);
    await persistSessionNow(positionOverrideMs: 0);
  }

  /// Clears all upcoming entries after `currentIndex` while keeping the
  /// currently playing track uninterrupted.
  Future<void> clearUpNext() async {
    final int? currentIdx = _queue.state.currentIndex;
    if (_disposed ||
        currentIdx == null ||
        currentIdx + 1 >= _queue.state.length) {
      return;
    }
    final int oldLength = _queue.state.length;
    final PlaybackQueueState updated = _queue.clearUpNext();
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));

    if (_nativePlaylistLoaded) {
      for (int i = oldLength - 1; i > currentIdx; i--) {
        await _audio.removePlaylistTrack(i);
      }
    }
    await persistSessionNow();
  }

  /// Jumps directly to [index] in the active queue and starts playback.
  Future<void> jumpToQueueIndex(int index) async {
    if (_disposed || index < 0 || index >= _queue.state.length) {
      return;
    }
    final int epoch = ++_navigationEpoch;
    final QueueNavigationResult res = _queue.jumpTo(index);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: res.state, clearUnavailableWarning: true));

    if (res.track == null) {
      return;
    }

    if (!await _doesTrackExist(res.track!)) {
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      await _handleMissingTrackDuringPlayback(res.track!);
      return;
    }
    if (epoch != _navigationEpoch || _disposed) {
      return;
    }

    unawaited(_ensureLyricsLoaded(res.track!));
    if (_nativePlaylistLoaded) {
      await _audio.jumpToPlaylistIndex(index);
    } else {
      await _openFullQueueInEngine(autoPlay: true);
    }
    if (epoch != _navigationEpoch || _disposed) {
      return;
    }
    await persistSessionNow(positionOverrideMs: 0);
  }

  /// Skips to the next available track in the queue.
  Future<void> skipNext() async {
    if (_disposed || _queue.state.isEmpty) {
      return;
    }
    final int epoch = ++_navigationEpoch;
    final QueueNavigationResult res = _queue.next();
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: res.state));

    if (res.action == QueueAction.noop) {
      return;
    }
    if (res.action == QueueAction.restartCurrent) {
      await _audio.seek(Duration.zero);
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      await _audio.play();
      await persistSessionNow(positionOverrideMs: 0);
      return;
    }
    if (res.action == QueueAction.playTrack && res.track != null) {
      if (!await _doesTrackExist(res.track!)) {
        if (epoch != _navigationEpoch || _disposed) {
          return;
        }
        await _handleMissingTrackDuringPlayback(res.track!);
        return;
      }
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      unawaited(_ensureLyricsLoaded(res.track!));
      final int targetIdx = res.state.currentIndex ?? 0;
      if (_nativePlaylistLoaded) {
        await _audio.jumpToPlaylistIndex(targetIdx);
      } else {
        await _openFullQueueInEngine(autoPlay: true);
      }
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      await persistSessionNow(positionOverrideMs: 0);
    }
  }

  /// Applies SPEC.md Rule 9 (`>= 3000 ms` restarts current track, `< 3000 ms`
  /// jumps to previous available track).
  Future<void> skipPrevious() async {
    if (_disposed || _queue.state.isEmpty) {
      return;
    }
    final int epoch = ++_navigationEpoch;
    final bool shouldKeepPlaying =
        _state.playback.isPlaying ||
        _state.playback.status == PlaybackStatus.loading;
    final QueueNavigationResult res = _queue.previous(
      currentPositionMs: _state.playback.positionMs,
    );
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: res.state));

    if (res.action == QueueAction.restartCurrent) {
      await _audio.seek(Duration.zero);
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      await persistSessionNow(positionOverrideMs: 0);
      return;
    }
    if (res.action == QueueAction.playTrack && res.track != null) {
      if (!await _doesTrackExist(res.track!)) {
        if (epoch != _navigationEpoch || _disposed) {
          return;
        }
        await _handleMissingTrackDuringPlayback(res.track!);
        return;
      }
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      unawaited(_ensureLyricsLoaded(res.track!));
      final int targetIdx = res.state.currentIndex ?? 0;
      if (_nativePlaylistLoaded) {
        await _audio.jumpToPlaylistIndex(
          targetIdx,
          autoPlay: shouldKeepPlaying,
        );
      } else {
        await _openFullQueueInEngine(autoPlay: shouldKeepPlaying);
      }
      if (epoch != _navigationEpoch || _disposed) {
        return;
      }
      await persistSessionNow(positionOverrideMs: 0);
    }
  }

  /// Toggles shuffle while keeping the currently playing audio track active
  /// without interrupting playback!
  Future<void> toggleShuffle() async {
    if (_disposed) {
      return;
    }
    final int? oldCurrentIdx = _queue.state.currentIndex;
    final int oldLength = _queue.state.length;
    final PlaybackQueueState updated = _queue.toggleShuffle();
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));

    if (_nativePlaylistLoaded &&
        oldCurrentIdx != null &&
        updated.currentIndex != null &&
        updated.isNotEmpty) {
      // Rebuild surrounding native playlist slots around the active track
      // so the currently playing stream never glitches or restarts!
      for (int i = oldLength - 1; i > oldCurrentIdx; i--) {
        await _audio.removePlaylistTrack(i);
      }
      for (int i = oldCurrentIdx - 1; i >= 0; i--) {
        await _audio.removePlaylistTrack(i);
      }
      final int newCurrentIdx = updated.currentIndex!;
      for (int i = 0; i < newCurrentIdx; i++) {
        await _audio.insertPlaylistTrack(i, updated.entries[i].track);
      }
      for (int i = newCurrentIdx + 1; i < updated.entries.length; i++) {
        await _audio.insertPlaylistTrack(i, updated.entries[i].track);
      }
    }
    await persistSessionNow();
  }

  /// Cycles repeat mode (`off -> all -> one -> off`) and syncs native playlist loop.
  Future<void> cycleRepeatMode() async {
    if (_disposed) {
      return;
    }
    final PlaybackQueueState updated = _queue.cycleRepeatMode();
    await _audio.setRepeatMode(updated.repeatMode);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: updated));
    await persistSessionNow();
  }

  Future<void> togglePlayPause() async {
    if (_disposed) {
      return;
    }
    if (!_state.playback.hasTrack && _queue.state.currentTrack != null) {
      await _openFullQueueInEngine(autoPlay: true);
      return;
    }
    await _audio.togglePlayPause();
  }

  Future<void> play() async {
    if (_disposed) {
      return;
    }
    if (!_state.playback.hasTrack && _queue.state.currentTrack != null) {
      await _openFullQueueInEngine(autoPlay: true);
      return;
    }
    await _audio.play();
  }

  Future<void> pause() => _audio.pause();

  Future<void> seek(Duration position) async {
    final int durationMs = _state.playback.durationMs > 0
        ? _state.playback.durationMs
        : (_state.playback.track?.effectiveChapterDurationMs ?? 0);

    // Dragging the scrubber all the way to the end of a track (`>= duration - 250ms`)
    // advances to the next track (or restarts cleanly under Repeat One) instead
    // of seeking past EOF in libmpv and unexpectedly rewinding to 00:00.
    if (durationMs > 1000 && position.inMilliseconds >= durationMs - 250) {
      if (_queue.state.repeatMode == RepeatMode.one) {
        await _audio.seek(Duration.zero);
        if (_state.playback.isPlaying) {
          await _audio.play();
        }
        await persistSessionNow(positionOverrideMs: 0);
        return;
      }
      await skipNext();
      return;
    }

    await _audio.seek(position);
    await persistSessionNow(positionOverrideMs: position.inMilliseconds);
  }

  Future<void> seekRelative(Duration delta) async {
    final int nextMs = (_state.playback.positionMs + delta.inMilliseconds)
        .clamp(
          0,
          _state.playback.durationMs > 0
              ? _state.playback.durationMs
              : 86400000,
        );
    await seek(Duration(milliseconds: nextMs));
  }

  Future<void> setVolume(double normalizedVolume) =>
      _audio.setVolume(normalizedVolume);

  void dismissUnavailableWarning() {
    _emit(_state.copyWith(clearUnavailableWarning: true));
  }

  /// Reconciles queued track availability and metadata after a library rescan.
  Future<void> reconcileWithLibrary(LibrarySnapshot library) async {
    if (_disposed || _queue.state.isEmpty) {
      return;
    }
    final Map<String, AudioTrack> byId = <String, AudioTrack>{};
    final Map<String, AudioTrack> byLowerPath = <String, AudioTrack>{};
    for (final AudioTrack track in library.allTracks) {
      byId[track.id] = track;
      byLowerPath[normalizePathSeparators(track.filePath).toLowerCase()] =
          track;
    }

    PlaybackQueueState latest = _queue.state;
    for (final QueueEntry entry in latest.entries) {
      final String key = normalizePathSeparators(
        entry.track.filePath,
      ).toLowerCase();
      if ((byId.containsKey(entry.track.id) || byLowerPath.containsKey(key)) &&
          !entry.track.isAvailable) {
        latest = _queue.markTrackAvailable(entry.track.filePath);
      }
    }
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: latest));

    final AudioTrack? current = latest.currentTrack;
    if (current != null) {
      final String key = normalizePathSeparators(
        current.filePath,
      ).toLowerCase();
      final AudioTrack? refreshed = byId[current.id] ?? byLowerPath[key];
      if (refreshed != null) {
        await _ensureLyricsLoaded(refreshed);
      }
    }
  }

  Future<void> _openFullQueueInEngine({required bool autoPlay}) async {
    final PlaybackQueueState currentQueue = _queue.state;
    final AudioTrack? currentTrack = currentQueue.currentTrack;
    if (currentQueue.isEmpty || currentTrack == null) {
      _nativePlaylistLoaded = false;
      await _audio.stop();
      return;
    }

    if (!await _doesTrackExist(currentTrack)) {
      await _handleMissingTrackDuringPlayback(currentTrack);
      return;
    }

    await _ensureLyricsLoaded(currentTrack);
    _nativePlaylistLoaded = true;
    await _audio.openPlaylist(
      currentQueue.tracks,
      initialIndex: currentQueue.currentIndex ?? 0,
      autoPlay: autoPlay,
    );
  }

  Future<void> _handleMissingTrackDuringPlayback(AudioTrack missing) async {
    final PlaybackQueueState marked = _queue.markTrackUnavailable(
      missing.filePath,
    );
    _syncAndroidTransportCallbacks();
    _emit(
      _state.copyWith(
        queue: marked,
        unavailableTrackPath: missing.filePath,
      ),
    );

    // Advance automatically to the next valid track if one exists (SPEC Rule 10).
    final QueueNavigationResult nextValid = _queue.next(isAutoAdvance: true);
    _syncAndroidTransportCallbacks();
    _emit(_state.copyWith(queue: nextValid.state));

    if (nextValid.action == QueueAction.playTrack &&
        nextValid.track != null &&
        nextValid.track!.filePath != missing.filePath) {
      await _openFullQueueInEngine(autoPlay: true);
    } else {
      _nativePlaylistLoaded = false;
      await _audio.stop();
    }
    await persistSessionNow(positionOverrideMs: 0);
  }

  Future<void> _ensureLyricsLoaded(AudioTrack track) async {
    _loadedLyricsForTrackId = track.id;
    _loadedLyricsPath = track.lyricsPath;

    if (track.lyricsPath == null || track.lyricsPath!.trim().isEmpty) {
      _emit(_state.copyWith(clearLyrics: true, isLoadingLyrics: false));
      return;
    }

    _emit(_state.copyWith(isLoadingLyrics: true));
    final LrcDocument? doc = await _scanner.loadTrackLyrics(track);
    if (_disposed || _loadedLyricsForTrackId != track.id) {
      return;
    }
    _emit(
      _state.copyWith(
        activeLyrics: doc,
        clearLyrics: doc == null || doc.isEmpty,
        isLoadingLyrics: false,
      ),
    );
  }

  /// Immediately persists the current queue and seek position to disk.
  Future<void> persistSessionNow({int? positionOverrideMs}) async {
    if (_disposed) {
      return;
    }
    final int pos = positionOverrideMs ?? _state.playback.positionMs;
    final PlaybackSessionSnapshot snapshot = PlaybackSessionSnapshot(
      queueState: _queue.state,
      positionMs: pos < 0 ? 0 : pos,
      savedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _storage.saveSession(snapshot);
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    await persistSessionNow();
    _disposed = true;
    await _playbackSub?.cancel();
    await _naturalIndexSub?.cancel();
    await _stateController.close();
  }
}
