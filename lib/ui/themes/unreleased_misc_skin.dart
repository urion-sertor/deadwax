import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'album_skin.dart';

/// Artisanal skin for `unreleased, MISC.` (2013 · Bootleg Archive · Double Disc).
///
/// Shares the clean atmospheric dual-wash + subtle 35mm grain structure and
/// typography hierarchy of `nostalgia, ULTRA.` while using a distinct cover-
/// derived palette (archival graphite, vermilion orange, warm manila sand) and
/// the Ampex master-tape artifact on desktop.
final class UnreleasedMiscSkin extends AlbumSkinSpec {
  const UnreleasedMiscSkin();

  static const Color _bgCanvas = Color(0xFF141413);
  static const Color _bgSurface = Color(0xFF1B1A18);
  static const Color _bgElevated = Color(0xFF252320);
  static const Color _borderHairline = Color(0x22EDE4D1);
  static const Color _inkPrimary = Color(0xFFEDE4D1);
  static const Color _inkSecondary = Color(0xFFA39B8B);
  static const Color _inkMuted = Color(0xFF6E685C);
  static const Color _vermilionAccent = Color(0xFFD64531);
  static const Color _tankOrangeGlow = Color(0xFFE57A44);
  static const Color _hazeSlateGlow = Color(0xFF7D786E);
  static const Color _manilaFill = Color(0xFFE3D6B9);
  static const Color _manilaInk = Color(0xFF151412);

  static const DeadwaxTokens _skinTokens = DeadwaxTokens(
    mode: DeadwaxThemeMode.obsidian,
    isDarkOverride: true,
    bgCanvas: _bgCanvas,
    bgSurface: _bgSurface,
    bgElevated: _bgElevated,
    borderHairline: _borderHairline,
    inkPrimary: _inkPrimary,
    inkSecondary: _inkSecondary,
    inkMuted: _inkMuted,
    accentPrimary: _vermilionAccent,
    accentInverse: Color(0xFFFAF5EC),
    progressFillStart: _vermilionAccent,
    progressFillEnd: _tankOrangeGlow,
    activePillBg: _manilaFill,
    activePillFg: _manilaInk,
    stateLive: Color(0xFF6BB56E),
    stateWarn: Color(0xFFD89A48),
    stateError: _vermilionAccent,
    displayFont: DeadwaxTokens.caprasimoFontFamily,
    isDisplayVariableFont: false,
    defaultDisplayWeight: FontWeight.w400,
    displayLetterSpacingRatio: -0.015,
  );

  @override
  AlbumSkinId get id => AlbumSkinId.unreleasedMisc;

  @override
  String get displayName => 'unreleased, MISC.';

  @override
  String get eraLabel => '2013 · BOOTLEG ARCHIVE · DOUBLE DISC';

  @override
  String get typographyLabel => 'Caprasimo · DM Sans · JetBrains Mono';

  @override
  bool get isImplemented => true;

  @override
  List<Color> get previewSwatches => const <Color>[
    _bgCanvas,
    _bgSurface,
    _vermilionAccent,
    _tankOrangeGlow,
    _manilaFill,
  ];

  @override
  String description(AppStrings strings) => strings.skinUnreleasedDescription;

  @override
  AlbumThemeTokens resolveTokens({required DeadwaxThemeMode coreMode}) {
    return const AlbumThemeTokens(
      skinId: AlbumSkinId.unreleasedMisc,
      tokens: _skinTokens,
    );
  }

  @override
  Widget buildBackdrop({
    required Widget child,
    required AlbumThemeTokens themeTokens,
    String? artworkPath,
  }) {
    return _UnreleasedAtmosphericBackdrop(child: child);
  }

