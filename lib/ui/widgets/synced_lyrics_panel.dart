import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'smooth_scroll_area.dart';

/// Synchronized `.lrc` and static `.txt` lyrics panel (`SPEC.md` Rule 5).
///
/// Highlights the active timestamped line, smoothly auto-scrolls unless the
/// listener recently scrolled manually, and jumps playback on line tap.
class SyncedLyricsPanel extends StatefulWidget {
  const SyncedLyricsPanel({
    required this.lyrics,
    required this.isLoading,
    required this.positionMs,
    required this.tokens,
    required this.strings,
    required this.onSeekToMs,
    super.key,
  });

  final LrcDocument? lyrics;
  final bool isLoading;
  final int positionMs;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<int> onSeekToMs;

  @override
  State<SyncedLyricsPanel> createState() => _SyncedLyricsPanelState();
}

class _SyncedLyricsPanelState extends State<SyncedLyricsPanel> {
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  List<GlobalKey> _lineKeys = <GlobalKey>[];
  int _lastScrolledLine = -1;
  DateTime? _manualScrollUntil;

  @override
  void initState() {
    super.initState();
    _rebuildLineKeys();
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.lyrics, widget.lyrics)) {
      _lastScrolledLine = -1;
      _rebuildLineKeys();
      return;
    }

    final LrcDocument? doc = widget.lyrics;
    if (doc != null && doc.isSynced && doc.isNotEmpty) {
      final int activeIdx = doc.activeLineIndexAt(widget.positionMs);
      if (activeIdx != _lastScrolledLine && activeIdx >= 0) {
        _lastScrolledLine = activeIdx;
        _autoScrollToLine(activeIdx);
      }
    }
  }

  void _rebuildLineKeys() {
    final int count = widget.lyrics?.lines.length ?? 0;
    _lineKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
  }

  void _autoScrollToLine(int index) {
    final DateTime? pauseAutoUntil = _manualScrollUntil;
    if (pauseAutoUntil != null && DateTime.now().isBefore(pauseAutoUntil)) {
      return;
    }
    if (index < 0 || index >= _lineKeys.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index >= _lineKeys.length) {
        return;
      }
      final BuildContext? lineCtx = _lineKeys[index].currentContext;
      if (lineCtx != null) {
        unawaited(
          Scrollable.ensureVisible(
            lineCtx,
            alignment: 0.34,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;

    if (widget.isLoading) {
      return Center(
        child: Text(
          strings.statusLoading,
          style: tokens.mono(size: 11, color: tokens.inkMuted),
        ),
      );
    }

    final LrcDocument? doc = widget.lyrics;
    if (doc == null || doc.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.noLyricsTitle,
                  style: tokens.display(size: 20, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.noLyricsBody,
                  style: tokens.ui(
                    size: 13,
                    color: tokens.inkSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final int activeIndex = doc.isSynced
        ? doc.activeLineIndexAt(widget.positionMs)
        : -1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: tokens.borderHairline),
            ),
          ),
          child: Row(
            children: <Widget>[
              Text(
                doc.isSynced
                    ? strings.syncedLyricsBadge
                    : strings.staticLyricsBadge,
                style: tokens.mono(
                  size: 10,
                  weight: FontWeight.w600,
                  color: doc.isSynced ? tokens.inkPrimary : tokens.inkMuted,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              if (doc.isSynced)
                Text(
                  strings.tapLineToSeekHint,
                  style: tokens.mono(
                    size: 10,
                    color: tokens.inkMuted,
                    letterSpacing: 0.4,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: NotificationListener<UserScrollNotification>(
            onNotification: (UserScrollNotification notification) {
              _manualScrollUntil = DateTime.now().add(
                const Duration(seconds: 4),
              );
              return false;
            },
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < doc.lines.length; i++)
                    _LyricLineRow(
                      key: i < _lineKeys.length ? _lineKeys[i] : null,
                      line: doc.lines[i],
                      isSynced: doc.isSynced,
                      isActive: i == activeIndex,
                      isPast: doc.isSynced && activeIndex >= 0 && i < activeIndex,
                      tokens: tokens,
                      onTap: doc.isSynced
                          ? () {
                              _manualScrollUntil = null;
                              widget.onSeekToMs(doc.lines[i].timestampMs);
                            }
                          : null,
                    ),
                  const SizedBox(height: 64),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LyricLineRow extends StatelessWidget {
  const _LyricLineRow({
    required this.line,
    required this.isSynced,
    required this.isActive,
    required this.isPast,
    required this.tokens,
    this.onTap,
    super.key,
  });

  final LrcLine line;
  final bool isSynced;
  final bool isActive;
  final bool isPast;
  final DeadwaxTokens tokens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (!isSynced && line.text.trim().isEmpty) {
      return const SizedBox(height: 16);
    }

    final Color textColor = !isSynced
        ? tokens.inkPrimary
        : (isActive
              ? tokens.inkPrimary
              : (isPast
                    ? tokens.inkSecondary.withValues(alpha: 0.72)
                    : tokens.inkSecondary));

    return InkWell(
      mouseCursor: onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: isActive
            ? BoxDecoration(
                color: tokens.bgElevated,
                border: Border(
                  left: BorderSide(color: tokens.accentPrimary, width: 2),
                ),
              )
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            if (isSynced) ...<Widget>[
              SizedBox(
                width: 46,
                child: Text(
                  formatDurationMs(line.timestampMs),
                  style: tokens.mono(
                    size: 10,
                    color: isActive ? tokens.inkPrimary : tokens.inkMuted,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                line.text,
                style: tokens.ui(
                  size: isActive ? 18 : 15,
                  weight: isActive ? FontWeight.w600 : FontWeight.w400,
                  color: textColor,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
