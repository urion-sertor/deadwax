import 'dart:math';

import '../models/audio_track.dart';

/// Supported playback repeat modes for Deadwax V1.
enum RepeatMode {
  off('off'),
  all('all'),
  one('one');

  const RepeatMode(this.id);

  final String id;

  static RepeatMode fromId(String? raw) {
    if (raw == null) {
      return RepeatMode.off;
    }
    final String lower = raw.trim().toLowerCase();
    for (final RepeatMode mode in RepeatMode.values) {
      if (mode.id == lower) {
        return mode;
      }
    }
    return RepeatMode.off;
  }
}

/// Action instructing the audio engine how to respond to a queue transition.
enum QueueAction {
  playTrack,
  restartCurrent,
  stop,
  noop,
}

/// Single uniquely identified slot in the playback queue, allowing duplicate
/// tracks to be reordered or removed unambiguously.
final class QueueEntry {
  const QueueEntry({
    required this.queueId,
    required this.track,
  });

  factory QueueEntry.fromJson(Map<String, Object?> json) {
    final Object? rawTrack = json['track'];
    final AudioTrack track = rawTrack is Map<Object?, Object?>
        ? AudioTrack.fromJson(
            rawTrack.map(
              (Object? k, Object? v) => MapEntry<String, Object?>(
                k.toString(),
                v,
              ),
            ),
          )
        : AudioTrack.fromFilePath('');
    return QueueEntry(
      queueId: (json['queueId'] as String?) ?? track.id,
      track: track,
    );
  }

  final String queueId;
  final AudioTrack track;

  QueueEntry copyWith({
    String? queueId,
    AudioTrack? track,
  }) {
    return QueueEntry(
      queueId: queueId ?? this.queueId,
      track: track ?? this.track,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'queueId': queueId,
      'track': track.toJson(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is QueueEntry &&
        other.queueId == queueId &&
        other.track == track;
  }

  @override
  int get hashCode => Object.hash(queueId, track);
}

/// Immutable snapshot of the active Deadwax playback queue.
final class PlaybackQueueState {
  PlaybackQueueState({
    required List<QueueEntry> entries,
    required List<QueueEntry> originalEntries,
    required this.currentIndex,
    this.repeatMode = RepeatMode.off,
    this.isShuffleEnabled = false,
  }) : entries = List<QueueEntry>.unmodifiable(entries),
       originalEntries = List<QueueEntry>.unmodifiable(originalEntries);

  factory PlaybackQueueState.empty() => PlaybackQueueState(
    entries: const <QueueEntry>[],
    originalEntries: const <QueueEntry>[],
    currentIndex: null,
  );

  factory PlaybackQueueState.fromJson(Map<String, Object?> json) {
    List<QueueEntry> decodeList(Object? raw) {
      if (raw is! List<Object?>) {
        return const <QueueEntry>[];
      }
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(
            (Map<Object?, Object?> item) => QueueEntry.fromJson(
              item.map(
                (Object? k, Object? v) => MapEntry<String, Object?>(
                  k.toString(),
                  v,
                ),
              ),
            ),
          )
          .toList();
    }

    final List<QueueEntry> entries = decodeList(json['entries']);
    final List<QueueEntry> original = decodeList(json['originalEntries']);
    final int? rawIndex = (json['currentIndex'] as num?)?.toInt();
    final int? safeIndex =
        (rawIndex != null && rawIndex >= 0 && rawIndex < entries.length)
        ? rawIndex
        : (entries.isEmpty ? null : 0);

    return PlaybackQueueState(
      entries: entries,
      originalEntries: original.isEmpty ? entries : original,
      currentIndex: safeIndex,
      repeatMode: RepeatMode.fromId(json['repeatMode'] as String?),
      isShuffleEnabled: (json['isShuffleEnabled'] as bool?) ?? false,
    );
  }

  final List<QueueEntry> entries;
  final List<QueueEntry> originalEntries;
  final int? currentIndex;
  final RepeatMode repeatMode;
  final bool isShuffleEnabled;

  bool get isEmpty => entries.isEmpty;
  bool get isNotEmpty => entries.isNotEmpty;
  int get length => entries.length;

  QueueEntry? get currentEntry {
    final int? idx = currentIndex;
    if (idx == null || idx < 0 || idx >= entries.length) {
      return null;
    }
    return entries[idx];
  }

  AudioTrack? get currentTrack => currentEntry?.track;

  List<AudioTrack> get tracks => List<AudioTrack>.unmodifiable(
    entries.map((QueueEntry e) => e.track),
  );

  /// Upcoming queue entries strictly after [currentIndex] (*Up Next*).
  List<QueueEntry> get upNextEntries {
    final int? idx = currentIndex;
    if (idx == null || idx + 1 >= entries.length) {
      return const <QueueEntry>[];
    }
    return List<QueueEntry>.unmodifiable(entries.sublist(idx + 1));
  }

  bool get hasNext {
    if (entries.isEmpty || currentIndex == null) {
      return false;
    }
    if (repeatMode == RepeatMode.all || repeatMode == RepeatMode.one) {
      return entries.any((QueueEntry e) => e.track.isAvailable);
    }
    for (int i = currentIndex! + 1; i < entries.length; i++) {
      if (entries[i].track.isAvailable) {
        return true;
      }
    }
    return false;
  }

  bool get hasPrevious {
    if (entries.isEmpty || currentIndex == null) {
      return false;
    }
    if (repeatMode == RepeatMode.all) {
      return entries.any((QueueEntry e) => e.track.isAvailable);
    }
    for (int i = currentIndex! - 1; i >= 0; i--) {
      if (entries[i].track.isAvailable) {
        return true;
      }
    }
    return false;
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'entries': entries.map((QueueEntry e) => e.toJson()).toList(),
      'originalEntries': originalEntries
          .map((QueueEntry e) => e.toJson())
          .toList(),
      'currentIndex': currentIndex,
      'repeatMode': repeatMode.id,
      'isShuffleEnabled': isShuffleEnabled,
    };
  }
}

/// Outcome of a navigation or mutation operation on [PlaybackQueueController].
final class QueueNavigationResult {
  const QueueNavigationResult({
    required this.state,
    required this.action,
    this.track,
  });

