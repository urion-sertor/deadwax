import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';

/// Sober hairlined track row enforcing tabular figures, missing-file inline
/// warnings, clean long-title truncation, right-click context menu, and
/// platform-appropriate activation (double-click on Windows Desktop, single
/// tap on Android Mobile).
class TrackRowTile extends StatefulWidget {
  const TrackRowTile({
    required this.track,
    required this.displayNumber,
    required this.isActive,
    required this.isPlaying,
    required this.tokens,
    required this.strings,
    required this.onPlay,
    required this.onAddToQueue,
    this.isDesktopPlatform = false,
    this.isSelected = false,
    this.onSelect,
    this.albumArtistContext,
    this.showAlbumSubtitle = false,
    this.onOpenAlbum,
    super.key,
  });

  final AudioTrack track;
  final int displayNumber;
  final bool isActive;
  final bool isPlaying;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onPlay;
  final VoidCallback onAddToQueue;
  final bool isDesktopPlatform;
  final bool isSelected;
  final VoidCallback? onSelect;
  final String? albumArtistContext;
  final bool showAlbumSubtitle;
  final VoidCallback? onOpenAlbum;

  @override
  State<TrackRowTile> createState() => _TrackRowTileState();
}

class _TrackRowTileState extends State<TrackRowTile> {
  DateTime? _lastPrimaryTapAt;
  final GlobalKey _moreButtonKey = GlobalKey();

  void _handlePrimaryTap() {
    if (!widget.isDesktopPlatform) {
      widget.onPlay();
      return;
    }

    final DateTime now = DateTime.now();
    final DateTime? previous = _lastPrimaryTapAt;
    _lastPrimaryTapAt = now;
    widget.onSelect?.call();

    if (previous != null &&
        now.difference(previous) <= const Duration(milliseconds: 360)) {
      _lastPrimaryTapAt = null;
      widget.onPlay();
    }
  }

  Future<void> _openContextMenuAt(Offset globalPosition) async {
    widget.onSelect?.call();
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final RenderObject? overlayObj = Overlay.of(
      context,
    ).context.findRenderObject();
    if (overlayObj is! RenderBox) {
      return;
    }

    final RelativeRect position = RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
      Offset.zero & overlayObj.size,
    );

