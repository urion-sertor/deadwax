import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';

/// Resolved visual tokens for an active [AlbumSkinSpec] (`DESIGN.md` section 3).
@immutable
final class AlbumThemeTokens {
  const AlbumThemeTokens({
    required this.skinId,
    required this.tokens,
  });

  final AlbumSkinId skinId;
  final DeadwaxTokens tokens;

  Color get canvas => tokens.bgCanvas;
  Color get surface => tokens.bgSurface;
  Color get elevated => tokens.bgElevated;
  Color get border => tokens.borderHairline;
  Color get inkPrimary => tokens.inkPrimary;
  Color get inkSecondary => tokens.inkSecondary;
  Color get inkMuted => tokens.inkMuted;
  Color get accent => tokens.accentPrimary;
  Color get accentInverse => tokens.accentInverse;
  Color get progressFill => tokens.effectiveProgressStart;
  Color get progressFillEnd => tokens.effectiveProgressEnd;
  String get fontDisplay => tokens.displayFont;
  String get fontUi => tokens.uiFont;
  String get fontMono => tokens.monoFont;
  bool get isDark => tokens.isDark;
}

/// Runtime playback & album context passed to a skin's protagonist artifacts
/// and album header accents without duplicating playback logic.
final class AlbumSkinContext {
  const AlbumSkinContext({
    required this.album,
    required this.activeTrack,
    required this.playback,
    required this.queue,
    required this.themeTokens,
    required this.strings,
    this.isCompact = false,
    this.selectedDiscNumber,
    this.onSelectDiscNumber,
    this.onOpenLinerNotes,
    this.onSelectChapterIndex,
  });

  final Album? album;
  final AudioTrack? activeTrack;
  final PlaybackSnapshot playback;
  final PlaybackQueueState queue;
  final AlbumThemeTokens themeTokens;
  final AppStrings strings;
  final bool isCompact;
  final int? selectedDiscNumber;
  final ValueChanged<int?>? onSelectDiscNumber;
  final VoidCallback? onOpenLinerNotes;
  final ValueChanged<int>? onSelectChapterIndex;
}

/// Extensible contract implemented by every Deadwax album skin (`DESIGN.md` 3).
///
/// Separates:
/// 1. Color, typography, and backdrop texture tokens ([resolveTokens], [buildBackdrop]).
/// 2. Album title lockups & protagonist handcrafted artifacts ([buildAlbumTitleLockup],
///    [buildNowPlayingArtifact], [buildAlbumDetailAccent]).
/// 3. Shared immutable playback controls and unified tabs reused across all skins.
abstract class AlbumSkinSpec {
  const AlbumSkinSpec();

  AlbumSkinId get id;

  /// Human-readable name displayed in the Skins catalog.
  String get displayName;

  /// Compact editorial era/format metadata (e.g. `2011 · MIXTAPE · 35MM / CASSETTE`).
  String get eraLabel;

  /// Typography stack summary shown in the Skins catalog.
  String get typographyLabel;

  /// Whether this skin's full artisanal UI is shipped in the current release.
  bool get isImplemented;

  /// Representative color swatches shown in the Skins catalog.
  List<Color> get previewSwatches;

  /// Localized description shown in the Skins catalog.
  String description(AppStrings strings);

  /// Resolves the palette and typography tokens for this skin.
  AlbumThemeTokens resolveTokens({required DeadwaxThemeMode coreMode});

  /// Renders the album-specific backdrop (ambient veil, 35mm wash + grain,
  /// ruled master-tape paper, etc.) behind [child].
  Widget buildBackdrop({
    required Widget child,
    required AlbumThemeTokens themeTokens,
    String? artworkPath,
  });

  /// Renders the album's title lockup (matching literal cover typography where
  /// applicable, with clean wrapping and ellipsis for long titles).
  Widget buildAlbumTitleLockup({
    required String title,
    required AlbumThemeTokens themeTokens,
    double fontSize = 30,
    int maxLines = 3,
    TextAlign textAlign = TextAlign.start,
  });

  /// Optional handcrafted protagonist artifact rendered inside *Now Playing*
  /// (both desktop left column and compact mobile layout).
  Widget? buildNowPlayingArtifact(
    BuildContext context,
    AlbumSkinContext skinContext,
  );

  /// Optional contextual accent strip rendered inside *Album Detail*.
  Widget? buildAlbumDetailAccent(
    BuildContext context,
    AlbumSkinContext skinContext,
  );

  /// Miniature visual specimen rendered in the Skins gallery.
  Widget buildSpecimenPreview(
    BuildContext context, {
    required AlbumThemeTokens themeTokens,
    required AppStrings strings,
  });
}

/// Custom linear gradient slider track for skins whose seekbar blends two
/// colors (such as `nostalgia, ULTRA`'s BMW E30 orange -> warm amber gradient).
final class DeadwaxGradientSliderTrackShape extends SliderTrackShape
    with BaseSliderTrackShape {
  const DeadwaxGradientSliderTrackShape({
    required this.activeStartColor,
    required this.activeEndColor,
    required this.inactiveColor,
  });

  final Color activeStartColor;
  final Color activeEndColor;
  final Color inactiveColor;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
  }) {
    final Rect trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    if (trackRect.width <= 0 || trackRect.height <= 0) {
      return;
    }

    final Canvas canvas = context.canvas;
    final double clampedThumbX = thumbCenter.dx.clamp(
      trackRect.left,
      trackRect.right,
    );

    final Paint inactivePaint = Paint()..color = inactiveColor;
    canvas.drawRect(trackRect, inactivePaint);

    final double activeWidth = clampedThumbX - trackRect.left;
    if (activeWidth > 0.5) {
      final Rect activeRect = Rect.fromLTWH(
        trackRect.left,
        trackRect.top,
        activeWidth,
        trackRect.height,
      );
      final Paint activePaint = Paint()
        ..shader = LinearGradient(
          colors: <Color>[activeStartColor, activeEndColor],
        ).createShader(trackRect);
      canvas.drawRect(activeRect, activePaint);
    }
  }
}
