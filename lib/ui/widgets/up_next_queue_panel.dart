import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'album_artwork_view.dart';
import 'smooth_scroll_area.dart';

/// Spotify-style 3-section editable Queue panel:
/// 1. `NOW PLAYING` / `SONANDO AHORA` (active track)
/// 2. `NEXT IN QUEUE` / `SIGUIENTE EN LA COLA` (explicit user-added tracks
///    ahead of the album, with a `CLEAR` / `VACIAR` button that clears ONLY this
///    section, plus drag-to-reorder and per-item remove)
/// 3. `NEXT FROM: <Album>` / `SIGUIENTE DESDE: <Álbum>` (remaining upcoming
///    tracks of the active album/context, also reorderable and removable).
class UpNextQueuePanel extends StatefulWidget {
  const UpNextQueuePanel({
    required this.queue,
    required this.isPlaying,
    required this.tokens,
    required this.strings,
    required this.onJumpToIndex,
    required this.onReorder,
    required this.onRemoveAt,
    required this.onClearUserQueue,
    this.onAddToQueue,
    this.isDesktopPlatform = false,
    super.key,
  });

  final PlaybackQueueState queue;
  final bool isPlaying;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<int> onJumpToIndex;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<int> onRemoveAt;
  final VoidCallback onClearUserQueue;
  final ValueChanged<AudioTrack>? onAddToQueue;
  final bool isDesktopPlatform;

  @override
  State<UpNextQueuePanel> createState() => _UpNextQueuePanelState();
}

class _UpNextQueuePanelState extends State<UpNextQueuePanel> {
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  String? _selectedQueueId;
  String? _lastTappedQueueId;
  DateTime? _lastTapAt;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleRowTap(QueueEntry entry, int globalIndex) {
    if (!widget.isDesktopPlatform) {
      widget.onJumpToIndex(globalIndex);
      return;
    }

    final DateTime now = DateTime.now();
    final bool sameEntry = _lastTappedQueueId == entry.queueId;
    final DateTime? prevAt = _lastTapAt;

    setState(() {
      _selectedQueueId = entry.queueId;
    });
    _lastTappedQueueId = entry.queueId;
    _lastTapAt = now;

    if (sameEntry &&
        prevAt != null &&
        now.difference(prevAt) <= const Duration(milliseconds: 360)) {
      _lastTapAt = null;
      widget.onJumpToIndex(globalIndex);
    }
  }