    final _TrackMenuAction? chosen = await showMenu<_TrackMenuAction>(
      context: context,
      position: position,
      color: tokens.bgSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        side: BorderSide(color: tokens.borderHairline),
      ),
      items: <PopupMenuEntry<_TrackMenuAction>>[
        PopupMenuItem<_TrackMenuAction>(
          value: _TrackMenuAction.playNow,
          mouseCursor: SystemMouseCursors.click,
          child: Text(strings.playTooltip, style: tokens.ui(size: 13)),
        ),
        PopupMenuItem<_TrackMenuAction>(
          value: _TrackMenuAction.addToQueue,
          mouseCursor: SystemMouseCursors.click,
          child: Text(strings.addToQueueAction, style: tokens.ui(size: 13)),
        ),
        if (widget.onOpenAlbum != null)
          PopupMenuItem<_TrackMenuAction>(
            value: _TrackMenuAction.openAlbum,
            mouseCursor: SystemMouseCursors.click,
            child: Text(strings.openAlbumAction, style: tokens.ui(size: 13)),
          ),
      ],
    );

    if (!mounted || chosen == null) {
      return;
    }
    switch (chosen) {
      case _TrackMenuAction.playNow:
        widget.onPlay();
      case _TrackMenuAction.addToQueue:
        widget.onAddToQueue();
      case _TrackMenuAction.openAlbum:
        widget.onOpenAlbum?.call();
    }
  }

  void _openContextMenuFromButton() {
    final RenderObject? boxObj = _moreButtonKey.currentContext
        ?.findRenderObject();
    if (boxObj is RenderBox) {
      final Offset global = boxObj.localToGlobal(
        Offset(boxObj.size.width, boxObj.size.height),
      );
      _openContextMenuAt(global);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AudioTrack track = widget.track;
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final bool unavailable = !track.isAvailable;
    final String numberLabel = widget.displayNumber.toString().padLeft(2, '0');
    final ParsedTrackTitle parsedTitle = TitleFeaturingParser.parse(
      track.title,
    );
    final String? subtitle = _buildSubtitle(parsedTitle);
    final bool hasLrc =
        track.lyricsPath != null && track.lyricsPath!.trim().isNotEmpty;

    final Color rowBg = widget.isActive
        ? tokens.bgElevated
        : (widget.isSelected
              ? tokens.bgElevated.withValues(alpha: 0.55)
              : Colors.transparent);

    final Widget rowContent = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapUp: (TapUpDetails details) =>
          _openContextMenuAt(details.globalPosition),
      child: Material(
        color: rowBg,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: _handlePrimaryTap,
          hoverColor: tokens.bgElevated.withValues(alpha: 0.65),
          splashColor: tokens.bgElevated,
          highlightColor: tokens.bgElevated,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: widget.isSelected && !widget.isActive
                      ? tokens.inkSecondary
                      : Colors.transparent,
                  width: 2,
                ),
                bottom: BorderSide(color: tokens.borderHairline),
              ),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 30,
                  child: widget.isActive
                      ? Icon(
                          widget.isPlaying ? Icons.graphic_eq : Icons.pause,
                          size: 15,
                          color: tokens.accentPrimary,
                        )
                      : Text(
                          numberLabel,
                          style: tokens.mono(
                            size: 11,
                            color: unavailable
                                ? tokens.stateWarn
                                : tokens.inkMuted,
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        parsedTitle.cleanTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.ui(
                          size: 14,
                          weight: widget.isActive
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: unavailable
                              ? tokens.stateWarn
                              : tokens.inkPrimary,
                        ),
                      ),
                      if (subtitle != null || unavailable) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          unavailable
                              ? '${strings.trackUnavailableBadge}${subtitle != null ? ' · $subtitle' : ''}'
                              : subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.ui(
                            size: 12,
                            color: unavailable
                                ? tokens.stateWarn
                                : tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasLrc) ...<Widget>[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: tokens.borderHairline),
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                    ),
                    child: Text(
                      'LRC',
                      style: tokens.mono(
                        size: 9,
                        color: tokens.inkSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                Text(
                  track.durationMs != null && track.durationMs! > 0
                      ? formatDurationMs(track.durationMs!)
                      : '--:--',
                  style: tokens.mono(
                    size: 11,
                    color: widget.isActive
                        ? tokens.inkPrimary
                        : tokens.inkSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  key: _moreButtonKey,
                  mouseCursor: SystemMouseCursors.click,
                  onTap: _openContextMenuFromButton,
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.more_horiz,
                      size: 18,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.isDesktopPlatform) {
      return rowContent;
    }

    // Mobile touch ergonomics: swipe Left -> Right to add track to Queue
    // cleanly without dismissing the row from the album/catalog.
    return Dismissible(
      key: ValueKey<String>(
        'swipe-add-queue-${track.id}-${widget.displayNumber}',
      ),
      direction: DismissDirection.startToEnd,
      dismissThresholds: const <DismissDirection, double>{
        DismissDirection.startToEnd: 0.22,
      },
      movementDuration: const Duration(milliseconds: 180),
      confirmDismiss: (DismissDirection _) async {
        unawaited(HapticFeedback.lightImpact());
        widget.onAddToQueue();
        return false;
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: tokens.bgElevated,
          border: Border(
            left: BorderSide(color: tokens.accentPrimary, width: 2),
            bottom: BorderSide(color: tokens.borderHairline),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.playlist_add,
              size: 20,
              color: tokens.accentPrimary,
            ),
            const SizedBox(width: 8),
            Text(
              strings.isEs ? 'A LA COLA' : 'ADD QUEUE',
              style: tokens.mono(
                size: 10.5,
                weight: FontWeight.w600,
                color: tokens.inkPrimary,
                letterSpacing: 0.9,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: const SizedBox.shrink(),
      child: rowContent,
    );
  }

  String? _buildSubtitle(ParsedTrackTitle parsedTitle) {
    final AudioTrack track = widget.track;
    final String cleanArtist = track.artist.trim();
    final String cleanAlbum = track.album.trim();
    if (widget.showAlbumSubtitle) {
      final String artistWithFeat = TitleFeaturingParser.formatArtistLine(
        artist: cleanArtist,
        featuredArtists: parsedTitle.featuredArtists,
      );
      final List<String> parts = <String>[
        if (artistWithFeat.isNotEmpty) artistWithFeat,
        if (cleanAlbum.isNotEmpty) cleanAlbum,
      ];
      return parts.isEmpty ? null : parts.join(' — ');
    }
    final bool matchesAlbumArtist =
        widget.albumArtistContext != null &&
        cleanArtist.isNotEmpty &&
        cleanArtist.toLowerCase() ==
            widget.albumArtistContext!.trim().toLowerCase();
    if (matchesAlbumArtist || cleanArtist.isEmpty) {
      return parsedTitle.hasFeaturing
          ? 'feat. ${parsedTitle.featuredArtists!}'
          : null;
    }
    return TitleFeaturingParser.formatArtistLine(
      artist: cleanArtist,
      featuredArtists: parsedTitle.featuredArtists,
    );
  }
}

enum _TrackMenuAction {
  playNow,
  addToQueue,
  openAlbum,
}
