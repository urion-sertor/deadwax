import 'dart:async';
import 'dart:io';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

final class _FakeGaplessAudioEngine implements AudioEngineController {
  final StreamController<PlaybackSnapshot> _snapshotCtrl =
      StreamController<PlaybackSnapshot>.broadcast();
  final StreamController<int> _naturalIdxCtrl =
      StreamController<int>.broadcast();

  PlaybackSnapshot _snapshot = const PlaybackSnapshot.idle();
  final List<AudioTrack> playlist = <AudioTrack>[];
  int activeIndex = -1;
  int openPlaylistCalls = 0;
  RepeatMode repeatMode = RepeatMode.off;

  @override
  Stream<PlaybackSnapshot> get snapshotStream => _snapshotCtrl.stream;

  @override
  PlaybackSnapshot get currentSnapshot => _snapshot;

  @override
  Stream<int> get naturalTrackIndexStream => _naturalIdxCtrl.stream;

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    _snapshotCtrl.add(next);
  }

  void simulateGaplessAdvance(int nextIndex) {
    activeIndex = nextIndex;
    final AudioTrack nextTrack = playlist[nextIndex];
    _emit(
      _snapshot.copyWith(
        status: PlaybackStatus.playing,
        track: nextTrack,
        positionMs: 0,
        durationMs: nextTrack.durationMs ?? 180000,
      ),
    );
    _naturalIdxCtrl.add(nextIndex);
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
    openPlaylistCalls += 1;
    playlist
      ..clear()
      ..addAll(tracks);
    activeIndex = initialIndex;
    final AudioTrack current = tracks[initialIndex];
    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused,
        track: current,
        positionMs: initialPosition?.inMilliseconds ?? 0,
        durationMs: current.durationMs ?? 180000,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> insertPlaylistTrack(int index, AudioTrack track) async {
    final int clamped = index.clamp(0, playlist.length);
    playlist.insert(clamped, track);
    if (clamped <= activeIndex) {
      activeIndex += 1;
    }
  }

  @override
  Future<void> removePlaylistTrack(int index) async {
    playlist.removeAt(index);
    if (index < activeIndex) {
      activeIndex -= 1;
    }
  }

  @override
  Future<void> movePlaylistTrack(int oldIndex, int newIndex) async {
    final AudioTrack moved = playlist.removeAt(oldIndex);
    playlist.insert(newIndex, moved);
    if (activeIndex == oldIndex) {
      activeIndex = newIndex;
    } else if (oldIndex < activeIndex && newIndex >= activeIndex) {
      activeIndex -= 1;
    } else if (oldIndex > activeIndex && newIndex <= activeIndex) {
      activeIndex += 1;
    }
  }

  @override
  Future<void> jumpToPlaylistIndex(int index, {bool autoPlay = true}) async {
    activeIndex = index;
    final AudioTrack target = playlist[index];
    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused,
        track: target,
        positionMs: 0,
        durationMs: target.durationMs ?? 180000,
      ),
    );
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    repeatMode = mode;
  }

  @override
  void bindQueueTransportCallbacks({
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    bool hasNext = false,
    bool hasPrevious = false,
  }) {}

  @override
  Future<void> play() async {
    _emit(_snapshot.copyWith(status: PlaybackStatus.playing));
  }

  @override
  Future<void> pause() async {
    _emit(_snapshot.copyWith(status: PlaybackStatus.paused));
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
    playlist.clear();
    activeIndex = -1;
    _emit(const PlaybackSnapshot.idle());
  }

  @override
  Future<void> setVolume(double normalizedVolume) async {
    _emit(_snapshot.copyWith(volume: normalizedVolume));
  }

  @override
  Future<void> dispose() async {
    await _naturalIdxCtrl.close();
    await _snapshotCtrl.close();
  }
}

final class _NoopDiscordController implements DiscordRpcController {
  @override
  DiscordRpcSnapshot get currentSnapshot => const DiscordRpcSnapshot(
    status: DiscordRpcStatus.disabled,
    enabled: false,
    clientIdConfigured: false,
    activeActivityType: DiscordActivityType.listening,
    reconnectAttempt: 0,
    hasFallbackToPlaying: false,
  );

  @override
  Stream<DiscordRpcSnapshot> get snapshotStream =>
      const Stream<DiscordRpcSnapshot>.empty();

  @override
  Future<void> clearActivity() async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<void> sendManualHeartbeat(PlaybackSnapshot playback) async {}
  @override
  Future<void> setClientId(String? clientId) async {}
  @override
  Future<void> setEnabled(bool enabled) async {}
  @override
  Future<void> setPreferredActivityType(DiscordActivityType type) async {}
  @override
  Future<void> syncPlayback(
    PlaybackSnapshot playback, {
    bool force = false,
  }) async {}
}

