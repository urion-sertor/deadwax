import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'album_skin.dart';
import 'deadwax_core_skin.dart';

/// Placeholder descriptor for the `Endless` skin (`DESIGN.md` section 4.3),
/// showcased in the S-04 Skins gallery and scheduled for full delivery in S-05.
final class EndlessPlaceholderSkin extends AlbumSkinSpec {
  const EndlessPlaceholderSkin();

  static const Color _bgCanvas = Color(0xFF07080A);
  static const Color _bgSurface = Color(0xFF0F1116);
  static const Color _bgElevated = Color(0xFF171A22);
  static const Color _borderHairline = Color(0xFF1F222A);
  static const Color _inkPrimary = Color(0xFFE8EAEF);
  static const Color _inkSecondary = Color(0xFF79818F);
  static const Color _inkMuted = Color(0xFF4D535E);

  static const DeadwaxTokens _previewTokens = DeadwaxTokens(
    mode: DeadwaxThemeMode.obsidian,
    isDarkOverride: true,
    bgCanvas: _bgCanvas,
    bgSurface: _bgSurface,
    bgElevated: _bgElevated,
    borderHairline: _borderHairline,
    inkPrimary: _inkPrimary,
    inkSecondary: _inkSecondary,
    inkMuted: _inkMuted,
    accentPrimary: Color(0xFFFFFFFF),
    accentInverse: _bgCanvas,
    stateLive: Color(0xFFE8EAEF),
    stateWarn: Color(0xFFA7B0BF),
    stateError: Color(0xFFD64531),
  );

  @override
  AlbumSkinId get id => AlbumSkinId.endless;

  @override
  String get displayName => 'ENDLESS';

  @override
  String get eraLabel => '2016 · VISUAL ALBUM · MONOCHROME';

  @override
  String get typographyLabel => 'Syne · Space Grotesk · JetBrains Mono';

  @override
  bool get isImplemented => false;

  @override
  List<Color> get previewSwatches => const <Color>[
    _bgCanvas,
    _bgSurface,
    _inkSecondary,
    _inkPrimary,
    Color(0xFFFFFFFF),
  ];

  @override
  String description(AppStrings strings) => strings.skinEndlessDescription;

  @override
  AlbumThemeTokens resolveTokens({required DeadwaxThemeMode coreMode}) {
    return const AlbumThemeTokens(
      skinId: AlbumSkinId.endless,
      tokens: _previewTokens,
    );
  }

  @override
  Widget buildBackdrop({
    required Widget child,
    required AlbumThemeTokens themeTokens,
    String? artworkPath,
  }) {
    return const DeadwaxCoreSkin().buildBackdrop(
      child: child,
      themeTokens: themeTokens,
      artworkPath: artworkPath,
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
      title.toUpperCase(),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: _previewTokens.display(
        size: fontSize * 0.88,
        letterSpacing: 0.12 * fontSize,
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
    const DeadwaxTokens t = _previewTokens;
    return SizedBox(
      height: 108,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: _bgCanvas),
          const RepaintBoundary(
            child: IgnorePointer(
              child: CustomPaint(painter: _VhsScanlinesPreviewPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFFFFF),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'GAPLESS STREAM · CH 01 / 18',
                      style: t.mono(
                        size: 9,
                        color: _inkSecondary,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                buildAlbumTitleLockup(
                  title: 'ENDLESS',
                  themeTokens: themeTokens,
                  fontSize: 22,
                  maxLines: 1,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    for (int i = 0; i < 12; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i < 4
                              ? const Color(0xFFFFFFFF)
                              : _borderHairline,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _VhsScanlinesPreviewPainter extends CustomPainter {
  const _VhsScanlinesPreviewPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.025)
      ..strokeWidth = 1.0;
    for (double y = 2; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VhsScanlinesPreviewPainter oldDelegate) =>
      false;
}
