import 'dart:io';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late SettingsStorageService storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('deadwax_settings_test_');
    storage = SettingsStorageService(storageDirectory: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('SettingsStorageService', () {
    test('returns defaults when files do not exist and persists settings atomically', () async {
      final AppSettings initial = await storage.loadSettings();
      expect(initial, equals(AppSettings.defaults()));

      final AppSettings updated = AppSettings(
        themeMode: DeadwaxThemeMode.cottonPaper,
        localeOverride: AppLocale.es,
        rootFolders: const <String>[r'F:\Music'],
        closeToTray: false,
        discordAppId: '9876543210',
        volume: 0.85,
      );
      await storage.saveSettings(updated);

      final AppSettings reloaded = await storage.loadSettings();
      expect(reloaded, equals(updated));
    });

    test('persists and reloads PlaybackSessionSnapshot and survives corrupt JSON', () async {
      final PlaybackQueueController queue = PlaybackQueueController();
      queue.setQueue(<AudioTrack>[
        AudioTrack.fromFilePath(
          p.join(tempDir.path, '01-intro.flac'),
          title: 'Intro',
          artist: 'Frank Ocean',
          album: 'Endless',
        ),
      ]);

      final PlaybackSessionSnapshot session = PlaybackSessionSnapshot(
        queueState: queue.state,
        positionMs: 42100,
        savedAtMs: 1700000000000,
      );
      await storage.saveSession(session);

      final PlaybackSessionSnapshot reloaded = await storage.loadSession();
      expect(reloaded, equals(session));

      // Corrupt JSON falls back cleanly to empty session without throwing.
      await storage.sessionFile.writeAsString('{broken json');
      final PlaybackSessionSnapshot recovered = await storage.loadSession();
      expect(recovered.hasActiveTrack, isFalse);
    });
  });
}
