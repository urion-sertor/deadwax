import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlaybackSessionSnapshot persistence model', () {
    test('empty session reports no active track', () {
      final PlaybackSessionSnapshot empty = PlaybackSessionSnapshot.empty();
      expect(empty.hasActiveTrack, isFalse);
      expect(empty.activeTrack, isNull);
      expect(empty.positionMs, equals(0));
    });

    test('serializes and restores queue state, active track, repeat/shuffle, and position', () {
      final PlaybackQueueController queue = PlaybackQueueController();
      queue.setQueue(
        <AudioTrack>[
          AudioTrack.fromFilePath(
            '/music/nostalgia, ULTRA/01 Street Fighter.mp3',
            title: 'Street Fighter',
            artist: 'Frank Ocean',
            album: 'nostalgia, ULTRA',
            durationMs: 25000,
          ),
          AudioTrack.fromFilePath(
            '/music/nostalgia, ULTRA/03 Novacane.mp3',
            title: 'Novacane',
            artist: 'Frank Ocean',
            album: 'nostalgia, ULTRA',
            durationMs: 302000,
          ),
        ],
        startIndex: 1,
      );
      queue.setRepeatMode(RepeatMode.all);

      final PlaybackSessionSnapshot session = PlaybackSessionSnapshot(
        queueState: queue.state,
        positionMs: 84250,
        savedAtMs: 1700000000000,
      );

      expect(session.hasActiveTrack, isTrue);
      expect(session.activeTrack?.title, equals('Novacane'));

      final Map<String, Object?> encoded = session.toJson();
      final PlaybackSessionSnapshot restored = PlaybackSessionSnapshot.fromJson(
        encoded,
      );

      expect(restored, equals(session));
      expect(restored.positionMs, equals(84250));
      expect(restored.activeTrack?.title, equals('Novacane'));
      expect(restored.queueState.repeatMode, equals(RepeatMode.all));
    });

    test('handles unknown schema version or negative position safely', () {
      final PlaybackSessionSnapshot unsupported =
          PlaybackSessionSnapshot.fromJson(<String, Object?>{
            'schemaVersion': 999,
            'positionMs': 5000,
          });
      expect(unsupported.hasActiveTrack, isFalse);

      final PlaybackSessionSnapshot clamped = PlaybackSessionSnapshot.fromJson(
        <String, Object?>{
          'schemaVersion': PlaybackSessionSnapshot.currentSchemaVersion,
          'positionMs': -450,
        },
      );
      expect(clamped.positionMs, equals(0));
    });
  });
}
