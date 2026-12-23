import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'deadwax_tokens.dart';

/// Extracts and caches a desaturated dominant tint from local album artwork
/// for Deadwax Core's subtle `<= 12%` ambient veil (`DESIGN.md` section 4.4).
abstract final class CoverPaletteExtractor {
  static const int _maxCacheEntries = 64;
  static final LinkedHashMap<String, Color> _cache =
      LinkedHashMap<String, Color>();

  /// Returns a cached color immediately if already computed.
  static Color? peekCached(String? artworkPath) {
    if (artworkPath == null || artworkPath.trim().isEmpty) {
      return null;
    }
    return _cache[artworkPath.trim()];
  }

  /// Asynchronously samples a `20x20` downscaled thumbnail of [artworkPath]
  /// and returns a desaturated ambient color, or `null` if unavailable.
  static Future<Color?> resolveAmbientTint(String? artworkPath) async {
    if (artworkPath == null || artworkPath.trim().isEmpty) {
      return null;
    }
    final String key = artworkPath.trim();
    final Color? cached = _cache[key];
    if (cached != null) {
      return cached;
    }

    ui.Codec? codec;
    ui.Image? image;
    try {
      final File file = File(key);
      if (!await file.exists()) {
        return null;
      }
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        return null;
      }

      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 20,
        targetHeight: 20,
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      image = frame.image;
      final ByteData? rgba = await image.toByteData();
      if (rgba == null || rgba.lengthInBytes < 4) {
        return null;
      }

      double weightedR = 0;
      double weightedG = 0;
      double weightedB = 0;
      double totalWeight = 0;

      for (int offset = 0; offset + 3 < rgba.lengthInBytes; offset += 4) {
        final int r = rgba.getUint8(offset);
        final int g = rgba.getUint8(offset + 1);
        final int b = rgba.getUint8(offset + 2);
        final int a = rgba.getUint8(offset + 3);
        if (a < 40) {
          continue;
        }

        // Favor mid-tone chromatic pixels over pure black/white borders.
        final int maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final int minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
        final double saturation = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
        final double luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
        final double midToneBias = 1.0 - ((luma - 0.5).abs() * 1.4).clamp(0.0, 0.85);
        final double weight = 0.25 + (saturation * 1.6) * midToneBias;

        weightedR += r * weight;
        weightedG += g * weight;
        weightedB += b * weight;
        totalWeight += weight;
      }

      if (totalWeight <= 0) {
        return null;
      }

      final Color rawAvg = Color.fromARGB(
        255,
        (weightedR / totalWeight).round().clamp(0, 255),
        (weightedG / totalWeight).round().clamp(0, 255),
        (weightedB / totalWeight).round().clamp(0, 255),
      );

      // Desaturate moderately per DESIGN.md 4.4 so it never feels neon.
      final HSLColor hsl = HSLColor.fromColor(rawAvg);
      final Color desaturated = hsl
          .withSaturation((hsl.saturation * 0.62).clamp(0.08, 0.52))
          .withLightness(hsl.lightness.clamp(0.32, 0.62))
          .toColor();

      if (_cache.length >= _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = desaturated;
      return desaturated;
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}

/// Renders Deadwax Core's subtle `<= 12%` top-corner ambient veil (`DESIGN.md` 4.4).
class AmbientArtworkVeil extends StatefulWidget {
  const AmbientArtworkVeil({
    required this.artworkPath,
    required this.tokens,
    required this.child,
    super.key,
  });

  final String? artworkPath;
  final DeadwaxTokens tokens;
  final Widget child;

  @override
  State<AmbientArtworkVeil> createState() => _AmbientArtworkVeilState();
}

class _AmbientArtworkVeilState extends State<AmbientArtworkVeil> {
  Color? _tint;

  @override
  void initState() {
    super.initState();
    _tint = CoverPaletteExtractor.peekCached(widget.artworkPath);
    _resolve();
  }

  @override
  void didUpdateWidget(covariant AmbientArtworkVeil oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artworkPath != widget.artworkPath) {
      _tint = CoverPaletteExtractor.peekCached(widget.artworkPath);
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final String? targetPath = widget.artworkPath;
    if (targetPath == null || targetPath.trim().isEmpty) {
      if (mounted && _tint != null) {
        setState(() {
          _tint = null;
        });
      }
      return;
    }
    final Color? resolved = await CoverPaletteExtractor.resolveAmbientTint(
      targetPath,
    );
    if (!mounted || widget.artworkPath != targetPath) {
      return;
    }
    if (resolved != _tint) {
      setState(() {
        _tint = resolved;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color? tint = _tint;
    // Strictly <= 12% opacity per DESIGN.md section 4.4.
    final double veilOpacity = widget.tokens.isDark ? 0.11 : 0.09;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(color: widget.tokens.bgCanvas),
        if (tint != null)
          RepaintBoundary(
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.85, -0.92),
                    radius: 1.25,
                    colors: <Color>[
                      tint.withValues(alpha: veilOpacity),
                      tint.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}
