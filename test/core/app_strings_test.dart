import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppStrings bilingual EN / ES dictionary', () {
    test('provides non-empty localized strings for both EN and ES', () {
      final AppStrings en = AppStrings.of(AppLocale.en);
      final AppStrings es = AppStrings.of(AppLocale.es);

      final List<String> enValues = <String>[
        en.appTitle,
        en.sliceBadge,
        en.audioSectionTitle,
        en.discordSectionTitle,
        en.pickAudioFile,
        en.loadPath,
        en.pathHint,
        en.noTrackLoaded,
        en.selectLocalTrackHint,
        en.volumeLabel,
        en.playTooltip,
        en.pauseTooltip,
        en.previousTrackTooltip,
        en.nextTrackTooltip,
        en.discordEnabledLabel,
        en.discordAppIdLabel,
        en.discordAppIdHint,
        en.applyAppId,
        en.syncPresence,
        en.clearPresence,
        en.discordIdlePolicyNote,
        en.discordAndroidNote,
        en.statusIdle,
        en.statusLoading,
        en.statusPlaying,
        en.statusPaused,
        en.statusCompleted,
        en.statusError,
        en.discordConnected,
        en.discordConnecting,
        en.discordDisconnected,
        en.discordDisabled,
        en.discordMissingAppId,
        en.discordUnsupported,
        en.fileMissingError,
        en.unsupportedFormatError,
      ];

      final List<String> esValues = <String>[
        es.appTitle,
        es.sliceBadge,
        es.audioSectionTitle,
        es.discordSectionTitle,
        es.pickAudioFile,
        es.loadPath,
        es.pathHint,
        es.noTrackLoaded,
        es.selectLocalTrackHint,
        es.volumeLabel,
        es.playTooltip,
        es.pauseTooltip,
        es.previousTrackTooltip,
        es.nextTrackTooltip,
        es.discordEnabledLabel,
        es.discordAppIdLabel,
        es.discordAppIdHint,
        es.applyAppId,
        es.syncPresence,
        es.clearPresence,
        es.discordIdlePolicyNote,
        es.discordAndroidNote,
        es.statusIdle,
        es.statusLoading,
        es.statusPlaying,
        es.statusPaused,
        es.statusCompleted,
        es.statusError,
        es.discordConnected,
        es.discordConnecting,
        es.discordDisconnected,
        es.discordDisabled,
        es.discordMissingAppId,
        es.discordUnsupported,
        es.fileMissingError,
        es.unsupportedFormatError,
      ];

      expect(enValues.length, equals(esValues.length));
      for (final String value in <String>[...enValues, ...esValues]) {
        expect(value.trim(), isNotEmpty);
      }

      // Verify language switching actually changes translated strings.
      expect(en.pickAudioFile, isNot(equals(es.pickAudioFile)));
      expect(en.statusPlaying, isNot(equals(es.statusPlaying)));
      expect(en.discordConnected, isNot(equals(es.discordConnected)));
      expect(en.navShelf, isNot(equals(es.navShelf)));
      expect(en.navNowPlaying, isNot(equals(es.navNowPlaying)));
      expect(es.navNowPlaying, equals('SONANDO'));
      expect(en.emptyShelfTitle, isNot(equals(es.emptyShelfTitle)));
      expect(en.trayQuit, isNot(equals(es.trayQuit)));
      expect(en.skinsGallerySubtitle, isNot(equals(es.skinsGallerySubtitle)));
      expect(en.skinStatusAvailable, isNot(equals(es.skinStatusAvailable)));
      expect(en.skinStatusComingS05, isNot(equals(es.skinStatusComingS05)));
      expect(en.openSkinsCatalogAction, isNot(equals(es.openSkinsCatalogAction)));
      expect(en.formatSkinAlbumMatches(2), equals('2 ACTIVE ALBUMS'));
      expect(es.formatSkinAlbumMatches(2), equals('2 ÁLBUMES ACTIVOS'));
      expect(en.formatSkinAlbumMatches(1), equals('1 ACTIVE ALBUM'));
      expect(es.formatSkinAlbumMatches(1), equals('1 ÁLBUM ACTIVO'));
    });

    test('parses AppLocale codes and formats multi-disc + liner note album tech lines', () {
      expect(AppLocale.fromCode('es'), equals(AppLocale.es));
      expect(AppLocale.fromCode('EN'), equals(AppLocale.en));
      expect(AppLocale.fromCode('fr'), isNull);

      final Album album = Album(
        id: 'frank::nu',
        title: 'nostalgia, ULTRA',
        artist: 'Frank Ocean',
        folderPath: '/music/nu',
        discs: <DiscGroup>[
          DiscGroup(
            discNumber: 1,
            tracks: <AudioTrack>[
              AudioTrack.fromFilePath('/music/nu/01.mp3'),
              AudioTrack.fromFilePath('/music/nu/02.mp3'),
            ],
          ),
          DiscGroup(
            discNumber: 2,
            tracks: <AudioTrack>[
              AudioTrack.fromFilePath('/music/nu/03.mp3'),
            ],
          ),
        ],
        totalDiscs: 2,
        resolvedSkinId: AlbumSkinId.nostalgiaUltra,
        linerNotes: const <LinerNote>[
          LinerNote(
            id: 'note-1',
            filePath: '/music/nu/the thank yous.rtf',
            title: 'the thank yous',
            format: LinerNoteFormat.rtf,
            plainText: 'Thanks.',
          ),
        ],
      );

      expect(
        AppStrings.of(AppLocale.en).formatAlbumTechLine(album),
        equals('2 DISCS · 3 TRACKS · RTF'),
      );
      expect(
        AppStrings.of(AppLocale.es).formatAlbumTechLine(album),
        equals('2 DISCOS · 3 PISTAS · RTF'),
      );
    });
  });
}
