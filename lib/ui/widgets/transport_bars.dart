import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../core/core.dart';
import '../../services/services.dart';
import '../screens/now_playing_view.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/album_skin.dart';
import 'album_artwork_view.dart';

/// Discreet non-blocking top scan progress indicator (`DESIGN.md` section 6).
class ScanProgressInlineBar extends StatelessWidget {
  const ScanProgressInlineBar({
    required this.progress,
    required this.tokens,
    required this.strings,
    super.key,
  });

  final LibraryScanProgress progress;
  final DeadwaxTokens tokens;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final bool active = switch (progress.phase) {
      LibraryScanPhase.discovering ||
      LibraryScanPhase.scanning ||
      LibraryScanPhase.grouping ||
      LibraryScanPhase.saving => true,
      LibraryScanPhase.idle ||
      LibraryScanPhase.completed ||
      LibraryScanPhase.error => false,
    };
    if (!active) {
      return const SizedBox.shrink();
    }

    final String label = switch (progress.phase) {
      LibraryScanPhase.discovering => strings.scanDiscovering,
      LibraryScanPhase.scanning => strings.formatScanningFiles(
        progress.scannedFiles,
        progress.totalFiles,
      ),
      LibraryScanPhase.grouping => strings.scanGrouping,
      LibraryScanPhase.saving => strings.scanSaving,
      _ => '',
    };

    return Container(
      color: tokens.bgElevated,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: tokens.stateLive,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: tokens.mono(
                    size: 10.5,
                    weight: FontWeight.w600,
                    color: tokens.inkPrimary,
                  ),
                ),
                if (progress.currentFolder != null) ...<Widget>[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      progress.currentFolder!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: tokens.mono(size: 10, color: tokens.inkMuted),
                    ),
                  ),
                ],
              ],
            ),
          ),
          LinearProgressIndicator(
            minHeight: 2,
            value:
                progress.phase == LibraryScanPhase.scanning &&
                    progress.totalFiles > 0
                ? progress.progress
                : null,
            backgroundColor: tokens.borderHairline,
            color: tokens.accentPrimary,
          ),
        ],
      ),
    );
  }
}

