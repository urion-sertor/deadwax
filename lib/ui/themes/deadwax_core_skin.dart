import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/cover_palette_extractor.dart' show AmbientArtworkVeil;
import '../theme/deadwax_tokens.dart';
import 'album_skin.dart';

/// Fallback skin implementing *Archival Museum* (`DESIGN.md` sections 2 & 4.4).
///
/// Inherits the active Obsidiana or Cotton Paper palette and overlays an
/// ultra-subtle `<= 12%` top-corner ambient tint extracted from album artwork.
final class DeadwaxCoreSkin extends AlbumSkinSpec {
  const DeadwaxCoreSkin();

  @override
  AlbumSkinId get id => AlbumSkinId.deadwaxCore;

  @override
  String get displayName => 'Deadwax Core';

  @override
  String get eraLabel => 'ARCHIVAL MUSEUM · FALLBACK';

  @override
  String get typographyLabel => 'Syne · DM Sans · JetBrains Mono';

  @override
  bool get isImplemented => true;

  @override
  List<Color> get previewSwatches => const <Color>[
    Color(0xFF080808),
    Color(0xFF0E0E0E),
    Color(0xFF202020),
    Color(0xFF8A8A8A),
    Color(0xFFF8F8F8),
  ];

  @override
  String description(AppStrings strings) => strings.skinCoreDescription;

  @override
  AlbumThemeTokens resolveTokens({required DeadwaxThemeMode coreMode}) {
    return AlbumThemeTokens(
      skinId: AlbumSkinId.deadwaxCore,
      tokens: DeadwaxTokens.fromMode(coreMode),
    );
  }

  @override
  Widget buildBackdrop({
    required Widget child,
    required AlbumThemeTokens themeTokens,
    String? artworkPath,
  }) {
    return AmbientArtworkVeil(
      artworkPath: artworkPath,
      tokens: themeTokens.tokens,
      child: child,
    );
  }

  @override
  Widget buildAlbumTitleLockup({
    required String title,
    required AlbumThemeTokens themeTokens,
    double fontSize = 30,
    int maxLines = 3,
    TextAlign textAlign = TextAlign.start,
  }) {
    return Text(
      title,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: themeTokens.tokens.display(
        size: fontSize,
        height: 1.12,
      ),
    );
  }

  @override
  Widget? buildNowPlayingArtifact(
    BuildContext context,
    AlbumSkinContext skinContext,
  ) {
    return null;
  }

  @override
  Widget? buildAlbumDetailAccent(
    BuildContext context,
    AlbumSkinContext skinContext,
  ) {
    return null;
  }

  @override
  Widget buildSpecimenPreview(
    BuildContext context, {
    required AlbumThemeTokens themeTokens,
    required AppStrings strings,
  }) {
    final DeadwaxTokens t = themeTokens.tokens;
    return Container(
      height: 108,
      color: t.bgCanvas,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: <Widget>[
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border.all(color: t.borderHairline),
            ),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: t.inkMuted),
                ),
                child: Center(
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.inkSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'DW-000 // ARCHIVAL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.mono(
                    size: 9.5,
                    color: t.inkMuted,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.display(size: 19, height: 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  'OBSIDIAN · <= 12% VEIL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.mono(
                    size: 9.5,
                    color: t.inkSecondary,
                    letterSpacing: 0.7,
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
