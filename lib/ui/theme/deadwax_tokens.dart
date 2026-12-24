import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Color, surface, and typography tokens for Deadwax Core (*Archival Museum*)
/// and artisanal per-album skins (`DESIGN.md` sections 2 & 3).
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
    this.isDarkOverride,
    this.progressFillStart,
    this.progressFillEnd,
    this.activePillBg,
    this.activePillFg,
    this.displayFont = displayFontFamily,
    this.uiFont = uiFontFamily,
    this.monoFont = monoFontFamily,
    this.isDisplayVariableFont = true,
    this.isUiVariableFont = true,
    this.isMonoVariableFont = true,
    this.defaultDisplayWeight = FontWeight.w700,
    this.displayLetterSpacingRatio = -0.02,
  });

  factory DeadwaxTokens.fromMode(DeadwaxThemeMode mode) => obsidian;

  /// Obsidiana dark palette (`DESIGN.md` 2.1).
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
  final bool? isDarkOverride;
  final Color? progressFillStart;
  final Color? progressFillEnd;
  final Color? activePillBg;
  final Color? activePillFg;
  final String displayFont;
  final String uiFont;
  final String monoFont;
  final bool isDisplayVariableFont;
  final bool isUiVariableFont;
  final bool isMonoVariableFont;
  final FontWeight defaultDisplayWeight;
  final double displayLetterSpacingRatio;

  bool get isDark => isDarkOverride ?? mode.isDark;

  Color get effectiveProgressStart => progressFillStart ?? accentPrimary;
  Color get effectiveProgressEnd =>
      progressFillEnd ?? progressFillStart ?? accentPrimary;
  bool get hasProgressGradient =>
      progressFillStart != null &&
      progressFillEnd != null &&
      progressFillStart != progressFillEnd;

  Color get effectiveActivePillBg => activePillBg ?? accentPrimary;
  Color get effectiveActivePillFg => activePillFg ?? accentInverse;

  static const String displayFontFamily = 'Syne';
  static const String uiFontFamily = 'DM Sans';
  static const String monoFontFamily = 'JetBrains Mono';
  static const String caprasimoFontFamily = 'Caprasimo';
  static const String ibmPlexMonoFontFamily = 'IBM Plex Mono';
  static const String jostFontFamily = 'Jost';

  static const TextStyle monoBase = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: <String>['Consolas', 'monospace'],
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  /// Display typography (defaults to `Syne`, or active album skin display font).
  TextStyle display({
    double size = 24,
    FontWeight? weight,
    Color? color,
    double height = 1.15,
    double? letterSpacing,
    FontStyle fontStyle = FontStyle.normal,
  }) {
    final FontWeight effectiveWeight = displayFont == caprasimoFontFamily
        ? FontWeight.w400
        : (weight ?? defaultDisplayWeight);
    return TextStyle(
      fontFamily: displayFont,
      fontSize: size,
      fontWeight: effectiveWeight,
      fontStyle: fontStyle,
      fontVariations: isDisplayVariableFont
          ? <FontVariation>[
              FontVariation('wght', effectiveWeight.value.toDouble()),
            ]
          : null,
      color: color ?? inkPrimary,
      height: height,
      letterSpacing: letterSpacing ?? (displayLetterSpacingRatio * size),
    );
  }

  /// Reading & UI typography (defaults to `DM Sans`, or skin UI font).
  TextStyle ui({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.35,
    double? letterSpacing,
  }) {
    final bool isMonoUi = uiFont == ibmPlexMonoFontFamily ||
        uiFont == monoFontFamily;
    return TextStyle(
      fontFamily: uiFont,
      fontFamilyFallback: isMonoUi
          ? const <String>['Consolas', 'monospace']
          : null,
      fontSize: size,
      fontWeight: weight,
      fontVariations: isUiVariableFont
          ? <FontVariation>[FontVariation('wght', weight.value.toDouble())]
          : null,
      fontFeatures: isMonoUi
          ? const <FontFeature>[FontFeature.tabularFigures()]
          : null,
      color: color ?? inkPrimary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Tabular instrumentation & catalog typography (`JetBrains Mono` / `IBM Plex Mono`).
  TextStyle mono({
    double size = 11,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.25,
    double letterSpacing = 0.6,
  }) {
    return TextStyle(
      fontFamily: monoFont,
      fontFamilyFallback: const <String>['Consolas', 'monospace'],
      fontSize: size,
      fontWeight: weight,
      fontVariations: isMonoVariableFont
          ? <FontVariation>[FontVariation('wght', weight.value.toDouble())]
          : null,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      color: color ?? inkSecondary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}