  @override
  Widget buildAlbumTitleLockup({
    required String title,
    required AlbumThemeTokens themeTokens,
    double fontSize = 30,
    int maxLines = 3,
    TextAlign textAlign = TextAlign.start,
  }) {
    final RegExpMatch? match = RegExp(
      r'^(unreleased\s*,?)\s*(misc\.?)(.*)$',
      caseSensitive: false,
    ).firstMatch(title.trim());

    if (match != null) {
      final String prefix = match.group(1)!.toLowerCase();
      final String miscPart = match.group(2)!.toUpperCase();
      final String suffix = match.group(3) ?? '';
      final String miscWord = miscPart.endsWith('.')
          ? miscPart.substring(0, miscPart.length - 1)
          : miscPart;

      return Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: prefix,
              style: TextStyle(
                fontFamily: DeadwaxTokens.caprasimoFontFamily,
                fontSize: fontSize,
                fontWeight: FontWeight.w400,
                color: _inkPrimary,
                height: 1.08,
                letterSpacing: -0.02 * fontSize,
              ),
            ),
            const TextSpan(text: ' '),
            TextSpan(
              text: miscWord,
              style: TextStyle(
                fontFamily: DeadwaxTokens.uiFontFamily,
                fontSize: fontSize * 0.90,
                fontWeight: FontWeight.w300,
                fontVariations: const <FontVariation>[
                  FontVariation('wght', 300),
                ],
                color: _inkSecondary,
                height: 1.08,
                letterSpacing: 0.04 * fontSize,
              ),
            ),
            TextSpan(
              text: '.',
              style: TextStyle(
                fontFamily: DeadwaxTokens.uiFontFamily,
                fontSize: fontSize * 0.90,
                fontWeight: FontWeight.w500,
                color: _vermilionAccent,
                height: 1.08,
              ),
            ),
            if (suffix.trim().isNotEmpty)
              TextSpan(
                text: suffix,
                style: TextStyle(
                  fontFamily: DeadwaxTokens.monoFontFamily,
                  fontSize: fontSize * 0.45,
                  fontWeight: FontWeight.w400,
                  color: _inkMuted,
                ),
              ),
          ],
        ),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
      );
    }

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
    return _AmpexMasterTapeArtifact(
      album: skinContext.album,
      activeTrack: skinContext.activeTrack,
      tokens: skinContext.themeTokens.tokens,
      strings: skinContext.strings,
      isCompact: skinContext.isCompact,
      selectedDiscNumber: skinContext.selectedDiscNumber,
      onSelectDiscNumber: skinContext.onSelectDiscNumber,
    );
  }

  @override
  Widget? buildAlbumDetailAccent(
    BuildContext context,
    AlbumSkinContext skinContext,
  ) {
    final DeadwaxTokens tokens = skinContext.themeTokens.tokens;
    final Album? album = skinContext.album;
    final String artworkSource = _formatArtworkSource(
      album?.artwork,
      skinContext.strings,
    );

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        _UnofficialArchiveStamp(tokens: tokens),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _bgSurface.withValues(alpha: 0.78),
            border: Border.all(color: _borderHairline),
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
          child: Text(
            'AMPEX 456 · $artworkSource',
            style: tokens.mono(
              size: 9.5,
              color: _inkSecondary,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget buildSpecimenPreview(
    BuildContext context, {
    required AlbumThemeTokens themeTokens,
    required AppStrings strings,
  }) {
    final DeadwaxTokens t = themeTokens.tokens;
    return SizedBox(
      height: 108,
      child: _UnreleasedAtmosphericBackdrop(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'AMPEX 456 // REEL 1/2 · EMBEDDED APIC',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.mono(
                        size: 8.5,
                        color: _inkSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 5),
                    buildAlbumTitleLockup(
                      title: 'unreleased, MISC.',
                      themeTokens: themeTokens,
                      fontSize: 20,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          color: _manilaFill,
                          child: Text(
                            'DISC 1 (15)',
                            style: t.mono(
                              size: 8.5,
                              weight: FontWeight.w600,
                              color: _manilaInk,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: _borderHairline),
                          ),
                          child: Text(
                            'DISC 2 (18)',
                            style: t.mono(
                              size: 8.5,
                              color: _inkSecondary,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _UnofficialArchiveStamp(tokens: t, compact: true),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatArtworkSource(
    AlbumArtwork? artwork,
    AppStrings strings,
  ) {
    if (artwork == null || !artwork.hasFile) {
      return strings.artworkSourceNone;
    }
    final String base = switch (artwork.sourceType) {
      ArtworkSourceType.embeddedApic => strings.artworkSourceEmbeddedApic,
      ArtworkSourceType.folderImage => strings.artworkSourceFolderCover,
      ArtworkSourceType.none => strings.artworkSourceNone,
    };
    final int? bytes = artwork.byteSize;
    if (bytes != null && bytes >= 1024) {
      final int kb = (bytes / 1024).round();
      return '$base · ${kb}KB';
    }
    return base;
  }
}

/// Clean atmospheric backdrop mirroring `nostalgia, ULTRA.`'s structural dual
/// radial washes + lightweight film grain using the cover's graphite, vermilion
/// motorcycle orange, and pale sand-haze palette (zero ruled notebook lines).
class _UnreleasedAtmosphericBackdrop extends StatelessWidget {
  const _UnreleasedAtmosphericBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: UnreleasedMiscSkin._bgCanvas),
        RepaintBoundary(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.82, -0.88),
                  radius: 1.15,
                  colors: <Color>[
                    UnreleasedMiscSkin._vermilionAccent.withValues(alpha: 0.18),
                    UnreleasedMiscSkin._vermilionAccent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        RepaintBoundary(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.84, 0.86),
                  radius: 1.25,
                  colors: <Color>[
                    UnreleasedMiscSkin._hazeSlateGlow.withValues(alpha: 0.20),
                    UnreleasedMiscSkin._hazeSlateGlow.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        const RepaintBoundary(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _UnreleasedAnalogGrainPainter(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

final class _UnreleasedAnalogGrainPainter extends CustomPainter {
  const _UnreleasedAnalogGrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final Paint warmSpeck = Paint()
      ..color = UnreleasedMiscSkin._inkPrimary.withValues(alpha: 0.026);
    final Paint darkSpeck = Paint()
      ..color = const Color(0xFF060605).withValues(alpha: 0.08);

    const double tile = 96.0;
    const List<Offset> lightOffsets = <Offset>[
      Offset(13, 19),
      Offset(41, 11),
      Offset(67, 31),
      Offset(82, 53),
      Offset(24, 71),
      Offset(53, 85),
      Offset(79, 16),
    ];
    const List<Offset> darkOffsets = <Offset>[
      Offset(17, 41),
      Offset(48, 56),
      Offset(73, 76),
      Offset(87, 26),
      Offset(10, 88),
    ];

    for (double y = 0; y < size.height; y += tile) {
      for (double x = 0; x < size.width; x += tile) {
        for (final Offset o in lightOffsets) {
          final double px = x + o.dx;
          final double py = y + o.dy;
          if (px < size.width && py < size.height) {
            canvas.drawRect(Rect.fromLTWH(px, py, 1.2, 1.2), warmSpeck);
          }
        }
        for (final Offset o in darkOffsets) {
          final double px = x + o.dx;
          final double py = y + o.dy;
          if (px < size.width && py < size.height) {
            canvas.drawRect(Rect.fromLTWH(px, py, 1.3, 1.3), darkSpeck);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _UnreleasedAnalogGrainPainter oldDelegate) =>
      false;
}

class _UnofficialArchiveStamp extends StatelessWidget {
  const _UnofficialArchiveStamp({
    required this.tokens,
    this.compact = false,
  });

  final DeadwaxTokens tokens;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.052,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 8,
          vertical: compact ? 3 : 4,
        ),
        decoration: BoxDecoration(
          color: UnreleasedMiscSkin._vermilionAccent.withValues(alpha: 0.09),
          border: Border.all(
            color: UnreleasedMiscSkin._vermilionAccent.withValues(alpha: 0.82),
            width: 1.2,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(1)),
        ),
        child: Text(
          compact ? 'UNOFFICIAL\nARCHIVE' : 'UNOFFICIAL ARCHIVE',
          textAlign: TextAlign.center,
          style: tokens.mono(
            size: compact ? 8 : 9,
            weight: FontWeight.w600,
            color: UnreleasedMiscSkin._vermilionAccent,
            height: 1.15,
            letterSpacing: compact ? 0.9 : 1.1,
          ),
        ),
      ),
    );
  }
}

/// Protagonist Ampex master-tape index card for Desktop *Sonando* with tilted
/// `UNOFFICIAL ARCHIVE` stamp, dynamic `REEL 1/2` / `REEL 2/2`, `EMBEDDED APIC`
/// telemetry, and inverted-manila `DISC 1 / DISC 2` switcher.
class _AmpexMasterTapeArtifact extends StatelessWidget {
  const _AmpexMasterTapeArtifact({
    required this.album,
    required this.activeTrack,
    required this.tokens,
    required this.strings,
    required this.isCompact,
    this.selectedDiscNumber,
    this.onSelectDiscNumber,
  });

  final Album? album;
  final AudioTrack? activeTrack;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final bool isCompact;
  final int? selectedDiscNumber;
  final ValueChanged<int?>? onSelectDiscNumber;

  @override
  Widget build(BuildContext context) {
    final Album? currentAlbum = album;
    final int totalDiscs =
        currentAlbum?.totalDiscs ?? activeTrack?.totalDiscs ?? 1;
    final int activeDisc =
        activeTrack?.discNumber ??
        selectedDiscNumber ??
        (currentAlbum != null && currentAlbum.discs.isNotEmpty
            ? currentAlbum.discs.first.discNumber
            : 1);
    final String reelLabel =
        'REEL $activeDisc/${totalDiscs < 1 ? 1 : totalDiscs}';
    final String artworkMeta = UnreleasedMiscSkin._formatArtworkSource(
      currentAlbum?.artwork,
      strings,
    );

    return Container(
      key: const Key('unreleased-ampex-artifact'),
      decoration: BoxDecoration(
        color: UnreleasedMiscSkin._bgSurface.withValues(alpha: 0.82),
        border: Border.all(color: UnreleasedMiscSkin._borderHairline),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            height: 3,
            color: UnreleasedMiscSkin._manilaFill,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 11 : 13,
              isCompact ? 9 : 11,
              isCompact ? 11 : 13,
              isCompact ? 9 : 11,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'AMPEX 456 // MASTER',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.mono(
                              size: 9.5,
                              weight: FontWeight.w600,
                              color: UnreleasedMiscSkin._inkPrimary,
                              letterSpacing: 0.9,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '15 IPS · 2-TRACK STUDIO STOCK',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.mono(
                              size: 8.5,
                              color: UnreleasedMiscSkin._inkMuted,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _UnofficialArchiveStamp(tokens: tokens),
                  ],
                ),
                SizedBox(height: isCompact ? 8 : 10),
                Container(
                  decoration: BoxDecoration(
                    color: UnreleasedMiscSkin._bgCanvas.withValues(alpha: 0.85),
                    border: Border.all(
                      color: UnreleasedMiscSkin._borderHairline,
                    ),
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'TAPE REEL',
                                  style: tokens.mono(
                                    size: 8,
                                    color: UnreleasedMiscSkin._inkMuted,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  reelLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.mono(
                                    size: 10.5,
                                    weight: FontWeight.w600,
                                    color: UnreleasedMiscSkin._inkPrimary,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          color: UnreleasedMiscSkin._borderHairline,
                        ),
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'COVER SOURCE',
                                  style: tokens.mono(
                                    size: 8,
                                    color: UnreleasedMiscSkin._inkMuted,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  artworkMeta,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.mono(
                                    size: 10,
                                    color: UnreleasedMiscSkin._inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (currentAlbum != null &&
                    currentAlbum.isMultiDisc &&
                    onSelectDiscNumber != null) ...<Widget>[
                  SizedBox(height: isCompact ? 8 : 10),
                  Row(
                    children: <Widget>[
                      for (int i = 0; i < currentAlbum.discs.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _ManilaDiscTab(
                            key: Key(
                              'ampex-disc-${currentAlbum.discs[i].discNumber}-tab',
                            ),
                            label:
                                '${strings.formatDiscLabel(currentAlbum.discs[i].discNumber)} (${currentAlbum.discs[i].trackCount})',
                            isSelected:
                                selectedDiscNumber ==
                                    currentAlbum.discs[i].discNumber ||
                                (selectedDiscNumber == null &&
                                    activeDisc ==
                                        currentAlbum.discs[i].discNumber),
                            isFiltered:
                                selectedDiscNumber ==
                                currentAlbum.discs[i].discNumber,
                            tokens: tokens,
                            onTap: () {
                              final int discNum =
                                  currentAlbum.discs[i].discNumber;
                              if (!isCompact && selectedDiscNumber == discNum) {
                                onSelectDiscNumber!(null);
                              } else {
                                onSelectDiscNumber!(discNum);
                              }
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ManilaDiscTab extends StatelessWidget {
  const _ManilaDiscTab({
    required this.label,
    required this.isSelected,
    required this.isFiltered,
    required this.tokens,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool isSelected;
  final bool isFiltered;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? UnreleasedMiscSkin._manilaFill
              : UnreleasedMiscSkin._bgCanvas,
          border: Border.all(
            color: isFiltered
                ? UnreleasedMiscSkin._vermilionAccent
                : (isSelected
                      ? UnreleasedMiscSkin._manilaFill
                      : UnreleasedMiscSkin._borderHairline),
          ),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: tokens.mono(
            size: 10,
            weight: FontWeight.w600,
            color: isSelected
                ? UnreleasedMiscSkin._manilaInk
                : UnreleasedMiscSkin._inkSecondary,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
  }
}
