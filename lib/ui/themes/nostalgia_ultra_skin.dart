import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'album_skin.dart';

/// Artisanal skin for `nostalgia, ULTRA` (2011 · Mixtape · 35mm / Cassette,
/// `DESIGN.md` section 4.1 + cover-faithful `Caprasimo` + `IBM Plex Mono` lockup).
final class NostalgiaUltraSkin extends AlbumSkinSpec {
  const NostalgiaUltraSkin();

  static const Color _bgCanvas = Color(0xFF111813);
  static const Color _bgSurface = Color(0xFF0D1510);
  static const Color _bgElevated = Color(0xFF17231B);
  static const Color _borderHairline = Color(0x24F4ECD8);
  static const Color _inkPrimary = Color(0xFFF4ECD8);
  static const Color _inkSecondary = Color(0xFFA7AA9B);
  static const Color _inkMuted = Color(0xFF6B7364);
  static const Color _e30Orange = Color(0xFFEF6A2D);
  static const Color _e30Amber = Color(0xFFF5A24C);
  static const Color _e30Glow = Color(0xFFE85A1E);
  static const Color _pineForest = Color(0xFF1E4A30);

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
    accentPrimary: _e30Orange,
    accentInverse: _bgCanvas,
    progressFillStart: _e30Orange,
    progressFillEnd: _e30Amber,
    activePillBg: _e30Orange,
    activePillFg: _bgCanvas,
    stateLive: Color(0xFF56BE74),
    stateWarn: _e30Amber,
    stateError: Color(0xFFE05638),
    displayFont: DeadwaxTokens.caprasimoFontFamily,
    isDisplayVariableFont: false,
    defaultDisplayWeight: FontWeight.w400,
    displayLetterSpacingRatio: -0.015,
  );

  @override
  AlbumSkinId get id => AlbumSkinId.nostalgiaUltra;

  @override
  String get displayName => 'nostalgia, ULTRA.';

  @override
  String get eraLabel => '2011 · MIXTAPE · 35MM / CASSETTE';

  @override
  String get typographyLabel => 'Caprasimo · IBM Plex Mono · DM Sans';

  @override
  bool get isImplemented => true;

  @override
  List<Color> get previewSwatches => const <Color>[
    _bgCanvas,
    _pineForest,
    _e30Orange,
    _e30Amber,
    _inkPrimary,
  ];

  @override
  String description(AppStrings strings) => strings.skinNostalgiaDescription;

  @override
  AlbumThemeTokens resolveTokens({required DeadwaxThemeMode coreMode}) {
    return const AlbumThemeTokens(
      skinId: AlbumSkinId.nostalgiaUltra,
      tokens: _skinTokens,
    );
  }

  @override
  Widget buildBackdrop({
    required Widget child,
    required AlbumThemeTokens themeTokens,
    String? artworkPath,
  }) {
    return _Nostalgia35mmBackdrop(child: child);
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
      r'^(nostalgia\s*,?)\s*(ultra\.?)(.*)$',
      caseSensitive: false,
    ).firstMatch(title.trim());

    if (match != null) {
      final String prefix = match.group(1)!.toLowerCase();
      final String ultraPart = match.group(2)!.toUpperCase();
      final String suffix = match.group(3) ?? '';
      final String ultraWord = ultraPart.endsWith('.')
          ? ultraPart.substring(0, ultraPart.length - 1)
          : ultraPart;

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
              text: ultraWord,
              style: TextStyle(
                fontFamily: DeadwaxTokens.ibmPlexMonoFontFamily,
                fontSize: fontSize * 0.86,
                fontWeight: FontWeight.w300,
                color: _inkPrimary,
                height: 1.08,
                letterSpacing: 0.08 * fontSize,
              ),
            ),
            TextSpan(
              text: '.',
              style: TextStyle(
                fontFamily: DeadwaxTokens.ibmPlexMonoFontFamily,
                fontSize: fontSize * 0.86,
                fontWeight: FontWeight.w500,
                color: _e30Orange,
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
                  color: _inkSecondary,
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
    return _NostalgiaCassetteArtifact(
      album: skinContext.album,
      activeTrack: skinContext.activeTrack,
      playback: skinContext.playback,
      tokens: skinContext.themeTokens.tokens,
      strings: skinContext.strings,
      isCompact: skinContext.isCompact,
      onOpenLinerNotes: skinContext.onOpenLinerNotes,
    );
  }

  @override
  Widget? buildAlbumDetailAccent(
    BuildContext context,
    AlbumSkinContext skinContext,
  ) {
    final DeadwaxTokens tokens = skinContext.themeTokens.tokens;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _bgSurface.withValues(alpha: 0.78),
        border: Border.all(color: _borderHairline),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: _e30Orange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'CHROME TYPE II · 35MM',
            style: tokens.mono(
              size: 9.5,
              weight: FontWeight.w600,
              color: _inkPrimary,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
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
      child: _Nostalgia35mmBackdrop(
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
                      'CHROME TYPE II · C-60',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.mono(
                        size: 9,
                        color: _e30Amber,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 5),
                    buildAlbumTitleLockup(
                      title: 'nostalgia, ULTRA.',
                      themeTokens: themeTokens,
                      fontSize: 21,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'COUNTER: A-03 · THE THANK YOUS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.mono(
                        size: 9,
                        color: _inkSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const SizedBox(
                width: 82,
                height: 44,
                child: CustomPaint(
                  painter: _CassetteWindowPainter(
                    rotationRadians: 0.45,
                    progress: 0.34,
                    isPlaying: true,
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

/// Nocturnal 35mm Kodak backdrop with subtle BMW E30 orange (`<= 20%`) and pine
/// forest (`30%`) radial washes plus low-GPU static film grain.
class _Nostalgia35mmBackdrop extends StatelessWidget {
  const _Nostalgia35mmBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: NostalgiaUltraSkin._bgCanvas),
        RepaintBoundary(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.82, -0.88),
                  radius: 1.15,
                  colors: <Color>[
                    NostalgiaUltraSkin._e30Glow.withValues(alpha: 0.20),
                    NostalgiaUltraSkin._e30Glow.withValues(alpha: 0.0),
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
                    NostalgiaUltraSkin._pineForest.withValues(alpha: 0.30),
                    NostalgiaUltraSkin._pineForest.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        const RepaintBoundary(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _FilmGrain35mmPainter(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

final class _FilmGrain35mmPainter extends CustomPainter {
  const _FilmGrain35mmPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    // Deterministic lightweight 35mm grain specks spaced on a coarse prime grid
    // so GPU cost stays negligible while preserving tactile analog warmth.
    final Paint warmSpeck = Paint()
      ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.028);
    final Paint darkSpeck = Paint()
      ..color = const Color(0xFF050806).withValues(alpha: 0.08);

    const double tile = 96.0;
    const List<Offset> lightOffsets = <Offset>[
      Offset(11, 17),
      Offset(37, 9),
      Offset(63, 29),
      Offset(84, 51),
      Offset(22, 68),
      Offset(51, 83),
      Offset(77, 14),
    ];
    const List<Offset> darkOffsets = <Offset>[
      Offset(19, 39),
      Offset(46, 54),
      Offset(71, 78),
      Offset(89, 24),
      Offset(8, 86),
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

    // Ultra-faint 35mm film edge registration ticks along top edge.
    final Paint frameTick = Paint()
      ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.045)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      const Offset(0, 1),
      Offset(size.width, 1),
      frameTick,
    );
  }

  @override
  bool shouldRepaint(covariant _FilmGrain35mmPainter oldDelegate) => false;
}

/// Protagonist Chrome Type II cassette window with slow twin-reel rotation
/// during playback (honoring reduced motion), analog side/track counter, and
/// integrated direct button for `the thank yous` liner notes.
class _NostalgiaCassetteArtifact extends StatefulWidget {
  const _NostalgiaCassetteArtifact({
    required this.album,
    required this.activeTrack,
    required this.playback,
    required this.tokens,
    required this.strings,
    required this.isCompact,
    this.onOpenLinerNotes,
  });

  final Album? album;
  final AudioTrack? activeTrack;
  final PlaybackSnapshot playback;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final bool isCompact;
  final VoidCallback? onOpenLinerNotes;

  @override
  State<_NostalgiaCassetteArtifact> createState() =>
      _NostalgiaCassetteArtifactState();
}

class _NostalgiaCassetteArtifactState extends State<_NostalgiaCassetteArtifact>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reelController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );

  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _NostalgiaCassetteArtifact oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playback.isPlaying != widget.playback.isPlaying) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final bool shouldSpin = widget.playback.isPlaying && !_reduceMotion;
    if (shouldSpin) {
      if (!_reelController.isAnimating) {
        _reelController.repeat();
      }
    } else {
      if (_reelController.isAnimating) {
        _reelController.stop(canceled: false);
      }
    }
  }

  @override
  void dispose() {
    _reelController.dispose();
    super.dispose();
  }

  String _computeCounterLabel() {
    final AudioTrack? track = widget.activeTrack;
    final Album? album = widget.album;
    if (track == null) {
      return 'COUNTER: A-00';
    }

    int trackIndex = 1;
    int totalTracks = 14;
    if (album != null && album.tracks.isNotEmpty) {
      totalTracks = album.tracks.length;
      final int idx = album.tracks.indexWhere((AudioTrack t) => t.id == track.id);
      if (idx >= 0) {
        trackIndex = idx + 1;
      } else if (track.trackNumber != null && track.trackNumber! > 0) {
        trackIndex = track.trackNumber!;
      }
    } else if (track.trackNumber != null && track.trackNumber! > 0) {
      trackIndex = track.trackNumber!;
    }

    final int sideASize = math.max(1, (totalTracks / 2).ceil());
    final bool isSideB = totalTracks >= 8 && trackIndex > sideASize;
    final String side = isSideB ? 'B' : 'A';
    final int sideIndex = isSideB ? (trackIndex - sideASize) : trackIndex;
    return 'COUNTER: $side-${sideIndex.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final Album? album = widget.album;
    final LinerNote? linerNote = (album != null && album.hasLinerNotes)
        ? album.linerNotes.first
        : null;
    final double padH = widget.isCompact ? 11 : 13;
    final double padV = widget.isCompact ? 9 : 11;
    final double windowHeight = widget.isCompact ? 46 : 58;

    return Container(
      key: const Key('nostalgia-cassette-artifact'),
      decoration: BoxDecoration(
        color: NostalgiaUltraSkin._bgSurface.withValues(alpha: 0.80),
        border: Border.all(color: NostalgiaUltraSkin._borderHairline),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'CHROME TYPE II · 70µs EQ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(
                    size: 9.5,
                    weight: FontWeight.w600,
                    color: NostalgiaUltraSkin._inkSecondary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: widget.playback.isPlaying
                      ? NostalgiaUltraSkin._e30Orange
                      : NostalgiaUltraSkin._inkMuted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                widget.playback.isPlaying
                    ? strings.cassetteTapeRunning
                    : strings.cassetteTapeStandby,
                style: tokens.mono(
                  size: 9,
                  weight: FontWeight.w600,
                  color: widget.playback.isPlaying
                      ? NostalgiaUltraSkin._e30Amber
                      : NostalgiaUltraSkin._inkMuted,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          SizedBox(height: widget.isCompact ? 7 : 9),
          RepaintBoundary(
            child: SizedBox(
              height: windowHeight,
              child: AnimatedBuilder(
                animation: _reelController,
                builder: (BuildContext _, Widget? _) {
                  return CustomPaint(
                    painter: _CassetteWindowPainter(
                      rotationRadians: _reelController.value * math.pi * 2,
                      progress: widget.playback.progress,
                      isPlaying: widget.playback.isPlaying,
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(height: widget.isCompact ? 8 : 10),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF070B08),
                  border: Border.all(color: NostalgiaUltraSkin._borderHairline),
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
                child: Text(
                  _computeCounterLabel(),
                  style: tokens.mono(
                    size: 10,
                    weight: FontWeight.w600,
                    color: NostalgiaUltraSkin._inkPrimary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: linerNote != null && widget.onOpenLinerNotes != null
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          key: const Key('nostalgia-open-thank-yous-button'),
                          mouseCursor: SystemMouseCursors.click,
                          onTap: widget.onOpenLinerNotes,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(2),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: NostalgiaUltraSkin._e30Orange.withValues(
                                alpha: 0.14,
                              ),
                              border: Border.all(
                                color: NostalgiaUltraSkin._e30Orange.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                              borderRadius: const BorderRadius.all(
                                Radius.circular(2),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.article_outlined,
                                  size: 12,
                                  color: NostalgiaUltraSkin._e30Amber,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    linerNote.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: tokens.mono(
                                      size: 9.5,
                                      weight: FontWeight.w600,
                                      color: NostalgiaUltraSkin._inkPrimary,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'C-60 · 35MM',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.mono(
                            size: 9.5,
                            color: NostalgiaUltraSkin._inkMuted,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _CassetteWindowPainter extends CustomPainter {
  const _CassetteWindowPainter({
    required this.rotationRadians,
    required this.progress,
    required this.isPlaying,
  });

  final double rotationRadians;
  final double progress;
  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 12 || size.height <= 12) {
      return;
    }

    final Rect outer = Offset.zero & size;
    final RRect frame = RRect.fromRectAndRadius(
      outer,
      const Radius.circular(2),
    );

    // Recessed smoked acrylic window shell.
    canvas.drawRRect(
      frame,
      Paint()..color = const Color(0xFF070C09),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..color = NostalgiaUltraSkin._borderHairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    canvas.save();
    canvas.clipRRect(frame.deflate(1));

    final double cy = size.height * 0.52;
    final double leftX = size.width * 0.24;
    final double rightX = size.width * 0.76;
    final double hubRadius = math.min(size.height * 0.27, size.width * 0.085);
    final double clampedProgress = progress.clamp(0.0, 1.0);

    // Magnetic tape spool pack radii shift dynamically from left to right.
    final double maxTapePack = hubRadius + math.min(size.height * 0.24, 15.0);
    final double minTapePack = hubRadius + 2.5;
    final double leftTapeRadius =
        maxTapePack - (maxTapePack - minTapePack) * clampedProgress;
    final double rightTapeRadius =
        minTapePack + (maxTapePack - minTapePack) * clampedProgress;

    final Paint tapePackPaint = Paint()..color = const Color(0xFF211711);
    final Paint tapeEdgePaint = Paint()
      ..color = NostalgiaUltraSkin._e30Orange.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(Offset(leftX, cy), leftTapeRadius, tapePackPaint);
    canvas.drawCircle(Offset(leftX, cy), leftTapeRadius, tapeEdgePaint);
    canvas.drawCircle(Offset(rightX, cy), rightTapeRadius, tapePackPaint);
    canvas.drawCircle(Offset(rightX, cy), rightTapeRadius, tapeEdgePaint);

    // Central gauge bridge between the two reels.
    final double bridgeLeft = leftX + maxTapePack * 0.58;
    final double bridgeRight = rightX - maxTapePack * 0.58;
    if (bridgeRight > bridgeLeft + 10) {
      final Rect gaugeRect = Rect.fromLTRB(
        bridgeLeft,
        size.height * 0.26,
        bridgeRight,
        size.height * 0.76,
      );
      canvas.drawRect(
        gaugeRect,
        Paint()..color = const Color(0xFF0D1410),
      );
      canvas.drawRect(
        gaugeRect,
        Paint()
          ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );

      // Vertical tape gauge ticks inside bridge.
      final Paint tickPaint = Paint()
        ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.26)
        ..strokeWidth = 0.9;
      for (int i = 1; i <= 5; i++) {
        final double tx =
            gaugeRect.left + (gaugeRect.width * i / 6.0);
        final double tickH = i == 3 ? 8.0 : 5.0;
        canvas.drawLine(
          Offset(tx, gaugeRect.bottom - tickH),
          Offset(tx, gaugeRect.bottom - 1),
          tickPaint,
        );
      }

      // Live E30 tape position hairline needle inside gauge.
      final double needleX =
          gaugeRect.left + gaugeRect.width * clampedProgress;
      canvas.drawLine(
        Offset(needleX, gaugeRect.top + 2),
        Offset(needleX, gaugeRect.bottom - 2),
        Paint()
          ..color = isPlaying
              ? NostalgiaUltraSkin._e30Orange
              : NostalgiaUltraSkin._e30Amber.withValues(alpha: 0.65)
          ..strokeWidth = 1.4,
      );
    }

    // Mechanical toothed reels.
    _drawReelHub(canvas, Offset(leftX, cy), hubRadius, rotationRadians);
    _drawReelHub(canvas, Offset(rightX, cy), hubRadius, rotationRadians);

    // Subtle smoked acrylic top highlight line.
    canvas.drawLine(
      const Offset(2, 2),
      Offset(size.width - 2, 2),
      Paint()
        ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.08)
        ..strokeWidth = 1.0,
    );

    canvas.restore();
  }

  void _drawReelHub(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
  ) {
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF131A15),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // 6-tooth mechanical cassette drive splines.
    final Paint toothPaint = Paint()
      ..color = NostalgiaUltraSkin._inkPrimary.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.square;
    for (int i = 0; i < 6; i++) {
      final double theta = angle + (i * math.pi / 3.0);
      final Offset inner = Offset(
        center.dx + math.cos(theta) * (radius * 0.44),
        center.dy + math.sin(theta) * (radius * 0.44),
      );
      final Offset outer = Offset(
        center.dx + math.cos(theta) * (radius * 0.86),
        center.dy + math.sin(theta) * (radius * 0.86),
      );
      canvas.drawLine(inner, outer, toothPaint);
    }

    // Center spindle hole + warm accent ring when active.
    canvas.drawCircle(
      center,
      radius * 0.34,
      Paint()..color = const Color(0xFF070C09),
    );
    canvas.drawCircle(
      center,
      radius * 0.34,
      Paint()
        ..color = isPlaying
            ? NostalgiaUltraSkin._e30Orange.withValues(alpha: 0.85)
            : NostalgiaUltraSkin._inkSecondary.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _CassetteWindowPainter oldDelegate) {
    return oldDelegate.rotationRadians != rotationRadians ||
        (oldDelegate.progress - progress).abs() > 0.004 ||
        oldDelegate.isPlaying != isPlaying;
  }
}
