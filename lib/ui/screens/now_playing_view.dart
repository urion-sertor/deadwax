import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../core/core.dart';
import '../theme/cover_palette_extractor.dart' show AmbientArtworkVeil;
import '../theme/deadwax_tokens.dart';
import '../widgets/album_artwork_view.dart';
import '../widgets/liner_notes_panel.dart';
import '../widgets/smooth_scroll_area.dart';
import '../widgets/synced_lyrics_panel.dart';
import '../widgets/track_row_tile.dart';
import '../widgets/up_next_queue_panel.dart';

/// Unified Now Playing content tabs defined in DESIGN.md section 3.
enum NowPlayingTab {
  tracklist,
  lyrics,
  linerNotes,
  upNext,
}

/// Desktop asymmetric 2-column *Now Playing* view (`DESIGN.md` section 5):
/// - Left fixed column (`~360px`): HD cover + telemetry strip + wrapping title + album link.
/// - Right flexible column: unified tabs (`TRACKLIST`, `LYRICS (.LRC)`, `LINER NOTES`, `UP NEXT`).
class DesktopNowPlayingView extends StatefulWidget {
  const DesktopNowPlayingView({
    required this.playback,
    required this.queue,
    required this.activeAlbum,
    required this.activeLyrics,
    required this.isLoadingLyrics,
    required this.selectedTab,
    required this.isDesktopPlatform,
    required this.tokens,
    required this.strings,
    required this.onSelectTab,
    required this.onOpenAlbumDetail,
    required this.onPlayAlbumTrackAt,
    required this.onAddToQueue,
    required this.onSeekToMs,
    required this.onJumpToQueueIndex,
    required this.onReorderQueue,
    required this.onRemoveQueueAt,
    required this.onClearUserQueue,
    this.playbackListenable,
    super.key,
  });

  final PlaybackSnapshot playback;
  final ValueListenable<PlaybackSnapshot>? playbackListenable;
  final PlaybackQueueState queue;
  final Album? activeAlbum;
  final LrcDocument? activeLyrics;
  final bool isLoadingLyrics;
  final NowPlayingTab selectedTab;
  final bool isDesktopPlatform;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<NowPlayingTab> onSelectTab;
  final ValueChanged<Album> onOpenAlbumDetail;
  final ValueChanged<int> onPlayAlbumTrackAt;
  final ValueChanged<AudioTrack> onAddToQueue;
  final ValueChanged<int> onSeekToMs;
  final ValueChanged<int> onJumpToQueueIndex;
  final void Function(int oldIndex, int newIndex) onReorderQueue;
  final ValueChanged<int> onRemoveQueueAt;
  final VoidCallback onClearUserQueue;

  @override
  State<DesktopNowPlayingView> createState() => _DesktopNowPlayingViewState();
}

class _DesktopNowPlayingViewState extends State<DesktopNowPlayingView> {
  final SmoothDesktopScrollController _leftScrollController =
      SmoothDesktopScrollController();
  final SmoothDesktopScrollController _tracklistScrollController =
      SmoothDesktopScrollController();
  String? _selectedTrackId;

