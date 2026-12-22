import 'package:material_ui/material_ui.dart';

/// Archival Museum color tokens defined in DESIGN.md section 2.1.
@immutable
final class DeadwaxTokens {
  const DeadwaxTokens({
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

  /// Default Obsidiana dark palette.
  static const DeadwaxTokens obsidian = DeadwaxTokens(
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

  /// Cotton Paper light palette (ready for S-03 toggle).
  static const DeadwaxTokens cottonPaper = DeadwaxTokens(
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

  static const TextStyle monoBase = TextStyle(
    fontFamily: 'Consolas',
    fontFamilyFallback: <String>['JetBrains Mono', 'monospace'],
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );
}
