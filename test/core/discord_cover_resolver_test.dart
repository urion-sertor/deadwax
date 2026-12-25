import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DiscordCoverValidator', () {
    test('accepts public HTTPS URLs and alphanumeric Discord asset keys', () {
      expect(
        DiscordCoverValidator.normalizeValidValue(
          '  https://coverartarchive.org/release-group/abc/front-500  ',
        ),
        equals('https://coverartarchive.org/release-group/abc/front-500'),
      );
      expect(
        DiscordCoverValidator.normalizeValidValue('deadwax_vinyl'),
        equals('deadwax_vinyl'),
      );
      expect(
        DiscordCoverValidator.normalizeValidValue('unreleased-misc-2013'),
        equals('unreleased-misc-2013'),
      );
    });

    test('rejects local paths, http://, file://, blank, and malformed values', () {
      const List<String> invalid = <String>[
        '',
        '   ',
        'x',
        'http://example.com/cover.jpg',
        'file:///C:/music/cover.png',
        r'C:\Music\nostalcover.png',
        '/storage/emulated/0/Music/cover.jpg',
        'https://localhost/cover.jpg',
        'https://127.0.0.1/cover.jpg',
        'https://169.254.169.254/latest/meta-data',
        'https://192.168.1.10/cover.jpg',
        'https://10.0.0.5/cover.jpg',
        'https://172.16.0.1/cover.jpg',
        'https://[::1]/cover.jpg',
        'https://user:pass@cdn.example.com/cover.jpg',
        'https://host.local/cover.jpg',
        'invalid spaces key',
      ];
      for (final String value in invalid) {
        expect(
          DiscordCoverValidator.normalizeValidValue(value),
          isNull,
          reason: 'Should reject "$value"',
        );
      }

      final String overlong =
          'https://cdn.example.com/${List<String>.filled(250, 'a').join()}.jpg';
      expect(DiscordCoverValidator.normalizeValidValue(overlong), isNull);
    });
  });

  group('DiscordCoverResolver 3-level priority (SPEC.md §5)', () {
    test('prioritizes Level 1 manual covers over Level 2 Cover Art Archive and Level 3 fallback', () {
      final Map<String, String> manual = <String, String>{
        'frank-ocean::unreleased-misc': 'https://cdn.example.com/unreleased.jpg',
        'nostalgia, ULTRA.': 'nostalgia_asset_key',
      };
      final Map<String, String> archiveCache = <String, String>{
        'frank-ocean::unreleased-misc':
            'https://coverartarchive.org/release-group/111/front-500',
        'frank-ocean::endless':
            'https://coverartarchive.org/release-group/222/front-500',
      };

      // Level 1 exact albumId wins over archive cache.
      final DiscordCoverResolution r1 = DiscordCoverResolver.resolve(
        albumId: 'frank-ocean::unreleased-misc',
        albumTitle: 'Unreleased, MISC.',
        artist: 'Frank Ocean',
        manualCovers: manual,
        archiveCacheCovers: archiveCache,
        allowArchiveLookup: true,
      );
      expect(r1.source, equals(DiscordCoverSource.manual));
      expect(r1.largeImageKey, equals('https://cdn.example.com/unreleased.jpg'));

      // Level 1 human-friendly title key matches normalized album title.
      final DiscordCoverResolution r2 = DiscordCoverResolver.resolve(
        albumId: 'frank-ocean::nostalgia-ultra',
        albumTitle: 'nostalgia, ULTRA',
        artist: 'Frank Ocean',
        manualCovers: manual,
        archiveCacheCovers: archiveCache,
        allowArchiveLookup: true,
      );
      expect(r2.source, equals(DiscordCoverSource.manual));
      expect(r2.largeImageKey, equals('nostalgia_asset_key'));

      // Level 2 Cover Art Archive is used ONLY when opt-in lookup is enabled.
      final DiscordCoverResolution r3OptInOff = DiscordCoverResolver.resolve(
        albumId: 'frank-ocean::endless',
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
        manualCovers: manual,
        archiveCacheCovers: archiveCache,
      );
      expect(r3OptInOff.source, equals(DiscordCoverSource.fallback));
      expect(r3OptInOff.largeImageKey, equals('deadwax_vinyl'));

      final DiscordCoverResolution r3OptInOn = DiscordCoverResolver.resolve(
        albumId: 'frank-ocean::endless',
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
        manualCovers: manual,
        archiveCacheCovers: archiveCache,
        allowArchiveLookup: true,
      );
      expect(r3OptInOn.source, equals(DiscordCoverSource.coverArtArchive));
      expect(
        r3OptInOn.largeImageKey,
        equals('https://coverartarchive.org/release-group/222/front-500'),
      );

      // Level 3 fallback when nothing matches.
      final DiscordCoverResolution r4 = DiscordCoverResolver.resolve(
        albumTitle: 'Unknown Demo',
        artist: 'Indie Artist',
        manualCovers: manual,
        archiveCacheCovers: archiveCache,
        allowArchiveLookup: true,
      );
      expect(r4.source, equals(DiscordCoverSource.fallback));
      expect(r4.largeImageKey, equals('deadwax_vinyl'));
    });

    test('ignores invalid local paths inside manual map and falls back safely', () {
      final DiscordCoverResolution resolved = DiscordCoverResolver.resolve(
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
        manualCovers: const <String, String>{
          'Endless': r'C:\Music\Endless\cover.jpg',
        },
      );
      expect(resolved.source, equals(DiscordCoverSource.fallback));
      expect(resolved.largeImageKey, equals('deadwax_vinyl'));
    });
  });

  group('DiscordCoverMapCodec & CoverArtArchiveQuery', () {
    test('decodes flat or wrapped discord_covers.json filtering invalid entries and round-trips', () {
      const String rawJson = '''
{
  "_comment": "ignored",
  "frank-ocean::endless": "https://cdn.example.com/endless.jpg",
  "Unreleased, MISC.": "unreleased_asset",
  "bad_local": "C:\\\\music\\\\cover.png",
  "bad_http": "http://insecure.example.com/a.jpg"
}
''';
      final Map<String, String> decoded = DiscordCoverMapCodec.decode(rawJson);
      expect(
        decoded,
        equals(<String, String>{
          'frank-ocean::endless': 'https://cdn.example.com/endless.jpg',
          'Unreleased, MISC.': 'unreleased_asset',
        }),
      );

      final String reencoded = DiscordCoverMapCodec.encode(decoded);
      expect(DiscordCoverMapCodec.decode(reencoded), equals(decoded));

      final Map<String, String> wrapped = DiscordCoverMapCodec.decode(
        '{"schemaVersion": 1, "covers": {"Endless": "https://cdn.example.com/e.png"}}',
      );
      expect(wrapped['Endless'], equals('https://cdn.example.com/e.png'));
    });

    test('builds MusicBrainz search URI and ranks matching release-group MBIDs', () {
      final Uri uri = CoverArtArchiveQuery.buildMusicBrainzSearchUri(
        albumTitle: 'Endless',
        artist: 'Frank Ocean',
      );
      expect(uri.scheme, equals('https'));
      expect(uri.host, equals('musicbrainz.org'));
      expect(uri.path, equals('/ws/2/release-group/'));
      expect(uri.queryParameters['fmt'], equals('json'));
      expect(uri.queryParameters['query'], contains('releasegroup:"Endless"'));
      expect(uri.queryParameters['query'], contains('artist:"Frank Ocean"'));

      const String mbResponse = '''
{
  "release-groups": [
    {
      "id": "wrong-artist-id",
      "score": 100,
      "title": "Endless",
      "artist-credit": [{"name": "Completely Different Band"}]
    },
    {
      "id": "low-score-id",
      "score": 40,
      "title": "Endless",
      "artist-credit": [{"name": "Frank Ocean"}]
    },
    {
      "id": "exact-match-mbid",
      "score": 98,
      "title": "Endless",
      "artist-credit": [{"name": "Frank Ocean"}]
    }
  ]
}
''';
      final List<String> candidates =
          CoverArtArchiveQuery.extractCandidateReleaseGroupIds(
            responseBody: mbResponse,
            albumTitle: 'Endless',
            artist: 'Frank Ocean',
          );

      expect(candidates, equals(<String>['exact-match-mbid']));
      expect(
        CoverArtArchiveQuery.buildCoverArtArchiveFrontUri(
          candidates.first,
        ).toString(),
        equals(
          'https://coverartarchive.org/release-group/exact-match-mbid/front-500',
        ),
      );
      expect(
        CoverArtArchiveQuery.buildCoverArtArchiveJsonUri(
          candidates.first,
        ).toString(),
        equals(
          'https://coverartarchive.org/release-group/exact-match-mbid',
        ),
      );

      // Cover Art Archive JSON parsing: prefers front image 500px thumbnail & upgrades http -> https.
      const String caaJson = '''
{
  "images": [
    {
      "front": false,
      "types": ["Back"],
      "image": "https://coverartarchive.org/release/abc/back.jpg"
    },
    {
      "front": true,
      "types": ["Front"],
      "image": "http://coverartarchive.org/release/abc/1234.png",
      "thumbnails": {
        "500": "http://coverartarchive.org/release/abc/1234-500.jpg",
        "1200": "https://coverartarchive.org/release/abc/1234-1200.jpg"
      }
    }
  ]
}
''';
      expect(
        CoverArtArchiveQuery.extractFrontCoverUrlFromArchiveJson(caaJson),
        equals('https://coverartarchive.org/release/abc/1234-500.jpg'),
      );
    });
  });
}
