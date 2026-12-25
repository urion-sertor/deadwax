import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'deadwax_logo_mark.dart';

/// Unified top chrome bar for Deadwax:
/// - **Windows Desktop:** frameless integrated titlebar with official logo mark,
///   native Aero-Snap drag & double-click maximize/restore surface, top-edge
///   resize grips when restored, language toggle (`EN / ES`), and optically
///   balanced `10×10` window controls (`—`, `□/❐`, `×`).
/// - **Android Mobile:** clean archival header bar with logo mark, `DEADWAX`
///   wordmark, and quick language toggle.
class DeadwaxTopChromeBar extends StatefulWidget {
  const DeadwaxTopChromeBar({
    required this.tokens,
    required this.strings,
    required this.activeLocale,
    required this.isDesktopPlatform,
    required this.isWideLayout,
    required this.isWindowMaximized,
    required this.onToggleLocale,
    required this.onStartWindowDrag,
    required this.onStartWindowResize,
    required this.onMinimizeWindow,
    required this.onToggleMaximizeWindow,
    required this.onCloseWindow,
    super.key,
  });

  final DeadwaxTokens tokens;
  final AppStrings strings;
  final AppLocale activeLocale;
  final bool isDesktopPlatform;
  final bool isWideLayout;
  final bool isWindowMaximized;
  final VoidCallback onToggleLocale;
  final VoidCallback onStartWindowDrag;
  final ValueChanged<String> onStartWindowResize;
  final VoidCallback onMinimizeWindow;
  final VoidCallback onToggleMaximizeWindow;
  final VoidCallback onCloseWindow;

  @override
  State<DeadwaxTopChromeBar> createState() => _DeadwaxTopChromeBarState();
}

class _DeadwaxTopChromeBarState extends State<DeadwaxTopChromeBar> {
  DateTime? _lastPrimaryDownAt;
  Offset? _lastPrimaryDownPosition;

