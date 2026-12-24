import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'album_skin.dart';

/// Artisanal brutalist monochrome skin for `Endless` (2016 · Visual Album,
/// `DESIGN.md` section 4.3 + geometric Futura-faithful `Jost` typography).
///
/// Features cold obsidian B&W surfaces, ultra-subtle VHS horizontal scanlines
/// (`2.5%`), wide-tracked uppercase `Jost` display lockups, and an interactive
/// `● GAPLESS STREAM` segmented chapter bar (`CH XX / YY`).
final class EndlessSkin extends AlbumSkinSpec {
  const EndlessSkin();

  static const Color _bgCanvas = Color(0xFF07080A);
  static const Color _bgSurface = Color(0xFF0F1116);
  static const Color _bgElevated = Color(0xFF171A22);
  static const Color _borderHairline = Color(0xFF1F222A);
  static const Color _inkPrimary = Color(0xFFE8EAEF);
  static const Color _inkSecondary = Color(0xFF79818F);
  static const Color _inkMuted = Color(0xFF4D535E);
  static const Color _accentIce = Color(0xFFFFFFFF);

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
    accentPrimary: _accentIce,
    accentInverse: _bgCanvas,
    progressFillStart: _accentIce,
    progressFillEnd: _inkPrimary,
    activePillBg: _accentIce,
    activePillFg: _bgCanvas,
    stateLive: _accentIce,
    stateWarn: Color(0xFFA7B0BF),
    stateError: Color(0xFFD64531),
    displayFont: DeadwaxTokens.jostFontFamily,
    defaultDisplayWeight: FontWeight.w600,
    displayLetterSpacingRatio: 0.04,
  );

  @override
  AlbumSkinId get id => AlbumSkinId.endless;

  @override
  String get displayName => 'ENDLESS';

  @override
  String get eraLabel => '2016 · VISUAL ALBUM · MONOCHROME VHS';

  @override
  String get typographyLabel => 'Jost · DM Sans · JetBrains Mono';

  @override
  bool get isImplemented => true;

  @override
  List<Color> get previewSwatches => const <Color>[
    _bgCanvas,
    _bgSurface,
    _inkSecondary,
    _inkPrimary,
    _accentIce,
  ];

  @override
  String description(AppStrings strings) => strings.skinEndlessDescription;

  @override
  AlbumThemeTokens resolveTokens({required DeadwaxThemeMode coreMode}) {
    return const AlbumThemeTokens(
      skinId: AlbumSkinId.endless,
      tokens: _skinTokens,
    );
  }

  @override
  Widget buildBackdrop({
    required Widget child,
    required AlbumThemeTokens themeTokens,
    String? artworkPath,
  }) {
    return _EndlessMonochromeBackdrop(child: child);
  }

  @override
  Widget buildAlbumTitleLockup({
    required String title,
    required AlbumThemeTokens themeTokens,
    double fontSize = 30,
    int maxLines = 3,
    TextAlign textAlign = TextAlign.start,
  }) {
    final String clean = title.trim();
    final bool isShortEndless = clean.length <= 12;
    return Text(
      clean.toUpperCase(),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: TextStyle(
        fontFamily: DeadwaxTokens.jostFontFamily,
        fontSize: fontSize * 0.96,
        fontWeight: FontWeight.w600,
        fontVariations: const <FontVariation>[
          FontVariation('wght', 600),
        ],
        color: _accentIce,
        height: 1.08,
        letterSpacing: (isShortEndless ? 0.18 : 0.06) * fontSize,
      ),
    );
  }

  @override
  Widget? buildNowPlayingArtifact(
    BuildContext context,
    AlbumSkinContext skinContext,
  ) {
    return _EndlessGaplessStreamArtifact(
      album: skinContext.album,
      activeTrack: skinContext.activeTrack,
      playback: skinContext.playback,
      tokens: skinContext.themeTokens.tokens,
      strings: skinContext.strings,
      onSelectChapterIndex: skinContext.onSelectChapterIndex,
    );
  }

  @override
  Widget? buildAlbumDetailAccent(
    BuildContext context,
    AlbumSkinContext skinContext,
  ) {
    final DeadwaxTokens tokens = skinContext.themeTokens.tokens;
    final Album? album = skinContext.album;
    final String label = (album != null && album.isSingleFileCueAlbum)
        ? '${skinContext.strings.endlessGaplessStreamLabel} · ${skinContext.strings.formatEndlessChapterCount(album.trackCount)}'
        : skinContext.strings.endlessMonochromeVhsLabel;

    return Container(
      key: const Key('endless-detail-accent'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _bgSurface.withValues(alpha: 0.85),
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
              color: _accentIce,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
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
    const DeadwaxTokens t = _skinTokens;
    return SizedBox(
      height: 108,
      child: _EndlessMonochromeBackdrop(
        child: Padding(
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
                      color: _accentIce,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'GAPLESS STREAM · CH 07 / 21',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.mono(
                        size: 9,
                        color: _inkSecondary,
                        letterSpacing: 1.0,
                      ),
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
              const SizedBox(height: 9),
              Row(
                children: <Widget>[
                  for (int i = 0; i < 14; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 2.5),
                    Expanded(
                      flex: (i == 1 || i == 9) ? 2 : 1,
                      child: Container(
                        height: 3,
                        color: i < 5
                            ? _accentIce.withValues(alpha: 0.65)
                            : (i == 5 ? _accentIce : _borderHairline),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Computes stream-wide chapter index, elapsed ms, and total ms across either
/// a single-file `.cue` album or a multi-file album using the Endless skin.
({
  int activeChapterIndex,
  int totalChapters,
  int streamElapsedMs,
  int streamTotalMs,
  List<AudioTrack> chapters,
}) _computeStreamMetrics({
  required Album? album,
  required AudioTrack? activeTrack,
  required PlaybackSnapshot playback,
}) {
  final List<AudioTrack> chapters = album?.tracks ?? const <AudioTrack>[];
  if (chapters.isEmpty) {
    return (
      activeChapterIndex: 0,
      totalChapters: 1,
      streamElapsedMs: playback.positionMs,
      streamTotalMs: playback.durationMs > 0
          ? playback.durationMs
          : (activeTrack?.effectiveChapterDurationMs ?? 0),
      chapters: const <AudioTrack>[],
    );
  }

  int activeIndex = 0;
  if (activeTrack != null) {
    final int byId = chapters.indexWhere(
      (AudioTrack t) => t.id == activeTrack.id,
    );
    if (byId >= 0) {
      activeIndex = byId;
    } else if (activeTrack.trackNumber != null) {
      final int byNo = chapters.indexWhere(
        (AudioTrack t) => t.trackNumber == activeTrack.trackNumber,
      );
      if (byNo >= 0) {
        activeIndex = byNo;
      }
    }
  }

  int elapsedBefore = 0;
  int totalMs = 0;
  for (int i = 0; i < chapters.length; i++) {
    final int chDur =
        (i == activeIndex && playback.durationMs > 0)
        ? playback.durationMs
        : (chapters[i].effectiveChapterDurationMs ?? 0);
    if (i < activeIndex) {
      elapsedBefore += chDur;
    }
    totalMs += chDur;
  }

  final int currentPos = playback.positionMs.clamp(
    0,
    playback.durationMs > 0 ? playback.durationMs : 1 << 30,
  );
  final int streamElapsed = (elapsedBefore + currentPos).clamp(
    0,
    totalMs > 0 ? totalMs : (elapsedBefore + currentPos),
  );

  return (
    activeChapterIndex: activeIndex,
    totalChapters: chapters.length,
    streamElapsedMs: streamElapsed,
    streamTotalMs: totalMs,
    chapters: chapters,
  );
}

/// Cold monochrome brutalist backdrop with subtle concrete zenith light and
/// horizontal VHS scanlines (`rgba(255,255,255,0.025)`).
class _EndlessMonochromeBackdrop extends StatelessWidget {
  const _EndlessMonochromeBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: EndlessSkin._bgCanvas),
        RepaintBoundary(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.75, -0.9),
                  radius: 1.25,
                  colors: <Color>[
                    EndlessSkin._accentIce.withValues(alpha: 0.045),
                    EndlessSkin._accentIce.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        const RepaintBoundary(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _VhsScanlinesPainter(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

final class _VhsScanlinesPainter extends CustomPainter {
  const _VhsScanlinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Paint linePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.025)
      ..strokeWidth = 1.0;
    for (double y = 2; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VhsScanlinesPainter oldDelegate) => false;
}

/// Desktop protagonist artifact for `Endless`: continuous `● GAPLESS STREAM`
/// header, `CH XX / YY` tabular badge, clickable proportional chapter segments,
/// and global stream elapsed/total counter.
class _EndlessGaplessStreamArtifact extends StatefulWidget {
  const _EndlessGaplessStreamArtifact({
    required this.album,
    required this.activeTrack,
    required this.playback,
    required this.tokens,
    required this.strings,
    this.onSelectChapterIndex,
  });

  final Album? album;
  final AudioTrack? activeTrack;
  final PlaybackSnapshot playback;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<int>? onSelectChapterIndex;

  @override
  State<_EndlessGaplessStreamArtifact> createState() =>
      _EndlessGaplessStreamArtifactState();
}

class _EndlessGaplessStreamArtifactState
    extends State<_EndlessGaplessStreamArtifact> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final ({
      int activeChapterIndex,
      int totalChapters,
      int streamElapsedMs,
      int streamTotalMs,
      List<AudioTrack> chapters,
    }) metrics = _computeStreamMetrics(
      album: widget.album,
      activeTrack: widget.activeTrack,
      playback: widget.playback,
    );

    final int displayIndex = _hoveredIndex ?? metrics.activeChapterIndex;
    final String displayChapterTitle = TitleFeaturingParser.parse(
      (displayIndex >= 0 && displayIndex < metrics.chapters.length)
          ? metrics.chapters[displayIndex].title
          : (widget.activeTrack?.title ?? ''),
    ).cleanTitle;
    final String chapterBadge = strings.formatEndlessChapterBadge(
      displayIndex + 1,
      math.max(1, metrics.totalChapters),
    );

    return Container(
      key: const Key('endless-stream-artifact'),
      decoration: BoxDecoration(
        color: EndlessSkin._bgSurface.withValues(alpha: 0.86),
        border: Border.all(color: EndlessSkin._borderHairline),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: widget.playback.isPlaying
                      ? EndlessSkin._accentIce
                      : EndlessSkin._inkMuted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  strings.endlessGaplessStreamLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(
                    size: 9.5,
                    weight: FontWeight.w600,
                    color: EndlessSkin._inkPrimary,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: EndlessSkin._bgCanvas,
                  border: Border.all(color: EndlessSkin._borderHairline),
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
                child: Text(
                  chapterBadge,
                  style: tokens.mono(
                    size: 9.5,
                    weight: FontWeight.w600,
                    color: EndlessSkin._accentIce,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 20,
            child: _buildSegmentedChapterBar(
              chapters: metrics.chapters,
              activeIndex: metrics.activeChapterIndex,
              activeProgress: widget.playback.progress,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  displayChapterTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.mono(
                    size: 9.5,
                    color: _hoveredIndex != null
                        ? EndlessSkin._accentIce
                        : EndlessSkin._inkSecondary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              if (metrics.streamTotalMs > 0) ...<Widget>[
                const SizedBox(width: 10),
                Text(
                  '${formatDurationMs(metrics.streamElapsedMs)} / ${formatDurationMs(metrics.streamTotalMs)}',
                  style: tokens.mono(
                    size: 9.5,
                    color: EndlessSkin._inkMuted,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedChapterBar({
    required List<AudioTrack> chapters,
    required int activeIndex,
    required double activeProgress,
  }) {
    if (chapters.isEmpty) {
      return Center(
        child: Container(height: 4, color: EndlessSkin._borderHairline),
      );
    }

    // Weight segments by duration with a floor so brief ambient interludes
    // remain clearly visible and easily clickable.
    final int avgMs = math.max(
      15000,
      chapters.fold<int>(
            0,
            (int sum, AudioTrack t) => sum + (t.effectiveChapterDurationMs ?? 60000),
          ) ~/
          chapters.length,
    );
    final int minFlex = math.max(12, avgMs ~/ 4000);
    final double gap = chapters.length > 16 ? 2.0 : 3.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < chapters.length; i++) ...<Widget>[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            flex: math.max(
              minFlex,
              ((chapters[i].effectiveChapterDurationMs ?? avgMs) ~/ 2000).clamp(
                minFlex,
                minFlex * 5,
              ),
            ),
            child: MouseRegion(
              cursor: widget.onSelectChapterIndex != null
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onEnter: (_) => setState(() => _hoveredIndex = i),
              onExit: (_) {
                if (_hoveredIndex == i) {
                  setState(() => _hoveredIndex = null);
                }
              },
              child: GestureDetector(
                key: ValueKey<String>('endless-chapter-segment-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onSelectChapterIndex != null
                    ? () => widget.onSelectChapterIndex!(i)
                    : null,
                child: Align(
                  child: _ChapterBarSegment(
                    isCompleted: i < activeIndex,
                    isActive: i == activeIndex,
                    isHovered: _hoveredIndex == i,
                    activeProgress: activeProgress,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ChapterBarSegment extends StatelessWidget {
  const _ChapterBarSegment({
    required this.isCompleted,
    required this.isActive,
    required this.isHovered,
    required this.activeProgress,
  });

  final bool isCompleted;
  final bool isActive;
  final bool isHovered;
  final double activeProgress;

  @override
  Widget build(BuildContext context) {
    final double barHeight = isActive || isHovered ? 5.0 : 3.5;

    if (isActive) {
      return SizedBox(
        height: barHeight,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const ColoredBox(color: Color(0xFF282D38)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: activeProgress.clamp(0.04, 1.0),
              child: const ColoredBox(color: EndlessSkin._accentIce),
            ),
          ],
        ),
      );
    }

    final Color color = isHovered
        ? EndlessSkin._inkPrimary
        : (isCompleted
              ? EndlessSkin._accentIce.withValues(alpha: 0.55)
              : EndlessSkin._borderHairline);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      height: barHeight,
      color: color,
    );
  }
}

/// Ultra-slim, zero-card-overhead inline chapter strip designed specifically
/// for Android Mobile *Now Playing*: occupies only ~24px so transport controls
/// and bottom tabs are never pushed off-screen.
class EndlessMobileChapterStrip extends StatelessWidget {
  const EndlessMobileChapterStrip({
    required this.album,
    required this.activeTrack,
    required this.playback,
    required this.tokens,
    required this.strings,
    super.key,
  });

  final Album album;
  final AudioTrack? activeTrack;
  final PlaybackSnapshot playback;
  final DeadwaxTokens tokens;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final ({
      int activeChapterIndex,
      int totalChapters,
      int streamElapsedMs,
      int streamTotalMs,
      List<AudioTrack> chapters,
    }) metrics = _computeStreamMetrics(
      album: album,
      activeTrack: activeTrack,
      playback: playback,
    );
    if (metrics.chapters.length <= 1) {
      return const SizedBox.shrink();
    }

    final String chapterBadge = strings.formatEndlessChapterBadge(
      metrics.activeChapterIndex + 1,
      metrics.totalChapters,
    );

    return Column(
      key: const Key('endless-mobile-chapter-strip'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: playback.isPlaying
                    ? tokens.accentPrimary
                    : tokens.inkMuted,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${strings.endlessGaplessStreamLabel} · $chapterBadge',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.mono(
                  size: 9.5,
                  weight: FontWeight.w600,
                  color: tokens.inkSecondary,
                  letterSpacing: 0.9,
                ),
              ),
            ),
            if (metrics.streamTotalMs > 0) ...<Widget>[
              const SizedBox(width: 8),
              Text(
                '${formatDurationMs(metrics.streamElapsedMs)} / ${formatDurationMs(metrics.streamTotalMs)}',
                style: tokens.mono(
                  size: 9.5,
                  color: tokens.inkMuted,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 3,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < metrics.chapters.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 1.5),
                Expanded(
                  child: i == metrics.activeChapterIndex
                      ? Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            ColoredBox(color: tokens.borderHairline),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: playback.progress.clamp(0.08, 1.0),
                              child: ColoredBox(color: tokens.accentPrimary),
                            ),
                          ],
                        )
                      : ColoredBox(
                          color: i < metrics.activeChapterIndex
                              ? tokens.accentPrimary.withValues(alpha: 0.5)
                              : tokens.borderHairline,
                        ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