  final PlaybackQueueState state;
  final QueueAction action;
  final AudioTrack? track;
}

/// Pure Dart playback queue state machine handling Up Next editing, shuffle,
/// repeat (`off` / `all` / `one`), `< 3s` vs `>= 3s` previous-track semantics
/// (SPEC.md Rule 9), and unavailable/deleted file skipping (SPEC.md Rule 10).
final class PlaybackQueueController {
  PlaybackQueueController({
    PlaybackQueueState? initialState,
    Random? random,
  }) : _state = initialState ?? PlaybackQueueState.empty(),
       _random = random ?? Random();

  static const int defaultPreviousRestartThresholdMs = 3000;

  final Random _random;
  PlaybackQueueState _state;
  int _nextIdCounter = 1;

  PlaybackQueueState get state => _state;

  String _allocateQueueId() => 'q-${_nextIdCounter++}';

  /// Replaces the entire queue with [tracks], starting at [startIndex].
  QueueNavigationResult setQueue(
    List<AudioTrack> tracks, {
    int startIndex = 0,
    bool? shuffle,
  }) {
    if (tracks.isEmpty) {
      _state = PlaybackQueueState(
        entries: const <QueueEntry>[],
        originalEntries: const <QueueEntry>[],
        currentIndex: null,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: shuffle ?? _state.isShuffleEnabled,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.stop);
    }

    final int clampedStart = startIndex.clamp(0, tracks.length - 1);
    final List<QueueEntry> original = tracks
        .map(
          (AudioTrack track) => QueueEntry(
            queueId: _allocateQueueId(),
            track: track,
          ),
        )
        .toList();

    final bool effectiveShuffle = shuffle ?? _state.isShuffleEnabled;
    final List<QueueEntry> active;
    final int activeIndex;

    if (effectiveShuffle && original.length > 1) {
      final QueueEntry current = original[clampedStart];
      final List<QueueEntry> remaining = List<QueueEntry>.of(original)
        ..removeAt(clampedStart);
      remaining.shuffle(_random);
      active = <QueueEntry>[current, ...remaining];
      activeIndex = 0;
    } else {
      active = List<QueueEntry>.of(original);
      activeIndex = clampedStart;
    }

    _state = PlaybackQueueState(
      entries: active,
      originalEntries: original,
      currentIndex: activeIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: effectiveShuffle,
    );

    final AudioTrack chosen = _state.currentTrack!;
    if (!chosen.isAvailable) {
      return next(isAutoAdvance: true);
    }

    return QueueNavigationResult(
      state: _state,
      action: QueueAction.playTrack,
      track: chosen,
    );
  }

