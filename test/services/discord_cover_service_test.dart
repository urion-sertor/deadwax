import 'dart:io';
import 'dart:typed_data';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

final class _FakePipeTransport implements DiscordIpcTransport {
  bool _connected = false;
  final List<DiscordIpcFrame> sentFrames = <DiscordIpcFrame>[];
  final List<int> _incoming = <int>[];

  @override
  bool get isConnected => _connected;

  @override
  String? get connectedPipeName =>
      _connected ? r'\\.\pipe\discord-ipc-0' : null;

  @override
  Future<bool> connect() async {
    _connected = true;
    return true;
  }

  @override
  Future<void> write(Uint8List bytes) async {
    final DiscordIpcFrame frame = DiscordIpcCodec.decodeSingle(bytes);
    sentFrames.add(frame);
    if (frame.opcode == DiscordIpcOpcode.handshake) {
      _incoming.addAll(
        DiscordIpcCodec.encode(
          const DiscordIpcFrame(
            opcode: DiscordIpcOpcode.frame,
            payload: <String, Object?>{
              'cmd': 'DISPATCH',
              'evt': 'READY',
              'data': <String, Object?>{'v': 1},
            },
          ),
        ),
      );
    }
  }

  @override
  Future<Uint8List> readAvailable() async {
    if (_incoming.isEmpty) {
      return Uint8List(0);
    }
    final Uint8List out = Uint8List.fromList(_incoming);
    _incoming.clear();
    return out;
  }

