import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Single-line text widget that stays completely static when the text fits,
/// and smoothly scrolls horizontally (marquee) with a soft trailing fade when
/// the text overflows its container (Apple Music / Spotify *Now Playing* feel).
///
/// Honors `MediaQuery.disableAnimationsOf(context)` by falling back to a clean
/// static single line with ellipsis.
class MarqueeText extends StatefulWidget {
  const MarqueeText({
    required this.text,
    required this.style,
    this.velocityPxPerSecond = 34.0,
    this.initialPause = const Duration(milliseconds: 1800),
    this.endPause = const Duration(milliseconds: 1400),
    this.fadeWidth = 18.0,
    super.key,
  });

  final String text;
  final TextStyle style;
  final double velocityPxPerSecond;
  final Duration initialPause;
  final Duration endPause;
  final double fadeWidth;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  final ScrollController _scrollController = ScrollController();
  Timer? _pauseTimer;
  bool _isOverflowing = false;
  double _lastMaxWidth = 0;
  int _cycleGeneration = 0;

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _resetScroll();
    }
  }

  @override
  void dispose() {
    _cancelCycle();
    _scrollController.dispose();
    super.dispose();
  }

  void _cancelCycle() {
    _cycleGeneration++;
    _pauseTimer?.cancel();
    _pauseTimer = null;
  }

  void _resetScroll() {
    _cancelCycle();
    _isOverflowing = false;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _scheduleMarqueeIfNeeded({
    required bool overflows,
    required double maxWidth,
    required bool reduceMotion,
  }) {
    final bool shouldAnimate = overflows && !reduceMotion;
    if (!shouldAnimate) {
      if (_isOverflowing) {
        _isOverflowing = false;
        _resetScroll();
      }
      return;
    }

    if (!_isOverflowing || (maxWidth - _lastMaxWidth).abs() > 2.0) {
      _isOverflowing = true;
      _lastMaxWidth = maxWidth;
      _startMarqueeCycle();
    }
  }

  void _startMarqueeCycle() {
    _cancelCycle();
    final int gen = _cycleGeneration;
    _pauseTimer = Timer(widget.initialPause, () {
      unawaited(_runForwardScroll(gen));
    });
  }

  Future<void> _runForwardScroll(int gen) async {
    if (!mounted || gen != _cycleGeneration || !_scrollController.hasClients) {
      return;
    }
    final double maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 1.0) {
      return;
    }

    final int scrollMs = ((maxExtent / widget.velocityPxPerSecond) * 1000)
        .round()
        .clamp(1200, 20000);

    try {
      await _scrollController.animateTo(
        maxExtent,
        duration: Duration(milliseconds: scrollMs),
        curve: Curves.linear,
      );
    } catch (_) {
      return;
    }

    if (!mounted || gen != _cycleGeneration) {
      return;
    }

    _pauseTimer = Timer(widget.endPause, () {
      if (!mounted || gen != _cycleGeneration || !_scrollController.hasClients) {
        return;
      }
      _scrollController.jumpTo(0);
      _pauseTimer = Timer(widget.initialPause, () {
        unawaited(_runForwardScroll(gen));
      });
    });
  }

  double _measureTextWidth(BuildContext context) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 300.0;
        final double textWidth = _measureTextWidth(context);
        final bool overflows = textWidth > (maxWidth + 2.0);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _scheduleMarqueeIfNeeded(
              overflows: overflows,
              maxWidth: maxWidth,
              reduceMotion: reduceMotion,
            );
          }
        });

        if (!overflows || reduceMotion) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }

        final double fadeStop = (1.0 - (widget.fadeWidth / maxWidth)).clamp(
          0.72,
          0.96,
        );

        return ShaderMask(
          shaderCallback: (Rect bounds) {
            return LinearGradient(
              colors: const <Color>[
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: <double>[0.0, fadeStop, 1.0],
            ).createShader(bounds);
          },
          blendMode: BlendMode.dstIn,
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Padding(
              padding: EdgeInsets.only(right: widget.fadeWidth),
              child: Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                style: widget.style,
              ),
            ),
          ),
        );
      },
    );
  }
}
