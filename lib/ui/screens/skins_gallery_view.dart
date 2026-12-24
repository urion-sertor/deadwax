import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/theme_engine.dart';
import '../widgets/smooth_scroll_area.dart';

/// Archival catalog of registered Theme Engine skins (`SLICES.md` S-04).
///
/// Displays live visual specimens, typography stacks, palettes, and matched
/// albums from the user's local library with 1-click album open / play.
class SkinsGalleryView extends StatelessWidget {
  const SkinsGalleryView({
    required this.albums,
    required this.coreMode,
    required this.tokens,
    required this.strings,
    required this.onOpenAlbum,
    required this.onPlayAlbum,
    this.artisanalSkinsEnabled = true,
    this.onBack,
    super.key,
  });

  final List<Album> albums;
  final DeadwaxThemeMode coreMode;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<Album> onOpenAlbum;
  final ValueChanged<Album> onPlayAlbum;
  final bool artisanalSkinsEnabled;
  final VoidCallback? onBack;

  List<Album> _matchedAlbumsFor(AlbumSkinSpec spec) {
    if (spec.id == AlbumSkinId.deadwaxCore) {
      return albums
          .where(
            (Album a) =>
                ThemeEngine.activeSpecForAlbum(
                  a,
                  artisanalSkinsEnabled: artisanalSkinsEnabled,
                ).id ==
                spec.id,
          )
          .toList();
    }
    return albums.where((Album a) => a.resolvedSkinId == spec.id).toList();
  }

