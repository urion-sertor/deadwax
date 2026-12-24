import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/theme_engine.dart';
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

/// Desktop *Sonando* (*Now Playing*) view powered by the Theme Engine:
/// - **Default Clean Focus / Poster Mode (`!isSidePanelOpen`):** full-bleed
///   album atmosphere showcasing a large crisp `1:1` cover balanced beside the
///   album wordmark, track title, artist, and protagonist artifact (cassette /
///   Ampex master tape) with zero panel clutter.
/// - **Split Panel Mode (`isSidePanelOpen`):** asymmetric 2-column layout with
///   unified `TRACKLIST`, `LYRICS (.LRC)`, `LINER NOTES`, and `UP NEXT` tabs
///   and a crisp close button to return to Clean Focus Mode.
class DesktopNowPlayingView extends StatefulWidget {
  const DesktopNowPlayingView({
    required this.playback,
    required this.queue,
    required this.activeAlbum,
    required this.activeLyrics,
    required this.isLoadingLyrics,
    required this.selectedTab,
    required this.isSidePanelOpen,
    required this.isDesktopPlatform,
    required this.tokens,
    required this.strings,
    required this.onSelectTab,
    required this.onSetSidePanelOpen,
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
  final bool isSidePanelOpen;
  final bool isDesktopPlatform;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<NowPlayingTab> onSelectTab;
  final ValueChanged<bool> onSetSidePanelOpen;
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
  int? _selectedDiscNumber;

  @override
  void didUpdateWidget(covariant DesktopNowPlayingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeAlbum?.id != widget.activeAlbum?.id) {
      _selectedDiscNumber = null;
      _selectedTrackId = null;
    }
  }

  @override
  void dispose() {
    _leftScrollController.dispose();
    _tracklistScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Album? activeAlbum = widget.activeAlbum;
    final AlbumSkinSpec skin = ThemeEngine.activeSpecForAlbum(activeAlbum);
    final AlbumThemeTokens themeTokens = skin.resolveTokens(
      coreMode: widget.tokens.mode,
    );
    final DeadwaxTokens tokens = themeTokens.tokens;
    final AppStrings strings = widget.strings;
    final PlaybackSnapshot playback = widget.playback;
    final AudioTrack? track = playback.track ?? widget.queue.currentTrack;
    final String? coverPath =
        track?.artworkPath ?? activeAlbum?.artwork?.filePath;

    return skin.buildBackdrop(
      artworkPath: coverPath,
      themeTokens: themeTokens,
      child: widget.isSidePanelOpen
          ? _buildSplitPanelLayout(
              context,
              skin: skin,
              themeTokens: themeTokens,
              tokens: tokens,
              strings: strings,
              activeAlbum: activeAlbum,
              track: track,
              coverPath: coverPath,
            )
          : _buildCleanPosterFocusLayout(
              context,
              skin: skin,
              themeTokens: themeTokens,
              tokens: tokens,
              strings: strings,
              activeAlbum: activeAlbum,
              track: track,
              coverPath: coverPath,
            ),
    );
  }

  Widget _buildCleanPosterFocusLayout(
    BuildContext context, {
    required AlbumSkinSpec skin,
    required AlbumThemeTokens themeTokens,
    required DeadwaxTokens tokens,
    required AppStrings strings,
    required Album? activeAlbum,
    required AudioTrack? track,
    required String? coverPath,
  }) {
    final Widget artifactSlot = _buildArtifactSlot(
      context,
      skin: skin,
      themeTokens: themeTokens,
      activeAlbum: activeAlbum,
      track: track,
      topPadding: 20,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 22, 8),
          child: Row(
            children: <Widget>[
              Text(
                activeAlbum?.catalogNumber ?? 'DW-NOW',
                style: tokens.mono(
                  size: 10.5,
                  color: tokens.inkMuted,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _formatTelemetry(track),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(
                    size: 10,
                    color: tokens.inkSecondary,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                key: const Key('np-open-side-panel-button'),
                mouseCursor: SystemMouseCursors.click,
                onTap: () => widget.onSetSidePanelOpen(true),
                borderRadius: const BorderRadius.all(Radius.circular(2)),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgSurface.withValues(alpha: 0.65),
                    border: Border.all(color: tokens.borderHairline),
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.view_sidebar_outlined,
                        size: 15,
                        color: tokens.inkSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        strings.openSidePanelAction,
                        style: tokens.mono(
                          size: 10,
                          weight: FontWeight.w600,
                          color: tokens.inkPrimary,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool horizontalHero = constraints.maxWidth >= 780;
              if (horizontalHero) {
                final double maxCoverByHeight = constraints.maxHeight * 0.76;
                final double maxCoverByWidth =
                    (constraints.maxWidth - 460).clamp(240.0, 440.0);
                final double coverSize = math
                    .min(maxCoverByHeight, maxCoverByWidth)
                    .clamp(240.0, 440.0);

                return Center(
                  child: SingleChildScrollView(
                    controller: _leftScrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 36,
                      vertical: 16,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          AlbumArtworkView(
                            tokens: tokens,
                            artworkPath: coverPath,
                            catalogNumber: activeAlbum?.catalogNumber,
                            title: track?.album ?? activeAlbum?.title,
                            size: coverSize,
                          ),
                          const SizedBox(width: 40),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 280,
                              maxWidth: 380,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                if (track != null &&
                                    track.album.trim().isNotEmpty) ...<Widget>[
                                  InkWell(
                                    mouseCursor: activeAlbum != null
                                        ? SystemMouseCursors.click
                                        : SystemMouseCursors.basic,
                                    onTap: activeAlbum != null
                                        ? () => widget.onOpenAlbumDetail(
                                            activeAlbum,
                                          )
                                        : null,
                                    child: skin.id.isArtisanal
                                        ? skin.buildAlbumTitleLockup(
                                            title: track.album.trim(),
                                            themeTokens: themeTokens,
                                            fontSize: 18,
                                            maxLines: 1,
                                          )
                                        : Text(
                                            track.album.trim().toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tokens.mono(
                                              size: 11.5,
                                              color: tokens.inkMuted,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                Text(
                                  track?.title ?? strings.noTrackLoaded,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.display(
                                    size: 28,
                                    height: 1.14,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (track != null)
                                  Text(
                                    track.artist.trim().isNotEmpty
                                        ? track.artist.trim()
                                        : strings.unknownArtist,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: tokens.ui(
                                      size: 16,
                                      weight: FontWeight.w500,
                                      color: tokens.inkSecondary,
                                    ),
                                  )
                                else
                                  Text(
                                    strings.selectLocalTrackHint,
                                    style: tokens.ui(
                                      size: 13.5,
                                      color: tokens.inkSecondary,
                                    ),
                                  ),
                                artifactSlot,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final double stackedCover = math
                  .min(constraints.maxWidth - 64, 340.0)
                  .clamp(220.0, 340.0);
              return Center(
                child: SingleChildScrollView(
                  controller: _leftScrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Center(
                          child: AlbumArtworkView(
                            tokens: tokens,
                            artworkPath: coverPath,
                            catalogNumber: activeAlbum?.catalogNumber,
                            title: track?.album ?? activeAlbum?.title,
                            size: stackedCover,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          track?.title ?? strings.noTrackLoaded,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.display(
                            size: 24,
                            height: 1.16,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (track != null)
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
                        artifactSlot,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSplitPanelLayout(
    BuildContext context, {
    required AlbumSkinSpec skin,
    required AlbumThemeTokens themeTokens,
    required DeadwaxTokens tokens,
    required AppStrings strings,
    required Album? activeAlbum,
    required AudioTrack? track,
    required String? coverPath,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: 380,
          child: SingleChildScrollView(
            controller: _leftScrollController,
            padding: const EdgeInsets.fromLTRB(26, 22, 22, 28),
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
                    Flexible(
                      child: Text(
                        _formatTelemetry(track),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: tokens.mono(
                          size: 10,
                          color: tokens.inkSecondary,
                          letterSpacing: 0.7,
                        ),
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
                _buildArtifactSlot(
                  context,
                  skin: skin,
                  themeTokens: themeTokens,
                  activeAlbum: activeAlbum,
                  track: track,
                  topPadding: 14,
                ),
                const SizedBox(height: 16),
                Text(
                  track?.title ?? strings.noTrackLoaded,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.display(
                    size: 22,
                    height: 1.18,
                  ),
                ),
                const SizedBox(height: 7),
                if (track != null) ...<Widget>[
                  Text(
                    track.artist.trim().isNotEmpty
                        ? track.artist.trim()
                        : strings.unknownArtist,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.ui(
                      size: 14.5,
                      weight: FontWeight.w500,
                      color: tokens.inkSecondary,
                    ),
                  ),
                  if (track.album.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    InkWell(
                      mouseCursor: activeAlbum != null
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      onTap: activeAlbum != null
                          ? () => widget.onOpenAlbumDetail(activeAlbum)
                          : null,
                      child: skin.id.isArtisanal
                          ? skin.buildAlbumTitleLockup(
                              title: track.album.trim(),
                              themeTokens: themeTokens,
                              fontSize: 15,
                              maxLines: 1,
                            )
                          : Text(
                              track.album.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                color: tokens.bgSurface.withValues(alpha: 0.72),
                padding: const EdgeInsets.only(left: 16, right: 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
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
                              onTap: () =>
                                  widget.onSelectTab(NowPlayingTab.lyrics),
                            ),
                            _TabHeaderButton(
                              key: const Key('np-tab-liner-notes'),
                              label:
                                  activeAlbum != null &&
                                      activeAlbum.hasLinerNotes
                                  ? '${strings.tabLinerNotes} (${activeAlbum.linerNotes.length})'
                                  : strings.tabLinerNotes,
                              isSelected:
                                  widget.selectedTab ==
                                  NowPlayingTab.linerNotes,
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
                              onTap: () =>
                                  widget.onSelectTab(NowPlayingTab.upNext),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('np-close-side-panel-button'),
                      mouseCursor: SystemMouseCursors.click,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.onSetSidePanelOpen(false),
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: tokens.borderHairline),
              Expanded(
                child: _buildTabContent(track, tokens: tokens),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildArtifactSlot(
    BuildContext context, {
    required AlbumSkinSpec skin,
    required AlbumThemeTokens themeTokens,
    required Album? activeAlbum,
    required AudioTrack? track,
    required double topPadding,
  }) {
    Widget buildWithSnapshot(PlaybackSnapshot livePlayback) {
      final Widget? artifact = skin.buildNowPlayingArtifact(
        context,
        AlbumSkinContext(
          album: activeAlbum,
          activeTrack: livePlayback.track ?? track,
          playback: livePlayback,
          queue: widget.queue,
          themeTokens: themeTokens,
          strings: widget.strings,
          selectedDiscNumber: _selectedDiscNumber,
          onSelectDiscNumber: (int? discNumber) {
            setState(() {
              _selectedDiscNumber = discNumber;
            });
            widget.onSelectTab(NowPlayingTab.tracklist);
            widget.onSetSidePanelOpen(true);
          },
          onOpenLinerNotes: activeAlbum != null && activeAlbum.hasLinerNotes
              ? () {
                  widget.onSelectTab(NowPlayingTab.linerNotes);
                  widget.onSetSidePanelOpen(true);
                }
              : null,
        ),
      );
      if (artifact == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: EdgeInsets.only(top: topPadding),
        child: artifact,
      );
    }

    final ValueListenable<PlaybackSnapshot>? live = widget.playbackListenable;
    if (live != null && skin.id == AlbumSkinId.nostalgiaUltra) {
      return ValueListenableBuilder<PlaybackSnapshot>(
        valueListenable: live,
        builder: (BuildContext _, PlaybackSnapshot snap, Widget? _) =>
            buildWithSnapshot(snap),
      );
    }
    return buildWithSnapshot(widget.playback);
  }

  Widget _buildTabContent(
    AudioTrack? activeTrack, {
    required DeadwaxTokens tokens,
  }) {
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
        final List<DiscGroup> visibleDiscs = _selectedDiscNumber == null
            ? album.discs
            : album.discs
                  .where((DiscGroup d) => d.discNumber == _selectedDiscNumber)
                  .toList();

        return CustomScrollView(
          controller: _tracklistScrollController,
          slivers: <Widget>[
            if (album.isMultiDisc)
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgSurface.withValues(alpha: 0.72),
                    border: Border(
                      bottom: BorderSide(color: tokens.borderHairline),
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _NowPlayingDiscPill(
                        label: strings.allDiscsLabel,
                        isSelected: _selectedDiscNumber == null,
                        tokens: tokens,
                        onTap: () =>
                            setState(() => _selectedDiscNumber = null),
                      ),
                      for (final DiscGroup disc in album.discs)
                        _NowPlayingDiscPill(
                          label:
                              '${strings.formatDiscLabel(disc.discNumber)} (${disc.trackCount})',
                          isSelected: _selectedDiscNumber == disc.discNumber,
                          tokens: tokens,
                          onTap: () => setState(
                            () => _selectedDiscNumber = disc.discNumber,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            for (final DiscGroup disc in visibleDiscs) ...<Widget>[
              if (album.isMultiDisc)
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.bgSurface.withValues(alpha: 0.72),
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

/// Full-screen Android Mobile *Sonando* (*Now Playing*) modal powered by the
/// Theme Engine: clean, spacious layout without desktop artifact boxes so cover,
/// scrubber, and thumb controls breathe effortlessly under the album's palette,
/// backdrop, and typography.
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
    this.onPlayAlbumTrackAt,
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
  final void Function(Album album, int trackIndex)? onPlayAlbumTrackAt;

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

  DeadwaxTokens _resolveSkinTokensFor(MobileNowPlayingScreen source) {
    return ThemeEngine.resolveTokensForAlbum(
      source.activeAlbum,
      coreMode: source.tokens.mode,
    ).tokens;
  }

  @override
  Widget build(BuildContext context) {
    final Album? activeAlbum = widget.activeAlbum;
    final AlbumSkinSpec skin = ThemeEngine.activeSpecForAlbum(activeAlbum);
    final AlbumThemeTokens themeTokens = skin.resolveTokens(
      coreMode: widget.tokens.mode,
    );
    final DeadwaxTokens tokens = themeTokens.tokens;
    final AppStrings strings = widget.strings;
    final PlaybackSnapshot playback = widget.playback;
    final AudioTrack? track = playback.track ?? widget.queue.currentTrack;
    final String? coverPath =
        track?.artworkPath ?? activeAlbum?.artwork?.filePath;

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
      body: skin.buildBackdrop(
        artworkPath: coverPath,
        themeTokens: themeTokens,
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
                      child: skin.id.isArtisanal && activeAlbum != null
                          ? Center(
                              child: skin.buildAlbumTitleLockup(
                                title: activeAlbum.title,
                                themeTokens: themeTokens,
                                fontSize: 16,
                                maxLines: 1,
                                textAlign: TextAlign.center,
                              ),
                            )
                          : Text(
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
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340),
                          child: AlbumArtworkView(
                            tokens: tokens,
                            artworkPath: coverPath,
                            catalogNumber: activeAlbum?.catalogNumber,
                            title: track?.album,
                          ),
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
                    if (activeAlbum != null && activeAlbum.isMultiDisc) ...<Widget>[
                      Expanded(
                        child: _MobileSheetButton(
                          label: strings.tabTracklist,
                          tokens: tokens,
                          onTap: () => _openDiscTracklistSheet(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _MobileSheetButton(
                        label: strings.tabLyricsShort,
                        tokens: tokens,
                        onTap: () => _openBottomSheet(
                          context,
                          title: strings.tabLyrics,
                          builder:
                              (
                                MobileNowPlayingScreen live,
                                DeadwaxTokens liveTokens,
                              ) => SyncedLyricsPanel(
                                lyrics: live.activeLyrics,
                                isLoading: live.isLoadingLyrics,
                                positionMs: live.playback.positionMs,
                                tokens: liveTokens,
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
                        onTap: () => _openLinerNotesSheet(context),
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
                          builder:
                              (
                                MobileNowPlayingScreen live,
                                DeadwaxTokens liveTokens,
                              ) => UpNextQueuePanel(
                                queue: live.queue,
                                isPlaying: live.playback.isPlaying,
                                tokens: liveTokens,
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

  void _openLinerNotesSheet(BuildContext context) {
    _openBottomSheet(
      context,
      title: widget.strings.tabLinerNotes,
      builder: (MobileNowPlayingScreen live, DeadwaxTokens liveTokens) =>
          LinerNotesPanel(
            linerNotes: live.activeAlbum?.linerNotes ?? const <LinerNote>[],
            albumTitle: live.activeAlbum?.title,
            tokens: liveTokens,
            strings: live.strings,
          ),
    );
  }

  void _openDiscTracklistSheet(BuildContext context, {int? initialDisc}) {
    int? filterDisc = initialDisc;
    _openBottomSheet(
      context,
      title: widget.strings.tabTracklist,
      builder: (MobileNowPlayingScreen live, DeadwaxTokens liveTokens) {
        final Album? album = live.activeAlbum;
        if (album == null) {
          return const SizedBox.shrink();
        }
        final List<AudioTrack> flat = album.tracks;
        final Map<String, int> idxById = <String, int>{
          for (int i = 0; i < flat.length; i++) flat[i].id: i,
        };
        final AudioTrack? activeTrack =
            live.playback.track ?? live.queue.currentTrack;

        return StatefulBuilder(
          builder: (BuildContext _, StateSetter setSheetState) {
            final List<DiscGroup> discs = filterDisc == null
                ? album.discs
                : album.discs
                      .where((DiscGroup d) => d.discNumber == filterDisc)
                      .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (album.isMultiDisc)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: liveTokens.borderHairline),
                      ),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _NowPlayingDiscPill(
                          label: live.strings.allDiscsLabel,
                          isSelected: filterDisc == null,
                          tokens: liveTokens,
                          onTap: () => setSheetState(() => filterDisc = null),
                        ),
                        for (final DiscGroup disc in album.discs)
                          _NowPlayingDiscPill(
                            label:
                                '${live.strings.formatDiscLabel(disc.discNumber)} (${disc.trackCount})',
                            isSelected: filterDisc == disc.discNumber,
                            tokens: liveTokens,
                            onTap: () => setSheetState(
                              () => filterDisc = disc.discNumber,
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: <Widget>[
                      for (final DiscGroup disc in discs) ...<Widget>[
                        if (album.isMultiDisc)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: liveTokens.bgCanvas,
                              border: Border(
                                bottom: BorderSide(
                                  color: liveTokens.borderHairline,
                                ),
                              ),
                            ),
                            child: Text(
                              live.strings.formatDiscFraction(
                                disc.discNumber,
                                album.totalDiscs,
                              ),
                              style: liveTokens.mono(
                                size: 10.5,
                                weight: FontWeight.w600,
                                color: liveTokens.inkPrimary,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        for (int i = 0; i < disc.tracks.length; i++)
                          TrackRowTile(
                            track: disc.tracks[i],
                            displayNumber:
                                disc.tracks[i].trackNumber ?? (i + 1),
                            isActive: disc.tracks[i].id == activeTrack?.id,
                            isPlaying:
                                live.playback.isPlaying &&
                                disc.tracks[i].id == activeTrack?.id,
                            tokens: liveTokens,
                            strings: live.strings,
                            albumArtistContext: album.artist,
                            onPlay: () {
                              final int flatIdx =
                                  idxById[disc.tracks[i].id] ?? i;
                              live.onPlayAlbumTrackAt?.call(album, flatIdx);
                            },
                            onAddToQueue: () =>
                                live.onAddToQueue(disc.tracks[i]),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openBottomSheet(
    BuildContext context, {
    required String title,
    required Widget Function(
      MobileNowPlayingScreen live,
      DeadwaxTokens liveTokens,
    )
    builder,
  }) {
    final DeadwaxTokens initialSkinTokens = _resolveSkinTokensFor(widget);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: initialSkinTokens.bgSurface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: initialSkinTokens.borderHairline),
      ),
      builder: (BuildContext sheetContext) {
        return ValueListenableBuilder<MobileNowPlayingScreen>(
          valueListenable: _liveWidget,
          builder: (BuildContext _, MobileNowPlayingScreen live, Widget? _) {
            final DeadwaxTokens liveTokens = _resolveSkinTokensFor(live);
            return FractionallySizedBox(
              heightFactor: 0.78,
              child: ColoredBox(
                color: liveTokens.bgSurface,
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
                      Expanded(child: builder(live, liveTokens)),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _NowPlayingDiscPill extends StatelessWidget {
  const _NowPlayingDiscPill({
    required this.label,
    required this.isSelected,
    required this.tokens,
    required this.onTap,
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
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? tokens.effectiveActivePillBg : tokens.bgCanvas,
          border: Border.all(
            color: isSelected
                ? tokens.effectiveActivePillBg
                : tokens.borderHairline,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        child: Text(
          label,
          style: tokens.mono(
            size: 10,
            weight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? tokens.effectiveActivePillFg
                : tokens.inkSecondary,
            letterSpacing: 0.8,
          ),
        ),
      ),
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
