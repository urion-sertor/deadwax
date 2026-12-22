import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SkinResolver automatic matching (SPEC Rule 7)', () {
    test('normalizes punctuation, case, whitespace, and edition suffixes', () {
      expect(SkinResolver.normalizeKey('nostalgia, ULTRA'), equals('nostalgia ultra'));
      expect(SkinResolver.normalizeKey('Nostalgia, Ultra.'), equals('nostalgia ultra'));
      expect(SkinResolver.normalizeKey('Unreleased, MISC.'), equals('unreleased misc'));
      expect(SkinResolver.normalizeKey('Endless (CDQ)'), equals('endless'));
      expect(
        SkinResolver.normalizeKey('Endless [Remastered] (Deluxe)'),
        equals('endless'),
      );
    });

    test('resolves nostalgia, ULTRA variants to AlbumSkinId.nostalgiaUltra', () {
      for (final String title in const <String>[
        'nostalgia, ULTRA',
        'Nostalgia, Ultra.',
        'nostalgia ultra',
        'NOSTALGIA_ULTRA (Mixtape)',
      ]) {
        expect(
          SkinResolver.detectAutomaticSkin(
            albumTitle: title,
            artist: 'Frank Ocean',
          ),
          equals(AlbumSkinId.nostalgiaUltra),
          reason: 'Title "$title" should resolve to nostalgiaUltra',
        );
      }
    });

    test('resolves Unreleased, MISC. variants to AlbumSkinId.unreleasedMisc', () {
      for (final String title in const <String>[
        'Unreleased, MISC',
        'Unreleased, MISC.',
        'unreleased misc',
        'unreleased-misc [Bootleg]',
      ]) {
        expect(
          SkinResolver.detectAutomaticSkin(
            albumTitle: title,
            artist: 'Frank Ocean',
          ),
          equals(AlbumSkinId.unreleasedMisc),
          reason: 'Title "$title" should resolve to unreleasedMisc',
        );
      }
    });

    test('resolves Endless variants when artist matches or is empty, and falls back for unrelated artists', () {
      for (final String title in const <String>[
        'Endless',
        'ENDLESS',
        'Endless (CDQ)',
        'Endless [Remastered]',
      ]) {
        expect(
          SkinResolver.detectAutomaticSkin(
            albumTitle: title,
            artist: 'Frank Ocean',
          ),
          equals(AlbumSkinId.endless),
        );
        expect(
          SkinResolver.detectAutomaticSkin(albumTitle: title),
          equals(AlbumSkinId.endless),
        );
      }

      // Unrelated artist with an album also titled "Endless" must not false-match.
      expect(
        SkinResolver.detectAutomaticSkin(
          albumTitle: 'Endless',
          artist: 'Daft Punk',
        ),
        equals(AlbumSkinId.deadwaxCore),
      );
    });

    test('resolves any other album to AlbumSkinId.deadwaxCore', () {
      expect(
        SkinResolver.detectAutomaticSkin(
          albumTitle: 'Channel Orange',
          artist: 'Frank Ocean',
        ),
        equals(AlbumSkinId.deadwaxCore),
      );
      expect(
        SkinResolver.detectAutomaticSkin(
          albumTitle: 'Random Access Memories',
          artist: 'Daft Punk',
        ),
        equals(AlbumSkinId.deadwaxCore),
      );
    });
  });

  group('SkinResolver manual overrides (SPEC Rule 8)', () {
    test('manual override takes precedence over automatic detection including forcing Deadwax Core', () {
      final SkinResolutionResult forcedEndless = SkinResolver.resolve(
        albumId: 'daft-punk::discovery',
        albumTitle: 'Discovery',
        artist: 'Daft Punk',
        manualOverrides: const <String, AlbumSkinId>{
          'daft-punk::discovery': AlbumSkinId.endless,
        },
      );
      expect(forcedEndless.skinId, equals(AlbumSkinId.endless));
      expect(forcedEndless.isOverridden, isTrue);

      final SkinResolutionResult disabledDedicatedSkin = SkinResolver.resolve(
        albumId: 'frank-ocean::nostalgia-ultra',
        albumTitle: 'nostalgia, ULTRA',
        artist: 'Frank Ocean',
        manualOverrides: const <String, AlbumSkinId>{
          'frank-ocean::nostalgia-ultra': AlbumSkinId.deadwaxCore,
        },
      );
      expect(disabledDedicatedSkin.skinId, equals(AlbumSkinId.deadwaxCore));
      expect(disabledDedicatedSkin.isOverridden, isTrue);
    });
  });
}
