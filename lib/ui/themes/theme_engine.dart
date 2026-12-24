import '../../core/core.dart';
import 'album_skin.dart';
import 'deadwax_core_skin.dart';
import 'endless_placeholder_skin.dart';
import 'nostalgia_ultra_skin.dart';
import 'unreleased_misc_skin.dart';

export 'album_skin.dart';
export 'deadwax_core_skin.dart';
export 'endless_placeholder_skin.dart';
export 'nostalgia_ultra_skin.dart';
export 'unreleased_misc_skin.dart';

/// Central registry resolving per-album artisanal skins (`DESIGN.md` section 3).
abstract final class ThemeEngine {
  static const DeadwaxCoreSkin deadwaxCore = DeadwaxCoreSkin();
  static const NostalgiaUltraSkin nostalgiaUltra = NostalgiaUltraSkin();
  static const UnreleasedMiscSkin unreleasedMisc = UnreleasedMiscSkin();
  static const EndlessPlaceholderSkin endless = EndlessPlaceholderSkin();

  /// Ordered catalog of all V1 skins presented in the Skins gallery.
  static const List<AlbumSkinSpec> catalog = <AlbumSkinSpec>[
    nostalgiaUltra,
    unreleasedMisc,
    endless,
    deadwaxCore,
  ];

  /// Returns the registered [AlbumSkinSpec] for [skinId].
  static AlbumSkinSpec specForId(AlbumSkinId skinId) {
    return switch (skinId) {
      AlbumSkinId.deadwaxCore => deadwaxCore,
      AlbumSkinId.nostalgiaUltra => nostalgiaUltra,
      AlbumSkinId.unreleasedMisc => unreleasedMisc,
      AlbumSkinId.endless => endless,
    };
  }

  /// Resolves the active renderable [AlbumSkinSpec] for [album].
  ///
  /// Unimplemented future skins (such as `Endless` prior to S-05) safely fall
  /// back to [deadwaxCore] so playback UI never breaks.
  static AlbumSkinSpec activeSpecForAlbum(Album? album) {
    if (album == null) {
      return deadwaxCore;
    }
    final AlbumSkinSpec candidate = specForId(album.resolvedSkinId);
    if (!candidate.isImplemented) {
      return deadwaxCore;
    }
    return candidate;
  }

  /// Resolves the active [AlbumThemeTokens] for [album] under [coreMode].
  static AlbumThemeTokens resolveTokensForAlbum(
    Album? album, {
    required DeadwaxThemeMode coreMode,
  }) {
    return activeSpecForAlbum(album).resolveTokens(coreMode: coreMode);
  }
}
