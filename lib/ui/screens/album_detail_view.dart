import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/theme_engine.dart';
import '../widgets/album_artwork_view.dart';
import '../widgets/smooth_scroll_area.dart';
import '../widgets/track_row_tile.dart';

/// Album Detail view powered by the Deadwax Theme Engine (`DESIGN.md` §3–§5):
/// transforms backdrop, typography, wordmark lockup, disc selector pills, and
/// contextual skin accents for supported albums while falling back cleanly to
/// *Archival Museum* (*Deadwax Core*).
class AlbumDetailView extends StatefulWidget {
  const AlbumDetailView({
    required this.album,
    required this.backLabel,
    required this.activeTrackId,
    required this.isPlaying,
    required this.isDesktopPlatform,
    required this.tokens,
    required this.strings,
    required this.onBack,
    required this.onPlayAlbum,
    required this.onShuffleAlbum,
    required this.onAddAlbumToQueue,
    required this.onPlayTrackAtIndex,
    required this.onAddToQueue,
    required this.onOpenLinerNotes,
    this.artisanalSkinsEnabled = true,
    super.key,
  });

  final Album album;
  final String backLabel;
  final String? activeTrackId;
  final bool isPlaying;
  final bool isDesktopPlatform;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onBack;
  final VoidCallback onPlayAlbum;
  final VoidCallback onShuffleAlbum;
  final VoidCallback onAddAlbumToQueue;
  final ValueChanged<int> onPlayTrackAtIndex;
  final ValueChanged<AudioTrack> onAddToQueue;
  final VoidCallback onOpenLinerNotes;
  final bool artisanalSkinsEnabled;

  @override
  State<AlbumDetailView> createState() => _AlbumDetailViewState();
}