  void _handleDragSurfacePointerDown(PointerDownEvent event) {
    if (!widget.isDesktopPlatform ||
        (event.buttons & kPrimaryMouseButton) == 0) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime? prevTime = _lastPrimaryDownAt;
    final Offset? prevPos = _lastPrimaryDownPosition;
    if (prevTime != null &&
        prevPos != null &&
        now.difference(prevTime) <= const Duration(milliseconds: 350) &&
        (event.position - prevPos).distance <= 6.0) {
      _lastPrimaryDownAt = null;
      _lastPrimaryDownPosition = null;
      widget.onToggleMaximizeWindow();
      return;
    }
    _lastPrimaryDownAt = now;
    _lastPrimaryDownPosition = event.position;
    widget.onStartWindowDrag();
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final double barHeight = widget.isDesktopPlatform ? 44 : 48;

    return SizedBox(
      height: barHeight,
      child: ColoredBox(
        color: tokens.bgSurface,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Left brand mark + full draggable void up to the right controls.
                Expanded(
                  child: Listener(
                    key: const Key('desktop-titlebar-drag-region'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _handleDragSurfacePointerDown,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: widget.isWideLayout ? 18 : 14,
                        right: 12,
                      ),
                      child: Row(
                        children: <Widget>[
                          DeadwaxLogoMark(
                            key: const Key('deadwax-header-logo'),
                            size: widget.isDesktopPlatform ? 19 : 20,
                            color: tokens.inkPrimary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            widget.strings.appTitle,
                            style: tokens.display(
                              size: widget.isDesktopPlatform ? 15.5 : 17,
                              letterSpacing: 2.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Quick EN / ES toggle (with clean space reserved beside it for
                // V2's Info button).
                Center(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: widget.isDesktopPlatform ? 12 : 14,
                    ),
                    child: SizedBox(
                      height: 28,
                      child: OutlinedButton(
                        key: const Key('locale-toggle-button'),
                        onPressed: widget.onToggleLocale,
                        style: OutlinedButton.styleFrom(
                          enabledMouseCursor: SystemMouseCursors.click,
                          foregroundColor: tokens.inkPrimary,
                          side: BorderSide(color: tokens.borderHairline),
                          minimumSize: const Size(42, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(2)),
                          ),
                        ),
                        child: Text(
                          widget.activeLocale.code,
                          style: tokens.mono(
                            size: 10.5,
                            weight: FontWeight.w600,
                            color: tokens.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                if (widget.isDesktopPlatform) ...<Widget>[
                  Center(
                    child: Container(
                      width: 1,
                      height: 16,
                      color: tokens.borderHairline,
                    ),
                  ),
                  const SizedBox(width: 4),
                  _WindowCaptionButton(
                    key: const Key('window-minimize-button'),
                    glyph: _WindowGlyph.minimize,
                    tokens: tokens,
                    onTap: widget.onMinimizeWindow,
                  ),
                  _WindowCaptionButton(
                    key: const Key('window-maximize-button'),
                    glyph: widget.isWindowMaximized
                        ? _WindowGlyph.restore
                        : _WindowGlyph.maximize,
                    tokens: tokens,
                    onTap: widget.onToggleMaximizeWindow,
                  ),
                  _WindowCaptionButton(
                    key: const Key('window-close-button'),
                    glyph: _WindowGlyph.close,
                    tokens: tokens,
                    isDestructive: true,
                    onTap: widget.onCloseWindow,
                  ),
                ],
              ],
            ),

            // Thin 4px top resize grip on Windows when the window is restored
            // (left, right, and bottom edges are handled natively by Win32).
            if (widget.isDesktopPlatform && !widget.isWindowMaximized)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 4,
                child: Row(
                  children: <Widget>[
                    _TopEdgeResizeZone(
                      width: 8,
                      cursor: SystemMouseCursors.resizeUpLeftDownRight,
                      onResize: () => widget.onStartWindowResize('topLeft'),
                    ),
                    Expanded(
                      child: _TopEdgeResizeZone(
                        cursor: SystemMouseCursors.resizeUpDown,
                        onResize: () => widget.onStartWindowResize('top'),
                      ),
                    ),
                    _TopEdgeResizeZone(
                      width: 8,
                      cursor: SystemMouseCursors.resizeUpRightDownLeft,
                      onResize: () => widget.onStartWindowResize('topRight'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopEdgeResizeZone extends StatelessWidget {
  const _TopEdgeResizeZone({
    required this.cursor,
    required this.onResize,
    this.width,
  });

  final MouseCursor cursor;
  final VoidCallback onResize;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: cursor,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (PointerDownEvent event) {
          if ((event.buttons & kPrimaryMouseButton) != 0) {
            onResize();
          }
        },
        child: SizedBox(width: width, height: 4),
      ),
    );
  }
}

enum _WindowGlyph { minimize, maximize, restore, close }

class _WindowCaptionButton extends StatefulWidget {
  const _WindowCaptionButton({
    required this.glyph,
    required this.tokens,
    required this.onTap,
    this.isDestructive = false,
    super.key,
  });

  final _WindowGlyph glyph;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  State<_WindowCaptionButton> createState() => _WindowCaptionButtonState();
}

class _WindowCaptionButtonState extends State<_WindowCaptionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color bgColor = _hovered
        ? (widget.isDestructive
              ? widget.tokens.stateError
              : widget.tokens.bgElevated)
        : Colors.transparent;
    final Color fgColor = _hovered
        ? (widget.isDestructive
              ? const Color(0xFFF8F8F8)
              : widget.tokens.inkPrimary)
        : widget.tokens.inkSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: 46,
          color: bgColor,
          alignment: Alignment.center,
          child: SizedBox(
            width: 10,
            height: 10,
            child: CustomPaint(
              painter: _WindowGlyphPainter(
                glyph: widget.glyph,
                color: fgColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws optically matched 10×10 logical-pixel window controls with identical
/// 1.2px stroke weight so Minimize, Maximize/Restore, and Close have equal
/// visual presence.
final class _WindowGlyphPainter extends CustomPainter {
  const _WindowGlyphPainter({
    required this.glyph,
    required this.color,
  });

  final _WindowGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.square
      ..isAntiAlias = false;

    final double w = size.width;
    final double h = size.height;

    switch (glyph) {
      case _WindowGlyph.minimize:
        final double y = (h / 2).roundToDouble();
        canvas.drawLine(Offset(0, y), Offset(w, y), paint);

      case _WindowGlyph.maximize:
        canvas.drawRect(
          Rect.fromLTWH(0.5, 0.5, w - 1.0, h - 1.0),
          paint,
        );

      case _WindowGlyph.restore:
        // Front window square (8x8 bottom-left) + crisp offset back corner (top-right).
        canvas.drawRect(
          Rect.fromLTWH(0.5, 2.5, w - 3.0, h - 3.0),
          paint,
        );
        final Path backCorner = Path()
          ..moveTo(2.5, 0.5)
          ..lineTo(w - 0.5, 0.5)
          ..lineTo(w - 0.5, h - 2.5);
        canvas.drawPath(backCorner, paint);

      case _WindowGlyph.close:
        paint.isAntiAlias = true;
        canvas.drawLine(
          const Offset(0.5, 0.5),
          Offset(w - 0.5, h - 0.5),
          paint,
        );
        canvas.drawLine(
          Offset(w - 0.5, 0.5),
          Offset(0.5, h - 0.5),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _WindowGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
