import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const AudioTrack sampleTrack = AudioTrack(
    id: 'track-1',
    filePath: r'C:\Music\nostalgia, ULTRA\tagmp3_03-novacane.mp3',
    title: 'Novacane',
    artist: 'Frank Ocean',
    album: 'nostalgia, ULTRA',
    durationMs: 302000,
    formatLabel: 'MP3',
  );

  group('DiscordActivityBuilder', () {
    test('builds type 2 Listening payload with start/end timestamps while playing', () {
      final DateTime nowUtc = DateTime.utc(2026, 12, 22, 20, 30);
      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: sampleTrack,
        isPlaying: true,
        positionMs: 60000,
        durationMs: 302000,
        nowUtc: nowUtc,
      );

      final Map<String, Object?> json = payload.toActivityJson();
      final int expectedStart =
          (nowUtc.millisecondsSinceEpoch - 60000) ~/ 1000;
      final int expectedEnd = expectedStart + 302;

      expect(json['type'], equals(2));
      expect(json['status_display_type'], equals(1));
      expect(json['details'], equals('Novacane'));
      expect(json['state'], equals('Frank Ocean'));
      expect(
        json['timestamps'],
        equals(<String, Object?>{
          'start': expectedStart,
          'end': expectedEnd,
        }),
      );
      expect(
        json['assets'],
        equals(<String, Object?>{
          'large_image': 'deadwax_vinyl',
          'large_text': 'nostalgia, ULTRA',
        }),
      );
    });

    test('never duplicates album in large_text when artist is missing on type 2', () {
      final AudioTrack untaggedArtist = AudioTrack.fromFilePath(
        r'C:\Music\nostalgia, ULTRA\tagmp3_04-we-all-try.mp3',
      );
      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: untaggedArtist,
        isPlaying: true,
        positionMs: 10000,
        durationMs: 172000,
        nowUtc: DateTime.utc(2026, 12, 22, 20, 30),
      );

      final Map<String, Object?> json = payload.toActivityJson();
      expect(json['details'], equals('We All Try'));
      expect(json['state'], equals('nostalgia, ULTRA'));
      final Map<String, Object?> assets =
          json['assets']! as Map<String, Object?>;
      expect(assets.containsKey('large_text'), isFalse);
    });

    test('omits timestamps when paused so Discord stops advancing elapsed time', () {
      final DateTime nowUtc = DateTime.utc(2026, 12, 22, 20, 30);
      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: sampleTrack,
        isPlaying: false,
        positionMs: 45000,
        durationMs: 302000,
        nowUtc: nowUtc,
      );

      final Map<String, Object?> json = payload.toActivityJson();
      expect(json.containsKey('timestamps'), isFalse);
      final Map<String, Object?> assets =
          json['assets']! as Map<String, Object?>;
      expect(assets.containsKey('small_text'), isFalse);
    });

    test('supports fallback to type 0 Playing and custom HTTPS/asset artwork key', () {
      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: sampleTrack,
        isPlaying: true,
        positionMs: 0,
        durationMs: 0,
        nowUtc: DateTime.utc(2026, 12, 22, 20, 30),
        activityType: DiscordActivityType.playing,
        largeImageKey: 'https://coverartarchive.org/release/example/front.jpg',
      );

      final Map<String, Object?> command = payload.toSetActivityCommandJson(
        pid: 4242,
        nonce: 'nonce-1',
      );

      expect(command['cmd'], equals('SET_ACTIVITY'));
      expect(command['nonce'], equals('nonce-1'));

      final Map<String, Object?> args =
          command['args']! as Map<String, Object?>;
      expect(args['pid'], equals(4242));

      final Map<String, Object?> activity =
          args['activity']! as Map<String, Object?>;
      expect(activity['type'], equals(0));
      expect(activity['status_display_type'], equals(0));
      expect(activity['state'], equals('Frank Ocean — nostalgia, ULTRA'));

      final Map<String, Object?> assets =
          activity['assets']! as Map<String, Object?>;
      expect(
        assets['large_image'],
        equals('https://coverartarchive.org/release/example/front.jpg'),
      );

      final Map<String, Object?> timestamps =
          activity['timestamps']! as Map<String, Object?>;
      expect(timestamps.containsKey('start'), isTrue);
      expect(timestamps.containsKey('end'), isFalse);
    });

    test('safely bounds very short and >128 char fields for Discord IPC limits', () {
      final String longTitle = 'A' * 150;
      final AudioTrack edgeTrack = AudioTrack(
        id: 'edge',
        filePath: 'edge.mp3',
        title: longTitle,
        artist: 'X',
        album: '',
      );

      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: edgeTrack,
        isPlaying: true,
        positionMs: 0,
        durationMs: 10000,
        nowUtc: DateTime.utc(2026, 12, 22, 20, 30),
      );

      expect(payload.details.length, equals(128));
      expect(payload.details.endsWith('...'), isTrue);
      expect(payload.state.length, equals(2));
    });

    test('builds clear activity command with null activity', () {
      final Map<String, Object?> clear =
          DiscordActivityPayload.buildClearActivityCommandJson(
        pid: 1337,
        nonce: 'clear-1',
      );

      expect(clear['cmd'], equals('SET_ACTIVITY'));
      expect(clear['nonce'], equals('clear-1'));
      final Map<String, Object?> args = clear['args']! as Map<String, Object?>;
      expect(args['pid'], equals(1337));
      expect(args['activity'], isNull);
    });

    test('moves featuring credits from details into comma-separated state artists (Spotify style)', () {
      const AudioTrack featTrack = AudioTrack(
        id: 'endless-2',
        filePath: r'C:\Music\Endless\endless.mp3',
        title:
            'At Your Best (You Are Love) (feat. James Blake, Jonny Greenwood & London Contemporary Orchestra)',
        artist: 'Frank Ocean',
        album: 'Endless',
        durationMs: 320000,
      );

      final DiscordActivityPayload payload = DiscordActivityBuilder.fromPlayback(
        track: featTrack,
        isPlaying: true,
        positionMs: 10000,
        durationMs: 320000,
        nowUtc: DateTime.utc(2026, 12, 24, 23),
      );

      expect(payload.details, equals('At Your Best (You Are Love)'));
      expect(
        payload.state,
        equals(
          'Frank Ocean, James Blake, Jonny Greenwood, London Contemporary Orchestra',
        ),
      );
      expect(payload.largeImageText, equals('Endless'));
    });
  });
}
