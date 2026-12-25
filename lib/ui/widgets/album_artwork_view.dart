import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/deadwax_tokens.dart';

/// Archival `0px`-radius `1:1` cover artwork widget (`DESIGN.md` section 2.3).
///
/// Renders local folder/APIC cover images directly on the gallery canvas
/// without nested card padding, falling back to an engraved geometric vinyl
/// matrix placeholder when an album has no artwork file.
class AlbumArtworkView extends StatelessWidget {
  const AlbumArtworkView({
    required this.tokens,
    this.artworkPath,
    this.catalogNumber,
    this.title,
    this.size,
    this.showHairlineBorder = true,
    super.key,
  });

  final DeadwaxTokens tokens;
  final String? artworkPath;
  final String? catalogNumber;
  final String? title;
  final double? size;
  final bool showHairlineBorder;

  Widget _buildImageContent(
    BuildContext context, {
    required String cleanPath,
    required double logicalWidth,
  }) {
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final bool isSmallThumb = logicalWidth <= 64;
    // Decode tightly to the actual rendered box (with clean oversampling for
    // crisp typography on high-DPI displays) instead of decoding small shelf
    // thumbnails at 1280px, saving significant RAM across large libraries.
    final int decodeWidth = isSmallThumb
        ? (logicalWidth * dpr * 2.0).round().clamp(96, 256)
        : (logicalWidth * dpr * 1.75).round().clamp(256, 1024);

    return Image.file(
      File(cleanPath),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: decodeWidth,
      filterQuality: FilterQuality.high,
      isAntiAlias: true,
      gaplessPlayback: true,
      errorBuilder: (
        BuildContext context,
        Object error,
        StackTrace? stackTrace,
      ) {
        return _ArchivalVinylPlaceholder(
          tokens: tokens,
          catalogNumber: catalogNumber,
          title: title,
          compact: isSmallThumb,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? cleanPath = artworkPath?.trim();
    final bool hasFile = cleanPath != null && cleanPath.isNotEmpty;

    Widget content;
    if (hasFile) {
      if (size != null) {
        content = _buildImageContent(
          context,
          cleanPath: cleanPath,
          logicalWidth: size!,
        );
      } else {
        content = LayoutBuilder(
          builder: (BuildContext ctx, BoxConstraints constraints) {
            final double width =
                constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth
                : 320.0;
            return _buildImageContent(
              ctx,
              cleanPath: cleanPath,
              logicalWidth: width,
            );
          },
        );
      }
    } else {
      content = _ArchivalVinylPlaceholder(
        tokens: tokens,
        catalogNumber: catalogNumber,
        title: title,
        compact: size != null && size! <= 64,
      );
    }

    // Foreground decoration paints ONLY the 1px hairline border (never an
    // opaque background color, which would occlude the cover image).
    final Widget framed = RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: showHairlineBorder
              ? Border.all(color: tokens.borderHairline)
              : null,
        ),
        position: DecorationPosition.foreground,
        child: ColoredBox(
          color: tokens.bgSurface,
          child: ClipRect(
            child: SizedBox.expand(child: content),
          ),
        ),
      ),
    );

    if (size != null) {
      return SizedBox(
        width: size,
        height: size,
        child: framed,
      );
    }

    return AspectRatio(
      aspectRatio: 1.0,
      child: framed,
    );
  }
}

class _ArchivalVinylPlaceholder extends StatelessWidget {
  const _ArchivalVinylPlaceholder({
    required this.tokens,
    required this.compact,
    this.catalogNumber,
    this.title,
  });

  final DeadwaxTokens tokens;
  final String? catalogNumber;
  final String? title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DeadwaxGroovePainter(lineColor: tokens.borderHairline),
      child: Center(
        child: compact
            ? Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.inkMuted, width: 1.2),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      catalogNumber ?? 'DW-000',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.mono(
                        size: 10,
                        color: tokens.inkMuted,
                        letterSpacing: 1.2,
                      ),
                    ),
                    if (title != null && title!.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        title!.trim().toUpperCase(),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.mono(
                          size: 10,
                          color: tokens.inkSecondary,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

final class _DeadwaxGroovePainter extends CustomPainter {
  const _DeadwaxGroovePainter({
    required this.lineColor,
  });

  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final Offset center = size.center(Offset.zero);
    final double maxRadius = (size.shortestSide / 2) * 0.78;
    if (maxRadius <= 6) {
      return;
    }
    canvas.drawCircle(center, maxRadius, paint);
    canvas.drawCircle(center, maxRadius * 0.62, paint);
    canvas.drawCircle(center, maxRadius * 0.24, paint);
  }

  @override
  bool shouldRepaint(covariant _DeadwaxGroovePainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}
