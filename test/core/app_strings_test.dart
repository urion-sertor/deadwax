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
    });
  });
}