  /// Inserts [track] immediately after the current track (*Play Next*).
  PlaybackQueueState playNext(AudioTrack track) =>
      playNextAll(<AudioTrack>[track]);

  /// Inserts [tracks] immediately after the current track in their given order.
  PlaybackQueueState playNextAll(List<AudioTrack> tracks) {
    if (tracks.isEmpty) {
      return _state;
    }

    final List<QueueEntry> newEntries = tracks
        .map((AudioTrack t) => QueueEntry(queueId: _allocateQueueId(), track: t))
        .toList();

    if (_state.isEmpty) {
      _state = PlaybackQueueState(
        entries: newEntries,
        originalEntries: newEntries,
        currentIndex: 0,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return _state;
    }

    final int insertIndex = (_state.currentIndex ?? -1) + 1;
    final List<QueueEntry> nextActive = List<QueueEntry>.of(_state.entries)
      ..insertAll(insertIndex, newEntries);

    final List<QueueEntry> nextOriginal = List<QueueEntry>.of(
      _state.originalEntries,
    );
    final QueueEntry? activeEntry = _state.currentEntry;
    final int origAnchor = activeEntry == null
        ? nextOriginal.length
        : (nextOriginal.indexWhere(
                (QueueEntry e) => e.queueId == activeEntry.queueId,
              ) +
              1);
    final int safeOrigInsert = origAnchor <= 0
        ? nextOriginal.length
        : origAnchor.clamp(0, nextOriginal.length);
    nextOriginal.insertAll(safeOrigInsert, newEntries);

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: nextOriginal,
      currentIndex: _state.currentIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return _state;
  }

  /// Appends [track] to the end of the queue (*Add to Queue*).
  PlaybackQueueState addToQueue(AudioTrack track) =>
      addAllToQueue(<AudioTrack>[track]);

  /// Appends [tracks] to the end of the queue.
  PlaybackQueueState addAllToQueue(List<AudioTrack> tracks) {
    if (tracks.isEmpty) {
      return _state;
    }

    final List<QueueEntry> newEntries = tracks
        .map((AudioTrack t) => QueueEntry(queueId: _allocateQueueId(), track: t))
        .toList();

    final List<QueueEntry> nextActive = <QueueEntry>[
      ..._state.entries,
      ...newEntries,
    ];
    final List<QueueEntry> nextOriginal = <QueueEntry>[
      ..._state.originalEntries,
      ...newEntries,
    ];

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: nextOriginal,
      currentIndex: _state.currentIndex ?? 0,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return _state;
  }

  /// Removes the queue entry at [index] and adjusts `currentIndex` safely.
  QueueNavigationResult removeAt(int index) {
    if (index < 0 || index >= _state.entries.length) {
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    final QueueEntry removed = _state.entries[index];
    final List<QueueEntry> nextActive = List<QueueEntry>.of(_state.entries)
      ..removeAt(index);
    final List<QueueEntry> nextOriginal = List<QueueEntry>.of(
      _state.originalEntries,
    )..removeWhere((QueueEntry e) => e.queueId == removed.queueId);

    if (nextActive.isEmpty) {
      _state = PlaybackQueueState(
        entries: const <QueueEntry>[],
        originalEntries: const <QueueEntry>[],
        currentIndex: null,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.stop);
    }

    final int? oldCurrent = _state.currentIndex;
    if (oldCurrent == null) {
      _state = PlaybackQueueState(
        entries: nextActive,
        originalEntries: nextOriginal,
        currentIndex: 0,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    if (index < oldCurrent) {
      _state = PlaybackQueueState(
        entries: nextActive,
        originalEntries: nextOriginal,
        currentIndex: oldCurrent - 1,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    if (index > oldCurrent) {
      _state = PlaybackQueueState(
        entries: nextActive,
        originalEntries: nextOriginal,
        currentIndex: oldCurrent,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    // Removed the currently playing track: advance to next available entry.
    final int? nextAvailable = _findAvailableIndexForward(
      nextActive,
      startInclusive: oldCurrent,
      wrap: _state.repeatMode == RepeatMode.all,
    );
    if (nextAvailable == null) {
      _state = PlaybackQueueState(
        entries: nextActive,
        originalEntries: nextOriginal,
        currentIndex: nextActive.length - 1,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.stop);
    }

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: nextOriginal,
      currentIndex: nextAvailable,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return QueueNavigationResult(
      state: _state,
      action: QueueAction.playTrack,
      track: nextActive[nextAvailable].track,
    );
  }

  /// Moves the item at [oldIndex] to [newIndex] (0-indexed final destination),
  /// keeping [currentIndex] anchored to the currently playing track.
  PlaybackQueueState reorder(int oldIndex, int newIndex) {
    final int len = _state.entries.length;
    if (oldIndex < 0 ||
        oldIndex >= len ||
        newIndex < 0 ||
        newIndex >= len ||
        oldIndex == newIndex) {
      return _state;
    }

    final String? activeQueueId = _state.currentEntry?.queueId;
    final List<QueueEntry> reordered = List<QueueEntry>.of(_state.entries);
    final QueueEntry moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    final int? nextCurrentIndex = activeQueueId == null
        ? null
        : reordered.indexWhere((QueueEntry e) => e.queueId == activeQueueId);

    final List<QueueEntry> nextOriginal = _state.isShuffleEnabled
        ? _state.originalEntries
        : List<QueueEntry>.of(reordered);

    _state = PlaybackQueueState(
      entries: reordered,
      originalEntries: nextOriginal,
      currentIndex: nextCurrentIndex != null && nextCurrentIndex >= 0
          ? nextCurrentIndex
          : _state.currentIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return _state;
  }

  /// Jumps directly to [index] in the active queue.
  QueueNavigationResult jumpTo(int index) {
    if (index < 0 || index >= _state.entries.length) {
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    _state = PlaybackQueueState(
      entries: _state.entries,
      originalEntries: _state.originalEntries,
      currentIndex: index,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    final AudioTrack target = _state.entries[index].track;
    return QueueNavigationResult(
      state: _state,
      action: QueueAction.playTrack,
      track: target,
    );
  }

  /// Advances to the next playable track, respecting `repeatMode` and skipping
  /// unavailable tracks automatically (SPEC.md Rule 10).
  QueueNavigationResult next({bool isAutoAdvance = false}) {
    if (_state.isEmpty || _state.currentIndex == null) {
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    final int currentIdx = _state.currentIndex!;
    final QueueEntry current = _state.entries[currentIdx];

    if (isAutoAdvance &&
        _state.repeatMode == RepeatMode.one &&
        current.track.isAvailable) {
      return QueueNavigationResult(
        state: _state,
        action: QueueAction.restartCurrent,
        track: current.track,
      );
    }

    final int? targetIndex = _findAvailableIndexForward(
      _state.entries,
      startInclusive: currentIdx + 1,
      wrap: _state.repeatMode == RepeatMode.all,
      stopExclusiveOnWrap: currentIdx + 1,
    );

    if (targetIndex == null) {
      return QueueNavigationResult(
        state: _state,
        action: isAutoAdvance ? QueueAction.stop : QueueAction.noop,
      );
    }

    _state = PlaybackQueueState(
      entries: _state.entries,
      originalEntries: _state.originalEntries,
      currentIndex: targetIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );

    return QueueNavigationResult(
      state: _state,
      action: targetIndex == currentIdx
          ? QueueAction.restartCurrent
          : QueueAction.playTrack,
      track: _state.entries[targetIndex].track,
    );
  }

  /// Handles the Previous track command according to SPEC.md Rule 9:
  /// - `position >= 3000 ms` -> restarts current track to `00:00`.
  /// - `position < 3000 ms` -> jumps to the previous available track (wrapping
  ///   to the end when `repeatMode == RepeatMode.all`, or restarting track 0).
  QueueNavigationResult previous({
    required int currentPositionMs,
    int restartThresholdMs = defaultPreviousRestartThresholdMs,
  }) {
    if (_state.isEmpty || _state.currentIndex == null) {
      return QueueNavigationResult(state: _state, action: QueueAction.noop);
    }

    final int currentIdx = _state.currentIndex!;
    final AudioTrack currentTrack = _state.entries[currentIdx].track;

    if (currentPositionMs >= restartThresholdMs && currentTrack.isAvailable) {
      return QueueNavigationResult(
        state: _state,
        action: QueueAction.restartCurrent,
        track: currentTrack,
      );
    }

    final int? prevIndex = _findAvailableIndexBackward(
      _state.entries,
      startInclusive: currentIdx - 1,
      wrap: _state.repeatMode == RepeatMode.all,
      stopInclusiveOnWrap: currentIdx,
    );

    if (prevIndex == null) {
      if (currentTrack.isAvailable) {
        return QueueNavigationResult(
          state: _state,
          action: QueueAction.restartCurrent,
          track: currentTrack,
        );
      }
      return QueueNavigationResult(state: _state, action: QueueAction.stop);
    }

    _state = PlaybackQueueState(
      entries: _state.entries,
      originalEntries: _state.originalEntries,
      currentIndex: prevIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );

    return QueueNavigationResult(
      state: _state,
      action: prevIndex == currentIdx
          ? QueueAction.restartCurrent
          : QueueAction.playTrack,
      track: _state.entries[prevIndex].track,
    );
  }

  /// Toggles shuffle on/off while preserving the active track.
  PlaybackQueueState toggleShuffle() => setShuffle(!_state.isShuffleEnabled);

  /// Enables or disables shuffle while keeping the currently playing track active.
  PlaybackQueueState setShuffle(bool enabled) {
    if (enabled == _state.isShuffleEnabled) {
      return _state;
    }

    if (_state.isEmpty) {
      _state = PlaybackQueueState(
        entries: const <QueueEntry>[],
        originalEntries: const <QueueEntry>[],
        currentIndex: null,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: enabled,
      );
      return _state;
    }

    final QueueEntry? current = _state.currentEntry;

    if (enabled) {
      final List<QueueEntry> pool = List<QueueEntry>.of(_state.entries);
      if (current != null) {
        pool.removeWhere((QueueEntry e) => e.queueId == current.queueId);
        pool.shuffle(_random);
        final List<QueueEntry> shuffled = <QueueEntry>[current, ...pool];
        _state = PlaybackQueueState(
          entries: shuffled,
          originalEntries: _state.originalEntries,
          currentIndex: 0,
          repeatMode: _state.repeatMode,
          isShuffleEnabled: true,
        );
      } else {
        pool.shuffle(_random);
        _state = PlaybackQueueState(
          entries: pool,
          originalEntries: _state.originalEntries,
          currentIndex: 0,
          repeatMode: _state.repeatMode,
          isShuffleEnabled: true,
        );
      }
    } else {
      final List<QueueEntry> restored = List<QueueEntry>.of(
        _state.originalEntries,
      );
      final int restoredIndex = current == null
          ? 0
          : restored.indexWhere((QueueEntry e) => e.queueId == current.queueId);
      _state = PlaybackQueueState(
        entries: restored,
        originalEntries: restored,
        currentIndex: restoredIndex >= 0 ? restoredIndex : 0,
        repeatMode: _state.repeatMode,
      );
    }
    return _state;
  }

  /// Cycles repeat mode: `off -> all -> one -> off`.
  PlaybackQueueState cycleRepeatMode() {
    final RepeatMode nextMode = switch (_state.repeatMode) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    return setRepeatMode(nextMode);
  }

  /// Sets [repeatMode] explicitly.
  PlaybackQueueState setRepeatMode(RepeatMode mode) {
    if (mode == _state.repeatMode) {
      return _state;
    }
    _state = PlaybackQueueState(
      entries: _state.entries,
      originalEntries: _state.originalEntries,
      currentIndex: _state.currentIndex,
      repeatMode: mode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return _state;
  }

  /// Marks any queued track matching [filePath] as unavailable without crashing
  /// or mutating playback state abruptly (SPEC.md Rule 10).
  PlaybackQueueState markTrackUnavailable(String filePath) =>
      _setTrackAvailability(filePath, isAvailable: false);

  /// Restores availability for any queued track matching [filePath].
  PlaybackQueueState markTrackAvailable(String filePath) =>
      _setTrackAvailability(filePath, isAvailable: true);

  PlaybackQueueState _setTrackAvailability(
    String filePath, {
    required bool isAvailable,
  }) {
    final String normalizedTarget = filePath.trim().toLowerCase();
    if (normalizedTarget.isEmpty || _state.isEmpty) {
      return _state;
    }

    bool changed = false;
    List<QueueEntry> updateList(List<QueueEntry> source) {
      return source.map((QueueEntry entry) {
        if (entry.track.filePath.trim().toLowerCase() == normalizedTarget &&
            entry.track.isAvailable != isAvailable) {
          changed = true;
          return entry.copyWith(
            track: entry.track.copyWith(isAvailable: isAvailable),
          );
        }
        return entry;
      }).toList();
    }

    final List<QueueEntry> updatedActive = updateList(_state.entries);
    final List<QueueEntry> updatedOriginal = updateList(_state.originalEntries);

    if (!changed) {
      return _state;
    }

    _state = PlaybackQueueState(
      entries: updatedActive,
      originalEntries: updatedOriginal,
      currentIndex: _state.currentIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return _state;
  }

  /// Clears the queue completely.
  PlaybackQueueState clear() {
    _state = PlaybackQueueState(
      entries: const <QueueEntry>[],
      originalEntries: const <QueueEntry>[],
      currentIndex: null,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
    );
    return _state;
  }

  static int? _findAvailableIndexForward(
    List<QueueEntry> list, {
    required int startInclusive,
    required bool wrap,
    int? stopExclusiveOnWrap,
  }) {
    for (int i = startInclusive; i < list.length; i++) {
      if (list[i].track.isAvailable) {
        return i;
      }
    }
    if (!wrap) {
      return null;
    }
    final int limit = (stopExclusiveOnWrap ?? startInclusive).clamp(
      0,
      list.length,
    );
    for (int i = 0; i < limit; i++) {
      if (list[i].track.isAvailable) {
        return i;
      }
    }
    return null;
  }

  static int? _findAvailableIndexBackward(
    List<QueueEntry> list, {
    required int startInclusive,
    required bool wrap,
    int? stopInclusiveOnWrap,
  }) {
    for (int i = startInclusive; i >= 0; i--) {
      if (list[i].track.isAvailable) {
        return i;
      }
    }
    if (!wrap) {
      return null;
    }
    final int floor = (stopInclusiveOnWrap ?? 0).clamp(0, list.length - 1);
    for (int i = list.length - 1; i >= floor; i--) {
      if (list[i].track.isAvailable) {
        return i;
      }
    }
    return null;
  }
}
