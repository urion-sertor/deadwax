import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TitleFeaturingParser', () {
    test('separates parenthesized and bracketed featuring credits while preserving subtitle parentheses', () {
      final ParsedTrackTitle atYourBest = TitleFeaturingParser.parse(
        'At Your Best (You Are Love) (feat. James Blake, Jonny Greenwood & London Contemporary Orchestra)',
      );
      expect(atYourBest.cleanTitle, equals('At Your Best (You Are Love)'));
      expect(
        atYourBest.featuredArtists,
        equals('James Blake, Jonny Greenwood & London Contemporary Orchestra'),
      );
      expect(atYourBest.hasFeaturing, isTrue);

      final ParsedTrackTitle hero = TitleFeaturingParser.parse(
        'Hero (feat. Mick Jones, Paul Simonon & Diplo)',
      );
      expect(hero.cleanTitle, equals('Hero'));
      expect(
        hero.featuredArtists,
        equals('Mick Jones, Paul Simonon & Diplo'),
      );

      final ParsedTrackTitle analog = TitleFeaturingParser.parse(
        'Analog 2 (feat. Tyler, the Creator & Syd)',
      );
      expect(analog.cleanTitle, equals('Analog 2'));
      expect(analog.featuredArtists, equals('Tyler, the Creator & Syd'));

      final ParsedTrackTitle bracketed = TitleFeaturingParser.parse(
        'Oceans [ft. Jay Z]',
      );
      expect(bracketed.cleanTitle, equals('Oceans'));
      expect(bracketed.featuredArtists, equals('Jay Z'));

      final ParsedTrackTitle trailing = TitleFeaturingParser.parse(
        'Slide On Me featuring Alex G',
      );
      expect(trailing.cleanTitle, equals('Slide On Me'));
      expect(trailing.featuredArtists, equals('Alex G'));
    });

    test('preserves non-featuring parenthetical titles untouched', () {
      const List<String> nonFeatTitles = <String>[
        'Life Goes On (Blue Whale)',
        'Device Control (Reprise)',
        "Pyrite (Fool's Gold)",
        'Impietas + Deathwish (ASR)',
        'Novacane',
      ];
      for (final String raw in nonFeatTitles) {
        final ParsedTrackTitle parsed = TitleFeaturingParser.parse(raw);
        expect(parsed.cleanTitle, equals(raw));
        expect(parsed.hasFeaturing, isFalse);
        expect(parsed.featuredArtists, isNull);
      }
    });

    test('formats clean combined artist + featuring display line without duplicating guests', () {
      expect(
        TitleFeaturingParser.formatArtistLine(
          artist: 'Frank Ocean',
          featuredArtists: 'Alex G & Jazmine Sullivan',
        ),
        equals('Frank Ocean · feat. Alex G & Jazmine Sullivan'),
      );

      expect(
        TitleFeaturingParser.formatArtistLine(
          artist: '',
          featuredArtists: 'John Mayer',
          fallbackArtist: 'Frank Ocean',
        ),
        equals('Frank Ocean · feat. John Mayer'),
      );

      // Avoids duplicating feat. if artist tag already includes it.
      expect(
        TitleFeaturingParser.formatArtistLine(
          artist: 'Frank Ocean feat. John Mayer',
          featuredArtists: 'John Mayer',
        ),
        equals('Frank Ocean feat. John Mayer'),
      );
    });

    test('formats Spotify-style comma-separated artist list preserving internal commas like Tyler, the Creator', () {
      expect(
        TitleFeaturingParser.formatCommaSeparatedArtists(
          artist: 'Frank Ocean',
          featuredArtists:
              'James Blake, Jonny Greenwood & London Contemporary Orchestra',
        ),
        equals(
          'Frank Ocean, James Blake, Jonny Greenwood, London Contemporary Orchestra',
        ),
      );

      expect(
        TitleFeaturingParser.formatCommaSeparatedArtists(
          artist: 'Frank Ocean',
          featuredArtists: 'Tyler, the Creator & Syd',
        ),
        equals('Frank Ocean, Tyler, the Creator, Syd'),
      );

      expect(
        TitleFeaturingParser.formatCommaSeparatedArtists(
          artist: 'Frank Ocean',
          featuredArtists: 'Mick Jones, Paul Simonon & Diplo',
        ),
        equals('Frank Ocean, Mick Jones, Paul Simonon, Diplo'),
      );
    });
  });
}