class _AlbumDetailViewState extends State<AlbumDetailView> {
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  int? _selectedDiscNumber;
  String? _selectedTrackId;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AlbumDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.album.id != widget.album.id) {
      _selectedDiscNumber = null;
      _selectedTrackId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Album album = widget.album;
    final AlbumSkinSpec skin = ThemeEngine.activeSpecForAlbum(
      album,
      artisanalSkinsEnabled: widget.artisanalSkinsEnabled,
    );
    final AlbumThemeTokens themeTokens = skin.resolveTokens(
      coreMode: widget.tokens.mode,
    );
    final DeadwaxTokens tokens = themeTokens.tokens;
    final AppStrings strings = widget.strings;
    final List<AudioTrack> flatTracks = album.tracks;
    final Map<String, int> flatIndexById = <String, int>{
      for (int i = 0; i < flatTracks.length; i++) flatTracks[i].id: i,
    };

    final List<DiscGroup> visibleDiscs = _selectedDiscNumber == null
        ? album.discs
        : album.discs
              .where((DiscGroup d) => d.discNumber == _selectedDiscNumber)
              .toList();

    final AlbumSkinContext skinContext = AlbumSkinContext(
      album: album,
      activeTrack: null,
      playback: const PlaybackSnapshot.idle(),
      queue: PlaybackQueueState.empty(),
      themeTokens: themeTokens,
      strings: strings,
      selectedDiscNumber: _selectedDiscNumber,
      onSelectDiscNumber: (int? disc) =>
          setState(() => _selectedDiscNumber = disc),
      onOpenLinerNotes: album.hasLinerNotes ? widget.onOpenLinerNotes : null,
    );

    return skin.buildBackdrop(
      artworkPath: album.artwork?.filePath,
      themeTokens: themeTokens,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool isWide = constraints.maxWidth >= 760;
          final double hPad = isWide ? 32 : 16;

          return CustomScrollView(
            controller: _scrollController,
            slivers: <Widget>[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 12),
                sliver: SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: widget.onBack,
                      style: TextButton.styleFrom(
                        enabledMouseCursor: SystemMouseCursors.click,
                        foregroundColor: tokens.inkSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: Text(
                        widget.backLabel,
                        style: tokens.mono(
                          size: 11,
                          color: tokens.inkSecondary,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 24),
                sliver: SliverToBoxAdapter(
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            AlbumArtworkView(
                              tokens: tokens,
                              artworkPath: album.artwork?.filePath,
                              catalogNumber: album.catalogNumber,
                              title: album.title,
                              size: 220,
                            ),
                            const SizedBox(width: 28),
                            Expanded(
                              child: _buildHeaderMeta(
                                context,
                                skin: skin,
                                themeTokens: themeTokens,
                                skinContext: skinContext,
                                isWide: true,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 260,
                                ),
                                child: AlbumArtworkView(
                                  tokens: tokens,
                                  artworkPath: album.artwork?.filePath,
                                  catalogNumber: album.catalogNumber,
                                  title: album.title,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            _buildHeaderMeta(
                              context,
                              skin: skin,
                              themeTokens: themeTokens,
                              skinContext: skinContext,
                              isWide: false,
                            ),
                          ],
                        ),
                ),
              ),
              if (album.isMultiDisc)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 14),
                  sliver: SliverToBoxAdapter(
                    child: _buildDiscSelector(tokens),
                  ),
                ),
              SliverToBoxAdapter(
                child: Container(height: 1, color: tokens.borderHairline),
              ),
              for (final DiscGroup disc in visibleDiscs) ...<Widget>[
                if (album.isMultiDisc)
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: hPad,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.bgSurface.withValues(alpha: 0.78),
                        border: Border(
                          bottom: BorderSide(color: tokens.borderHairline),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Text(
                            strings.formatDiscFraction(
                              disc.discNumber,
                              album.totalDiscs,
                            ),
                            style: tokens.mono(
                              size: 11,
                              weight: FontWeight.w600,
                              color: tokens.inkPrimary,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            strings.formatTrackCount(disc.trackCount),
                            style: tokens.mono(
                              size: 10,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      final AudioTrack track = disc.tracks[index];
                      final int flatIdx = flatIndexById[track.id] ?? index;
                      return Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 20 : 4,
                        ),
                        child: TrackRowTile(
                          key: ValueKey<String>('album-track-${track.id}'),
                          track: track,
                          displayNumber: track.trackNumber ?? (index + 1),
                          isActive: track.id == widget.activeTrackId,
                          isPlaying:
                              widget.isPlaying &&
                              track.id == widget.activeTrackId,
                          isDesktopPlatform: widget.isDesktopPlatform,
                          isSelected: track.id == _selectedTrackId,
                          onSelect: () =>
                              setState(() => _selectedTrackId = track.id),
                          tokens: tokens,
                          strings: strings,
                          albumArtistContext: album.artist,
                          onPlay: () => widget.onPlayTrackAtIndex(flatIdx),
                          onAddToQueue: () => widget.onAddToQueue(track),
                        ),
                      );
                    },
                    childCount: disc.tracks.length,
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderMeta(
    BuildContext context, {
    required AlbumSkinSpec skin,
    required AlbumThemeTokens themeTokens,
    required AlbumSkinContext skinContext,
    required bool isWide,
  }) {
    final Album album = widget.album;
    final DeadwaxTokens tokens = themeTokens.tokens;
    final AppStrings strings = widget.strings;
    final Widget? skinAccent = skin.buildAlbumDetailAccent(
      context,
      skinContext,
    );

    final List<String> metaParts = <String>[
      album.catalogNumber ?? 'DW-000',
      if (album.year != null) album.year.toString(),
      if (album.genre != null && album.genre!.isNotEmpty)
        album.genre!.toUpperCase(),
      strings.formatAlbumTechLine(album),
      if (album.totalDurationMs > 0) formatDurationMs(album.totalDurationMs),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (skinAccent != null) ...<Widget>[
          skinAccent,
          const SizedBox(height: 10),
        ],
        Text(
          metaParts.join(' · '),
          style: tokens.mono(
            size: 11,
            color: tokens.inkMuted,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        skin.buildAlbumTitleLockup(
          title: album.title,
          themeTokens: themeTokens,
          fontSize: isWide ? 32 : 26,
        ),
        const SizedBox(height: 6),
        Text(
          album.artist.trim().isNotEmpty
              ? album.artist.trim()
              : strings.unknownArtist,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tokens.ui(
            size: 16,
            weight: FontWeight.w500,
            color: tokens.inkSecondary,
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 44,
              height: 44,
              child: FilledButton(
                key: const Key('album-play-button'),
                onPressed: widget.onPlayAlbum,
                style: FilledButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  backgroundColor: tokens.accentPrimary,
                  foregroundColor: tokens.accentInverse,
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
                child: const Icon(Icons.play_arrow, size: 24),
              ),
            ),
            SizedBox(
              width: 38,
              height: 38,
              child: OutlinedButton(
                key: const Key('album-shuffle-button'),
                onPressed: widget.onShuffleAlbum,
                style: _iconActionStyle(tokens),
                child: const Icon(Icons.shuffle, size: 17),
              ),
            ),
            SizedBox(
              width: 38,
              height: 38,
              child: OutlinedButton(
                key: const Key('album-add-queue-button'),
                onPressed: widget.onAddAlbumToQueue,
                style: _iconActionStyle(tokens),
                child: const Icon(Icons.playlist_add, size: 19),
              ),
            ),
            if (album.hasLinerNotes)
              SizedBox(
                height: 38,
                child: OutlinedButton.icon(
                  key: const Key('album-liner-notes-button'),
                  onPressed: widget.onOpenLinerNotes,
                  style: OutlinedButton.styleFrom(
                    enabledMouseCursor: SystemMouseCursors.click,
                    foregroundColor: tokens.inkPrimary,
                    backgroundColor: tokens.bgSurface.withValues(alpha: 0.72),
                    side: BorderSide(
                      color: skin.id.isArtisanal
                          ? tokens.accentPrimary.withValues(alpha: 0.55)
                          : tokens.borderHairline,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                  icon: Icon(
                    Icons.menu_book_outlined,
                    size: 15,
                    color: skin.id.isArtisanal
                        ? tokens.accentPrimary
                        : tokens.inkSecondary,
                  ),
                  label: Text(
                    album.linerNotes.length == 1
                        ? album.linerNotes.first.title
                        : '${strings.tabLinerNotes} (${album.linerNotes.length})',
                    style: tokens.mono(
                      size: 10.5,
                      weight: FontWeight.w600,
                      color: tokens.inkPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiscSelector(DeadwaxTokens tokens) {
    final AppStrings strings = widget.strings;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _DiscFilterPill(
          label: strings.allDiscsLabel,
          isSelected: _selectedDiscNumber == null,
          tokens: tokens,
          onTap: () => setState(() => _selectedDiscNumber = null),
        ),
        for (final DiscGroup disc in widget.album.discs)
          _DiscFilterPill(
            label:
                '${strings.formatDiscLabel(disc.discNumber)} (${disc.trackCount})',
            isSelected: _selectedDiscNumber == disc.discNumber,
            tokens: tokens,
            onTap: () => setState(() => _selectedDiscNumber = disc.discNumber),
          ),
      ],
    );
  }

  ButtonStyle _iconActionStyle(DeadwaxTokens tokens) {
    return OutlinedButton.styleFrom(
      enabledMouseCursor: SystemMouseCursors.click,
      foregroundColor: tokens.inkPrimary,
      backgroundColor: tokens.bgSurface.withValues(alpha: 0.72),
      side: BorderSide(color: tokens.borderHairline),
      padding: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)),
      ),
    );
  }
}

class _DiscFilterPill extends StatelessWidget {
  const _DiscFilterPill({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? tokens.effectiveActivePillBg : tokens.bgSurface,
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
            size: 11,
            weight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? tokens.effectiveActivePillFg
                : tokens.inkSecondary,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}