  @override
  Widget build(BuildContext context) {
    final int artisanalMatches = artisanalSkinsEnabled
        ? albums
              .where(
                (Album a) =>
                    ThemeEngine.activeSpecForAlbum(
                      a,
                      artisanalSkinsEnabled: artisanalSkinsEnabled,
                    ).id.isArtisanal,
              )
              .length
        : 0;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isWide = constraints.maxWidth >= 980;
        final double hPad = isWide ? 32 : 16;

        return DeadwaxScrollArea(
          builder: (BuildContext context, ScrollController controller) {
            return SingleChildScrollView(
              controller: controller,
              padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (onBack != null) ...<Widget>[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: onBack,
                          style: TextButton.styleFrom(
                            enabledMouseCursor: SystemMouseCursors.click,
                            foregroundColor: tokens.inkSecondary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(2),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: Text(
                            strings.navSettings,
                            style: tokens.mono(
                              size: 11,
                              color: tokens.inkSecondary,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                strings.skinsGalleryTitle,
                                style: tokens.display(),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                strings.skinsGallerySubtitle,
                                style: tokens.ui(
                                  size: 13.5,
                                  color: tokens.inkSecondary,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isWide) ...<Widget>[
                          const SizedBox(width: 24),
                          Text(
                            strings.formatSkinAlbumMatches(artisanalMatches),
                            style: tokens.mono(
                              size: 11,
                              color: artisanalMatches > 0
                                  ? tokens.inkPrimary
                                  : tokens.inkMuted,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 22),
                    if (isWide)
                      _buildTwoColumnGrid()
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (int i = 0; i < ThemeEngine.catalog.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(height: 18),
                            _SkinSpecimenPlate(
                              key: ValueKey<String>(
                                'skin-plate-${ThemeEngine.catalog[i].id.id}',
                              ),
                              spec: ThemeEngine.catalog[i],
                              matchedAlbums: _matchedAlbumsFor(
                                ThemeEngine.catalog[i],
                              ),
                              coreMode: coreMode,
                              tokens: tokens,
                              strings: strings,
                              expandBody: false,
                              onOpenAlbum: onOpenAlbum,
                              onPlayAlbum: onPlayAlbum,
                            ),
                          ],
                        ],
                      ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tokens.bgSurface,
                        border: Border.all(color: tokens.borderHairline),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: tokens.inkSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              strings.skinsAutoDetectionNote,
                              style: tokens.ui(
                                size: 12.5,
                                color: tokens.inkSecondary,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTwoColumnGrid() {
    const List<AlbumSkinSpec> items = ThemeEngine.catalog;
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < items.length; i += 2) {
      final AlbumSkinSpec left = items[i];
      final AlbumSkinSpec? right = (i + 1) < items.length ? items[i + 1] : null;
      if (i > 0) {
        rows.add(const SizedBox(height: 20));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _SkinSpecimenPlate(
                  key: ValueKey<String>('skin-plate-${left.id.id}'),
                  spec: left,
                  matchedAlbums: _matchedAlbumsFor(left),
                  coreMode: coreMode,
                  tokens: tokens,
                  strings: strings,
                  onOpenAlbum: onOpenAlbum,
                  onPlayAlbum: onPlayAlbum,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: right != null
                    ? _SkinSpecimenPlate(
                        key: ValueKey<String>('skin-plate-${right.id.id}'),
                        spec: right,
                        matchedAlbums: _matchedAlbumsFor(right),
                        coreMode: coreMode,
                        tokens: tokens,
                        strings: strings,
                        onOpenAlbum: onOpenAlbum,
                        onPlayAlbum: onPlayAlbum,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _SkinSpecimenPlate extends StatelessWidget {
  const _SkinSpecimenPlate({
    required this.spec,
    required this.matchedAlbums,
    required this.coreMode,
    required this.tokens,
    required this.strings,
    required this.onOpenAlbum,
    required this.onPlayAlbum,
    this.expandBody = true,
    super.key,
  });

  final AlbumSkinSpec spec;
  final List<Album> matchedAlbums;
  final DeadwaxThemeMode coreMode;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<Album> onOpenAlbum;
  final ValueChanged<Album> onPlayAlbum;
  final bool expandBody;

  @override
  Widget build(BuildContext context) {
    final AlbumThemeTokens specTheme = spec.resolveTokens(coreMode: coreMode);
    final String statusText = switch ((spec.id, spec.isImplemented)) {
      (AlbumSkinId.deadwaxCore, _) => strings.skinStatusFallback,
      (_, true) => strings.skinStatusAvailable,
      (_, false) => strings.skinStatusComingS05,
    };
    final Color statusColor = switch ((spec.id, spec.isImplemented)) {
      (AlbumSkinId.deadwaxCore, _) => tokens.inkSecondary,
      (_, true) => tokens.stateLive,
      (_, false) => tokens.stateWarn,
    };

    final Widget metadataBody = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  spec.eraLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(
                    size: 10,
                    color: tokens.inkMuted,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.6),
                  ),
                  borderRadius: const BorderRadius.all(
                    Radius.circular(2),
                  ),
                ),
                child: Text(
                  statusText,
                  style: tokens.mono(
                    size: 9,
                    weight: FontWeight.w600,
                    color: statusColor,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            spec.description(strings),
            style: tokens.ui(
              size: 13,
              color: tokens.inkSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Text(
                '${strings.skinTypographyLabel}: ',
                style: tokens.mono(
                  size: 9.5,
                  color: tokens.inkMuted,
                  letterSpacing: 0.8,
                ),
              ),
              Expanded(
                child: Text(
                  spec.typographyLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(
                    size: 10,
                    color: tokens.inkPrimary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                '${strings.skinPaletteLabel}: ',
                style: tokens.mono(
                  size: 9.5,
                  color: tokens.inkMuted,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 6),
              for (final Color swatch in spec.previewSwatches) ...<Widget>[
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    color: swatch,
                    border: Border.all(color: tokens.borderHairline),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: tokens.borderHairline),
          const SizedBox(height: 12),
          Text(
            '${strings.skinMatchedSectionLabel} (${matchedAlbums.length})',
            style: tokens.mono(
              size: 9.5,
              color: tokens.inkMuted,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 8),
          if (matchedAlbums.isEmpty)
            Text(
              strings.skinNoMatchedAlbums,
              style: tokens.ui(size: 12, color: tokens.inkMuted),
            )
          else
            for (final Album album in matchedAlbums.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${album.catalogNumber ?? 'DW-000'} · ${album.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.ui(
                          size: 13,
                          weight: FontWeight.w500,
                          color: tokens.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 30,
                      child: OutlinedButton(
                        key: ValueKey<String>(
                          'skin-open-album-${album.id}',
                        ),
                        onPressed: () => onOpenAlbum(album),
                        style: OutlinedButton.styleFrom(
                          enabledMouseCursor: SystemMouseCursors.click,
                          foregroundColor: tokens.inkPrimary,
                          side: BorderSide(
                            color: tokens.borderHairline,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(
                              Radius.circular(2),
                            ),
                          ),
                        ),
                        child: Text(
                          strings.skinOpenAlbumAction,
                          style: tokens.mono(
                            size: 9.5,
                            weight: FontWeight.w600,
                            color: tokens.inkPrimary,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      height: 30,
                      width: 30,
                      child: FilledButton(
                        onPressed: () => onPlayAlbum(album),
                        style: FilledButton.styleFrom(
                          enabledMouseCursor: SystemMouseCursors.click,
                          backgroundColor: tokens.accentPrimary,
                          foregroundColor: tokens.accentInverse,
                          padding: EdgeInsets.zero,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(
                              Radius.circular(2),
                            ),
                          ),
                        ),
                        child: const Icon(Icons.play_arrow, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: expandBody ? MainAxisSize.max : MainAxisSize.min,
        children: <Widget>[
          ClipRect(
            child: spec.buildSpecimenPreview(
              context,
              themeTokens: specTheme,
              strings: strings,
            ),
          ),
          Container(height: 1, color: tokens.borderHairline),
          if (expandBody) Expanded(child: metadataBody) else metadataBody,
        ],
      ),
    );
  }
}