/// Discreet inline Android notice prompting for "All files access" when
/// limited Scoped Storage hides `.rtf` liner notes, `.lrc` lyrics, and covers.
class AndroidLimitedAccessInlineBanner extends StatelessWidget {
  const AndroidLimitedAccessInlineBanner({
    required this.tokens,
    required this.strings,
    required this.onGrantAccess,
    required this.onDismiss,
    super.key,
  });

  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onGrantAccess;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: tokens.bgSurface,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: tokens.stateWarn, width: 2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  strings.androidStorageExplanation,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.ui(size: 12, color: tokens.inkSecondary),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onGrantAccess,
                child: Text(
                  strings.grantAndroidStorageButton,
                  style: tokens.mono(
                    size: 10,
                    weight: FontWeight.w600,
                    color: tokens.stateWarn,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close,
                  size: 16,
                  color: tokens.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Discreet inline missing-file banner (`SPEC.md` Rule 10 & `DESIGN.md` 6).
class UnavailableTrackInlineBanner extends StatelessWidget {
  const UnavailableTrackInlineBanner({
    required this.missingPath,
    required this.tokens,
    required this.strings,
    required this.onRescan,
    required this.onSkip,
    required this.onDismiss,
    super.key,
  });

  final String missingPath;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onRescan;
  final VoidCallback onSkip;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: tokens.bgSurface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: tokens.stateWarn, width: 2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Text(
                  '${strings.fileMissingError} ($missingPath)',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(size: 11, color: tokens.stateWarn),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextButton(
                    onPressed: onRescan,
                    child: Text(
                      strings.rescanLibrary,
                      style: tokens.mono(size: 10.5, color: tokens.inkPrimary),
                    ),
                  ),
                  TextButton(
                    onPressed: onSkip,
                    child: Text(
                      strings.skipUnavailableAction,
                      style: tokens.mono(size: 10.5, color: tokens.inkPrimary),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: onDismiss,
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fixed `76px` Desktop bottom transport bar (`DESIGN.md` section 5).
///
/// Features clear click cursors, zero intrusive hover tooltips on obvious
/// icons, and an unmistakable expand/collapse affordance into *Now Playing*.
class DesktopTransportBar extends StatefulWidget {
  const DesktopTransportBar({
    required this.playback,
    required this.queue,
    required this.isMuted,
    required this.effectiveVolume,
    required this.isNowPlayingOpen,
    required this.isSidePanelOpen,
    required this.activeNowPlayingTab,
    required this.tokens,
    required this.strings,
    required this.onToggleNowPlaying,
    required this.onOpenTab,
    required this.onTogglePlayPause,
    required this.onSkipPrevious,
    required this.onSkipNext,
    required this.onToggleShuffle,
    required this.onCycleRepeat,
    required this.onSeekToMs,
    required this.onVolumeChanged,
    required this.onToggleMute,
    super.key,
  });

  final PlaybackSnapshot playback;
  final PlaybackQueueState queue;
  final bool isMuted;
  final double effectiveVolume;
  final bool isNowPlayingOpen;
  final bool isSidePanelOpen;
  final NowPlayingTab activeNowPlayingTab;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onToggleNowPlaying;
  final ValueChanged<NowPlayingTab> onOpenTab;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipPrevious;
  final VoidCallback onSkipNext;
  final VoidCallback onToggleShuffle;
  final VoidCallback onCycleRepeat;
  final ValueChanged<int> onSeekToMs;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;

  @override
  State<DesktopTransportBar> createState() => _DesktopTransportBarState();
}

class _DesktopTransportBarState extends State<DesktopTransportBar> {
  double? _draggingMs;
  bool _trackZoneHovered = false;

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final PlaybackSnapshot playback = widget.playback;
    final AudioTrack? track = playback.track ?? widget.queue.currentTrack;

    final int durationMs = playback.durationMs > 0
        ? playback.durationMs
        : (track?.durationMs ?? 0);
    final double maxMs = durationMs > 0 ? durationMs.toDouble() : 1.0;
    final double currentMs = (_draggingMs ?? playback.positionMs.toDouble())
        .clamp(0.0, maxMs);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      height: 76,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(
          top: BorderSide(color: tokens.borderHairline),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: <Widget>[
          // Left: Clearly interactive Cover + Track metadata + Expand Now Playing pill
          Expanded(
            flex: 3,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _trackZoneHovered = true),
              onExit: (_) => setState(() => _trackZoneHovered = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onToggleNowPlaying,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _trackZoneHovered
                        ? tokens.bgElevated
                        : Colors.transparent,
                    border: Border.all(
                      color: _trackZoneHovered
                          ? tokens.borderHairline
                          : Colors.transparent,
                    ),
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                  child: Row(
                    children: <Widget>[
                      AlbumArtworkView(
                        tokens: tokens,
                        artworkPath: track?.artworkPath,
                        title: track?.album,
                        size: 46,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Builder(
                          builder: (BuildContext _) {
                            final ParsedTrackTitle? parsed = track != null
                                ? TitleFeaturingParser.parse(track.title)
                                : null;
                            final String subtitleText = track != null
                                ? <String>[
                                    TitleFeaturingParser.formatArtistLine(
                                      artist: track.artist,
                                      featuredArtists: parsed?.featuredArtists,
                                      fallbackArtist: strings.unknownArtist,
                                    ),
                                    if (track.album.trim().isNotEmpty)
                                      track.album.trim(),
                                  ].join(' · ')
                                : strings.selectLocalTrackHint;
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  parsed?.cleanTitle ?? strings.noTrackLoaded,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.ui(
                                    size: 13.5,
                                    weight: FontWeight.w600,
                                    color: track != null
                                        ? tokens.inkPrimary
                                        : tokens.inkMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitleText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.ui(
                                    size: 12,
                                    color: tokens.inkSecondary,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: widget.isNowPlayingOpen
                              ? tokens.accentPrimary
                              : tokens.bgSurface,
                          border: Border.all(color: tokens.borderHairline),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(2),
                          ),
                        ),
                        child: Icon(
                          widget.isNowPlayingOpen
                              ? Icons.keyboard_arrow_down
                              : Icons.keyboard_arrow_up,
                          size: 16,
                          color: widget.isNowPlayingOpen
                              ? tokens.accentInverse
                              : tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Center: Transport buttons (no tooltips) + Tabular Seek bar
          Expanded(
            flex: 5,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    IconButton(
                      mouseCursor: SystemMouseCursors.click,
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.onToggleShuffle,
                      icon: Icon(
                        Icons.shuffle,
                        size: 17,
                        color: widget.queue.isShuffleEnabled
                            ? tokens.accentPrimary
                            : tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      mouseCursor: track != null
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      visualDensity: VisualDensity.compact,
                      onPressed: track != null ? widget.onSkipPrevious : null,
                      icon: Icon(
                        Icons.skip_previous,
                        size: 21,
                        color: track != null
                            ? tokens.inkPrimary
                            : tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: FilledButton(
                        key: const Key('play-pause-button'),
                        onPressed: track != null
                            ? widget.onTogglePlayPause
                            : null,
                        style: FilledButton.styleFrom(
                          enabledMouseCursor: SystemMouseCursors.click,
                          disabledMouseCursor: SystemMouseCursors.basic,
                          backgroundColor: tokens.accentPrimary,
                          foregroundColor: tokens.accentInverse,
                          disabledBackgroundColor: tokens.bgElevated,
                          disabledForegroundColor: tokens.inkMuted,
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                        ),
                        child: Icon(
                          playback.isPlaying ? Icons.pause : Icons.play_arrow,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      mouseCursor: widget.queue.hasNext
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.queue.hasNext
                          ? widget.onSkipNext
                          : null,
                      icon: Icon(
                        Icons.skip_next,
                        size: 21,
                        color: widget.queue.hasNext
                            ? tokens.inkPrimary
                            : tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      mouseCursor: SystemMouseCursors.click,
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.onCycleRepeat,
                      icon: Icon(
                        widget.queue.repeatMode == RepeatMode.one
                            ? Icons.repeat_one
                            : Icons.repeat,
                        size: 17,
                        color: widget.queue.repeatMode != RepeatMode.off
                            ? tokens.accentPrimary
                            : tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 20,
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 44,
                        child: Text(
                          formatDurationMs(currentMs.round()),
                          textAlign: TextAlign.right,
                          style: tokens.mono(
                            size: 10.5,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MouseRegion(
                          cursor: durationMs > 0
                              ? SystemMouseCursors.click
                              : SystemMouseCursors.basic,
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 2.5,
                              activeTrackColor: tokens.effectiveProgressStart,
                              inactiveTrackColor: tokens.borderHairline,
                              thumbColor: tokens.effectiveProgressEnd,
                              trackShape: tokens.hasProgressGradient
                                  ? DeadwaxGradientSliderTrackShape(
                                      activeStartColor:
                                          tokens.effectiveProgressStart,
                                      activeEndColor:
                                          tokens.effectiveProgressEnd,
                                      inactiveColor: tokens.borderHairline,
                                    )
                                  : null,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 4.5,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10,
                              ),
                            ),
                            child: Slider(
                              value: currentMs,
                              max: maxMs,
                              onChanged: durationMs > 0
                                  ? (double v) =>
                                        setState(() => _draggingMs = v)
                                  : null,
                              onChangeEnd: durationMs > 0
                                  ? (double v) {
                                      setState(() => _draggingMs = null);
                                      widget.onSeekToMs(v.round());
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        child: Text(
                          formatDurationMs(durationMs),
                          style: tokens.mono(
                            size: 10.5,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // Right: Accessible Lyrics / Liner Notes / Queue icons + Volume
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                _TransportPanelIconButton(
                  key: const Key('bar-toggle-lyrics'),
                  icon: Icons.lyrics_outlined,
                  isActive:
                      widget.isNowPlayingOpen &&
                      widget.isSidePanelOpen &&
                      widget.activeNowPlayingTab == NowPlayingTab.lyrics,
                  tokens: tokens,
                  onTap: () => widget.onOpenTab(NowPlayingTab.lyrics),
                ),
                const SizedBox(width: 4),
                _TransportPanelIconButton(
                  key: const Key('bar-toggle-liner-notes'),
                  icon: Icons.menu_book_outlined,
                  isActive:
                      widget.isNowPlayingOpen &&
                      widget.isSidePanelOpen &&
                      widget.activeNowPlayingTab == NowPlayingTab.linerNotes,
                  tokens: tokens,
                  onTap: () => widget.onOpenTab(NowPlayingTab.linerNotes),
                ),
                const SizedBox(width: 4),
                _TransportPanelIconButton(
                  key: const Key('bar-toggle-up-next'),
                  icon: Icons.queue_music,
                  isActive:
                      widget.isNowPlayingOpen &&
                      widget.isSidePanelOpen &&
                      widget.activeNowPlayingTab == NowPlayingTab.upNext,
                  showBadgeDot: widget.queue.userQueueEntries.isNotEmpty,
                  tokens: tokens,
                  onTap: () => widget.onOpenTab(NowPlayingTab.upNext),
                ),
                const SizedBox(width: 8),
                IconButton(
                  mouseCursor: SystemMouseCursors.click,
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onToggleMute,
                  icon: Icon(
                    widget.isMuted || widget.effectiveVolume <= 0.001
                        ? Icons.volume_off_outlined
                        : Icons.volume_up_outlined,
                    size: 18,
                    color: widget.isMuted
                        ? tokens.stateWarn
                        : tokens.inkSecondary,
                  ),
                ),
                SizedBox(
                  width: 86,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 2,
                        activeTrackColor: tokens.inkPrimary,
                        inactiveTrackColor: tokens.borderHairline,
                        thumbColor: tokens.inkPrimary,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 4,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 10,
                        ),
                      ),
                      child: Slider(
                        value: widget.effectiveVolume.clamp(0.0, 1.0),
                        onChanged: widget.onVolumeChanged,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransportPanelIconButton extends StatelessWidget {
  const _TransportPanelIconButton({
    required this.icon,
    required this.isActive,
    required this.tokens,
    required this.onTap,
    this.showBadgeDot = false,
    super.key,
  });

  final IconData icon;
  final bool isActive;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;
  final bool showBadgeDot;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: isActive ? tokens.bgElevated : Colors.transparent,
          border: Border.all(
            color: isActive ? tokens.accentPrimary : Colors.transparent,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 19,
              color: isActive ? tokens.accentPrimary : tokens.inkSecondary,
            ),
            if (showBadgeDot && !isActive)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: tokens.accentPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Anchored `60px` Android Mobile mini-player (`DESIGN.md` section 5).
///
/// Expands to full-screen *Now Playing* on tap or upward vertical swipe.
class MobileMiniPlayerBar extends StatelessWidget {
  const MobileMiniPlayerBar({
    required this.playback,
    required this.queue,
    required this.tokens,
    required this.strings,
    required this.onExpand,
    required this.onTogglePlayPause,
    required this.onSkipNext,
    super.key,
  });

  final PlaybackSnapshot playback;
  final PlaybackQueueState queue;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onExpand;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipNext;

  @override
  Widget build(BuildContext context) {
    final AudioTrack? track = playback.track ?? queue.currentTrack;
    if (track == null) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onExpand,
      onVerticalDragEnd: (DragEndDetails details) {
        if ((details.primaryVelocity ?? 0) < -120) {
          onExpand();
        }
      },
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: tokens.bgSurface,
          border: Border(
            top: BorderSide(color: tokens.borderHairline),
          ),
        ),
        child: Column(
          children: <Widget>[
            LinearProgressIndicator(
              minHeight: 2,
              value: playback.progress,
              backgroundColor: tokens.borderHairline,
              color: tokens.accentPrimary,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 2),
                child: Row(
                  children: <Widget>[
                    AlbumArtworkView(
                      tokens: tokens,
                      artworkPath: track.artworkPath,
                      title: track.album,
                      size: 40,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Builder(
                        builder: (BuildContext _) {
                          final ParsedTrackTitle parsed =
                              TitleFeaturingParser.parse(track.title);
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                parsed.cleanTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.ui(
                                  size: 13.5,
                                  weight: FontWeight.w600,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                              Text(
                                TitleFeaturingParser.formatArtistLine(
                                  artist: track.artist,
                                  featuredArtists: parsed.featuredArtists,
                                  fallbackArtist: strings.unknownArtist,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.ui(
                                  size: 11.5,
                                  color: tokens.inkSecondary,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_up,
                      size: 18,
                      color: tokens.inkMuted,
                    ),
                    IconButton(
                      key: const Key('mini-play-pause-button'),
                      constraints: const BoxConstraints(
                        minWidth: 46,
                        minHeight: 48,
                      ),
                      onPressed: onTogglePlayPause,
                      icon: Icon(
                        playback.isPlaying ? Icons.pause : Icons.play_arrow,
                        size: 24,
                        color: tokens.inkPrimary,
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 48,
                      ),
                      onPressed: queue.hasNext ? onSkipNext : null,
                      icon: Icon(
                        Icons.skip_next,
                        size: 22,
                        color: queue.hasNext
                            ? tokens.inkPrimary
                            : tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