  @override
  void dispose() {
    _leftScrollController.dispose();
    _tracklistScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final PlaybackSnapshot playback = widget.playback;
    final Album? activeAlbum = widget.activeAlbum;
    final AudioTrack? track = playback.track ?? widget.queue.currentTrack;
    final String? coverPath =
        track?.artworkPath ?? activeAlbum?.artwork?.filePath;

    return AmbientArtworkVeil(
      artworkPath: coverPath,
      tokens: tokens,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 368,
            child: SingleChildScrollView(
              controller: _leftScrollController,
              padding: const EdgeInsets.fromLTRB(28, 24, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        activeAlbum?.catalogNumber ?? 'DW-NOW',
                        style: tokens.mono(
                          size: 10.5,
                          color: tokens.inkMuted,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _formatTelemetry(track),
                        style: tokens.mono(
                          size: 10.5,
                          color: tokens.inkSecondary,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AlbumArtworkView(
                    tokens: tokens,
                    artworkPath: coverPath,
                    catalogNumber: activeAlbum?.catalogNumber,
                    title: track?.album ?? activeAlbum?.title,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    track?.title ?? strings.noTrackLoaded,
                    style: tokens.display(
                      height: 1.18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (track != null) ...<Widget>[
                    Text(
                      track.artist.trim().isNotEmpty
                          ? track.artist.trim()
                          : strings.unknownArtist,
                      style: tokens.ui(
                        size: 15,
                        weight: FontWeight.w500,
                        color: tokens.inkSecondary,
                      ),
                    ),
                    if (track.album.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      InkWell(
                        mouseCursor: activeAlbum != null
                            ? SystemMouseCursors.click
                            : SystemMouseCursors.basic,
                        onTap: activeAlbum != null
                            ? () => widget.onOpenAlbumDetail(activeAlbum)
                            : null,
                        child: Text(
                          track.album.trim(),
                          style: tokens.mono(
                            size: 11.5,
                            color: tokens.inkMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ] else
                    Text(
                      strings.selectLocalTrackHint,
                      style: tokens.ui(size: 13, color: tokens.inkSecondary),
                    ),
                ],
              ),
            ),
          ),
          Container(width: 1, color: tokens.borderHairline),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  color: tokens.bgSurface.withValues(alpha: 0.65),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _TabHeaderButton(
                          key: const Key('np-tab-tracklist'),
                          label: strings.tabTracklist,
                          isSelected:
                              widget.selectedTab == NowPlayingTab.tracklist,
                          tokens: tokens,
                          onTap: () =>
                              widget.onSelectTab(NowPlayingTab.tracklist),
                        ),
                        _TabHeaderButton(
                          key: const Key('np-tab-lyrics'),
                          label: strings.tabLyrics,
                          isSelected:
                              widget.selectedTab == NowPlayingTab.lyrics,
                          tokens: tokens,
                          onTap: () => widget.onSelectTab(NowPlayingTab.lyrics),
                        ),
                        _TabHeaderButton(
                          key: const Key('np-tab-liner-notes'),
                          label: activeAlbum != null && activeAlbum.hasLinerNotes
                              ? '${strings.tabLinerNotes} (${activeAlbum.linerNotes.length})'
                              : strings.tabLinerNotes,
                          isSelected:
                              widget.selectedTab == NowPlayingTab.linerNotes,
                          tokens: tokens,
                          onTap: () =>
                              widget.onSelectTab(NowPlayingTab.linerNotes),
                        ),
                        _TabHeaderButton(
                          key: const Key('np-tab-up-next'),
                          label:
                              '${strings.tabUpNext} (${widget.queue.upNextEntries.length})',
                          isSelected:
                              widget.selectedTab == NowPlayingTab.upNext,
                          tokens: tokens,
                          onTap: () => widget.onSelectTab(NowPlayingTab.upNext),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(height: 1, color: tokens.borderHairline),
                Expanded(
                  child: _buildTabContent(track),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(AudioTrack? activeTrack) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;

    switch (widget.selectedTab) {
      case NowPlayingTab.tracklist:
        final Album? album = widget.activeAlbum;
        if (album == null) {
          return UpNextQueuePanel(
            queue: widget.queue,
            isPlaying: widget.playback.isPlaying,
            isDesktopPlatform: widget.isDesktopPlatform,
            tokens: tokens,
            strings: strings,
            onJumpToIndex: widget.onJumpToQueueIndex,
            onReorder: widget.onReorderQueue,
            onRemoveAt: widget.onRemoveQueueAt,
            onClearUserQueue: widget.onClearUserQueue,
            onAddToQueue: widget.onAddToQueue,
          );
        }
        final List<AudioTrack> flat = album.tracks;
        final Map<String, int> idxById = <String, int>{
          for (int i = 0; i < flat.length; i++) flat[i].id: i,
        };
        return CustomScrollView(
          controller: _tracklistScrollController,
          slivers: <Widget>[
            for (final DiscGroup disc in album.discs) ...<Widget>[
              if (album.isMultiDisc)
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.bgSurface.withValues(alpha: 0.7),
                      border: Border(
                        bottom: BorderSide(color: tokens.borderHairline),
                      ),
                    ),
                    child: Text(
                      strings.formatDiscFraction(
                        disc.discNumber,
                        album.totalDiscs,
                      ),
                      style: tokens.mono(
                        size: 10.5,
                        weight: FontWeight.w600,
                        color: tokens.inkPrimary,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int i) {
                    final AudioTrack track = disc.tracks[i];
                    return TrackRowTile(
                      track: track,
                      displayNumber: track.trackNumber ?? (i + 1),
                      isActive: track.id == activeTrack?.id,
                      isPlaying:
                          widget.playback.isPlaying &&
                          track.id == activeTrack?.id,
                      isDesktopPlatform: widget.isDesktopPlatform,
                      isSelected: track.id == _selectedTrackId,
                      onSelect: () =>
                          setState(() => _selectedTrackId = track.id),
                      tokens: tokens,
                      strings: strings,
                      albumArtistContext: album.artist,
                      onPlay: () => widget.onPlayAlbumTrackAt(
                        idxById[track.id] ?? i,
                      ),
                      onAddToQueue: () => widget.onAddToQueue(track),
                    );
                  },
                  childCount: disc.tracks.length,
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        );

      case NowPlayingTab.lyrics:
        final ValueListenable<PlaybackSnapshot>? live =
            widget.playbackListenable;
        if (live != null) {
          return ValueListenableBuilder<PlaybackSnapshot>(
            valueListenable: live,
            builder: (BuildContext _, PlaybackSnapshot snap, Widget? _) {
              return SyncedLyricsPanel(
                lyrics: widget.activeLyrics,
                isLoading: widget.isLoadingLyrics,
                positionMs: snap.positionMs,
                tokens: tokens,
                strings: strings,
                onSeekToMs: widget.onSeekToMs,
              );
            },
          );
        }
        return SyncedLyricsPanel(
          lyrics: widget.activeLyrics,
          isLoading: widget.isLoadingLyrics,
          positionMs: widget.playback.positionMs,
          tokens: tokens,
          strings: strings,
          onSeekToMs: widget.onSeekToMs,
        );

      case NowPlayingTab.linerNotes:
        return LinerNotesPanel(
          linerNotes: widget.activeAlbum?.linerNotes ?? const <LinerNote>[],
          albumTitle: widget.activeAlbum?.title,
          tokens: tokens,
          strings: strings,
        );

      case NowPlayingTab.upNext:
        return UpNextQueuePanel(
          queue: widget.queue,
          isPlaying: widget.playback.isPlaying,
          isDesktopPlatform: widget.isDesktopPlatform,
          tokens: tokens,
          strings: strings,
          onJumpToIndex: widget.onJumpToQueueIndex,
          onReorder: widget.onReorderQueue,
          onRemoveAt: widget.onRemoveQueueAt,
          onClearUserQueue: widget.onClearUserQueue,
          onAddToQueue: widget.onAddToQueue,
        );
    }
  }
}

/// Full-screen Android Mobile *Now Playing* modal (`DESIGN.md` section 5)
/// with thumb-ergonomic `>= 48dp` controls, reliable forward/backward scrubber,
/// and bottom sheets for `LYRICS`, `LINER NOTES`, and `UP NEXT`.
class MobileNowPlayingScreen extends StatefulWidget {
  const MobileNowPlayingScreen({
    required this.playback,
    required this.queue,
    required this.activeAlbum,
    required this.activeLyrics,
    required this.isLoadingLyrics,
    required this.tokens,
    required this.strings,
    required this.onClose,
    required this.onTogglePlayPause,
    required this.onSkipPrevious,
    required this.onSkipNext,
    required this.onToggleShuffle,
    required this.onCycleRepeat,
    required this.onSeekToMs,
    required this.onJumpToQueueIndex,
    required this.onReorderQueue,
    required this.onRemoveQueueAt,
    required this.onClearUserQueue,
    required this.onAddToQueue,
    super.key,
  });

  final PlaybackSnapshot playback;
  final PlaybackQueueState queue;
  final Album? activeAlbum;
  final LrcDocument? activeLyrics;
  final bool isLoadingLyrics;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onClose;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipPrevious;
  final VoidCallback onSkipNext;
  final VoidCallback onToggleShuffle;
  final VoidCallback onCycleRepeat;
  final ValueChanged<int> onSeekToMs;
  final ValueChanged<int> onJumpToQueueIndex;
  final void Function(int oldIndex, int newIndex) onReorderQueue;
  final ValueChanged<int> onRemoveQueueAt;
  final VoidCallback onClearUserQueue;
  final ValueChanged<AudioTrack> onAddToQueue;

  @override
  State<MobileNowPlayingScreen> createState() => _MobileNowPlayingScreenState();
}

class _MobileNowPlayingScreenState extends State<MobileNowPlayingScreen> {
  double? _draggingMs;
  late final ValueNotifier<MobileNowPlayingScreen> _liveWidget =
      ValueNotifier<MobileNowPlayingScreen>(widget);

  @override
  void didUpdateWidget(covariant MobileNowPlayingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _liveWidget.value = widget;
      }
    });
  }

  @override
  void dispose() {
    _liveWidget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final PlaybackSnapshot playback = widget.playback;
    final AudioTrack? track = playback.track ?? widget.queue.currentTrack;
    final String? coverPath =
        track?.artworkPath ?? widget.activeAlbum?.artwork?.filePath;

    final int effectiveDuration = playback.durationMs > 0
        ? playback.durationMs
        : (track?.durationMs ?? 0);
    final double maxMs = effectiveDuration > 0
        ? effectiveDuration.toDouble()
        : 1.0;
    final double currentMs = (_draggingMs ?? playback.positionMs.toDouble())
        .clamp(0.0, maxMs);

    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      body: AmbientArtworkVeil(
        artworkPath: coverPath,
        tokens: tokens,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      onPressed: widget.onClose,
                      icon: Icon(
                        Icons.keyboard_arrow_down,
                        size: 28,
                        color: tokens.inkPrimary,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _formatTelemetry(track),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.mono(
                          size: 10.5,
                          color: tokens.inkSecondary,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: AlbumArtworkView(
                          tokens: tokens,
                          artworkPath: coverPath,
                          catalogNumber: widget.activeAlbum?.catalogNumber,
                          title: track?.album,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        track?.title ?? strings.noTrackLoaded,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.display(
                          size: 22,
                          height: 1.18,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        track != null
                            ? <String>[
                                if (track.artist.trim().isNotEmpty)
                                  track.artist.trim()
                                else
                                  strings.unknownArtist,
                                if (track.album.trim().isNotEmpty)
                                  track.album.trim(),
                              ].join(' · ')
                            : strings.selectLocalTrackHint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.ui(size: 14, color: tokens.inkSecondary),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: SizedBox(
                          height: 48,
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 3,
                              activeTrackColor: tokens.accentPrimary,
                              inactiveTrackColor: tokens.borderHairline,
                              thumbColor: tokens.accentPrimary,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 20,
                              ),
                            ),
                            child: Slider(
                              value: currentMs,
                              max: maxMs,
                              onChanged: effectiveDuration > 0
                                  ? (double v) =>
                                        setState(() => _draggingMs = v)
                                  : null,
                              onChangeEnd: effectiveDuration > 0
                                  ? (double v) {
                                      setState(() => _draggingMs = null);
                                      widget.onSeekToMs(v.round());
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            formatDurationMs(currentMs.round()),
                            style: tokens.mono(
                              size: 11.5,
                              color: tokens.inkSecondary,
                            ),
                          ),
                          Text(
                            formatDurationMs(effectiveDuration),
                            style: tokens.mono(
                              size: 11.5,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: widget.onToggleShuffle,
                            icon: Icon(
                              Icons.shuffle,
                              size: 21,
                              color: widget.queue.isShuffleEnabled
                                  ? tokens.accentPrimary
                                  : tokens.inkMuted,
                            ),
                          ),
                          IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: track != null
                                ? widget.onSkipPrevious
                                : null,
                            icon: Icon(
                              Icons.skip_previous,
                              size: 30,
                              color: track != null
                                  ? tokens.inkPrimary
                                  : tokens.inkMuted,
                            ),
                          ),
                          SizedBox(
                            width: 62,
                            height: 62,
                            child: FilledButton(
                              onPressed: track != null
                                  ? widget.onTogglePlayPause
                                  : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: tokens.accentPrimary,
                                foregroundColor: tokens.accentInverse,
                                disabledBackgroundColor: tokens.bgElevated,
                                disabledForegroundColor: tokens.inkMuted,
                                padding: EdgeInsets.zero,
                                shape: const CircleBorder(),
                              ),
                              child: Icon(
                                playback.isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                size: 30,
                              ),
                            ),
                          ),
                          IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: widget.queue.hasNext
                                ? widget.onSkipNext
                                : null,
                            icon: Icon(
                              Icons.skip_next,
                              size: 30,
                              color: widget.queue.hasNext
                                  ? tokens.inkPrimary
                                  : tokens.inkMuted,
                            ),
                          ),
                          IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: widget.onCycleRepeat,
                            icon: Icon(
                              widget.queue.repeatMode == RepeatMode.one
                                  ? Icons.repeat_one
                                  : Icons.repeat,
                              size: 21,
                              color: widget.queue.repeatMode != RepeatMode.off
                                  ? tokens.accentPrimary
                                  : tokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: tokens.borderHairline),
              Container(
                color: tokens.bgSurface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _MobileSheetButton(
                        label: strings.tabLyricsShort,
                        tokens: tokens,
                        onTap: () => _openBottomSheet(
                          context,
                          title: strings.tabLyrics,
                          builder: (MobileNowPlayingScreen live) =>
                              SyncedLyricsPanel(
                                lyrics: live.activeLyrics,
                                isLoading: live.isLoadingLyrics,
                                positionMs: live.playback.positionMs,
                                tokens: live.tokens,
                                strings: live.strings,
                                onSeekToMs: live.onSeekToMs,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MobileSheetButton(
                        label: strings.tabLinerNotesShort,
                        tokens: tokens,
                        onTap: () => _openBottomSheet(
                          context,
                          title: strings.tabLinerNotes,
                          builder: (MobileNowPlayingScreen live) =>
                              LinerNotesPanel(
                                linerNotes:
                                    live.activeAlbum?.linerNotes ??
                                    const <LinerNote>[],
                                albumTitle: live.activeAlbum?.title,
                                tokens: live.tokens,
                                strings: live.strings,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MobileSheetButton(
                        key: const Key('mobile-open-queue-sheet-button'),
                        label:
                            '${strings.tabUpNextShort} (${widget.queue.upNextEntries.length})',
                        tokens: tokens,
                        onTap: () => _openBottomSheet(
                          context,
                          title: strings.tabUpNext,
                          builder: (MobileNowPlayingScreen live) =>
                              UpNextQueuePanel(
                                queue: live.queue,
                                isPlaying: live.playback.isPlaying,
                                tokens: live.tokens,
                                strings: live.strings,
                                onJumpToIndex: live.onJumpToQueueIndex,
                                onReorder: live.onReorderQueue,
                                onRemoveAt: live.onRemoveQueueAt,
                                onClearUserQueue: live.onClearUserQueue,
                                onAddToQueue: live.onAddToQueue,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBottomSheet(
    BuildContext context, {
    required String title,
    required Widget Function(MobileNowPlayingScreen live) builder,
  }) {
    final DeadwaxTokens tokens = widget.tokens;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.bgSurface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: tokens.borderHairline),
      ),
      builder: (BuildContext sheetContext) {
        return ValueListenableBuilder<MobileNowPlayingScreen>(
          valueListenable: _liveWidget,
          builder:
              (BuildContext _, MobileNowPlayingScreen live, Widget? _) {
                final DeadwaxTokens liveTokens = live.tokens;
                return FractionallySizedBox(
                  heightFactor: 0.78,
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
                                  title,
                                  style: liveTokens.mono(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: liveTokens.inkPrimary,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
                                icon: Icon(
                                  Icons.close,
                                  size: 20,
                                  color: liveTokens.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(height: 1, color: liveTokens.borderHairline),
                        Expanded(child: builder(live)),
                      ],
                    ),
                  ),
                );
              },
        );
      },
    );
  }
}

class _TabHeaderButton extends StatelessWidget {
  const _TabHeaderButton({
    required this.label,
    required this.isSelected,
    required this.tokens,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool isSelected;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? tokens.accentPrimary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: tokens.mono(
            size: 11,
            weight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? tokens.inkPrimary : tokens.inkSecondary,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }
}

class _MobileSheetButton extends StatelessWidget {
  const _MobileSheetButton({
    required this.label,
    required this.tokens,
    required this.onTap,
    super.key,
  });

  final String label;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.inkPrimary,
          side: BorderSide(color: tokens.borderHairline),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.mono(
            size: 10.5,
            weight: FontWeight.w600,
            color: tokens.inkPrimary,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
  }
}

String _formatTelemetry(AudioTrack? track) {
  if (track == null) {
    return 'DEADWAX · GAPLESS';
  }
  final List<String> parts = <String>[
    if (track.formatLabel != null && track.formatLabel!.isNotEmpty)
      track.formatLabel!,
    if (track.bitrateKbps != null && track.bitrateKbps! > 0)
      '${track.bitrateKbps} KBPS',
    if (track.sampleRateHz != null && track.sampleRateHz! > 0)
      '${(track.sampleRateHz! / 1000).toStringAsFixed(1)} KHZ',
    'GAPLESS',
  ];
  return parts.join(' · ');
}
