import 'dart:async';
import 'dart:io';

import 'package:deadwax/core/core.dart';
import 'package:deadwax/main.dart';
import 'package:deadwax/services/services.dart';
import 'package:deadwax/ui/widgets/transport_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

final class _FakeAudioController implements AudioEngineController {
  final StreamController<PlaybackSnapshot> _controller =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot.idle();

  @override
  Stream<PlaybackSnapshot> get snapshotStream => _controller.stream;

  @override
  PlaybackSnapshot get currentSnapshot => _snapshot;

  @override
  Stream<int> get naturalTrackIndexStream => const Stream<int>.empty();

  @override
  Future<void> loadAndPlay(AudioTrack track) async {
    await openPlaylist(<AudioTrack>[track]);
  }

  @override
  Future<void> openPlaylist(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
    Duration? initialPosition,
  }) async {
    if (tracks.isEmpty) {
      await stop();
      return;
    }
    final AudioTrack track = tracks[initialIndex];
    _emit(
      _snapshot.copyWith(
        status: autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused,
        track: track,
        positionMs: initialPosition?.inMilliseconds ?? 15000,
        durationMs: track.durationMs ?? 240000,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> insertPlaylistTrack(int index, AudioTrack track) async {}
  @override
  Future<void> removePlaylistTrack(int index) async {}
  @override
  Future<void> movePlaylistTrack(int oldIndex, int newIndex) async {}

  @override
  Future<void> jumpToPlaylistIndex(int index, {bool autoPlay = true}) async {}

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {}

  @override
  void bindQueueTransportCallbacks({
    Future<void> Function()? onSkipNext,
    Future<void> Function()? onSkipPrevious,
    bool hasNext = false,
    bool hasPrevious = false,
  }) {}

  @override
  Future<void> play() async {
    if (_snapshot.track != null) {
      _emit(_snapshot.copyWith(status: PlaybackStatus.playing));
    }
  }

  @override
  Future<void> pause() async {
    if (_snapshot.track != null) {
      _emit(_snapshot.copyWith(status: PlaybackStatus.paused));
    }
  }

  @override
  Future<void> togglePlayPause() async {
    if (_snapshot.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    _emit(_snapshot.copyWith(positionMs: position.inMilliseconds));
  }

  @override
  Future<void> stop() async {
    _emit(const PlaybackSnapshot.idle());
  }

  @override
  Future<void> setVolume(double normalizedVolume) async {
    _emit(_snapshot.copyWith(volume: normalizedVolume));
  }

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    _controller.add(next);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

final class _FakeDiscordController implements DiscordRpcController {
  _FakeDiscordController({
    required bool supported,
  }) : _snapshot = DiscordRpcSnapshot(
         status: supported
             ? DiscordRpcStatus.connected
             : DiscordRpcStatus.unsupportedPlatform,
         enabled: true,
         clientIdConfigured: true,
         activeActivityType: DiscordActivityType.listening,
         reconnectAttempt: 0,
         hasFallbackToPlaying: false,
         pipeName: supported ? r'\\.\pipe\discord-ipc-0' : null,
         lastEventMessage: supported ? 'Connected (READY).' : 'Windows only.',
       );

  final StreamController<DiscordRpcSnapshot> _controller =
      StreamController<DiscordRpcSnapshot>.broadcast();
  DiscordRpcSnapshot _snapshot;
  int syncCount = 0;

  @override
  Stream<DiscordRpcSnapshot> get snapshotStream => _controller.stream;

  @override
  DiscordRpcSnapshot get currentSnapshot => _snapshot;

  @override
  Future<void> setEnabled(bool enabled) async {
    _snapshot = _snapshot.copyWith(
      enabled: enabled,
      status: enabled ? DiscordRpcStatus.connected : DiscordRpcStatus.disabled,
    );
    _controller.add(_snapshot);
  }

  @override
  Future<void> setClientId(String? clientId) async {
    final bool configured = clientId != null && clientId.trim().isNotEmpty;
    _snapshot = _snapshot.copyWith(
      clientIdConfigured: configured,
      status: configured
          ? DiscordRpcStatus.connected
          : DiscordRpcStatus.missingClientId,
    );
    _controller.add(_snapshot);
  }

  @override
  Future<void> setPreferredActivityType(DiscordActivityType type) async {
    _snapshot = _snapshot.copyWith(activeActivityType: type);
    _controller.add(_snapshot);
  }

  @override
  Future<void> syncPlayback(
    PlaybackSnapshot playback, {
    bool force = false,
  }) async {
    syncCount += 1;
  }

  @override
  Future<void> sendManualHeartbeat(PlaybackSnapshot playback) async {
    syncCount += 1;
  }

  @override
  Future<void> clearActivity() async {}

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

LibrarySnapshot _buildSampleLibrary() {
  final Album multiDisc = Album(
    id: 'frank-ocean::unreleased-misc',
    catalogNumber: 'DW-001',
    title: 'Unreleased, MISC.',
    artist: 'Frank Ocean',
    year: 2013,
    genre: 'R&B/Soul',
    folderPath: '/music/unreleased, MISC',
    totalDiscs: 2,
    resolvedSkinId: AlbumSkinId.unreleasedMisc,
    linerNotes: const <LinerNote>[
      LinerNote(
        id: 'note-1',
        filePath: '/music/unreleased, MISC/archive.rtf',
        title: 'the thank yous',
        format: LinerNoteFormat.rtf,
        plainText: 'Clean extracted archival liner note body.',
      ),
    ],
    discs: <DiscGroup>[
      DiscGroup(
        discNumber: 1,
        tracks: <AudioTrack>[
          AudioTrack.fromFilePath(
            '/music/unreleased, MISC/1-10 Analog 2 (feat. Tyler, the Creator & Syd).mp3',
            title: 'Analog 2 (feat. Tyler, the Creator & Syd)',
            artist: 'Frank Ocean',
            album: 'Unreleased, MISC.',
            discNumber: 1,
            totalDiscs: 2,
            trackNumber: 10,
            durationMs: 215000,
          ),
        ],
      ),
      DiscGroup(
        discNumber: 2,
        tracks: <AudioTrack>[
          AudioTrack.fromFilePath(
            '/music/unreleased, MISC/2-08 Hero (feat. Mick Jones, Paul Simonon & Diplo).mp3',
            title: 'Hero (feat. Mick Jones, Paul Simonon & Diplo)',
            artist: 'Frank Ocean',
            album: 'Unreleased, MISC.',
            discNumber: 2,
            totalDiscs: 2,
            trackNumber: 8,
            durationMs: 192000,
          ),
        ],
      ),
    ],
  );

  return LibrarySnapshot(
    rootFolders: const <String>['/music'],
    albums: <Album>[multiDisc],
    scannedAtMs: 1700000000000,
  );
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('deadwax_widget_s03_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      for (int attempt = 0; attempt < 8; attempt++) {
        try {
          await tempDir.delete(recursive: true);
          break;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 75));
        }
      }
    }
  });

  testWidgets(
    'Desktop 1280x720 Archival Museum renders shelf, multi-disc album detail, liner notes, SONANDO poster focus toggle, Skins gallery, and EN/ES switch',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final _FakeAudioController audio = _FakeAudioController();
      final _FakeDiscordController discord = _FakeDiscordController(
        supported: true,
      );
      final SettingsStorageService storage = SettingsStorageService(
        storageDirectory: tempDir,
      );
      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: tempDir),
      );
      final PlaybackCoordinator coordinator = PlaybackCoordinator(
        audioController: audio,
        discordController: discord,
        scannerService: scanner,
        storageService: storage,
        trackExistsChecker: (_) async => true,
      );

      await tester.pumpWidget(
        DeadwaxApp(
          coordinator: coordinator,
          audioController: audio,
          discordController: discord,
          scannerService: scanner,
          storageService: storage,
          trayService: DesktopTrayService(isSupportedPlatform: false),
          androidStorageService: AndroidStorageService(
            isAndroidPlatform: false,
          ),
          initialSettings: AppSettings.defaults(),
          initialLibrary: _buildSampleLibrary(),
          systemLocale: AppLocale.en,
          isDesktopPlatform: true,
          onPickMusicDirectory: () async => null,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DEADWAX'), findsOneWidget);
      expect(find.text('DW-001'), findsWidgets);
      expect(find.text('Unreleased, MISC.'), findsOneWidget);

      // Open multi-disc album detail and verify DISC 1/2 separation & long titles.
      await tester.tap(
        find.byKey(const ValueKey<String>('shelf-album-frank-ocean::unreleased-misc')),
      );
      await tester.pumpAndSettle();

      expect(find.text('DISC 1/2'), findsOneWidget);
      expect(find.text('DISC 2/2'), findsOneWidget);
      expect(
        find.text('Hero (feat. Mick Jones, Paul Simonon & Diplo)'),
        findsOneWidget,
      );

      // Play album and verify transport bar + Discord sync.
      await tester.tap(find.byKey(const Key('album-play-button')));
      await tester.pumpAndSettle();
      expect(discord.syncCount, greaterThanOrEqualTo(1));

      // Open Liner Notes tab in Now Playing (opens split panel directly).
      await tester.tap(find.byKey(const Key('album-liner-notes-button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Clean extracted archival liner note body.'),
        findsOneWidget,
      );

      // Collapse side panel into Clean Poster Focus Mode and verify open button appears.
      await tester.tap(find.byKey(const Key('np-close-side-panel-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('np-open-side-panel-button')), findsOneWidget);

      // Toggle EN -> ES without interrupting playback and verify SONANDO label.
      await tester.tap(find.byKey(const Key('locale-toggle-button')));
      await tester.pumpAndSettle();

      expect(find.text('COLECCIÓN'), findsWidgets);
      expect(find.text('SONANDO'), findsOneWidget);
      expect(find.text('ES'), findsOneWidget);

      // Open Desktop Skins gallery and verify catalog renders cleanly.
      await tester.tap(find.byKey(const Key('nav-skins')));
      await tester.pumpAndSettle();
      expect(find.text('THEME ENGINE · SKINS'), findsOneWidget);

      // Customize collection section title to ARCHIVO in Settings.
      await tester.tap(find.byKey(const Key('nav-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shelf-preset-archive')));
      await tester.pumpAndSettle();
      expect(find.text('ARCHIVO'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Android narrow 360x780 layout renders empty onboarding, shelf, and swipeable mini-player without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final _FakeAudioController audio = _FakeAudioController();
      final _FakeDiscordController discord = _FakeDiscordController(
        supported: false,
      );
      final SettingsStorageService storage = SettingsStorageService(
        storageDirectory: tempDir,
      );
      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: tempDir),
      );
      final PlaybackCoordinator coordinator = PlaybackCoordinator(
        audioController: audio,
        discordController: discord,
        scannerService: scanner,
        storageService: storage,
        trackExistsChecker: (_) async => true,
      );

      await tester.pumpWidget(
        DeadwaxApp(
          coordinator: coordinator,
          audioController: audio,
          discordController: discord,
          scannerService: scanner,
          storageService: storage,
          trayService: DesktopTrayService(isSupportedPlatform: false),
          androidStorageService: AndroidStorageService(
            isAndroidPlatform: false,
          ),
          initialSettings: AppSettings.defaults(),
          initialLibrary: _buildSampleLibrary(),
          systemLocale: AppLocale.es,
          isDesktopPlatform: false,
          onPickMusicDirectory: () async => null,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('COLECCIÓN'), findsWidgets);

      // Tap album -> tap Play button (Track 1 plays, Track 2 waits in SIGUIENTE DESDE).
      await tester.tap(
        find.byKey(
          const ValueKey<String>('shelf-album-frank-ocean::unreleased-misc'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('album-play-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mini-play-pause-button')), findsOneWidget);

      // Scroll to Track 2, open its `...` menu, and tap "Añadir a la cola" so
      // BOTH `SIGUIENTE EN LA COLA` and `SIGUIENTE DESDE` are populated at 360px.
      final Finder heroRow = find.text(
        'Hero (feat. Mick Jones, Paul Simonon & Diplo)',
      );
      await tester.scrollUntilVisible(
        heroRow,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final Finder moreButtons = find.byIcon(Icons.more_horiz);
      await tester.tap(moreButtons.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Añadir a la cola'));
      await tester.pumpAndSettle();
      // Let the confirmation SnackBar auto-dismiss before tapping the bottom bar.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // Expand Now Playing via mini-player and open Spanish Queue sheet at 360px.
      await tester.tap(find.byType(MobileMiniPlayerBar));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('mobile-open-queue-sheet-button')));
      await tester.pumpAndSettle();

      expect(find.text('SONANDO AHORA'), findsOneWidget);
      expect(find.text('SIGUIENTE EN LA COLA · 1'), findsOneWidget);
      expect(find.text('VACIAR'), findsOneWidget);
      expect(find.text('SIGUIENTE DESDE: UNRELEASED, MISC.'), findsOneWidget);

      // Tapping VACIAR clears ONLY SIGUIENTE EN LA COLA, preserving SIGUIENTE DESDE.
      await tester.tap(find.byKey(const Key('clear-user-queue-button')));
      await tester.pumpAndSettle();
      expect(find.text('SIGUIENTE EN LA COLA · 1'), findsNothing);
      expect(find.text('SIGUIENTE DESDE: UNRELEASED, MISC.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Android mobile supports swipe left-to-right to enqueue, swipe right-to-left in queue to remove, and system back navigation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final _FakeAudioController audio = _FakeAudioController();
      final _FakeDiscordController discord = _FakeDiscordController(
        supported: false,
      );
      final SettingsStorageService storage = SettingsStorageService(
        storageDirectory: tempDir,
      );
      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: tempDir),
      );
      final PlaybackCoordinator coordinator = PlaybackCoordinator(
        audioController: audio,
        discordController: discord,
        scannerService: scanner,
        storageService: storage,
        trackExistsChecker: (_) async => true,
      );

      await tester.pumpWidget(
        DeadwaxApp(
          coordinator: coordinator,
          audioController: audio,
          discordController: discord,
          scannerService: scanner,
          storageService: storage,
          trayService: DesktopTrayService(isSupportedPlatform: false),
          androidStorageService: AndroidStorageService(
            isAndroidPlatform: false,
          ),
          initialSettings: AppSettings.defaults(),
          initialLibrary: _buildSampleLibrary(),
          systemLocale: AppLocale.es,
          isDesktopPlatform: false,
          onPickMusicDirectory: () async => null,
        ),
      );
      await tester.pumpAndSettle();

      // Open album detail and start playing track 1.
      await tester.tap(
        find.byKey(
          const ValueKey<String>('shelf-album-frank-ocean::unreleased-misc'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('album-play-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('album-play-button')));
      await tester.pumpAndSettle();

      // Swipe Track 2 Left -> Right to add it to SIGUIENTE EN LA COLA without
      // removing the row from the album!
      final Finder heroRow = find.text(
        'Hero (feat. Mick Jones, Paul Simonon & Diplo)',
      );
      await tester.scrollUntilVisible(
        heroRow,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.drag(heroRow, const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(coordinator.state.queue.userQueueEntries.length, equals(1));
      expect(heroRow, findsOneWidget);

      // Let SnackBar dismiss, open Now Playing -> Queue sheet.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(MobileMiniPlayerBar));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mobile-open-queue-sheet-button')));
      await tester.pumpAndSettle();
      expect(find.text('SIGUIENTE EN LA COLA · 1'), findsOneWidget);

      // Swipe queued row Right -> Left inside Queue to remove it!
      final Finder queuedHero = find.text(
        'Hero (feat. Mick Jones, Paul Simonon & Diplo)',
      );
      await tester.drag(queuedHero.first, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(coordinator.state.queue.userQueueEntries, isEmpty);
      expect(find.text('SIGUIENTE EN LA COLA · 1'), findsNothing);

      // System Back #1 closes Queue sheet -> back to MobileNowPlayingScreen.
      final NavigatorState nav = tester.state<NavigatorState>(
        find.byType(Navigator),
      );
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('mobile-open-queue-sheet-button')),
        findsOneWidget,
      );

      // System Back #2 closes MobileNowPlayingScreen -> back to AlbumDetail.
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('album-play-button')), findsOneWidget);

      // System Back #3 inside DeadwaxShellScreen is intercepted by PopScope
      // (`maybePop` returns true = handled in-app, does NOT minimize) and
      // navigates AlbumDetail -> Shelf!
      final bool handledInApp = await nav.maybePop();
      await tester.pumpAndSettle();
      expect(handledInApp, isTrue);
      expect(find.byKey(const Key('album-play-button')), findsNothing);
      expect(
        find.byKey(
          const ValueKey<String>('shelf-album-frank-ocean::unreleased-misc'),
        ),
        findsOneWidget,
      );

      // System Back #4 on root Shelf with empty history returns false so
      // Android can minimize the app normally.
      final bool handledAtRoot = await nav.maybePop();
      await tester.pumpAndSettle();
      expect(handledAtRoot, isFalse);

      // Verify Android Settings -> Skins catalog renders cleanly at 360x780 (Regression #12).
      await tester.tap(find.byKey(const Key('mobile-nav-settings')));
      await tester.pumpAndSettle();
      final Finder openSkinsButton = find.byKey(
        const Key('settings-open-skins-catalog-button'),
      );
      await tester.scrollUntilVisible(
        openSkinsButton,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(openSkinsButton);
      await tester.pumpAndSettle();
      expect(find.text('THEME ENGINE · SKINS'), findsOneWidget);
      expect(find.text('nostalgia, ULTRA.'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Windows Desktop track rows require double-click to play and open context menu on right-click',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final _FakeAudioController audio = _FakeAudioController();
      final _FakeDiscordController discord = _FakeDiscordController(
        supported: true,
      );
      final SettingsStorageService storage = SettingsStorageService(
        storageDirectory: tempDir,
      );
      final LibraryScannerService scanner = LibraryScannerService(
        indexStore: LibraryIndexStore(storageDirectory: tempDir),
      );
      final PlaybackCoordinator coordinator = PlaybackCoordinator(
        audioController: audio,
        discordController: discord,
        scannerService: scanner,
        storageService: storage,
        trackExistsChecker: (_) async => true,
      );

      await tester.pumpWidget(
        DeadwaxApp(
          coordinator: coordinator,
          audioController: audio,
          discordController: discord,
          scannerService: scanner,
          storageService: storage,
          trayService: DesktopTrayService(isSupportedPlatform: false),
          androidStorageService: AndroidStorageService(
            isAndroidPlatform: false,
          ),
          initialSettings: AppSettings.defaults(),
          initialLibrary: _buildSampleLibrary(),
          systemLocale: AppLocale.en,
          isDesktopPlatform: true,
          onPickMusicDirectory: () async => null,
        ),
      );
      await tester.pumpAndSettle();

      // Single click enters album on desktop.
      await tester.tap(
        find.byKey(const ValueKey<String>('shelf-album-frank-ocean::unreleased-misc')),
      );
      await tester.pumpAndSettle();

      final Finder heroTrack = find.text(
        'Hero (feat. Mick Jones, Paul Simonon & Diplo)',
      );

      // Double-click detection uses the real wall clock, so let real time pass
      // between logically separate clicks (tester.pump only advances fake time).
      Future<void> waitRealTime() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 450)),
        );
      }

      // Single click on desktop track row selects it WITHOUT starting playback.
      await tester.tap(heroTrack);
      await tester.pump();
      expect(coordinator.state.playback.hasTrack, isFalse);
      await waitRealTime();

      // Right-click opens Spotify-clean context menu directly under pointer.
      await tester.tap(heroTrack, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Add to Queue'), findsOneWidget);
      // Dismiss context menu.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Double-click starts playback immediately.
      await waitRealTime();
      await tester.tap(heroTrack);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(heroTrack);
      await tester.pumpAndSettle();
      expect(
        coordinator.state.playback.track?.title,
        equals('Hero (feat. Mick Jones, Paul Simonon & Diplo)'),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
