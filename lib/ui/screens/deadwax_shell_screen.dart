import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../services/services.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/theme_engine.dart';
import '../widgets/desktop_window_chrome.dart';
import '../widgets/liner_notes_panel.dart';
import '../widgets/transport_bars.dart';
import '../widgets/up_next_queue_panel.dart';
import 'album_detail_view.dart';
import 'folders_and_settings_views.dart';
import 'now_playing_view.dart';
import 'shelf_view.dart';
import 'skins_gallery_view.dart';

/// Top-level navigation destinations in Deadwax Core.
enum DeadwaxDestination {
  shelf,
  albumDetail,
  tracks,
  upNext,
  nowPlaying,
  skins,
  folders,
  settings,
}

/// Primary responsive shell for Deadwax Core (*Archival Museum*):
/// - Desktop (`>= 960px`): chrome bar + `205px` sidebar + main canvas + `76px` transport bar + keyboard shortcuts + System Tray sync.
/// - Mobile (`< 960px`): header + main canvas + `60px` swipeable mini-player + bottom navigation bar.
class DeadwaxShellScreen extends StatefulWidget {
  const DeadwaxShellScreen({
    required this.coordinator,
    required this.scannerService,
    required this.storageService,
    required this.discordController,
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
  final LibraryScannerService scannerService;
  final SettingsStorageService storageService;
  final DiscordRpcController discordController;
  final DiscordCoverService? discordCoverService;
  final DesktopTrayService trayService;
  final AndroidStorageService androidStorageService;
  final AppSettings initialSettings;
  final LibrarySnapshot initialLibrary;
  final AppLocale systemLocale;
  final bool isDesktopPlatform;
  final Future<String?> Function() onPickMusicDirectory;

  @override
  State<DeadwaxShellScreen> createState() => _DeadwaxShellScreenState();
}

class _DeadwaxShellScreenState extends State<DeadwaxShellScreen>
    with WidgetsBindingObserver {
  late AppSettings _settings;
  late LibrarySnapshot _library;
  late PlaybackCoordinatorState _coordState;
  late DiscordRpcSnapshot _discordState;
  late LibraryScanProgress _scanProgress;
  AndroidStorageAccessState _androidAccess =
      const AndroidStorageAccessState.desktopSupported();
  bool _hadAndroidAllFilesAccess = false;
  bool _dismissedAndroidStorageBanner = false;

  DeadwaxDestination _destination = DeadwaxDestination.shelf;
  DeadwaxDestination _lastNonNowPlayingDestination = DeadwaxDestination.shelf;
  String? _selectedAlbumId;
  NowPlayingTab _nowPlayingTab = NowPlayingTab.tracklist;
  bool _isNowPlayingSidePanelOpen = false;
  final List<({DeadwaxDestination destination, String? albumId})> _navHistory =
      <({DeadwaxDestination destination, String? albumId})>[];
  late final ValueNotifier<PlaybackSnapshot> _livePlaybackNotifier;

  StreamSubscription<PlaybackCoordinatorState>? _coordSub;
  StreamSubscription<DiscordRpcSnapshot>? _discordSub;
  StreamSubscription<void>? _discordCoversSub;
  StreamSubscription<LibraryScanProgress>? _scanSub;
  StreamSubscription<DesktopShellCommand>? _trayCmdSub;
  StreamSubscription<DesktopWindowState>? _windowStateSub;

  DesktopWindowState _windowState = const DesktopWindowState();
  DesktopIntegrationState _desktopIntegration = const DesktopIntegrationState();
  bool _globalKeyboardHandlerAttached = false;
  bool _swallowedSpaceDown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.isDesktopPlatform) {
      HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
      _globalKeyboardHandlerAttached = true;
    }
    _settings = widget.initialSettings;
    _library = widget.initialLibrary;
    _coordState = widget.coordinator.state;
    _livePlaybackNotifier = ValueNotifier<PlaybackSnapshot>(
      _coordState.playback,
    );
    _discordState = widget.discordController.currentSnapshot;
    _scanProgress = widget.scannerService.currentProgress;

    _coordSub = widget.coordinator.stateStream.listen((
      PlaybackCoordinatorState next,
    ) {
      if (!mounted) {
        return;
      }
      final PlaybackCoordinatorState prev = _coordState;
      _livePlaybackNotifier.value = next.playback;

      // Avoid rebuilding the entire shell (and active scroll views) on pure
      // playback position ticks; only the transport bar and synced lyrics listen
      // to `_livePlaybackNotifier`.
      final bool structuralChanged =
          prev.playback.track != next.playback.track ||
          prev.playback.status != next.playback.status ||
          prev.playback.volume != next.playback.volume ||
          prev.playback.errorMessage != next.playback.errorMessage ||
          prev.queue != next.queue ||
          prev.activeLyrics != next.activeLyrics ||
          prev.isLoadingLyrics != next.isLoadingLyrics ||
          prev.unavailableTrackPath != next.unavailableTrackPath;

      if (structuralChanged) {
        setState(() {
          _coordState = next;
        });
      } else {
        _coordState = next;
      }

      // Only update native Windows System Tray when track/status/queue changes
      // (never on playback position ticks).
      if (prev.playback.track?.id != next.playback.track?.id ||
          prev.playback.track?.title != next.playback.track?.title ||
          prev.playback.isPlaying != next.playback.isPlaying ||
          prev.queue.currentIndex != next.queue.currentIndex ||
          prev.queue.length != next.queue.length) {
        _syncTray();
      }
    });

    _discordSub = widget.discordController.snapshotStream.listen((
      DiscordRpcSnapshot next,
    ) {
      if (!mounted) {
        return;
      }
      setState(() {
        _discordState = next;
      });
    });

    _discordCoversSub = widget.discordCoverService?.changesStream.listen((_) {
      if (mounted) {
        setState(() {});
      }
    });

    _scanSub = widget.scannerService.progressStream.listen((
      LibraryScanProgress next,
    ) {
      if (!mounted) {
        return;
      }
      setState(() {
        _scanProgress = next;
      });
    });

    _trayCmdSub = widget.trayService.commandStream.listen(
      _handleDesktopCommand,
    );
    _windowState = widget.trayService.currentWindowState;
    _windowStateSub = widget.trayService.windowStateStream.listen((
      DesktopWindowState next,
    ) {
      if (!mounted || next == _windowState) {
        return;
      }
      setState(() {
        _windowState = next;
      });
    });

    unawaited(
      widget.trayService.setWindowTheme(isDark: _settings.themeMode.isDark),
    );
    if (widget.isDesktopPlatform) {
      unawaited(widget.trayService.queryWindowState());
      unawaited(_refreshDesktopIntegration());
    }
    _syncTray();

    if (widget.androidStorageService.isAndroid) {
      unawaited(_refreshAndroidStorageState(initialCheck: true));
    }

    if (_settings.rootFolders.isNotEmpty && _library.albums.isEmpty) {
      unawaited(_runLibraryScan(forceFullRescan: false));
    }
  }

