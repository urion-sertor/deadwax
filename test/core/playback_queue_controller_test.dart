import 'dart:math';

import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

AudioTrack _track(int index, {bool isAvailable = true}) {
  return AudioTrack(
    id: 'track-$index',
    filePath: '/music/Album/0$index Track $index.flac',
    title: 'Track $index',
    artist: 'Artist',
    album: 'Album',
    trackNumber: index,
    isAvailable: isAvailable,
  );
}

void main() {
  group('PlaybackQueueController — Previous < 3s vs >= 3s (SPEC Rule 9)', () {
    test('restarts current track when position >= 3000 ms', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(<AudioTrack>[_track(1), _track(2), _track(3)], startIndex: 1);

      final QueueNavigationResult atThreshold = controller.previous(
        currentPositionMs: 3000,
      );
      expect(atThreshold.action, equals(QueueAction.restartCurrent));
      expect(atThreshold.track?.id, equals('track-2'));
      expect(controller.state.currentIndex, equals(1));

      final QueueNavigationResult wellPast = controller.previous(
        currentPositionMs: 45000,
      );
      expect(wellPast.action, equals(QueueAction.restartCurrent));
      expect(controller.state.currentIndex, equals(1));
    });

    test('jumps to previous track when position < 3000 ms', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(<AudioTrack>[_track(1), _track(2), _track(3)], startIndex: 1);

      final QueueNavigationResult result = controller.previous(
        currentPositionMs: 2999,
      );
      expect(result.action, equals(QueueAction.playTrack));
      expect(result.track?.id, equals('track-1'));
      expect(controller.state.currentIndex, equals(0));
    });

    test('wraps to last track on RepeatMode.all or restarts track 0 on RepeatMode.off', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(<AudioTrack>[_track(1), _track(2), _track(3)]);

      final QueueNavigationResult atStartOff = controller.previous(
        currentPositionMs: 500,
      );
      expect(atStartOff.action, equals(QueueAction.restartCurrent));
      expect(controller.state.currentIndex, equals(0));

      controller.setRepeatMode(RepeatMode.all);
      final QueueNavigationResult atStartWrap = controller.previous(
        currentPositionMs: 500,
      );
      expect(atStartWrap.action, equals(QueueAction.playTrack));
      expect(atStartWrap.track?.id, equals('track-3'));
      expect(controller.state.currentIndex, equals(2));
    });
  });

  group('PlaybackQueueController — Spotify-style Next in Queue & Next from Album', () {
    test('addToQueue queues tracks FIFO ahead of remaining album context, clearUserQueue preserves album, and reorder/remove track active entry', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(
        <AudioTrack>[_track(1), _track(2), _track(3)],
        contextTitle: 'nostalgia, ULTRA',
      );

      // Spotify behavior: addToQueue inserts ahead of remaining album tracks in FIFO order.
      controller.addToQueue(_track(99));
      controller.addToQueue(_track(100));

      expect(controller.state.contextTitle, equals('nostalgia, ULTRA'));
      expect(
        controller.state.userQueueEntries.map((QueueEntry e) => e.track.id).toList(),
        equals(<String>['track-99', 'track-100']),
      );
      expect(
        controller.state.nextFromContextEntries
            .map((QueueEntry e) => e.track.id)
            .toList(),
        equals(<String>['track-2', 'track-3']),
      );
      expect(
        controller.state.tracks.map((AudioTrack t) => t.id).toList(),
        equals(<String>['track-1', 'track-99', 'track-100', 'track-2', 'track-3']),
      );

      // clearUserQueue removes ONLY manually queued tracks, preserving the album context.
      controller.clearUserQueue();
      expect(controller.state.userQueueEntries, isEmpty);
      expect(
        controller.state.nextFromContextEntries
            .map((QueueEntry e) => e.track.id)
            .toList(),
        equals(<String>['track-2', 'track-3']),
      );

      // Re-add one track via playNext + addToQueue and verify reorder & remove.
      controller.playNext(_track(99));
      controller.addToQueue(_track(100));

      // Move active track-1 from index 0 to index 2 -> currentIndex follows it.
      controller.reorder(0, 2);
      expect(controller.state.currentIndex, equals(2));
      expect(controller.state.currentTrack?.id, equals('track-1'));

      // Remove an earlier entry -> currentIndex decrements cleanly.
      final QueueNavigationResult removedBefore = controller.removeAt(0);
      expect(removedBefore.action, equals(QueueAction.noop));
      expect(controller.state.currentIndex, equals(1));
      expect(controller.state.currentTrack?.id, equals('track-1'));

      // Remove the active entry -> automatically advances to track-2.
      final QueueNavigationResult removedCurrent = controller.removeAt(1);
      expect(removedCurrent.action, equals(QueueAction.playTrack));
      expect(removedCurrent.track?.id, equals('track-2'));
    });

    test('preserves manual Next in Queue ahead of shuffled album when toggling shuffle', () {
      final PlaybackQueueController controller = PlaybackQueueController(
        random: Random(7),
      );
      controller.setQueue(
        <AudioTrack>[_track(1), _track(2), _track(3), _track(4)],
      );
      controller.addToQueue(_track(99));

      controller.setShuffle(true);
      expect(controller.state.currentTrack?.id, equals('track-1'));
      expect(
        controller.state.userQueueEntries.map((QueueEntry e) => e.track.id).toList(),
        equals(<String>['track-99']),
      );
      expect(controller.state.nextFromContextEntries.length, equals(3));

      controller.setShuffle(false);
      expect(controller.state.currentTrack?.id, equals('track-1'));
      expect(
        controller.state.userQueueEntries.map((QueueEntry e) => e.track.id).toList(),
        equals(<String>['track-99']),
      );
      expect(
        controller.state.nextFromContextEntries
            .map((QueueEntry e) => e.track.id)
            .toList(),
        equals(<String>['track-2', 'track-3', 'track-4']),
      );
    });
  });

  group('PlaybackQueueController — Shuffle & Repeat modes', () {
    test('preserves active track when enabling shuffle and restores original order when disabling', () {
      final PlaybackQueueController controller = PlaybackQueueController(
        random: Random(42),
      );
      controller.setQueue(
        <AudioTrack>[_track(1), _track(2), _track(3), _track(4), _track(5)],
        startIndex: 2,
      );

      controller.setShuffle(true);
      expect(controller.state.isShuffleEnabled, isTrue);
      expect(controller.state.currentIndex, equals(0));
      expect(controller.state.currentTrack?.id, equals('track-3'));
      expect(controller.state.length, equals(5));

      controller.setShuffle(false);
      expect(controller.state.isShuffleEnabled, isFalse);
      expect(
        controller.state.tracks.map((AudioTrack t) => t.id).toList(),
        equals(<String>['track-1', 'track-2', 'track-3', 'track-4', 'track-5']),
      );
      expect(controller.state.currentIndex, equals(2));
      expect(controller.state.currentTrack?.id, equals('track-3'));
    });

    test('handles repeat off, all, and one on auto-advance vs manual next', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(<AudioTrack>[_track(1), _track(2)], startIndex: 1);

      // Repeat off at end of queue -> stop on auto-advance, wrap to track 1 on manual Skip Next.
      expect(controller.state.hasNext, isTrue);
      expect(controller.next(isAutoAdvance: true).action, equals(QueueAction.stop));
      final QueueNavigationResult manualOffWrap = controller.next();
      expect(manualOffWrap.action, equals(QueueAction.playTrack));
      expect(manualOffWrap.track?.id, equals('track-1'));

      // Jump back to last track and test Repeat One.
      controller.jumpTo(1);
      controller.setRepeatMode(RepeatMode.one);
      final QueueNavigationResult repeatOneAuto = controller.next(
        isAutoAdvance: true,
      );
      expect(repeatOneAuto.action, equals(QueueAction.restartCurrent));
      expect(repeatOneAuto.track?.id, equals('track-2'));

      // Manual Skip Next on the last track in Repeat One wraps cleanly to track 1!
      final QueueNavigationResult repeatOneManualWrap = controller.next();
      expect(repeatOneManualWrap.action, equals(QueueAction.playTrack));
      expect(repeatOneManualWrap.track?.id, equals('track-1'));

      // Repeat all -> wraps to track 1 on auto-advance too.
      controller.jumpTo(1);
      controller.setRepeatMode(RepeatMode.all);
      final QueueNavigationResult repeatAllNext = controller.next(
        isAutoAdvance: true,
      );
      expect(repeatAllNext.action, equals(QueueAction.playTrack));
      expect(repeatAllNext.track?.id, equals('track-1'));
    });
  });

  group('PlaybackQueueController — Missing/moved files & persistence (SPEC Rule 10)', () {
    test('marks missing track unavailable without crashing and skips to next valid track', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      final AudioTrack t1 = _track(1);
      final AudioTrack t2 = _track(2);
      final AudioTrack t3 = _track(3);
      controller.setQueue(<AudioTrack>[t1, t2, t3]);

      controller.markTrackUnavailable(t2.filePath);
      expect(controller.state.entries[1].track.isAvailable, isFalse);

      // Next skips unavailable track-2 directly to track-3!
      final QueueNavigationResult skipped = controller.next();
      expect(skipped.action, equals(QueueAction.playTrack));
      expect(skipped.track?.id, equals('track-3'));
      expect(controller.state.currentIndex, equals(2));

      // Previous (<3s) skips unavailable track-2 back to track-1!
      final QueueNavigationResult skippedBack = controller.previous(
        currentPositionMs: 1000,
      );
      expect(skippedBack.action, equals(QueueAction.playTrack));
      expect(skippedBack.track?.id, equals('track-1'));

      // Restoring availability after rescan makes track-2 playable again.
      controller.markTrackAvailable(t2.filePath);
      expect(controller.state.entries[1].track.isAvailable, isTrue);
    });

    test('serializes and restores queue state cleanly via JSON without queueId collisions', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(<AudioTrack>[_track(1), _track(2)], startIndex: 1);
      controller.setRepeatMode(RepeatMode.all);

      final Map<String, Object?> json = controller.state.toJson();
      final PlaybackQueueState restored = PlaybackQueueState.fromJson(json);

      expect(restored, equals(controller.state));
      expect(restored.length, equals(2));
      expect(restored.currentIndex, equals(1));
      expect(restored.currentTrack?.id, equals('track-2'));
      expect(restored.repeatMode, equals(RepeatMode.all));

      // Restoring into a fresh controller must allocate fresh non-colliding IDs!
      final PlaybackQueueController rehydrated = PlaybackQueueController(
        initialState: restored,
      );
      rehydrated.addToQueue(_track(3));
      final Set<String> uniqueQueueIds = rehydrated.state.entries
          .map((QueueEntry e) => e.queueId)
          .toSet();
      expect(uniqueQueueIds.length, equals(3));
    });

    test('clearUpNext removes upcoming entries without interrupting current track, and syncNaturalAdvanceToIndex updates index seamlessly', () {
      final PlaybackQueueController controller = PlaybackQueueController();
      controller.setQueue(
        <AudioTrack>[_track(1), _track(2), _track(3), _track(4)],
      );

      controller.syncNaturalAdvanceToIndex(1);
      expect(controller.state.currentIndex, equals(1));
      expect(controller.state.currentTrack?.id, equals('track-2'));
      expect(controller.state.upNextEntries.length, equals(2));

      controller.clearUpNext();
      expect(controller.state.currentIndex, equals(1));
      expect(controller.state.currentTrack?.id, equals('track-2'));
      expect(controller.state.upNextEntries, isEmpty);
      expect(controller.state.length, equals(2));
    });
  });
}
