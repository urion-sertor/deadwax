import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Archival Museum color & typography tokens defined in DESIGN.md section 2.
@immutable
final class DeadwaxTokens {
  const DeadwaxTokens({
    required this.mode,
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgElevated,
    required this.borderHairline,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accentPrimary,
    required this.accentInverse,
    required this.stateLive,
    required this.stateWarn,
    required this.stateError,
  });

  factory DeadwaxTokens.fromMode(DeadwaxThemeMode mode) {
    return switch (mode) {
      DeadwaxThemeMode.obsidian => obsidian,
      DeadwaxThemeMode.cottonPaper => cottonPaper,
    };
  }

  /// Default Obsidiana dark palette (`DESIGN.md` 2.1).
  static const DeadwaxTokens obsidian = DeadwaxTokens(
    mode: DeadwaxThemeMode.obsidian,
    bgCanvas: Color(0xFF080808),
    bgSurface: Color(0xFF0E0E0E),
    bgElevated: Color(0xFF171717),
    borderHairline: Color(0xFF202020),
    inkPrimary: Color(0xFFF8F8F8),
    inkSecondary: Color(0xFF8A8A8A),
    inkMuted: Color(0xFF525252),
    accentPrimary: Color(0xFFF8F8F8),
    accentInverse: Color(0xFF080808),
    stateLive: Color(0xFF33C26A),
    stateWarn: Color(0xFFD49449),
    stateError: Color(0xFFD64531),
  );

  /// Cotton Paper light palette (`DESIGN.md` 2.1).
  static const DeadwaxTokens cottonPaper = DeadwaxTokens(
    mode: DeadwaxThemeMode.cottonPaper,
    bgCanvas: Color(0xFFF6F4EF),
    bgSurface: Color(0xFFEFEDE7),
    bgElevated: Color(0xFFE5E2DA),
    borderHairline: Color(0xFFDCD8CE),
    inkPrimary: Color(0xFF121211),
    inkSecondary: Color(0xFF6D6A64),
    inkMuted: Color(0xFF9A968E),
    accentPrimary: Color(0xFF121211),
    accentInverse: Color(0xFFF6F4EF),
    stateLive: Color(0xFF1F9D55),
    stateWarn: Color(0xFFB77729),
    stateError: Color(0xFFBE3422),
  );

  final DeadwaxThemeMode mode;
  final Color bgCanvas;
  final Color bgSurface;
  final Color bgElevated;
  final Color borderHairline;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accentPrimary;
  final Color accentInverse;
  final Color stateLive;
  final Color stateWarn;
  final Color stateError;

  bool get isDark => mode.isDark;

  static const String displayFontFamily = 'Syne';
  static const String uiFontFamily = 'DM Sans';
  static const String monoFontFamily = 'JetBrains Mono';

  static const TextStyle monoBase = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: <String>['Consolas', 'monospace'],
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  /// Display typography (`Syne`, `600`–`700`, tight tracking `-0.02em`).
  TextStyle display({
    double size = 24,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double height = 1.15,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: size,
      fontWeight: weight,
      fontVariations: <FontVariation>[
        FontVariation('wght', weight.value.toDouble()),
      ],
      color: color ?? inkPrimary,
      height: height,
      letterSpacing: letterSpacing ?? (-0.02 * size),
    );
  }

  /// Reading & UI typography (`DM Sans`, `400`–`600`).
  TextStyle ui({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.35,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: uiFontFamily,
      fontSize: size,
      fontWeight: weight,
      fontVariations: <FontVariation>[
        FontVariation('wght', weight.value.toDouble()),
      ],
      color: color ?? inkPrimary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Tabular instrumentation & catalog typography (`JetBrains Mono`).
  TextStyle mono({
    double size = 11,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.25,
    double letterSpacing = 0.6,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontFamilyFallback: const <String>['Consolas', 'monospace'],
      fontSize: size,
      fontWeight: weight,
      fontVariations: <FontVariation>[
        FontVariation('wght', weight.value.toDouble()),
      ],
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      color: color ?? inkSecondary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}
