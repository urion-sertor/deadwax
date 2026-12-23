import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/cover_palette_extractor.dart' show AmbientArtworkVeil;
import '../theme/deadwax_tokens.dart';
import '../widgets/album_artwork_view.dart';
import '../widgets/smooth_scroll_area.dart';
import '../widgets/track_row_tile.dart';

/// Archival Album Detail view supporting multi-disc separation (`DISC 1 / DISC 2`),
/// subtle ambient cover veil (`<= 12%`), Play/Shuffle/Queue controls,
/// double-click + right-click on desktop tracks, and direct Liner Notes access.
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
    final DeadwaxTokens tokens = widget.tokens;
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

    return AmbientArtworkVeil(
      artworkPath: album.artwork?.filePath,
      tokens: tokens,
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
                            Expanded(child: _buildHeaderMeta()),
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
                            _buildHeaderMeta(),
                          ],
                        ),
                ),
              ),
              if (album.isMultiDisc)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 14),
                  sliver: SliverToBoxAdapter(
                    child: _buildDiscSelector(),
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
                        color: tokens.bgSurface.withValues(alpha: 0.72),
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

  Widget _buildHeaderMeta() {
    final Album album = widget.album;
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;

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
        Text(
          metaParts.join(' · '),
          style: tokens.mono(
            size: 11,
            color: tokens.inkMuted,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          album.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: tokens.display(
            size: 30,
            height: 1.12,
          ),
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
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            SizedBox(
              height: 40,
              child: FilledButton.icon(
                key: const Key('album-play-button'),
                onPressed: widget.onPlayAlbum,
                style: FilledButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  backgroundColor: tokens.accentPrimary,
                  foregroundColor: tokens.accentInverse,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(
                  strings.playAlbum,
                  style: tokens.mono(
                    size: 11,
                    weight: FontWeight.w600,
                    color: tokens.accentInverse,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                key: const Key('album-shuffle-button'),
                onPressed: widget.onShuffleAlbum,
                style: _secondaryButtonStyle(tokens),
                icon: const Icon(Icons.shuffle, size: 16),
                label: Text(
                  strings.shuffleAlbum,
                  style: tokens.mono(
                    size: 11,
                    color: tokens.inkPrimary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                onPressed: widget.onAddAlbumToQueue,
                style: _secondaryButtonStyle(tokens),
                icon: const Icon(Icons.playlist_add, size: 18),
                label: Text(
                  strings.addToQueueAction.toUpperCase(),
                  style: tokens.mono(
                    size: 11,
                    color: tokens.inkPrimary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
            if (album.hasLinerNotes)
              SizedBox(
                height: 40,
                child: OutlinedButton.icon(
                  key: const Key('album-liner-notes-button'),
                  onPressed: widget.onOpenLinerNotes,
                  style: _secondaryButtonStyle(tokens),
                  icon: const Icon(Icons.article_outlined, size: 16),
                  label: Text(
                    '${strings.tabLinerNotes} (${album.linerNotes.length})',
                    style: tokens.mono(
                      size: 11,
                      color: tokens.inkPrimary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiscSelector() {
    final DeadwaxTokens tokens = widget.tokens;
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

  ButtonStyle _secondaryButtonStyle(DeadwaxTokens tokens) {
    return OutlinedButton.styleFrom(
      enabledMouseCursor: SystemMouseCursors.click,
      foregroundColor: tokens.inkPrimary,
      backgroundColor: tokens.bgSurface.withValues(alpha: 0.65),
      side: BorderSide(color: tokens.borderHairline),
      padding: const EdgeInsets.symmetric(horizontal: 14),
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
          color: isSelected ? tokens.accentPrimary : tokens.bgSurface,
          border: Border.all(
            color: isSelected ? tokens.accentPrimary : tokens.borderHairline,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        child: Text(
          label,
          style: tokens.mono(
            size: 11,
            weight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? tokens.accentInverse : tokens.inkSecondary,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}