  Future<void> _openQueueContextMenu(
    Offset globalPosition,
    QueueEntry entry,
    int globalIndex, {
    required bool allowAddToUserQueue,
  }) async {
    setState(() {
      _selectedQueueId = entry.queueId;
    });
    final RenderObject? overlayObj = Overlay.of(
      context,
    ).context.findRenderObject();
    if (overlayObj is! RenderBox) {
      return;
    }
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;

    final int? action = await showMenu<int>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
        Offset.zero & overlayObj.size,
      ),
      color: tokens.bgSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        side: BorderSide(color: tokens.borderHairline),
      ),
      items: <PopupMenuEntry<int>>[
        PopupMenuItem<int>(
          value: 1,
          mouseCursor: SystemMouseCursors.click,
          child: Text(strings.playTooltip, style: tokens.ui(size: 13)),
        ),
        if (allowAddToUserQueue && widget.onAddToQueue != null)
          PopupMenuItem<int>(
            value: 3,
            mouseCursor: SystemMouseCursors.click,
            child: Text(strings.addToQueueAction, style: tokens.ui(size: 13)),
          ),
        PopupMenuItem<int>(
          value: 2,
          mouseCursor: SystemMouseCursors.click,
          child: Text(
            strings.removeFromQueueTooltip,
            style: tokens.ui(size: 13),
          ),
        ),
      ],
    );

    if (!mounted || action == null) {
      return;
    }
    if (action == 1) {
      widget.onJumpToIndex(globalIndex);
    } else if (action == 2) {
      widget.onRemoveAt(globalIndex);
    } else if (action == 3) {
      widget.onAddToQueue?.call(entry.track);
    }
  }

  Widget _proxyDecorator(
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    final DeadwaxTokens tokens = widget.tokens;
    return Material(
      color: tokens.bgElevated,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: tokens.inkSecondary),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PlaybackQueueState queue = widget.queue;
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;

    if (queue.isEmpty || queue.currentEntry == null) {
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
                  strings.emptyQueueTitle,
                  style: tokens.display(size: 20, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.emptyQueueBody,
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

    final QueueEntry currentEntry = queue.currentEntry!;
    final List<QueueEntry> userQueue = queue.userQueueEntries;
    final int userStart = queue.userQueueStartIndex;
    final List<QueueEntry> nextFrom = queue.nextFromContextEntries;
    final int contextStart = queue.contextUpcomingStartIndex;

    return CustomScrollView(
      controller: _scrollController,
      slivers: <Widget>[
        // Section 1: NOW PLAYING / SONANDO AHORA
        SliverToBoxAdapter(
          child: _SectionBar(
            title: strings.nowPlayingHeader,
            tokens: tokens,
          ),
        ),
        SliverToBoxAdapter(
          child: _buildNowPlayingRow(currentEntry, tokens, strings),
        ),

        // Section 2: NEXT IN QUEUE / SIGUIENTE EN LA COLA (explicit user queue)
        if (userQueue.isNotEmpty) ...<Widget>[
          SliverToBoxAdapter(
            child: _SectionBar(
              title: '${strings.nextInQueueHeader} · ${userQueue.length}',
              tokens: tokens,
              trailing: TextButton(
                key: const Key('clear-user-queue-button'),
                onPressed: widget.onClearUserQueue,
                style: TextButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  foregroundColor: tokens.inkSecondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                child: Text(
                  strings.clearUpNext,
                  style: tokens.mono(
                    size: 10,
                    weight: FontWeight.w600,
                    color: tokens.inkPrimary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ),
          ),
          SliverReorderableList(
            itemCount: userQueue.length,
            proxyDecorator: _proxyDecorator,
            onReorderItem: (int oldLocal, int newLocal) {
              if (oldLocal != newLocal) {
                widget.onReorder(userStart + oldLocal, userStart + newLocal);
              }
            },
            itemBuilder: (BuildContext context, int localIdx) {
              final QueueEntry entry = userQueue[localIdx];
              final int globalIdx = userStart + localIdx;
              return _buildUpcomingRow(
                entry: entry,
                localIndex: localIdx,
                globalIndex: globalIdx,
                allowAddToUserQueue: false,
                tokens: tokens,
              );
            },
          ),
        ],

        // Section 3: NEXT FROM: <Album> / SIGUIENTE DESDE: <Álbum>
        if (nextFrom.isNotEmpty) ...<Widget>[
          SliverToBoxAdapter(
            child: _SectionBar(
              title: strings.formatNextFrom(queue.contextTitle).toUpperCase(),
              tokens: tokens,
              trailing: Text(
                '${nextFrom.length}',
                style: tokens.mono(size: 10.5, color: tokens.inkMuted),
              ),
            ),
          ),
          SliverReorderableList(
            itemCount: nextFrom.length,
            proxyDecorator: _proxyDecorator,
            onReorderItem: (int oldLocal, int newLocal) {
              if (oldLocal != newLocal) {
                widget.onReorder(
                  contextStart + oldLocal,
                  contextStart + newLocal,
                );
              }
            },
            itemBuilder: (BuildContext context, int localIdx) {
              final QueueEntry entry = nextFrom[localIdx];
              final int globalIdx = contextStart + localIdx;
              return _buildUpcomingRow(
                entry: entry,
                localIndex: localIdx,
                globalIndex: globalIdx,
                allowAddToUserQueue: true,
                tokens: tokens,
              );
            },
          ),
        ],

        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  Widget _buildNowPlayingRow(
    QueueEntry entry,
    DeadwaxTokens tokens,
    AppStrings strings,
  ) {
    final AudioTrack track = entry.track;
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        border: Border(
          left: BorderSide(color: tokens.accentPrimary, width: 2),
          bottom: BorderSide(color: tokens.borderHairline),
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Icon(
              widget.isPlaying ? Icons.graphic_eq : Icons.pause,
              size: 16,
              color: tokens.accentPrimary,
            ),
          ),
          const SizedBox(width: 6),
          AlbumArtworkView(
            tokens: tokens,
            artworkPath: track.artworkPath,
            title: track.album,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Builder(
              builder: (BuildContext _) {
                final ParsedTrackTitle parsed = TitleFeaturingParser.parse(
                  track.title,
                );
                final String artistLine = TitleFeaturingParser.formatArtistLine(
                  artist: track.artist,
                  featuredArtists: parsed.featuredArtists,
                  fallbackArtist: strings.unknownArtist,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      parsed.cleanTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.ui(
                        size: 13.5,
                        weight: FontWeight.w600,
                        color: tokens.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      <String>[
                        if (artistLine.isNotEmpty) artistLine,
                        if (track.album.trim().isNotEmpty) track.album.trim(),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.ui(
                        size: 11.5,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (track.durationMs != null && track.durationMs! > 0) ...<Widget>[
            const SizedBox(width: 8),
            Text(
              formatDurationMs(track.durationMs!),
              style: tokens.mono(size: 10.5, color: tokens.inkSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUpcomingRow({
    required QueueEntry entry,
    required int localIndex,
    required int globalIndex,
    required bool allowAddToUserQueue,
    required DeadwaxTokens tokens,
  }) {
    final AudioTrack track = entry.track;
    final bool isSelected = entry.queueId == _selectedQueueId;

    final AppStrings strings = widget.strings;
    final Widget rowCore = GestureDetector(
      key: widget.isDesktopPlatform
          ? ValueKey<String>('queue-entry-${entry.queueId}')
          : null,
      behavior: HitTestBehavior.opaque,
      onSecondaryTapUp: (TapUpDetails details) => _openQueueContextMenu(
        details.globalPosition,
        entry,
        globalIndex,
        allowAddToUserQueue: allowAddToUserQueue,
      ),
      child: Material(
        color: isSelected
            ? tokens.bgElevated.withValues(alpha: 0.55)
            : Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: () => _handleRowTap(entry, globalIndex),
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isSelected ? tokens.inkSecondary : Colors.transparent,
                  width: 2,
                ),
                bottom: BorderSide(color: tokens.borderHairline),
              ),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 24,
                  child: Text(
                    (localIndex + 1).toString().padLeft(2, '0'),
                    style: tokens.mono(size: 10, color: tokens.inkMuted),
                  ),
                ),
                const SizedBox(width: 6),
                AlbumArtworkView(
                  tokens: tokens,
                  artworkPath: track.artworkPath,
                  title: track.album,
                  size: 36,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Builder(
                    builder: (BuildContext _) {
                      final ParsedTrackTitle parsed = TitleFeaturingParser.parse(
                        track.title,
                      );
                      final String artistLine =
                          TitleFeaturingParser.formatArtistLine(
                            artist: track.artist,
                            featuredArtists: parsed.featuredArtists,
                          );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            parsed.cleanTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.ui(
                              size: 13.5,
                              color: !track.isAvailable
                                  ? tokens.stateWarn
                                  : tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            <String>[
                              if (artistLine.isNotEmpty) artistLine,
                              if (track.album.trim().isNotEmpty)
                                track.album.trim(),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.ui(
                              size: 11.5,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                if (track.durationMs != null &&
                    track.durationMs! > 0) ...<Widget>[
                  const SizedBox(width: 8),
                  Text(
                    formatDurationMs(track.durationMs!),
                    style: tokens.mono(size: 10.5, color: tokens.inkMuted),
                  ),
                ],
                const SizedBox(width: 2),
                IconButton(
                  mouseCursor: SystemMouseCursors.click,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onRemoveAt(globalIndex),
                  icon: Icon(
                    Icons.close,
                    size: 16,
                    color: tokens.inkSecondary,
                  ),
                ),
                MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: ReorderableDragStartListener(
                    index: localIndex,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.drag_handle,
                        size: 18,
                        color: tokens.inkMuted,
                      ),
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
      return rowCore;
    }

    // Mobile touch ergonomics: swipe Right -> Left removes entry from Queue.
    return Dismissible(
      key: ValueKey<String>('queue-entry-${entry.queueId}'),
      direction: DismissDirection.endToStart,
      dismissThresholds: const <DismissDirection, double>{
        DismissDirection.endToStart: 0.26,
      },
      movementDuration: const Duration(milliseconds: 180),
      onDismissed: (DismissDirection _) {
        unawaited(HapticFeedback.lightImpact());
        widget.onRemoveAt(globalIndex);
      },
      background: const SizedBox.shrink(),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: tokens.stateError.withValues(alpha: 0.16),
          border: Border(
            right: BorderSide(color: tokens.stateError, width: 2),
            bottom: BorderSide(color: tokens.borderHairline),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              strings.isEs ? 'QUITAR' : 'REMOVE',
              style: tokens.mono(
                size: 10.5,
                weight: FontWeight.w600,
                color: tokens.stateError,
                letterSpacing: 0.9,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.delete_outline,
              size: 19,
              color: tokens.stateError,
            ),
          ],
        ),
      ),
      child: rowCore,
    );
  }
}

class _SectionBar extends StatelessWidget {
  const _SectionBar({
    required this.title,
    required this.tokens,
    this.trailing,
  });

  final String title;
  final DeadwaxTokens tokens;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(
          bottom: BorderSide(color: tokens.borderHairline),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.mono(
                size: 10.5,
                weight: FontWeight.w600,
                color: tokens.inkSecondary,
                letterSpacing: 1.0,
              ),
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