void main() {
  late Directory tempDir;
  late _FakeGaplessAudioEngine engine;
  late SettingsStorageService storage;
  late LibraryScannerService scanner;
  late PlaybackCoordinator coordinator;
  late Set<String> existingPaths;

  AudioTrack makeTrack(int n, {String? lyricsPath}) {
    final String path = p.join(tempDir.path, '0$n-track.mp3');
    existingPaths.add(path);
    return AudioTrack.fromFilePath(
      path,
      title: 'Track $n',
      artist: 'Frank Ocean',
      album: 'nostalgia, ULTRA',
      durationMs: 180000,
      lyricsPath: lyricsPath,
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('deadwax_coord_test_');
    existingPaths = <String>{};
    engine = _FakeGaplessAudioEngine();
    storage = SettingsStorageService(storageDirectory: tempDir);
    scanner = LibraryScannerService(
      indexStore: LibraryIndexStore(storageDirectory: tempDir),
    );
    coordinator = PlaybackCoordinator(
      audioController: engine,
      discordController: _NoopDiscordController(),
      scannerService: scanner,
      storageService: storage,
      trackExistsChecker: (AudioTrack t) async =>
          existingPaths.contains(t.filePath),
    );
  });

  tearDown(() async {
    await coordinator.dispose();
    await scanner.dispose();
    await engine.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PlaybackCoordinator — Gapless playlist sync, editing, lyrics & persistence', () {
    test('mutates Up Next live (playNext, addToQueue, reorder, remove, shuffle) without reloading active track', () async {
      final File lrcFile = File(p.join(tempDir.path, '01-track.lrc'));
      await lrcFile.writeAsString('[00:05.00]First synced line\n');

      final AudioTrack t1 = makeTrack(1, lyricsPath: lrcFile.path);
      final AudioTrack t2 = makeTrack(2);
      final AudioTrack t3 = makeTrack(3);
      final AudioTrack t4 = makeTrack(4);

      await coordinator.playTracks(
        <AudioTrack>[t1, t2],
        contextTitle: 'nostalgia, ULTRA',
      );
      expect(engine.openPlaylistCalls, equals(1));
      expect(
        coordinator.state.activeLyrics?.lines.single.text,
        equals('First synced line'),
      );

      // Spotify behavior: addToQueue inserts live FIFO ahead of remaining album
      // tracks WITHOUT reloading the currently playing track.
      await coordinator.addToQueue(t3);
      await coordinator.addToQueue(t4);
      expect(engine.openPlaylistCalls, equals(1));
      expect(
        engine.playlist.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Track 1', 'Track 3', 'Track 4', 'Track 2']),
      );
      expect(
        coordinator.state.queue.userQueueEntries
            .map((QueueEntry e) => e.track.title)
            .toList(),
        equals(<String>['Track 3', 'Track 4']),
      );
      expect(
        coordinator.state.queue.nextFromContextEntries
            .map((QueueEntry e) => e.track.title)
            .toList(),
        equals(<String>['Track 2']),
      );

      // Live Reorder & Remove non-playing item keep openPlaylistCalls == 1!
      await coordinator.reorderQueue(2, 1);
      expect(
        engine.playlist.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Track 1', 'Track 4', 'Track 3', 'Track 2']),
      );
      await coordinator.removeQueueAt(2);
      expect(
        engine.playlist.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Track 1', 'Track 4', 'Track 2']),
      );
      expect(engine.openPlaylistCalls, equals(1));

      // clearUserQueue removes ONLY manual Next in Queue while keeping album Track 2!
      await coordinator.clearUserQueue();
      expect(
        engine.playlist.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Track 1', 'Track 2']),
      );
      expect(engine.openPlaylistCalls, equals(1));

      // Re-add Track 4 to Next in Queue and toggle Shuffle: active Track 1 and
      // manual Track 4 stay intact without reloading!
      await coordinator.addToQueue(t4);
      await coordinator.toggleShuffle();
      expect(engine.openPlaylistCalls, equals(1));
      expect(engine.playlist[engine.activeIndex].title, equals('Track 1'));
      expect(
        engine.playlist.map((AudioTrack t) => t.title).toList(),
        equals(
          coordinator.state.queue.tracks.map((AudioTrack t) => t.title).toList(),
        ),
      );

      // Simulate native gapless transition to index 1 (Track 4 consumed from user queue).
      engine.simulateGaplessAdvance(1);
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.state.queue.currentIndex, equals(1));
      expect(coordinator.state.queue.userQueueEntries, isEmpty);
    });

    test('applies <3s vs >=3s previous rule, skips deleted files inline, and restores persisted session paused', () async {
      final AudioTrack t1 = makeTrack(1);
      final AudioTrack t2 = makeTrack(2);
      final AudioTrack t3 = makeTrack(3);

      await coordinator.playTracks(<AudioTrack>[t1, t2, t3], startIndex: 1);

      // Seek to 12s -> previous restarts Track 2 at 00:00.
      await coordinator.seek(const Duration(seconds: 12));
      await coordinator.skipPrevious();
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 2'));
      expect(coordinator.state.playback.positionMs, equals(0));

      // Position < 3s -> previous jumps back to Track 1.
      await coordinator.skipPrevious();
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 1'));

      // Delete Track 2 from disk -> skipNext marks it unavailable with inline notice and jumps to Track 3!
      existingPaths.remove(t2.filePath);
      await coordinator.skipNext();
      expect(coordinator.state.hasUnavailableWarning, isTrue);
      expect(coordinator.state.unavailableTrackPath, equals(t2.filePath));
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 3'));

      // Seek to 47s and verify cold-start session restore loads paused at 47s.
      await coordinator.seek(const Duration(seconds: 47));
      final PlaybackSessionSnapshot saved = await storage.loadSession();
      expect(saved.positionMs, equals(47000));
      expect(saved.activeTrack?.title, equals('Track 3'));

      final _FakeGaplessAudioEngine coldEngine = _FakeGaplessAudioEngine();
      final PlaybackCoordinator coldCoordinator = PlaybackCoordinator(
        audioController: coldEngine,
        discordController: _NoopDiscordController(),
        scannerService: scanner,
        storageService: storage,
        trackExistsChecker: (AudioTrack t) async =>
            existingPaths.contains(t.filePath),
      );
      await coldCoordinator.restoreSession(saved);

      expect(coldCoordinator.state.playback.status, equals(PlaybackStatus.paused));
      expect(coldCoordinator.state.playback.positionMs, equals(47000));
      expect(coldCoordinator.state.queue.currentTrack?.title, equals('Track 3'));
      await coldCoordinator.dispose();
      await coldEngine.dispose();
    });

    test('rapid consecutive skipNext calls settle cleanly on final track and keep pause/play responsive', () async {
      final List<AudioTrack> tracks = <AudioTrack>[
        makeTrack(1),
        makeTrack(2),
        makeTrack(3),
        makeTrack(4),
        makeTrack(5),
      ];
      await coordinator.playTracks(tracks, contextTitle: 'nostalgia, ULTRA');
      expect(coordinator.state.playback.isPlaying, isTrue);

      // Fire 4 concurrent rapid skipNext calls without awaiting between taps.
      await Future.wait<void>(<Future<void>>[
        coordinator.skipNext(),
        coordinator.skipNext(),
        coordinator.skipNext(),
        coordinator.skipNext(),
      ]);

      expect(coordinator.state.queue.currentTrack?.title, equals('Track 5'));
      expect(engine.activeIndex, equals(4));
      expect(coordinator.state.playback.isPlaying, isTrue);

      // Pause and resume must remain immediately responsive after rapid skips.
      await coordinator.togglePlayPause();
      expect(coordinator.state.playback.status, equals(PlaybackStatus.paused));

      await coordinator.togglePlayPause();
      expect(coordinator.state.playback.status, equals(PlaybackStatus.playing));
    });

    test('scrubbing to the very end advances to next track (or restarts in Repeat One) and manual Skip Next wraps from last track', () async {
      final AudioTrack t1 = makeTrack(1);
      final AudioTrack t2 = makeTrack(2);
      await coordinator.playTracks(<AudioTrack>[t1, t2]);

      // Scrubbing to end of Track 1 (180000ms) advances cleanly to Track 2.
      await coordinator.seek(const Duration(milliseconds: 180000));
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 2'));

      // On last track (Track 2) with RepeatMode.off, manual skipNext wraps to Track 1!
      await coordinator.skipNext();
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 1'));

      // In RepeatMode.one, scrubbing to the end restarts the current track at 00:00,
      // while manual skipNext on the last track still wraps back to Track 1.
      await coordinator.jumpToQueueIndex(1);
      await coordinator.cycleRepeatMode(); // all
      await coordinator.cycleRepeatMode(); // one
      expect(coordinator.state.queue.repeatMode, equals(RepeatMode.one));

      await coordinator.seek(const Duration(milliseconds: 180000));
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 2'));
      expect(coordinator.state.playback.positionMs, equals(0));

      await coordinator.skipNext();
      expect(coordinator.state.queue.currentTrack?.title, equals('Track 1'));
    });
  });
}
