import 'dart:async';

import 'package:flutter/gestures.dart' show Drag, PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

/// Custom [MaterialScrollBehavior] applying Archival Museum interactive
/// scrollbars on desktop and enabling smooth pointer/touch scrolling.
final class DeadwaxScrollBehavior extends MaterialScrollBehavior {
  const DeadwaxScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final TargetPlatform platform = getPlatform(context);
    final bool isDesktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
    if (!isDesktop ||
        details.controller == null ||
        details.direction == AxisDirection.left ||
        details.direction == AxisDirection.right) {
      return child;
    }
    return Scrollbar(
      controller: details.controller,
      interactive: true,
      radius: Radius.zero,
      child: child,
    );
  }
}

/// Desktop-tuned [ScrollController] that smoothly interpolates notched mouse
/// wheel deltas (`PointerScrollEvent`) at 60/120 FPS while keeping scrollbar
/// thumb dragging, precision trackpads, and touch scrolling 100% instant 1:1.
final class SmoothDesktopScrollController extends ScrollController {
  SmoothDesktopScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
    this.enableSmoothWheel = true,
  });

  final bool enableSmoothWheel;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _SmoothDesktopScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
      enableSmoothWheel: enableSmoothWheel,
    );
  }
}

final class _SmoothDesktopScrollPosition extends ScrollPositionWithSingleContext {
  _SmoothDesktopScrollPosition({
    required super.physics,
    required super.context,
    required this.enableSmoothWheel,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  final bool enableSmoothWheel;
  double? _targetPixels;
  bool _isAnimatingWheel = false;

  void _cancelSmoothWheel() {
    _isAnimatingWheel = false;
    _targetPixels = null;
  }

  @override
  void pointerScroll(double delta) {
    if (!enableSmoothWheel || !hasPixels || delta == 0.0) {
      _cancelSmoothWheel();
      super.pointerScroll(delta);
      return;
    }

    // Ultra-small deltas come from high-resolution wheels or precision
    // trackpads, which are already smooth and should apply immediately.
    if (delta.abs() < 12.0) {
      _cancelSmoothWheel();
      super.pointerScroll(delta);
      return;
    }

    final bool reversing =
        _isAnimatingWheel &&
        _targetPixels != null &&
        ((_targetPixels! - pixels) * delta < 0);
    final double base = (_isAnimatingWheel && _targetPixels != null && !reversing)
        ? _targetPixels!
        : pixels;
    final double nextTarget = (base + delta).clamp(
      minScrollExtent,
      maxScrollExtent,
    );

    if ((nextTarget - pixels).abs() < 0.5) {
      _cancelSmoothWheel();
      return;
    }

    _targetPixels = nextTarget;
    _isAnimatingWheel = true;

    final double distance = (nextTarget - pixels).abs();
    final int durationMs = (120 + (distance * 0.14).round()).clamp(130, 220);

    unawaited(
      animateTo(
        nextTarget,
        duration: Duration(milliseconds: durationMs),
        curve: Curves.easeOutCubic,
      ).whenComplete(() {
        if (_targetPixels == nextTarget) {
          _isAnimatingWheel = false;
        }
      }),
    );
  }

  @override
  void jumpTo(double value) {
    _cancelSmoothWheel();
    super.jumpTo(value);
  }

  @override
  ScrollHoldController hold(VoidCallback holdCancelCallback) {
    _cancelSmoothWheel();
    return super.hold(holdCancelCallback);
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _cancelSmoothWheel();
    return super.drag(details, dragCancelCallback);
  }
}

/// Reusable wrapper providing a lifecycle-managed [SmoothDesktopScrollController]
/// to any scrollable view without boilerplate.
class DeadwaxScrollArea extends StatefulWidget {
  const DeadwaxScrollArea({
    required this.builder,
    this.enableSmoothWheel = true,
    super.key,
  });

  final Widget Function(BuildContext context, ScrollController controller)
  builder;
  final bool enableSmoothWheel;

  @override
  State<DeadwaxScrollArea> createState() => _DeadwaxScrollAreaState();
}

class _DeadwaxScrollAreaState extends State<DeadwaxScrollArea> {
  late final SmoothDesktopScrollController _controller =
      SmoothDesktopScrollController(
        enableSmoothWheel: widget.enableSmoothWheel,
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
