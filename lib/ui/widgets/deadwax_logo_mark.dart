import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Official Deadwax *Run-Out Groove* vector emblem.
///
/// Visualizes the literal *deadwax* (run-out groove) between the outer recorded
/// vinyl band and the center label, interrupted by a 45-degree stylus lead-in
/// notch. Automatically switches to micro-optimized stroke weights at `<= 24px`
/// so header and compact placements remain razor-sharp.
class DeadwaxLogoMark extends StatelessWidget {
  const DeadwaxLogoMark({
    this.size = 22,
    this.color = const Color(0xFFF8F8F8),
    this.microOptimized,
    super.key,
  });

  final double size;
  final Color color;

  /// When omitted, automatically enables micro-optimized strokes at `<= 24px`.
  final bool? microOptimized;

  @override
  Widget build(BuildContext context) {
    final bool micro = microOptimized ?? (size <= 24);
    return SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _RunOutGroovePainter(
            color: color,
            micro: micro,
          ),
        ),
      ),
    );
  }
}

final class _RunOutGroovePainter extends CustomPainter {
  const _RunOutGroovePainter({
    required this.color,
    required this.micro,
  });

  final Color color;
  final bool micro;

  static const double _degToRad = math.pi / 180.0;

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.shortestSide / 100.0;
    final Offset center = size.center(Offset.zero);
    final double dx = center.dx - 50.0 * unit;
    final double dy = center.dy - 50.0 * unit;

    // 1. Outer recorded vinyl band broken cleanly at -45 deg (46-deg gap).
    final double outerRadius = (micro ? 35.5 : 35.0) * unit;
    final Paint outerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (micro ? 13.0 : 11.0) * unit
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      -22.0 * _degToRad,
      314.0 * _degToRad,
      false,
      outerPaint,
    );

    // 2. Subtle etched run-out groove arc inside the smooth deadwax band.
    if (!micro) {
      final Paint groovePaint = Paint()
        ..color = color.withValues(alpha: 0.44)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1 * unit
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 23.5 * unit),
        10.0 * _degToRad,
        95.0 * _degToRad,
        false,
        groovePaint,
      );
    }

    // 3. Precision 45-degree stylus lead-in notch flush with outer rim.
    final Paint notchPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (micro ? 7.5 : 5.5) * unit
      ..strokeCap = StrokeCap.butt;

    final Offset notchStart = micro
        ? Offset(dx + 65.0 * unit, dy + 35.0 * unit)
        : Offset(dx + 64.5 * unit, dy + 35.5 * unit);
    final Offset notchEnd = micro
        ? Offset(dx + 79.5 * unit, dy + 20.5 * unit)
        : Offset(dx + 78.6 * unit, dy + 21.4 * unit);
    canvas.drawLine(notchStart, notchEnd, notchPaint);

    // 4. Center record label ring with punched spindle hole.
    final Paint labelPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (micro ? 8.5 : 6.5) * unit;
    canvas.drawCircle(center, (micro ? 12.0 : 11.5) * unit, labelPaint);
  }

  @override
  bool shouldRepaint(covariant _RunOutGroovePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.micro != micro;
}
