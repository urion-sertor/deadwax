import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;

import 'core/core.dart';
import 'services/services.dart';
import 'ui/screens/deadwax_shell_screen.dart';
import 'ui/widgets/smooth_scroll_area.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  // Keep decoded cover art cache bounded for lean steady-state RAM on both
  // Windows Desktop and Android while preserving instant shelf scrolling.
  PaintingBinding.instance.imageCache
    ..maximumSize = 240
    ..maximumSizeBytes = Platform.isAndroid ? (48 << 20) : (64 << 20);

  if (Platform.isAndroid) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF080808),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFF080808),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  final AndroidStorageService androidStorage = AndroidStorageService();
  final String? androidFilesDir = await androidStorage
      .getAppFilesDirectoryPath();
  final Directory appDataDir = resolveDeadwaxAppDataDirectory(
    platformFilesDir: androidFilesDir,
  );

  final SettingsStorageService settingsStorage = SettingsStorageService(
    storageDirectory: appDataDir,
  );
  final LibraryIndexStore indexStore = LibraryIndexStore(
    storageDirectory: Directory(p.join(appDataDir.path, 'library')),
  );
  final LibraryScannerService scannerService = LibraryScannerService(
    indexStore: indexStore,
  );

  final (
    AppSettings savedSettings,
    LibrarySnapshot cachedLibrary,
    PlaybackSessionSnapshot savedSession,
    String? envDiscordAppId,
  ) = await (
    settingsStorage.loadSettings(),
    scannerService.loadCachedLibrary(),
    settingsStorage.loadSession(),
    loadLocalDiscordAppId(),
  ).wait;

  final String? effectiveDiscordAppId =
      savedSettings.discordAppId ?? envDiscordAppId;
  final AppSettings hydratedSettings =
      (savedSettings.discordAppId == null && effectiveDiscordAppId != null)
      ? savedSettings.copyWith(discordAppId: effectiveDiscordAppId)
      : savedSettings;

  final MediaKitAudioEngineService audioService =
      await MediaKitAudioEngineService.create();
  await audioService.setVolume(hydratedSettings.effectiveVolume);

  final DiscordCoverService discordCoverService = DiscordCoverService(
    storageDirectory: appDataDir,
  );
  await discordCoverService.initialize();

  final DiscordRpcService discordService = DiscordRpcService(
    coverService: discordCoverService,
    initialClientId: effectiveDiscordAppId,
    initialEnabled: hydratedSettings.discordRpcEnabled,
  );
  unawaited(discordService.start());

  final PlaybackCoordinator coordinator = PlaybackCoordinator(
    audioController: audioService,
    discordController: discordService,
    scannerService: scannerService,
    storageService: settingsStorage,
  );
  await coordinator.restoreSession(savedSession);

  final DesktopTrayService trayService = DesktopTrayService();

  final Locale platformLocale =
      WidgetsBinding.instance.platformDispatcher.locale;
  final AppLocale systemLocale =
      platformLocale.languageCode.toLowerCase() == 'es'
      ? AppLocale.es
      : AppLocale.en;

  runApp(
    DeadwaxApp(
      coordinator: coordinator,
      audioController: audioService,
      discordController: discordService,
      discordCoverService: discordCoverService,
      scannerService: scannerService,
      storageService: settingsStorage,
      trayService: trayService,
      androidStorageService: androidStorage,
      initialSettings: hydratedSettings,
      initialLibrary: cachedLibrary,
      systemLocale: systemLocale,
      isDesktopPlatform: Platform.isWindows,
      onPickMusicDirectory: _pickLocalMusicDirectory,
    ),
  );
}

Future<String?> _pickLocalMusicDirectory() async {
  final Uri? pickedUri = await FilePicker.pickDirectory(
    dialogTitle: 'Deadwax',
  );
  if (pickedUri == null) {
    return null;
  }
  return resolvePickedDirectoryPath(pickedUri.toString());
}

/// Root Flutter application widget for Deadwax.
class DeadwaxApp extends StatefulWidget {
  const DeadwaxApp({
    required this.coordinator,
    required this.audioController,
    required this.discordController,
    required this.scannerService,
    required this.storageService,
    required this.trayService,
    required this.androidStorageService,
    required this.initialSettings,
    required this.initialLibrary,
    required this.systemLocale,
    required this.isDesktopPlatform,
    required this.onPickMusicDirectory,
    this.discordCoverService,
    super.key,
  });

  final PlaybackCoordinator coordinator;
  final AudioEngineController audioController;
  final DiscordRpcController discordController;
  final DiscordCoverService? discordCoverService;
  final LibraryScannerService scannerService;
  final SettingsStorageService storageService;
  final DesktopTrayService trayService;
  final AndroidStorageService androidStorageService;
  final AppSettings initialSettings;
  final LibrarySnapshot initialLibrary;
  final AppLocale systemLocale;
  final bool isDesktopPlatform;
  final Future<String?> Function() onPickMusicDirectory;

  @override
  State<DeadwaxApp> createState() => _DeadwaxAppState();
}

class _DeadwaxAppState extends State<DeadwaxApp> {
  @override
  void dispose() {
    unawaited(widget.coordinator.dispose());
    unawaited(widget.trayService.dispose());
    unawaited(widget.scannerService.dispose());
    unawaited(widget.discordController.dispose());
    unawaited(widget.discordCoverService?.dispose());
    unawaited(widget.audioController.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Deadwax',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const DeadwaxScrollBehavior(),
      home: DeadwaxShellScreen(
        coordinator: widget.coordinator,
        scannerService: widget.scannerService,
        storageService: widget.storageService,
        discordController: widget.discordController,
        discordCoverService: widget.discordCoverService,
        trayService: widget.trayService,
        androidStorageService: widget.androidStorageService,
        initialSettings: widget.initialSettings,
        initialLibrary: widget.initialLibrary,
        systemLocale: widget.systemLocale,
        isDesktopPlatform: widget.isDesktopPlatform,
        onPickMusicDirectory: widget.onPickMusicDirectory,
      ),
    );
  }
}
