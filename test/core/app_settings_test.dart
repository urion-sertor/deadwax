import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppSettings domain model & persistence', () {
    test('provides sensible Archival Museum defaults', () {
      final AppSettings defaults = AppSettings.defaults();
      expect(defaults.themeMode, equals(DeadwaxThemeMode.obsidian));
      expect(defaults.themeMode.isDark, isTrue);
      expect(defaults.localeOverride, isNull);
      expect(defaults.effectiveLocale(AppLocale.es), equals(AppLocale.es));
      expect(defaults.effectiveLocale(AppLocale.en), equals(AppLocale.en));
      expect(defaults.rootFolders, isEmpty);
      expect(defaults.closeToTray, isTrue);
      expect(defaults.artisanalSkinsEnabled, isTrue);
      expect(defaults.discordRpcEnabled, isTrue);
      expect(defaults.discordCoverLookupEnabled, isFalse);
      expect(defaults.discordAppId, isNull);
      expect(defaults.volume, equals(1.0));
      expect(defaults.isMuted, isFalse);
      expect(defaults.effectiveVolume, equals(1.0));
    });

    test('deduplicates root folders case-insensitively across slash styles and removes cleanly', () {
      final AppSettings s1 = AppSettings.defaults()
          .addRootFolder(r'F:\Music\Frank Ocean')
          .addRootFolder('f:/music/frank ocean/')
          .addRootFolder(r'D:\Archive');

      expect(s1.rootFolders, equals(<String>[r'F:\Music\Frank Ocean', r'D:\Archive']));

      final AppSettings s2 = s1.removeRootFolder('f:/music/frank ocean');
      expect(s2.rootFolders, equals(<String>[r'D:\Archive']));
    });

    test('toggles mute while preserving and restoring pre-mute volume', () {
      final AppSettings initial = AppSettings(volume: 0.72);
      final AppSettings muted = initial.toggleMute();
      expect(muted.isMuted, isTrue);
      expect(muted.effectiveVolume, equals(0.0));
      expect(muted.preMuteVolume, closeTo(0.72, 0.0001));

      final AppSettings unmuted = muted.toggleMute();
      expect(unmuted.isMuted, isFalse);
      expect(unmuted.effectiveVolume, closeTo(0.72, 0.0001));
    });

    test('round-trips JSON serialization, migrates legacy light mode to obsidian, and clamps invalid values safely', () {
      final AppSettings custom = AppSettings(
        localeOverride: AppLocale.es,
        rootFolders: const <String>['/storage/emulated/0/Music'],
        closeToTray: false,
        artisanalSkinsEnabled: false,
        discordRpcEnabled: false,
        discordCoverLookupEnabled: true,
        discordAppId: '  123456789012345678  ',
        volume: 1.5,
        isMuted: true,
        preMuteVolume: 0.65,
      );

      expect(custom.volume, equals(1.0));
      expect(custom.artisanalSkinsEnabled, isFalse);
      expect(custom.discordCoverLookupEnabled, isTrue);
      expect(custom.discordAppId, equals('123456789012345678'));
      expect(custom.themeMode, equals(DeadwaxThemeMode.obsidian));
      expect(custom.themeMode.isDark, isTrue);

      final Map<String, Object?> json = custom.toJson();
      final AppSettings decoded = AppSettings.fromJson(json);
      expect(decoded, equals(custom));
      expect(decoded.hashCode, equals(custom.hashCode));

      // Legacy saved cotton_paper mode safely migrates to obsidian.
      final AppSettings migrated = AppSettings.fromJson(<String, Object?>{
        ...json,
        'themeMode': 'cotton_paper',
      });
      expect(migrated.themeMode, equals(DeadwaxThemeMode.obsidian));
    });

    test('supports customizable shelf title presets and custom user title', () {
      final AppSettings defaults = AppSettings.defaults();
      expect(defaults.shelfTitlePreset, equals(ShelfTitlePreset.collection));
      expect(
        AppStrings.of(AppLocale.es).resolveShelfTitle(defaults),
        equals('COLECCIÓN'),
      );
      expect(
        AppStrings.of(AppLocale.en).resolveShelfTitle(defaults),
        equals('SHELF'),
      );

      final AppSettings archive = defaults.copyWith(
        shelfTitlePreset: ShelfTitlePreset.archive,
      );
      expect(
        AppStrings.of(AppLocale.es).resolveShelfTitle(archive),
        equals('ARCHIVO'),
      );

      final AppSettings custom = defaults.copyWith(
        shelfTitlePreset: ShelfTitlePreset.custom,
        customShelfTitle: '  Mi Caja  ',
      );
      expect(
        AppStrings.of(AppLocale.es).resolveShelfTitle(custom),
        equals('MI CAJA'),
      );
      expect(AppSettings.fromJson(custom.toJson()), equals(custom));
    });
  });
}