  @override
  void didUpdateWidget(covariant DeadwaxShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isDesktopPlatform && !_globalKeyboardHandlerAttached) {
      HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
      _globalKeyboardHandlerAttached = true;
    } else if (!widget.isDesktopPlatform && _globalKeyboardHandlerAttached) {
      HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
      _globalKeyboardHandlerAttached = false;
    }
  }

  @override
  void dispose() {
    if (_globalKeyboardHandlerAttached) {
      HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
      _globalKeyboardHandlerAttached = false;
    }
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_coordSub?.cancel());
    unawaited(_discordSub?.cancel());
    unawaited(_discordCoversSub?.cancel());
    unawaited(_scanSub?.cancel());
    unawaited(_trayCmdSub?.cancel());
    unawaited(_windowStateSub?.cancel());
    _livePlaybackNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.androidStorageService.isAndroid) {
      unawaited(_refreshAndroidStorageState(initialCheck: false));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(widget.coordinator.persistSessionNow());
    }
  }

  AppLocale get _activeLocale =>
      _settings.effectiveLocale(widget.systemLocale);
  AppStrings get _strings => AppStrings.of(_activeLocale);
  DeadwaxTokens get _tokens => DeadwaxTokens.fromMode(_settings.themeMode);
  String get _shelfTitle => _strings.resolveShelfTitle(_settings);

  bool get _isScanning => switch (_scanProgress.phase) {
    LibraryScanPhase.discovering ||
    LibraryScanPhase.scanning ||
    LibraryScanPhase.grouping ||
    LibraryScanPhase.saving => true,
    _ => false,
  };

  bool get _canNavigateBack =>
      _navHistory.isNotEmpty || _destination != DeadwaxDestination.shelf;

  void _pushCurrentToHistory() {
    final ({DeadwaxDestination destination, String? albumId}) current = (
      destination: _destination,
      albumId: _selectedAlbumId,
    );
    if (_navHistory.isNotEmpty && _navHistory.last == current) {
      return;
    }
    _navHistory.add(current);
    if (_navHistory.length > 24) {
      _navHistory.removeAt(0);
    }
  }

  void _navigateTo(
    DeadwaxDestination target, {
    String? albumId,
    bool resetHistory = false,
  }) {
    final String? nextAlbumId = target == DeadwaxDestination.albumDetail
        ? (albumId ?? _selectedAlbumId)
        : _selectedAlbumId;
    if (target == _destination && nextAlbumId == _selectedAlbumId) {
      return;
    }
    setState(() {
      if (resetHistory) {
        _navHistory.clear();
      } else {
        _pushCurrentToHistory();
      }
      if (target != DeadwaxDestination.nowPlaying) {
        _lastNonNowPlayingDestination = target;
      }
      _selectedAlbumId = nextAlbumId;
      _destination = target;
    });
  }

  void _openAlbumDetail(Album album) {
    _navigateTo(DeadwaxDestination.albumDetail, albumId: album.id);
  }

  void _handleBackNavigation() {
    if (_navHistory.isNotEmpty) {
      setState(() {
        final ({DeadwaxDestination destination, String? albumId}) prev =
            _navHistory.removeLast();
        _destination = prev.destination;
        _selectedAlbumId = prev.albumId;
        if (prev.destination != DeadwaxDestination.nowPlaying) {
          _lastNonNowPlayingDestination = prev.destination;
        }
      });
      return;
    }
    if (_destination != DeadwaxDestination.shelf) {
      setState(() {
        _destination = DeadwaxDestination.shelf;
        _lastNonNowPlayingDestination = DeadwaxDestination.shelf;
      });
    }
  }

  void _toggleDesktopNowPlaying() {
    setState(() {
      if (_destination == DeadwaxDestination.nowPlaying) {
        _destination = _lastNonNowPlayingDestination;
      } else {
        _lastNonNowPlayingDestination = _destination;
        _isNowPlayingSidePanelOpen = false;
        _destination = DeadwaxDestination.nowPlaying;
      }
    });
  }

  void _openOrToggleDesktopTab(NowPlayingTab tab) {
    setState(() {
      if (_destination == DeadwaxDestination.nowPlaying &&
          _isNowPlayingSidePanelOpen &&
          _nowPlayingTab == tab) {
        _isNowPlayingSidePanelOpen = false;
      } else {
        if (_destination != DeadwaxDestination.nowPlaying) {
          _lastNonNowPlayingDestination = _destination;
        }
        _nowPlayingTab = tab;
        _isNowPlayingSidePanelOpen = true;
        _destination = DeadwaxDestination.nowPlaying;
      }
    });
  }

  Album? _findAlbumById(String? id) {
    if (id == null) {
      return null;
    }
    for (final Album album in _library.albums) {
      if (album.id == id) {
        return album;
      }
    }
    return null;
  }

  Album? _resolveActiveTrackAlbum() {
    final AudioTrack? active =
        _coordState.playback.track ?? _coordState.queue.currentTrack;
    if (active == null) {
      return null;
    }
    for (final Album album in _library.albums) {
      for (final AudioTrack t in album.tracks) {
        if (t.id == active.id) {
          return album;
        }
      }
    }
    final String targetPath = normalizePathSeparators(
      active.filePath,
    ).toLowerCase();
    for (final Album album in _library.albums) {
      for (final AudioTrack t in album.tracks) {
        if (normalizePathSeparators(t.filePath).toLowerCase() == targetPath) {
          return album;
        }
      }
    }
    final String normAlbumTitle = SkinResolver.normalizeKey(active.album);
    if (normAlbumTitle.isNotEmpty) {
      for (final Album album in _library.albums) {
        if (SkinResolver.normalizeKey(album.title) == normAlbumTitle) {
          return album;
        }
      }
    }
    return null;
  }

  void _syncTray() {
    unawaited(
      widget.trayService.syncState(
        playback: _coordState.playback,
        queue: _coordState.queue,
        strings: _strings,
        closeToTray: _settings.closeToTray,
      ),
    );
  }

  Future<void> _handleDesktopCommand(DesktopShellCommand command) async {
    switch (command) {
      case DesktopShellCommand.togglePlayPause:
        await widget.coordinator.togglePlayPause();
      case DesktopShellCommand.play:
        await widget.coordinator.play();
      case DesktopShellCommand.pause:
        await widget.coordinator.pause();
      case DesktopShellCommand.nextTrack:
        await widget.coordinator.skipNext();
      case DesktopShellCommand.previousTrack:
        await widget.coordinator.skipPrevious();
      case DesktopShellCommand.requestQuit:
        await _performCleanDesktopQuit();
    }
  }

  Future<void> _performCleanDesktopQuit() async {
    await widget.coordinator.persistSessionNow();
    await widget.discordController.clearActivity();
    await widget.trayService.quitApplication();
  }

  Future<void> _refreshDesktopIntegration() async {
    final DesktopIntegrationState state =
        await widget.trayService.queryDesktopIntegration();
    if (!mounted) {
      return;
    }
    setState(() {
      _desktopIntegration = state;
    });
  }

  Future<void> _handleToggleDesktopShortcut(bool enabled) async {
    final DesktopIntegrationState next =
        await widget.trayService.setDesktopShortcut(enabled: enabled);
    if (!mounted) {
      return;
    }
    setState(() {
      _desktopIntegration = next;
    });
  }

  Future<void> _handleToggleStartMenuShortcut(bool enabled) async {
    final DesktopIntegrationState next =
        await widget.trayService.setStartMenuShortcut(enabled: enabled);
    if (!mounted) {
      return;
    }
    setState(() {
      _desktopIntegration = next;
    });
  }

  Future<void> _refreshAndroidStorageState({required bool initialCheck}) async {
    final AndroidStorageAccessState access = await widget.androidStorageService
        .getAccessState();
    if (!mounted) {
      return;
    }
    final bool newlyGrantedAllFiles =
        !initialCheck &&
        !_hadAndroidAllFilesAccess &&
        access.hasAllFilesAccess;
    setState(() {
      _androidAccess = access;
      _hadAndroidAllFilesAccess = access.hasAllFilesAccess;
    });

    // When returning from Android Settings after activating "All files access",
    // rescan immediately so `.rtf` liner notes, `.lrc` lyrics, and loose HD
    // covers hidden by Scoped Storage appear right away.
    if (newlyGrantedAllFiles &&
        _settings.rootFolders.isNotEmpty &&
        !_isScanning) {
      await _runLibraryScan(forceFullRescan: true);
    }
  }

  Future<void> _updateSettings(AppSettings next) async {
    setState(() {
      _settings = next;
    });
    await widget.storageService.saveSettings(next);
    _syncTray();
  }

  Future<void> _handleChangeLocale(AppLocale locale) async {
    await _updateSettings(_settings.copyWith(localeOverride: locale));
  }

  Future<void> _handleToggleLocaleQuick() async {
    final AppLocale next = _activeLocale == AppLocale.en
        ? AppLocale.es
        : AppLocale.en;
    await _handleChangeLocale(next);
  }

  Future<void> _handleSetAlbumSkinOverride(
    String albumId,
    AlbumSkinId? skinId,
  ) async {
    final LibrarySnapshot updated = await widget.scannerService.setSkinOverride(
      albumId,
      skinId,
    );
    if (!mounted) {
      return;
    }
    if (updated.albums.isNotEmpty) {
      setState(() {
        _library = updated;
      });
      return;
    }
    // Fallback for in-memory test libraries not yet persisted in index store.
    final List<Album> nextAlbums = _library.albums.map((Album album) {
      if (album.id != albumId) {
        return album;
      }
      final SkinResolutionResult resolved = SkinResolver.resolve(
        albumId: album.id,
        albumTitle: album.title,
        artist: album.artist,
        directOverride: skinId,
      );
      return album.copyWith(
        resolvedSkinId: resolved.skinId,
        isSkinOverridden: resolved.isOverridden,
      );
    }).toList();
    setState(() {
      _library = LibrarySnapshot(
        rootFolders: _library.rootFolders,
        albums: nextAlbums,
        scannedAtMs: _library.scannedAtMs,
        cachedFiles: _library.cachedFiles,
      );
    });
  }

  Future<void> _handleAddMusicFolder() async {
    if (widget.androidStorageService.isAndroid &&
        !_androidAccess.hasMediaAudioAccess) {
      await widget.androidStorageService.requestStorageAccess(
        openAllFilesSettings: false,
      );
      await _refreshAndroidStorageState(initialCheck: true);
    }

    final String? picked = await widget.onPickMusicDirectory();
    if (picked == null || picked.trim().isEmpty) {
      return;
    }

    final AppSettings updated = _settings.addRootFolder(picked);
    await _updateSettings(updated);
    await _runLibraryScan(forceFullRescan: false);
  }

  Future<void> _handleRemoveMusicFolder(String folder) async {
    final AppSettings updated = _settings.removeRootFolder(folder);
    await _updateSettings(updated);
    await _runLibraryScan(forceFullRescan: false);
  }

  Future<void> _runLibraryScan({required bool forceFullRescan}) async {
    final LibrarySnapshot snapshot = await widget.scannerService.scanFolders(
      _settings.rootFolders,
      forceFullRescan: forceFullRescan,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _library = snapshot;
      if (_selectedAlbumId != null &&
          _findAlbumById(_selectedAlbumId) == null) {
        _selectedAlbumId = null;
        if (_destination == DeadwaxDestination.albumDetail) {
          _destination = DeadwaxDestination.shelf;
        }
      }
    });
    await widget.coordinator.reconcileWithLibrary(snapshot);
  }

  Future<void> _handleVolumeChanged(double value) async {
    final double clamped = value.clamp(0.0, 1.0);
    final AppSettings next = _settings.copyWith(
      volume: clamped,
      isMuted: false,
      preMuteVolume: clamped > 0.05 ? clamped : _settings.preMuteVolume,
    );
    setState(() {
      _settings = next;
    });
    await widget.coordinator.setVolume(next.effectiveVolume);
    unawaited(widget.storageService.saveSettings(next));
  }

  Future<void> _handleToggleMute() async {
    final AppSettings next = _settings.toggleMute();
    setState(() {
      _settings = next;
    });
    await widget.coordinator.setVolume(next.effectiveVolume);
    await widget.storageService.saveSettings(next);
  }

  void _showSoberNotice(String message) {
    if (!mounted) {
      return;
    }
    final DeadwaxTokens tokens = _tokens;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: tokens.bgElevated,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(2)),
            side: BorderSide(color: tokens.borderHairline),
          ),
          content: Text(
            message,
            style: tokens.mono(size: 11, color: tokens.inkPrimary),
          ),
        ),
      );
  }

  bool _isTextInputFocused() {
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    final BuildContext? ctx = primary?.context;
    if (ctx == null) {
      return false;
    }
    if (ctx.widget is EditableText) {
      return true;
    }
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _handleGlobalKeyEvent(KeyEvent event) {
    if (!mounted || !widget.isDesktopPlatform) {
      return false;
    }

    final LogicalKeyboardKey key = event.logicalKey;

    // Swallow the matching KeyRepeat/KeyUp after we handled a Space KeyDown so
    // any previously focused button/switch never re-triggers on key release.
    if (key == LogicalKeyboardKey.space && _swallowedSpaceDown) {
      if (event is KeyUpEvent) {
        _swallowedSpaceDown = false;
      }
      return true;
    }

    if (_isTextInputFocused()) {
      return false;
    }

    // Never intercept OS window-management or browser-style modifier combos
    // such as Alt+Space or Win+ArrowLeft/Right.
    if (HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return false;
    }

    final bool isDown = event is KeyDownEvent;
    final bool isRepeat = event is KeyRepeatEvent;
    if (!isDown && !isRepeat) {
      return false;
    }

    final bool ctrl = HardwareKeyboard.instance.isControlPressed;

    if (key == LogicalKeyboardKey.space && !ctrl) {
      if (isDown) {
        _swallowedSpaceDown = true;
        unawaited(widget.coordinator.togglePlayPause());
      }
      return true;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (ctrl) {
        if (isDown) {
          unawaited(widget.coordinator.skipPrevious());
        }
      } else {
        unawaited(
          widget.coordinator.seekRelative(const Duration(seconds: -5)),
        );
      }
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (ctrl) {
        if (isDown) {
          unawaited(widget.coordinator.skipNext());
        }
      } else {
        unawaited(widget.coordinator.seekRelative(const Duration(seconds: 5)));
      }
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp && !ctrl) {
      unawaited(_handleVolumeChanged(_settings.volume + 0.05));
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown && !ctrl) {
      unawaited(_handleVolumeChanged(_settings.volume - 0.05));
      return true;
    }
    if (key == LogicalKeyboardKey.keyM && !ctrl) {
      if (isDown) {
        unawaited(_handleToggleMute());
      }
      return true;
    }

    return false;
  }

  void _openMobileNowPlayingModal() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (
          BuildContext routeContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return StreamBuilder<PlaybackCoordinatorState>(
            stream: widget.coordinator.stateStream,
            initialData: widget.coordinator.state,
            builder: (
              BuildContext context,
              AsyncSnapshot<PlaybackCoordinatorState> snap,
            ) {
              final PlaybackCoordinatorState live =
                  snap.data ?? widget.coordinator.state;
              final Album? liveAlbum = _resolveAlbumForState(live);
              return MobileNowPlayingScreen(
                playback: live.playback,
                queue: live.queue,
                activeAlbum: liveAlbum,
                activeLyrics: live.activeLyrics,
                isLoadingLyrics: live.isLoadingLyrics,
                artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
                tokens: _tokens,
                strings: _strings,
                onClose: () => Navigator.of(routeContext).pop(),
                onTogglePlayPause: () =>
                    unawaited(widget.coordinator.togglePlayPause()),
                onSkipPrevious: () =>
                    unawaited(widget.coordinator.skipPrevious()),
                onSkipNext: () => unawaited(widget.coordinator.skipNext()),
                onToggleShuffle: () =>
                    unawaited(widget.coordinator.toggleShuffle()),
                onCycleRepeat: () =>
                    unawaited(widget.coordinator.cycleRepeatMode()),
                onSeekToMs: (int ms) => unawaited(
                  widget.coordinator.seek(Duration(milliseconds: ms)),
                ),
                onJumpToQueueIndex: (int idx) =>
                    unawaited(widget.coordinator.jumpToQueueIndex(idx)),
                onReorderQueue: (int oldIdx, int newIdx) =>
                    unawaited(widget.coordinator.reorderQueue(oldIdx, newIdx)),
                onRemoveQueueAt: (int idx) =>
                    unawaited(widget.coordinator.removeQueueAt(idx)),
                onClearUserQueue: () =>
                    unawaited(widget.coordinator.clearUserQueue()),
                onAddToQueue: (AudioTrack track) {
                  unawaited(widget.coordinator.addToQueue(track));
                  _showSoberNotice(_strings.addedToQueueNotice);
                },
              );
            },
          );
        },
        transitionsBuilder: (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<Offset> offset = Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          );
          return SlideTransition(position: offset, child: child);
        },
      ),
    );
  }

  Album? _resolveAlbumForState(PlaybackCoordinatorState targetState) {
    final AudioTrack? track =
        targetState.playback.track ?? targetState.queue.currentTrack;
    if (track == null) {
      return null;
    }
    for (final Album album in _library.albums) {
      for (final AudioTrack t in album.tracks) {
        if (t.id == track.id) {
          return album;
        }
      }
    }
    final String lowerPath = normalizePathSeparators(
      track.filePath,
    ).toLowerCase();
    for (final Album album in _library.albums) {
      for (final AudioTrack t in album.tracks) {
        if (normalizePathSeparators(t.filePath).toLowerCase() == lowerPath) {
          return album;
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = _tokens;
    final AppStrings strings = _strings;

    return Theme(
      data: ThemeData(
        brightness: tokens.isDark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: tokens.bgCanvas,
        fontFamily: DeadwaxTokens.uiFontFamily,
        colorScheme: tokens.isDark
            ? ColorScheme.dark(
                surface: tokens.bgSurface,
                primary: tokens.accentPrimary,
                onPrimary: tokens.accentInverse,
                secondary: tokens.inkSecondary,
                error: tokens.stateError,
              )
            : ColorScheme.light(
                surface: tokens.bgSurface,
                primary: tokens.accentPrimary,
                onPrimary: tokens.accentInverse,
                secondary: tokens.inkSecondary,
                error: tokens.stateError,
              ),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(
            mouseCursor: WidgetStateProperty.resolveWith<MouseCursor>((
              Set<WidgetState> states,
            ) {
              return states.contains(WidgetState.disabled)
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click;
            }),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: ButtonStyle(
            mouseCursor: WidgetStateProperty.resolveWith<MouseCursor>((
              Set<WidgetState> states,
            ) {
              return states.contains(WidgetState.disabled)
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click;
            }),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: ButtonStyle(
            mouseCursor: WidgetStateProperty.resolveWith<MouseCursor>((
              Set<WidgetState> states,
            ) {
              return states.contains(WidgetState.disabled)
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click;
            }),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(
            mouseCursor: WidgetStateProperty.resolveWith<MouseCursor>((
              Set<WidgetState> states,
            ) {
              return states.contains(WidgetState.disabled)
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click;
            }),
          ),
        ),
        scrollbarTheme: ScrollbarThemeData(
          interactive: true,
          radius: Radius.zero,
          thickness: WidgetStateProperty.resolveWith<double>((
            Set<WidgetState> states,
          ) {
            return states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.dragged)
                ? 8.0
                : 5.0;
          }),
          thumbColor: WidgetStateProperty.resolveWith<Color>((
            Set<WidgetState> states,
          ) {
            if (states.contains(WidgetState.dragged)) {
              return tokens.inkPrimary.withValues(alpha: 0.72);
            }
            if (states.contains(WidgetState.hovered)) {
              return tokens.inkSecondary.withValues(alpha: 0.85);
            }
            return tokens.inkMuted.withValues(alpha: 0.55);
          }),
          trackColor: WidgetStateProperty.resolveWith<Color>((
            Set<WidgetState> states,
          ) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.dragged)) {
              return tokens.bgElevated.withValues(alpha: 0.45);
            }
            return Colors.transparent;
          }),
        ),
        useMaterial3: true,
      ),
      child: PopScope(
        canPop: !_canNavigateBack,
        onPopInvokedWithResult: (bool didPop, Object? _) {
          if (!didPop) {
            _handleBackNavigation();
          }
        },
        child: TickerMode(
          // Pause all UI animation tickers (cassette reels, marquee, etc.)
          // while Deadwax is hidden in the Windows System Tray so background
          // playback keeps CPU/GPU overhead near zero.
          enabled: !(widget.isDesktopPlatform && _windowState.isHidden),
          child: Scaffold(
            backgroundColor: tokens.bgCanvas,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  // Guard against degenerate OS minimize/transition viewports
                  // (e.g. 0x0 or tiny Win32 taskbar minimize frames).
                  if (constraints.maxWidth < 200 ||
                      constraints.maxHeight < 200) {
                    return const SizedBox.shrink();
                  }
                  final bool isDesktopWide = constraints.maxWidth >= 960;
                  if (isDesktopWide) {
                    return _buildDesktopLayout(tokens, strings);
                  }
                  return _buildMobileLayout(tokens, strings);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  DeadwaxTokens _resolveDesktopTransportTokens(DeadwaxTokens coreTokens) {
    if (_destination == DeadwaxDestination.nowPlaying) {
      final Album? activeAlbum =
          _resolveActiveTrackAlbum() ?? _findAlbumById(_selectedAlbumId);
      return ThemeEngine.resolveTokensForAlbum(
        activeAlbum,
        coreMode: _settings.themeMode,
        artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
      ).tokens;
    }
    if (_destination == DeadwaxDestination.albumDetail) {
      final Album? selectedAlbum = _findAlbumById(_selectedAlbumId);
      return ThemeEngine.resolveTokensForAlbum(
        selectedAlbum,
        coreMode: _settings.themeMode,
        artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
      ).tokens;
    }
    return coreTokens;
  }

  Widget _buildDesktopLayout(DeadwaxTokens tokens, AppStrings strings) {
    final DeadwaxTokens transportTokens = _resolveDesktopTransportTokens(
      tokens,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeaderBar(tokens, strings, isWide: true),
        Container(height: 1, color: tokens.borderHairline),
        ScanProgressInlineBar(
          progress: _scanProgress,
          tokens: tokens,
          strings: strings,
        ),
        if (_coordState.hasUnavailableWarning)
          UnavailableTrackInlineBanner(
            missingPath: _coordState.unavailableTrackPath!,
            tokens: tokens,
            strings: strings,
            onRescan: () => unawaited(_runLibraryScan(forceFullRescan: false)),
            onSkip: () {
              widget.coordinator.dismissUnavailableWarning();
              unawaited(widget.coordinator.skipNext());
            },
            onDismiss: widget.coordinator.dismissUnavailableWarning,
          ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildDesktopSidebar(tokens, strings),
              Container(width: 1, color: tokens.borderHairline),
              Expanded(
                child: _buildMainContentArea(
                  tokens,
                  strings,
                  isDesktopWide: true,
                ),
              ),
            ],
          ),
        ),
        ValueListenableBuilder<PlaybackSnapshot>(
          valueListenable: _livePlaybackNotifier,
          builder: (BuildContext _, PlaybackSnapshot livePlayback, Widget? _) {
            return DesktopTransportBar(
              playback: livePlayback,
              queue: _coordState.queue,
              isMuted: _settings.isMuted,
              effectiveVolume: _settings.effectiveVolume,
              isNowPlayingOpen: _destination == DeadwaxDestination.nowPlaying,
              isSidePanelOpen: _isNowPlayingSidePanelOpen,
              activeNowPlayingTab: _nowPlayingTab,
              tokens: transportTokens,
              strings: strings,
              onToggleNowPlaying: _toggleDesktopNowPlaying,
              onOpenTab: _openOrToggleDesktopTab,
              onTogglePlayPause: () =>
                  unawaited(widget.coordinator.togglePlayPause()),
              onSkipPrevious: () =>
                  unawaited(widget.coordinator.skipPrevious()),
              onSkipNext: () => unawaited(widget.coordinator.skipNext()),
              onToggleShuffle: () =>
                  unawaited(widget.coordinator.toggleShuffle()),
              onCycleRepeat: () =>
                  unawaited(widget.coordinator.cycleRepeatMode()),
              onSeekToMs: (int ms) => unawaited(
                widget.coordinator.seek(Duration(milliseconds: ms)),
              ),
              onVolumeChanged: (double v) =>
                  unawaited(_handleVolumeChanged(v)),
              onToggleMute: () => unawaited(_handleToggleMute()),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMobileLayout(DeadwaxTokens tokens, AppStrings strings) {
    final DeadwaxDestination mobileDest =
        _destination == DeadwaxDestination.nowPlaying
        ? DeadwaxDestination.shelf
        : _destination;
    final bool showAndroidLimitedBanner =
        widget.androidStorageService.isAndroid &&
        !_androidAccess.hasAllFilesAccess &&
        !_dismissedAndroidStorageBanner &&
        _settings.rootFolders.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeaderBar(tokens, strings, isWide: false),
        Container(height: 1, color: tokens.borderHairline),
        ScanProgressInlineBar(
          progress: _scanProgress,
          tokens: tokens,
          strings: strings,
        ),
        if (showAndroidLimitedBanner)
          AndroidLimitedAccessInlineBanner(
            tokens: tokens,
            strings: strings,
            onGrantAccess: () async {
              await widget.androidStorageService.requestStorageAccess();
              await _refreshAndroidStorageState(initialCheck: false);
            },
            onDismiss: () =>
                setState(() => _dismissedAndroidStorageBanner = true),
          ),
        if (_coordState.hasUnavailableWarning)
          UnavailableTrackInlineBanner(
            missingPath: _coordState.unavailableTrackPath!,
            tokens: tokens,
            strings: strings,
            onRescan: () => unawaited(_runLibraryScan(forceFullRescan: false)),
            onSkip: () {
              widget.coordinator.dismissUnavailableWarning();
              unawaited(widget.coordinator.skipNext());
            },
            onDismiss: widget.coordinator.dismissUnavailableWarning,
          ),
        Expanded(
          child: _buildMainContentArea(
            tokens,
            strings,
            isDesktopWide: false,
            overrideDestination: mobileDest,
          ),
        ),
        ValueListenableBuilder<PlaybackSnapshot>(
          valueListenable: _livePlaybackNotifier,
          builder: (BuildContext _, PlaybackSnapshot livePlayback, Widget? _) {
            return MobileMiniPlayerBar(
              playback: livePlayback,
              queue: _coordState.queue,
              tokens: tokens,
              strings: strings,
              onExpand: _openMobileNowPlayingModal,
              onTogglePlayPause: () =>
                  unawaited(widget.coordinator.togglePlayPause()),
              onSkipNext: () => unawaited(widget.coordinator.skipNext()),
            );
          },
        ),
        _buildMobileBottomNav(tokens, strings, mobileDest),
      ],
    );
  }

  Widget _buildTopHeaderBar(
    DeadwaxTokens tokens,
    AppStrings strings, {
    required bool isWide,
  }) {
    return DeadwaxTopChromeBar(
      tokens: tokens,
      strings: strings,
      activeLocale: _activeLocale,
      isDesktopPlatform: widget.isDesktopPlatform,
      isWideLayout: isWide,
      isWindowMaximized: _windowState.isMaximized,
      onToggleLocale: _handleToggleLocaleQuick,
      onStartWindowDrag: () => unawaited(widget.trayService.startWindowDrag()),
      onStartWindowResize: (String edge) =>
          unawaited(widget.trayService.startWindowResize(edge)),
      onMinimizeWindow: () => unawaited(widget.trayService.minimizeWindow()),
      onToggleMaximizeWindow: () =>
          unawaited(widget.trayService.toggleMaximizeWindow()),
      onCloseWindow: () => unawaited(widget.trayService.closeWindow()),
    );
  }

  Widget _buildDesktopSidebar(DeadwaxTokens tokens, AppStrings strings) {
    final bool shelfActive =
        _destination == DeadwaxDestination.shelf ||
        _destination == DeadwaxDestination.albumDetail;
    final bool discordLive =
        _discordState.status == DiscordRpcStatus.connected;

    return Container(
      width: 205,
      color: tokens.bgSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 12),
          _SidebarNavItem(
            key: const Key('nav-shelf'),
            label: _shelfTitle,
            badge: _library.albumCount > 0
                ? _library.albumCount.toString()
                : null,
            icon: Icons.grid_view_outlined,
            selected: shelfActive,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.shelf),
          ),
          _SidebarNavItem(
            key: const Key('nav-tracks'),
            label: strings.navTracks,
            badge: _library.totalTrackCount > 0
                ? _library.totalTrackCount.toString()
                : null,
            icon: Icons.queue_music_outlined,
            selected: _destination == DeadwaxDestination.tracks,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.tracks),
          ),
          _SidebarNavItem(
            key: const Key('nav-up-next'),
            label: strings.navUpNext,
            badge: _coordState.queue.upNextEntries.isNotEmpty
                ? _coordState.queue.upNextEntries.length.toString()
                : null,
            icon: Icons.playlist_play,
            selected: _destination == DeadwaxDestination.upNext,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.upNext),
          ),
          _SidebarNavItem(
            key: const Key('nav-now-playing'),
            label: strings.navNowPlaying,
            icon: Icons.album_outlined,
            selected: _destination == DeadwaxDestination.nowPlaying,
            tokens: tokens,
            onTap: () {
              setState(() {
                _isNowPlayingSidePanelOpen = false;
              });
              _navigateTo(DeadwaxDestination.nowPlaying);
            },
          ),
          _SidebarNavItem(
            key: const Key('nav-skins'),
            label: strings.navSkins,
            badge: () {
              final int count = _library.albums
                  .where(
                    (Album a) => ThemeEngine.activeSpecForAlbum(
                      a,
                      artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
                    ).id.isArtisanal,
                  )
                  .length;
              return count > 0 ? count.toString() : null;
            }(),
            icon: Icons.layers_outlined,
            selected: _destination == DeadwaxDestination.skins,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.skins),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(height: 1, color: tokens.borderHairline),
          ),
          _SidebarNavItem(
            key: const Key('nav-folders'),
            label: strings.navFolders,
            badge: _settings.rootFolders.isNotEmpty
                ? _settings.rootFolders.length.toString()
                : null,
            icon: Icons.folder_outlined,
            selected: _destination == DeadwaxDestination.folders,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.folders),
          ),
          _SidebarNavItem(
            key: const Key('nav-settings'),
            label: strings.navSettings,
            icon: Icons.tune,
            selected: _destination == DeadwaxDestination.settings,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.settings),
          ),
          const Spacer(),
          Container(height: 1, color: tokens.borderHairline),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: discordLive ? tokens.stateLive : tokens.inkMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'DISCORD RPC',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.mono(
                          size: 9.5,
                          color: tokens.inkSecondary,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: tokens.stateLive,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'LIBMPV · ${strings.gaplessBadge}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.mono(
                          size: 9.5,
                          color: tokens.inkMuted,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileBottomNav(
    DeadwaxTokens tokens,
    AppStrings strings,
    DeadwaxDestination current,
  ) {
    final bool shelfSelected =
        current == DeadwaxDestination.shelf ||
        current == DeadwaxDestination.albumDetail;

    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(
          top: BorderSide(color: tokens.borderHairline),
        ),
      ),
      child: Row(
        children: <Widget>[
          _MobileNavButton(
            key: const Key('mobile-nav-shelf'),
            label: _shelfTitle,
            icon: Icons.grid_view_outlined,
            selected: shelfSelected,
            tokens: tokens,
            onTap: () => _navigateTo(
              DeadwaxDestination.shelf,
              resetHistory: true,
            ),
          ),
          _MobileNavButton(
            key: const Key('mobile-nav-tracks'),
            label: strings.navTracks,
            icon: Icons.queue_music_outlined,
            selected: current == DeadwaxDestination.tracks,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.tracks),
          ),
          _MobileNavButton(
            key: const Key('mobile-nav-folders'),
            label: strings.navFolders,
            icon: Icons.folder_outlined,
            selected: current == DeadwaxDestination.folders,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.folders),
          ),
          _MobileNavButton(
            key: const Key('mobile-nav-settings'),
            label: strings.navSettings,
            icon: Icons.tune,
            selected:
                current == DeadwaxDestination.settings ||
                current == DeadwaxDestination.skins,
            tokens: tokens,
            onTap: () => _navigateTo(DeadwaxDestination.settings),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContentArea(
    DeadwaxTokens tokens,
    AppStrings strings, {
    required bool isDesktopWide,
    DeadwaxDestination? overrideDestination,
  }) {
    final DeadwaxDestination target = overrideDestination ?? _destination;
    final AudioTrack? activeTrack =
        _coordState.playback.track ?? _coordState.queue.currentTrack;
    final Album? activeAlbum = _resolveActiveTrackAlbum();

    switch (target) {
      case DeadwaxDestination.shelf:
        return ShelfView(
          shelfTitle: _shelfTitle,
          albums: _library.albums,
          isScanning: _isScanning,
          artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
          tokens: tokens,
          strings: strings,
          activeAlbumId: activeAlbum?.id,
          onSelectAlbum: _openAlbumDetail,
          onPlayAlbum: (Album album) {
            unawaited(widget.coordinator.playAlbum(album));
          },
          onAddMusicFolder: () => unawaited(_handleAddMusicFolder()),
        );

      case DeadwaxDestination.albumDetail:
        final Album? selected = _findAlbumById(_selectedAlbumId);
        if (selected == null) {
          return ShelfView(
            shelfTitle: _shelfTitle,
            albums: _library.albums,
            isScanning: _isScanning,
            artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
            tokens: tokens,
            strings: strings,
            activeAlbumId: activeAlbum?.id,
            onSelectAlbum: _openAlbumDetail,
            onPlayAlbum: (Album album) =>
                unawaited(widget.coordinator.playAlbum(album)),
            onAddMusicFolder: () => unawaited(_handleAddMusicFolder()),
          );
        }
        return AlbumDetailView(
          album: selected,
          backLabel: _shelfTitle,
          activeTrackId: activeTrack?.id,
          isPlaying: _coordState.playback.isPlaying,
          isDesktopPlatform: widget.isDesktopPlatform,
          artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
          tokens: tokens,
          strings: strings,
          onBack: _handleBackNavigation,
          onPlayAlbum: () => unawaited(widget.coordinator.playAlbum(selected)),
          onShuffleAlbum: () => unawaited(
            widget.coordinator.playAlbum(selected, shuffle: true),
          ),
          onAddAlbumToQueue: () {
            unawaited(widget.coordinator.addAlbumToQueue(selected));
            _showSoberNotice(strings.addedToQueueNotice);
          },
          onPlayTrackAtIndex: (int idx) => unawaited(
            widget.coordinator.playAlbum(selected, startTrackIndex: idx),
          ),
          onAddToQueue: (AudioTrack track) {
            unawaited(widget.coordinator.addToQueue(track));
            _showSoberNotice(strings.addedToQueueNotice);
          },
          onOpenLinerNotes: () =>
              _openAlbumLinerNotes(selected, isDesktopWide: isDesktopWide),
        );

      case DeadwaxDestination.tracks:
        return AllTracksCatalogView(
          albums: _library.albums,
          activeTrackId: activeTrack?.id,
          isPlaying: _coordState.playback.isPlaying,
          isDesktopPlatform: widget.isDesktopPlatform,
          tokens: tokens,
          strings: strings,
          onPlayFromList: (List<AudioTrack> tracks, int index) => unawaited(
            widget.coordinator.playTracks(tracks, startIndex: index),
          ),
          onAddToQueue: (AudioTrack track) {
            unawaited(widget.coordinator.addToQueue(track));
            _showSoberNotice(strings.addedToQueueNotice);
          },
          onOpenAlbum: _openAlbumDetail,
        );

      case DeadwaxDestination.upNext:
        return UpNextQueuePanel(
          queue: _coordState.queue,
          isPlaying: _coordState.playback.isPlaying,
          isDesktopPlatform: widget.isDesktopPlatform,
          tokens: tokens,
          strings: strings,
          onJumpToIndex: (int idx) =>
              unawaited(widget.coordinator.jumpToQueueIndex(idx)),
          onReorder: (int oldIdx, int newIdx) =>
              unawaited(widget.coordinator.reorderQueue(oldIdx, newIdx)),
          onRemoveAt: (int idx) =>
              unawaited(widget.coordinator.removeQueueAt(idx)),
          onClearUserQueue: () =>
              unawaited(widget.coordinator.clearUserQueue()),
          onAddToQueue: (AudioTrack track) {
            unawaited(widget.coordinator.addToQueue(track));
            _showSoberNotice(strings.addedToQueueNotice);
          },
        );

      case DeadwaxDestination.nowPlaying:
        final Album? contextAlbum =
            activeAlbum ?? _findAlbumById(_selectedAlbumId);
        return DesktopNowPlayingView(
          playback: _coordState.playback,
          playbackListenable: _livePlaybackNotifier,
          queue: _coordState.queue,
          activeAlbum: contextAlbum,
          activeLyrics: _coordState.activeLyrics,
          isLoadingLyrics: _coordState.isLoadingLyrics,
          selectedTab: _nowPlayingTab,
          isSidePanelOpen: _isNowPlayingSidePanelOpen,
          isDesktopPlatform: widget.isDesktopPlatform,
          artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
          tokens: tokens,
          strings: strings,
          onSelectTab: (NowPlayingTab tab) =>
              setState(() => _nowPlayingTab = tab),
          onSetSidePanelOpen: (bool open) =>
              setState(() => _isNowPlayingSidePanelOpen = open),
          onOpenAlbumDetail: _openAlbumDetail,
          onPlayAlbumTrackAt: (int idx) {
            if (contextAlbum != null) {
              unawaited(
                widget.coordinator.playAlbum(
                  contextAlbum,
                  startTrackIndex: idx,
                ),
              );
            }
          },
          onAddToQueue: (AudioTrack track) {
            unawaited(widget.coordinator.addToQueue(track));
            _showSoberNotice(strings.addedToQueueNotice);
          },
          onSeekToMs: (int ms) => unawaited(
            widget.coordinator.seek(Duration(milliseconds: ms)),
          ),
          onJumpToQueueIndex: (int idx) =>
              unawaited(widget.coordinator.jumpToQueueIndex(idx)),
          onReorderQueue: (int oldIdx, int newIdx) =>
              unawaited(widget.coordinator.reorderQueue(oldIdx, newIdx)),
          onRemoveQueueAt: (int idx) =>
              unawaited(widget.coordinator.removeQueueAt(idx)),
          onClearUserQueue: () =>
              unawaited(widget.coordinator.clearUserQueue()),
        );

      case DeadwaxDestination.skins:
        return SkinsGalleryView(
          albums: _library.albums,
          coreMode: _settings.themeMode,
          artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
          tokens: tokens,
          strings: strings,
          onOpenAlbum: _openAlbumDetail,
          onPlayAlbum: (Album album) =>
              unawaited(widget.coordinator.playAlbum(album)),
          onBack: isDesktopWide ? null : _handleBackNavigation,
        );

      case DeadwaxDestination.folders:
        return FoldersManagerView(
          rootFolders: _settings.rootFolders,
          isScanning: _isScanning,
          isAndroidPlatform: widget.androidStorageService.isAndroid,
          androidStorageState: _androidAccess,
          tokens: tokens,
          strings: strings,
          onAddFolder: () => unawaited(_handleAddMusicFolder()),
          onRemoveFolder: (String folder) =>
              unawaited(_handleRemoveMusicFolder(folder)),
          onRescan: () => unawaited(_runLibraryScan(forceFullRescan: false)),
          onForceFullRescan: () =>
              unawaited(_runLibraryScan(forceFullRescan: true)),
          onRequestAndroidStorage: () async {
            await widget.androidStorageService.requestStorageAccess();
            await _refreshAndroidStorageState(initialCheck: false);
          },
        );

      case DeadwaxDestination.settings:
        return SettingsView(
          settings: _settings,
          albums: _library.albums,
          activeLocale: _activeLocale,
          isDesktopPlatform: widget.isDesktopPlatform,
          discordSnapshot: _discordState,
          playbackSnapshot: _coordState.playback,
          discordCoverService: widget.discordCoverService,
          tokens: tokens,
          strings: strings,
          onChangeShelfPreset: (ShelfTitlePreset preset) => unawaited(
            _updateSettings(_settings.copyWith(shelfTitlePreset: preset)),
          ),
          onApplyCustomShelfTitle: (String rawTitle) => unawaited(
            _updateSettings(
              _settings.copyWith(
                shelfTitlePreset: ShelfTitlePreset.custom,
                customShelfTitle: rawTitle,
                clearCustomShelfTitle: rawTitle.trim().isEmpty,
              ),
            ),
          ),
          onChangeLocale: (AppLocale loc) =>
              unawaited(_handleChangeLocale(loc)),
          onToggleArtisanalSkins: (bool enabled) => unawaited(
            _updateSettings(_settings.copyWith(artisanalSkinsEnabled: enabled)),
          ),
          onSetAlbumSkinOverride: _handleSetAlbumSkinOverride,
          onOpenSkinsCatalog: () => _navigateTo(DeadwaxDestination.skins),
          onOpenAlbum: _openAlbumDetail,
          onChangeCloseToTray: (bool enabled) => unawaited(
            _updateSettings(_settings.copyWith(closeToTray: enabled)),
          ),
          onHideToTrayNow: () => unawaited(widget.trayService.hideToTray()),
          desktopIntegration: _desktopIntegration,
          onToggleDesktopShortcut: (bool enabled) =>
              unawaited(_handleToggleDesktopShortcut(enabled)),
          onToggleStartMenuShortcut: (bool enabled) =>
              unawaited(_handleToggleStartMenuShortcut(enabled)),
          onOpenInstallDirectory: () =>
              unawaited(widget.trayService.openInstallDirectory()),
          onToggleDiscordEnabled: (bool enabled) async {
            await widget.discordController.setEnabled(enabled);
            await _updateSettings(
              _settings.copyWith(discordRpcEnabled: enabled),
            );
          },
          onApplyDiscordAppId: (String rawId) async {
            final String trimmed = rawId.trim();
            await widget.discordController.setClientId(trimmed);
            await _updateSettings(
              _settings.copyWith(
                discordAppId: trimmed,
                clearDiscordAppId: trimmed.isEmpty,
              ),
            );
          },
          onSaveDiscordCover: (String albumId, String? rawValue) async {
            final DiscordCoverService? service = widget.discordCoverService;
            if (service == null) {
              return false;
            }
            return service.setManualCover(albumId, rawValue);
          },
          onDiscordManualSync: () => unawaited(
            widget.discordController.sendManualHeartbeat(_coordState.playback),
          ),
          onDiscordClear: () =>
              unawaited(widget.discordController.clearActivity()),
        );
    }
  }

  void _openAlbumLinerNotes(
    Album album, {
    required bool isDesktopWide,
  }) {
    final Album? activeAlbum = _resolveActiveTrackAlbum();
    if (isDesktopWide &&
        (activeAlbum == null || activeAlbum.id == album.id)) {
      setState(() {
        if (_destination != DeadwaxDestination.nowPlaying) {
          _lastNonNowPlayingDestination = _destination;
        }
        _selectedAlbumId = album.id;
        _nowPlayingTab = NowPlayingTab.linerNotes;
        _isNowPlayingSidePanelOpen = true;
        _destination = DeadwaxDestination.nowPlaying;
      });
      return;
    }

    final DeadwaxTokens tokens = ThemeEngine.resolveTokensForAlbum(
      album,
      coreMode: _settings.themeMode,
      artisanalSkinsEnabled: _settings.artisanalSkinsEnabled,
    ).tokens;
    final AppStrings strings = _strings;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.bgSurface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: tokens.borderHairline),
      ),
      builder: (BuildContext sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.82,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          strings.tabLinerNotes,
                          style: tokens.mono(
                            size: 12,
                            weight: FontWeight.w600,
                            color: tokens.inkPrimary,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: Icon(
                          Icons.close,
                          size: 20,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 1, color: tokens.borderHairline),
                Expanded(
                  child: LinerNotesPanel(
                    linerNotes: album.linerNotes,
                    albumTitle: album.title,
                    tokens: tokens,
                    strings: strings,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.tokens,
    required this.onTap,
    this.badge,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? tokens.bgElevated : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? tokens.accentPrimary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              icon,
              size: 17,
              color: selected ? tokens.inkPrimary : tokens.inkSecondary,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.mono(
                  size: 11,
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? tokens.inkPrimary : tokens.inkSecondary,
                  letterSpacing: 0.9,
                ),
              ),
            ),
            if (badge != null)
              Text(
                badge!,
                style: tokens.mono(
                  size: 10,
                  color: selected ? tokens.inkPrimary : tokens.inkMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MobileNavButton extends StatelessWidget {
  const _MobileNavButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.tokens,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 19,
              color: selected ? tokens.inkPrimary : tokens.inkMuted,
            ),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.mono(
                  size: 9,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? tokens.inkPrimary : tokens.inkMuted,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