  @override
  Future<void> close() async {
    _connected = false;
    _incoming.clear();
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('deadwax_discord_cov_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DiscordCoverService (Level 1 manual + Level 2 opt-in CAA + Level 3 fallback)', () {
    test('merges optional seed discord_covers.json, persists UI manual overrides, and rejects local paths', () async {
      final File seedFile = File(p.join(tempDir.path, 'seed_covers.json'));
      await seedFile.writeAsString(
        '{"Unreleased, MISC.": "https://cdn.example.com/unreleased_seed.jpg"}',
      );

      final Directory storageDir = Directory(p.join(tempDir.path, 'appdata'));
      final DiscordCoverService service = DiscordCoverService(
        storageDirectory: storageDir,
        seedCoverFilePaths: <String>[seedFile.path],
      );
      addTearDown(service.dispose);
      await service.initialize();

      // Seed file resolves Level 1 manual cover.
      final DiscordCoverResolution fromSeed = service.resolveSync(
        albumId: 'frank-ocean::unreleased-misc',
        albumTitle: 'Unreleased, MISC.',
        artist: 'Frank Ocean',
      );
      expect(fromSeed.source, equals(DiscordCoverSource.manual));
      expect(
        fromSeed.largeImageKey,
        equals('https://cdn.example.com/unreleased_seed.jpg'),
      );

      // Invalid local path is rejected cleanly.
      expect(
        await service.setManualCover(
          'frank-ocean::endless',
          r'C:\Music\Endless\cover.jpg',
        ),
        isFalse,
      );

      // Valid HTTPS URL overrides & persists to appdata/discord_covers.json.
      expect(
        await service.setManualCover(
          'frank-ocean::endless',
          'https://cdn.example.com/endless_custom.jpg',
        ),
        isTrue,
      );
      expect(await service.manualCoversFile.exists(), isTrue);

      // Cold reload restores persisted manual map.
      final DiscordCoverService reloaded = DiscordCoverService(
        storageDirectory: storageDir,
        seedCoverFilePaths: <String>[seedFile.path],
      );
      addTearDown(reloaded.dispose);
      await reloaded.initialize();
      final DiscordCoverResolution fromReload = reloaded.resolveSync(
        albumId: 'frank-ocean::endless',
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
      );
      expect(fromReload.source, equals(DiscordCoverSource.manual));
      expect(
        fromReload.largeImageKey,
        equals('https://cdn.example.com/endless_custom.jpg'),
      );
    });

    test('performs Cover Art Archive lookup only when opted in, caches hits & misses, and clears cache', () async {
      int fetchCalls = 0;
      final Directory storageDir = Directory(p.join(tempDir.path, 'appdata'));
      final DiscordCoverService service = DiscordCoverService(
        storageDirectory: storageDir,
        seedCoverFilePaths: const <String>[],
        archiveFetcher: ({required String albumTitle, required String artist}) async {
          fetchCalls++;
          if (albumTitle == 'Endless') {
            return 'https://coverartarchive.org/release-group/endless-id/front-500';
          }
          return null;
        },
      );
      addTearDown(service.dispose);
      await service.initialize();

      // Opt-in disabled -> 0 network requests, falls back to deadwax_vinyl.
      final DiscordCoverResolution disabled = await service.resolveAndLookup(
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
      );
      expect(disabled.source, equals(DiscordCoverSource.fallback));
      expect(disabled.largeImageKey, equals('deadwax_vinyl'));
      expect(fetchCalls, equals(0));

      // Enable opt-in -> fetches once and caches hit.
      await service.setArchiveLookupEnabled(true);
      final DiscordCoverResolution hit = await service.resolveAndLookup(
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
      );
      expect(hit.source, equals(DiscordCoverSource.coverArtArchive));
      expect(
        hit.largeImageKey,
        equals('https://coverartarchive.org/release-group/endless-id/front-500'),
      );
      expect(service.cachedArchiveCoverCount, equals(1));
      expect(fetchCalls, equals(1));

      // Second lookup hits local cache without repeating HTTP request.
      await service.resolveAndLookup(
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
      );
      expect(fetchCalls, equals(1));

      // Negative miss for bootleg is cached so subsequent tracks don't spam network.
      final DiscordCoverResolution miss1 = await service.resolveAndLookup(
        albumTitle: 'Unreleased, MISC.',
        artist: 'Frank Ocean',
      );
      expect(miss1.source, equals(DiscordCoverSource.fallback));
      expect(fetchCalls, equals(2));

      await service.resolveAndLookup(
        albumTitle: 'Unreleased, MISC.',
        artist: 'Frank Ocean',
      );
      expect(fetchCalls, equals(2));

      // Clearing cache resets count and permits fresh lookup.
      await service.clearArchiveCache();
      expect(service.cachedArchiveCoverCount, equals(0));
      await service.resolveAndLookup(
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
      );
      expect(fetchCalls, equals(3));
    });

    test('integrates with DiscordRpcService to push chapter metadata, async CAA cover, and live manual cover updates', () async {
      final _FakePipeTransport transport = _FakePipeTransport();
      final Directory storageDir = Directory(p.join(tempDir.path, 'appdata'));
      final DiscordCoverService coverService = DiscordCoverService(
        storageDirectory: storageDir,
        seedCoverFilePaths: const <String>[],
        initialArchiveLookupEnabled: true,
        archiveFetcher: ({required String albumTitle, required String artist}) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return 'https://coverartarchive.org/release-group/endless-id/front-500';
        },
      );
      addTearDown(coverService.dispose);
      await coverService.initialize();

      final DiscordRpcService rpc = DiscordRpcService(
        transport: transport,
        coverService: coverService,
        initialClientId: '1234567890',
        isPlatformSupported: true,
        pollInterval: const Duration(milliseconds: 10),
        handshakeTimeout: const Duration(milliseconds: 300),
      );
      addTearDown(rpc.dispose);
      await rpc.start();

      // Virtual .cue chapter track (Rushes, 3m25s, inside 45m audio file).
      const AudioTrack chapter = AudioTrack(
        id: r'F:\Music\Endless\endless.mp3#ch-17-1629000',
        filePath: r'F:\Music\Endless\endless.mp3',
        title: 'Rushes (feat. Alex G & Jazmine Sullivan)',
        artist: 'Frank Ocean',
        album: 'Endless',
        trackNumber: 17,
        totalTracks: 21,
        durationMs: 205000,
        chapterStartMs: 1629000,
        chapterEndMs: 1834000,
        cueSheetPath: r'F:\Music\Endless\Endless.cue',
      );

      await rpc.syncPlayback(
        const PlaybackSnapshot(
          status: PlaybackStatus.playing,
          track: chapter,
          positionMs: 15000,
          durationMs: 205000,
          volume: 1.0,
        ),
      );

      // Wait for async Cover Art Archive lookup to finish and re-push presence.
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final List<DiscordIpcFrame> activityFrames = transport.sentFrames
          .where((DiscordIpcFrame f) => f.command == 'SET_ACTIVITY')
          .toList();
      expect(activityFrames.length, greaterThanOrEqualTo(2));

      final Map<String, Object?> firstAssets =
          ((activityFrames.first.payload['args']!
                  as Map<String, Object?>)['activity']!
              as Map<String, Object?>)['assets']! as Map<String, Object?>;
      expect(firstAssets['large_image'], equals('deadwax_vinyl'));

      final Map<String, Object?> latestActivity =
          (activityFrames.last.payload['args']!
                  as Map<String, Object?>)['activity']!
              as Map<String, Object?>;
      expect(
        latestActivity['details'],
        equals('Rushes'),
      );
      expect(
        latestActivity['state'],
        equals('Frank Ocean, Alex G, Jazmine Sullivan'),
      );
      final Map<String, Object?> latestAssets =
          latestActivity['assets']! as Map<String, Object?>;
      expect(
        latestAssets['large_image'],
        equals('https://coverartarchive.org/release-group/endless-id/front-500'),
      );
      expect(latestAssets['large_text'], equals('Endless'));

      // Chapter-relative timestamps (205s span, NOT 45 minutes!).
      final Map<String, Object?> timestamps =
          latestActivity['timestamps']! as Map<String, Object?>;
      expect(
        (timestamps['end']! as int) - (timestamps['start']! as int),
        equals(205),
      );

      // Saving a manual cover immediately overrides & pushes fresh SET_ACTIVITY.
      await coverService.setManualCover(
        'Endless',
        'https://cdn.example.com/endless_hq.png',
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final Map<String, Object?> manualAssets =
          ((transport.sentFrames.last.payload['args']!
                  as Map<String, Object?>)['activity']!
              as Map<String, Object?>)['assets']! as Map<String, Object?>;
      expect(
        manualAssets['large_image'],
        equals('https://cdn.example.com/endless_hq.png'),
      );
    });
  });
}
