import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/theme_engine.dart';
import '../widgets/album_artwork_view.dart';
import '../widgets/smooth_scroll_area.dart';
import '../widgets/track_row_tile.dart';

/// Gallery Shelf view (*Archival Museum*, `DESIGN.md` section 2.3 & 5).
///
/// Covers rest directly on `bgCanvas` with `0px` radius, zero nested cards,
/// and strictly 3 micro-lines below each `1:1` cover. Single click enters the
/// album; clicking the circular Play button plays the album immediately.
class ShelfView extends StatelessWidget {
  const ShelfView({
    required this.shelfTitle,
    required this.albums,
    required this.isScanning,
    required this.tokens,
    required this.strings,
    required this.activeAlbumId,
    required this.onSelectAlbum,
    required this.onPlayAlbum,
    required this.onAddMusicFolder,
    this.artisanalSkinsEnabled = true,
    super.key,
  });

  final String shelfTitle;
  final List<Album> albums;
  final bool isScanning;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final String? activeAlbumId;
  final ValueChanged<Album> onSelectAlbum;
  final ValueChanged<Album> onPlayAlbum;
  final VoidCallback onAddMusicFolder;
  final bool artisanalSkinsEnabled;

  @override
  Widget build(BuildContext context) {
    if (albums.isEmpty) {
      return _EmptyShelfOnboarding(
        tokens: tokens,
        strings: strings,
        isScanning: isScanning,
        onAddMusicFolder: onAddMusicFolder,
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final int crossAxisCount;
        final double spacing;
        final double horizontalPad;

        if (width >= 1320) {
          crossAxisCount = 5;
          spacing = 28;
          horizontalPad = 36;
        } else if (width >= 1020) {
          crossAxisCount = 4;
          spacing = 24;
          horizontalPad = 32;
        } else if (width >= 680) {
          crossAxisCount = 3;
          spacing = 20;
          horizontalPad = 24;
        } else {
          crossAxisCount = 2;
          spacing = 16;
          horizontalPad = 16;
        }

        final double gridWidth = width - (horizontalPad * 2);
        final double itemWidth =
            (gridWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;
        final double itemHeight = itemWidth + 78;
        final double childAspectRatio =
            itemWidth > 0 && itemHeight > 0 ? itemWidth / itemHeight : 0.74;

        return DeadwaxScrollArea(
          builder: (BuildContext context, ScrollController controller) {
            return CustomScrollView(
              controller: controller,
              slivers: <Widget>[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    24,
                    horizontalPad,
                    16,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            shelfTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.display(),
                          ),
                        ),
                        Text(
                          strings.formatAlbumCount(albums.length),
                          style: tokens.mono(
                            size: 11,
                            color: tokens.inkMuted,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    4,
                    horizontalPad,
                    36,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: spacing,
                      mainAxisSpacing: spacing + 8,
                      childAspectRatio: childAspectRatio,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        final Album album = albums[index];
                        return _ShelfAlbumPiece(
                          key: ValueKey<String>('shelf-album-${album.id}'),
                          album: album,
                          isPlayingAlbum: album.id == activeAlbumId,
                          artisanalSkinsEnabled: artisanalSkinsEnabled,
                          tokens: tokens,
                          strings: strings,
                          onTap: () => onSelectAlbum(album),
                          onPlayTap: () => onPlayAlbum(album),
                        );
                      },
                      childCount: albums.length,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ShelfAlbumPiece extends StatefulWidget {
  const _ShelfAlbumPiece({
    required this.album,
    required this.isPlayingAlbum,
    required this.artisanalSkinsEnabled,
    required this.tokens,
    required this.strings,
    required this.onTap,
    required this.onPlayTap,
    super.key,
  });

  final Album album;
  final bool isPlayingAlbum;
  final bool artisanalSkinsEnabled;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onTap;
  final VoidCallback onPlayTap;

  @override
  State<_ShelfAlbumPiece> createState() => _ShelfAlbumPieceState();
}

class _ShelfAlbumPieceState extends State<_ShelfAlbumPiece> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Album album = widget.album;
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final bool hasArtisanalSkin = ThemeEngine.activeSpecForAlbum(
      album,
      artisanalSkinsEnabled: widget.artisanalSkinsEnabled,
    ).id.isArtisanal;
    final String artistLine = album.artist.trim().isNotEmpty
        ? album.artist.trim()
        : strings.unknownArtist;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Stack(
              children: <Widget>[
                AlbumArtworkView(
                  tokens: tokens,
                  artworkPath: album.artwork?.filePath,
                  catalogNumber: album.catalogNumber,
                  title: album.title,
                ),
                if (_hovered || widget.isPlayingAlbum)
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: FilledButton(
                        onPressed: widget.onPlayTap,
                        style: FilledButton.styleFrom(
                          enabledMouseCursor: SystemMouseCursors.click,
                          backgroundColor: tokens.accentPrimary,
                          foregroundColor: tokens.accentInverse,
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                        ),
                        child: Icon(
                          widget.isPlayingAlbum
                              ? Icons.graphic_eq
                              : Icons.play_arrow,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    album.catalogNumber ?? 'DW-000',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.mono(
                      size: 10,
                      color: widget.isPlayingAlbum
                          ? tokens.inkPrimary
                          : tokens.inkMuted,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                Text(
                  hasArtisanalSkin
                      ? strings.customSkinBadge
                      : strings.coreSkinBadge,
                  style: tokens.mono(
                    size: 10,
                    weight: hasArtisanalSkin
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: hasArtisanalSkin
                        ? tokens.inkPrimary
                        : tokens.inkMuted,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              album.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.ui(
                size: 14,
                weight: FontWeight.w600,
                color: tokens.inkPrimary,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$artistLine · ${strings.formatAlbumTechLine(album)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.ui(
                size: 12,
                color: tokens.inkSecondary,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyShelfOnboarding extends StatelessWidget {
  const _EmptyShelfOnboarding({
    required this.tokens,
    required this.strings,
    required this.isScanning,
    required this.onAddMusicFolder,
  });

  final DeadwaxTokens tokens;
  final AppStrings strings;
  final bool isScanning;
  final VoidCallback onAddMusicFolder;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                strings.emptyShelfEyebrow,
                style: tokens.mono(
                  size: 11,
                  color: tokens.inkMuted,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.emptyShelfTitle,
                style: tokens.display(
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                strings.emptyShelfBody,
                style: tokens.ui(
                  size: 14,
                  color: tokens.inkSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                height: 46,
                child: FilledButton.icon(
                  key: const Key('onboarding-add-folder-button'),
                  onPressed: isScanning ? null : onAddMusicFolder,
                  style: FilledButton.styleFrom(
                    enabledMouseCursor: SystemMouseCursors.click,
                    backgroundColor: tokens.accentPrimary,
                    foregroundColor: tokens.accentInverse,
                    disabledBackgroundColor: tokens.bgElevated,
                    disabledForegroundColor: tokens.inkMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: Text(
                    strings.addMusicFolder,
                    style: tokens.mono(
                      size: 12,
                      weight: FontWeight.w600,
                      color: tokens.accentInverse,
                      letterSpacing: 0.9,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Searchable flat archival index of all tracks across the library.
class AllTracksCatalogView extends StatefulWidget {
  const AllTracksCatalogView({
    required this.albums,
    required this.activeTrackId,
    required this.isPlaying,
    required this.isDesktopPlatform,
    required this.tokens,
    required this.strings,
    required this.onPlayFromList,
    required this.onAddToQueue,
    required this.onOpenAlbum,
    super.key,
  });

  final List<Album> albums;
  final String? activeTrackId;
  final bool isPlaying;
  final bool isDesktopPlatform;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final void Function(List<AudioTrack> tracks, int startIndex) onPlayFromList;
  final ValueChanged<AudioTrack> onAddToQueue;
  final ValueChanged<Album> onOpenAlbum;

  @override
  State<AllTracksCatalogView> createState() => _AllTracksCatalogViewState();
}

class _AllTracksCatalogViewState extends State<AllTracksCatalogView> {
  final TextEditingController _filterController = TextEditingController();
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  late List<({Album album, AudioTrack track})> _allPairs;
  late List<({Album album, AudioTrack track})> _filteredPairs;
  late List<AudioTrack> _filteredTracks;
  String _query = '';
  String? _selectedTrackId;

  @override
  void initState() {
    super.initState();
    _rebuildPairs();
  }

  @override
  void didUpdateWidget(covariant AllTracksCatalogView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.albums, widget.albums)) {
      _rebuildPairs();
    }
  }

  void _rebuildPairs() {
    final List<({Album album, AudioTrack track})> pairs =
        <({Album album, AudioTrack track})>[];
    for (final Album album in widget.albums) {
      for (final AudioTrack track in album.tracks) {
        pairs.add((album: album, track: track));
      }
    }
    _allPairs = pairs;
    _recomputeFilter();
  }

  void _recomputeFilter() {
    final String q = _query.trim().toLowerCase();
    _filteredPairs = q.isEmpty
        ? _allPairs
        : _allPairs.where((({Album album, AudioTrack track}) item) {
            return item.track.title.toLowerCase().contains(q) ||
                item.track.artist.toLowerCase().contains(q) ||
                item.album.title.toLowerCase().contains(q);
          }).toList();
    _filteredTracks = _filteredPairs
        .map((({Album album, AudioTrack track}) e) => e.track)
        .toList();
  }

  @override
  void dispose() {
    _filterController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final List<({Album album, AudioTrack track})> filtered = _filteredPairs;
    final List<AudioTrack> trackSequence = _filteredTracks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 14),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    strings.navTracks,
                    style: tokens.display(),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    strings.formatTrackCount(filtered.length),
                    style: tokens.mono(size: 11, color: tokens.inkMuted),
                  ),
                ],
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: TextField(
                  controller: _filterController,
                  onChanged: (String value) {
                    setState(() {
                      _query = value;
                      _recomputeFilter();
                    });
                  },
                  style: tokens.ui(size: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(
                      Icons.search,
                      size: 16,
                      color: tokens.inkMuted,
                    ),
                    hintText: strings.isEs
                        ? 'Filtrar pista, artista o álbum...'
                        : 'Filter track, artist, or album...',
                    hintStyle: tokens.ui(size: 12, color: tokens.inkMuted),
                    filled: true,
                    fillColor: tokens.bgSurface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                      borderSide: BorderSide(color: tokens.borderHairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                      borderSide: BorderSide(color: tokens.inkSecondary),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(height: 1, color: tokens.borderHairline),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    strings.noTrackLoaded,
                    style: tokens.ui(size: 14, color: tokens.inkSecondary),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.only(bottom: 28),
                  itemCount: filtered.length,
                  itemBuilder: (BuildContext context, int index) {
                    final ({Album album, AudioTrack track}) item =
                        filtered[index];
                    return TrackRowTile(
                      track: item.track,
                      displayNumber: index + 1,
                      isActive: item.track.id == widget.activeTrackId,
                      isPlaying:
                          widget.isPlaying &&
                          item.track.id == widget.activeTrackId,
                      isDesktopPlatform: widget.isDesktopPlatform,
                      isSelected: item.track.id == _selectedTrackId,
                      onSelect: () =>
                          setState(() => _selectedTrackId = item.track.id),
                      tokens: tokens,
                      strings: strings,
                      showAlbumSubtitle: true,
                      onPlay: () =>
                          widget.onPlayFromList(trackSequence, index),
                      onAddToQueue: () => widget.onAddToQueue(item.track),
                      onOpenAlbum: () => widget.onOpenAlbum(item.album),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
