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

/// Single uniquely identified slot in the playback queue, distinguishing
/// explicit user-queued tracks (*Next in Queue*, Spotify style) from
/// album/playlist context tracks (*Next from: Album*).
final class QueueEntry {
  const QueueEntry({
    required this.queueId,
    required this.track,
    this.isUserQueued = false,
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
      isUserQueued: (json['isUserQueued'] as bool?) ?? false,
    );
  }

  final String queueId;
  final AudioTrack track;

  /// `true` when explicitly queued by the user (*Next in Queue*), which always
  /// plays ahead of remaining album/context tracks (*Next from*).
  final bool isUserQueued;

  QueueEntry copyWith({
    String? queueId,
    AudioTrack? track,
    bool? isUserQueued,
  }) {
    return QueueEntry(
      queueId: queueId ?? this.queueId,
      track: track ?? this.track,
      isUserQueued: isUserQueued ?? this.isUserQueued,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'queueId': queueId,
      'track': track.toJson(),
      if (isUserQueued) 'isUserQueued': true,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is QueueEntry &&
        other.queueId == queueId &&
        other.track == track &&
        other.isUserQueued == isUserQueued;
  }

  @override
  int get hashCode => Object.hash(queueId, track, isUserQueued);
}

/// Immutable snapshot of the active Deadwax playback queue following Spotify's
/// 3-part mental model:
/// 1. [currentEntry] (*Now Playing*)
/// 2. [userQueueEntries] (*Next in Queue* — user-added tracks ahead of album)
/// 3. [nextFromContextEntries] (*Next from: [contextTitle]* — remaining context).
final class PlaybackQueueState {
  PlaybackQueueState({
    required List<QueueEntry> entries,
    required List<QueueEntry> originalEntries,
    required this.currentIndex,
    this.repeatMode = RepeatMode.off,
    this.isShuffleEnabled = false,
    this.contextTitle,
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
      originalEntries: original.isEmpty
          ? entries.where((QueueEntry e) => !e.isUserQueued).toList()
          : original,
      currentIndex: safeIndex,
      repeatMode: RepeatMode.fromId(json['repeatMode'] as String?),
      isShuffleEnabled: (json['isShuffleEnabled'] as bool?) ?? false,
      contextTitle: json['contextTitle'] as String?,
    );
  }

  final List<QueueEntry> entries;
  final List<QueueEntry> originalEntries;
  final int? currentIndex;
  final RepeatMode repeatMode;
  final bool isShuffleEnabled;
  final String? contextTitle;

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

  /// All upcoming entries strictly after [currentIndex] (`userQueue` + `nextFrom`).
  List<QueueEntry> get upNextEntries {
    final int? idx = currentIndex;
    if (idx == null || idx + 1 >= entries.length) {
      return const <QueueEntry>[];
    }
    return List<QueueEntry>.unmodifiable(entries.sublist(idx + 1));
  }

  /// Start index in [entries] of the *Next in Queue* user-added block.
  int get userQueueStartIndex {
    final int? idx = currentIndex;
    if (idx == null) {
      return 0;
    }
    return idx + 1;
  }

  /// Explicit user-added tracks (*Next in Queue*) sitting immediately after
  /// [currentIndex] and strictly ahead of remaining album/context tracks.
  List<QueueEntry> get userQueueEntries {
    final int start = userQueueStartIndex;
    if (currentIndex == null || start >= entries.length) {
      return const <QueueEntry>[];
    }
    final List<QueueEntry> result = <QueueEntry>[];
    for (int i = start; i < entries.length; i++) {
      if (!entries[i].isUserQueued) {
        break;
      }
      result.add(entries[i]);
    }
    return List<QueueEntry>.unmodifiable(result);
  }

  /// Index in [entries] where newly user-queued tracks are appended (end of
  /// [userQueueEntries], right before [nextFromContextEntries]).
  int get userQueueInsertionIndex =>
      userQueueStartIndex + userQueueEntries.length;

  /// Start index in [entries] of the remaining album/context tracks.
  int get contextUpcomingStartIndex => userQueueInsertionIndex;

  /// Remaining upcoming album/context tracks playing after [userQueueEntries].
  List<QueueEntry> get nextFromContextEntries {
    final int start = contextUpcomingStartIndex;
    if (currentIndex == null || start >= entries.length) {
      return const <QueueEntry>[];
    }
    return List<QueueEntry>.unmodifiable(entries.sublist(start));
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
      if (contextTitle != null) 'contextTitle': contextTitle,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! PlaybackQueueState ||
        other.currentIndex != currentIndex ||
        other.repeatMode != repeatMode ||
        other.isShuffleEnabled != isShuffleEnabled ||
        other.contextTitle != contextTitle ||
        other.entries.length != entries.length ||
        other.originalEntries.length != originalEntries.length) {
      return false;
    }
    for (int i = 0; i < entries.length; i++) {
      if (other.entries[i] != entries[i]) {
        return false;
      }
    }
    for (int i = 0; i < originalEntries.length; i++) {
      if (other.originalEntries[i] != originalEntries[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(entries),
    Object.hashAll(originalEntries),
    currentIndex,
    repeatMode,
    isShuffleEnabled,
    contextTitle,
  );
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

/// Pure Dart Spotify-style playback queue state machine handling:
/// - Explicit *Next in Queue* (`addToQueue` inserts ahead of remaining album)
/// - *Next from: Album* context preservation & independent `clearUserQueue`
/// - Shuffle (preserves current track and manual queue while shuffling context)
/// - Repeat (`off` / `all` / `one`), `< 3s` vs `>= 3s` previous-track rule
///   (SPEC.md Rule 9), and missing/unavailable file skipping (SPEC.md Rule 10).
final class PlaybackQueueController {
  PlaybackQueueController({
    PlaybackQueueState? initialState,
    Random? random,
  }) : _state = initialState ?? PlaybackQueueState.empty(),
       _random = random ?? Random() {
    _syncNextIdCounterFromState(_state);
  }

  static const int defaultPreviousRestartThresholdMs = 3000;
  static final RegExp _queueIdPattern = RegExp(r'^q-(\d+)$');

  final Random _random;
  PlaybackQueueState _state;
  int _nextIdCounter = 1;

  PlaybackQueueState get state => _state;

  String _allocateQueueId() => 'q-${_nextIdCounter++}';

  void _syncNextIdCounterFromState(PlaybackQueueState target) {
    int maxSeen = _nextIdCounter - 1;
    for (final QueueEntry entry in <QueueEntry>[
      ...target.entries,
      ...target.originalEntries,
    ]) {
      final RegExpMatch? match = _queueIdPattern.firstMatch(entry.queueId);
      if (match != null) {
        final int? parsed = int.tryParse(match.group(1)!);
        if (parsed != null && parsed > maxSeen) {
          maxSeen = parsed;
        }
      }
    }
    _nextIdCounter = maxSeen + 1;
  }

  /// Restores a previously persisted [PlaybackQueueState] without ID collisions.
  PlaybackQueueState restoreState(PlaybackQueueState persistedState) {
    _state = persistedState;
    _syncNextIdCounterFromState(_state);
    return _state;
  }

  /// Synchronizes [currentIndex] when the native gapless audio playlist
  /// auto-advances seamlessly to [index] without interrupting playback.
  PlaybackQueueState syncNaturalAdvanceToIndex(int index) {
    if (index < 0 ||
        index >= _state.entries.length ||
        index == _state.currentIndex) {
      return _state;
    }
    _state = PlaybackQueueState(
      entries: _state.entries,
      originalEntries: _state.originalEntries,
      currentIndex: index,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
    );
    return _state;
  }

  /// Replaces the entire queue with [tracks] as a new playback context
  /// (e.g. an album), starting at [startIndex].
  QueueNavigationResult setQueue(
    List<AudioTrack> tracks, {
    int startIndex = 0,
    bool? shuffle,
    String? contextTitle,
  }) {
    final String? cleanContext =
        (contextTitle != null && contextTitle.trim().isNotEmpty)
        ? contextTitle.trim()
        : (tracks.isNotEmpty && tracks.first.album.trim().isNotEmpty
              ? tracks.first.album.trim()
              : null);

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
      contextTitle: cleanContext,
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

  /// Inserts [track] at the front of *Next in Queue* (plays immediately after
  /// the current track).
  PlaybackQueueState playNext(AudioTrack track) =>
      playNextAll(<AudioTrack>[track]);

  /// Inserts [tracks] at the front of *Next in Queue*.
  PlaybackQueueState playNextAll(List<AudioTrack> tracks) {
    if (tracks.isEmpty) {
      return _state;
    }

    if (_state.isEmpty) {
      final List<QueueEntry> initial = tracks
          .map(
            (AudioTrack t) => QueueEntry(
              queueId: _allocateQueueId(),
              track: t,
              isUserQueued: true,
            ),
          )
          .toList();
      _state = PlaybackQueueState(
        entries: initial,
        originalEntries: initial,
        currentIndex: 0,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
      );
      return _state;
    }

    final List<QueueEntry> newEntries = tracks
        .map(
          (AudioTrack t) => QueueEntry(
            queueId: _allocateQueueId(),
            track: t,
            isUserQueued: true,
          ),
        )
        .toList();

    final int insertIndex = _state.userQueueStartIndex;
    final List<QueueEntry> nextActive = List<QueueEntry>.of(_state.entries)
      ..insertAll(insertIndex, newEntries);

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: _state.originalEntries,
      currentIndex: _state.currentIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
    );
    return _state;
  }

  /// Appends [track] to the user's *Next in Queue* block (Spotify behavior:
  /// plays FIFO after current track and any previously user-queued tracks,
  /// strictly ahead of the remaining album/context tracks).
  PlaybackQueueState addToQueue(AudioTrack track) =>
      addAllToQueue(<AudioTrack>[track]);

  /// Appends [tracks] to the user's *Next in Queue* block ahead of remaining
  /// album/context tracks.
  PlaybackQueueState addAllToQueue(List<AudioTrack> tracks) {
    if (tracks.isEmpty) {
      return _state;
    }

    if (_state.isEmpty) {
      final List<QueueEntry> initial = tracks
          .map(
            (AudioTrack t) => QueueEntry(
              queueId: _allocateQueueId(),
              track: t,
            ),
          )
          .toList();
      _state = PlaybackQueueState(
        entries: initial,
        originalEntries: initial,
        currentIndex: 0,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: _state.isShuffleEnabled,
        contextTitle: tracks.first.album.trim().isNotEmpty
            ? tracks.first.album.trim()
            : null,
      );
      return _state;
    }

    final List<QueueEntry> newEntries = tracks
        .map(
          (AudioTrack t) => QueueEntry(
            queueId: _allocateQueueId(),
            track: t,
            isUserQueued: true,
          ),
        )
        .toList();

    final int insertIndex = _state.userQueueInsertionIndex;
    final List<QueueEntry> nextActive = List<QueueEntry>.of(_state.entries)
      ..insertAll(insertIndex, newEntries);

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: _state.originalEntries,
      currentIndex: _state.currentIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
    );
    return _state;
  }

  /// Clears ONLY the user-added *Next in Queue* tracks (Spotify's "Clear"
  /// button), keeping the active track and remaining *Next from: Album* intact.
  PlaybackQueueState clearUserQueue() {
    final int? idx = _state.currentIndex;
    if (_state.isEmpty || idx == null) {
      return _state;
    }
    final int userCount = _state.userQueueEntries.length;
    if (userCount == 0) {
      return _state;
    }

    final int start = _state.userQueueStartIndex;
    final List<QueueEntry> nextActive = List<QueueEntry>.of(_state.entries)
      ..removeRange(start, start + userCount);

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: _state.originalEntries,
      currentIndex: idx,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
    );
    return _state;
  }

  /// Removes all upcoming entries strictly after `currentIndex` while leaving
  /// the currently playing track untouched.
  PlaybackQueueState clearUpNext() {
    final int? idx = _state.currentIndex;
    if (_state.isEmpty || idx == null || idx + 1 >= _state.entries.length) {
      return _state;
    }
    final Set<String> removedIds = _state.entries
        .sublist(idx + 1)
        .map((QueueEntry e) => e.queueId)
        .toSet();
    final List<QueueEntry> keptActive = _state.entries.sublist(0, idx + 1);
    final List<QueueEntry> keptOriginal = _state.originalEntries
        .where((QueueEntry e) => !removedIds.contains(e.queueId))
        .toList();

    _state = PlaybackQueueState(
      entries: keptActive,
      originalEntries: keptOriginal.isEmpty
          ? keptActive.where((QueueEntry e) => !e.isUserQueued).toList()
          : keptOriginal,
      currentIndex: idx,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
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
        contextTitle: _state.contextTitle,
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
        contextTitle: _state.contextTitle,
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
        contextTitle: _state.contextTitle,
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
        contextTitle: _state.contextTitle,
      );
      return QueueNavigationResult(state: _state, action: QueueAction.stop);
    }

    _state = PlaybackQueueState(
      entries: nextActive,
      originalEntries: nextOriginal,
      currentIndex: nextAvailable,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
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
        : reordered.where((QueueEntry e) => !e.isUserQueued).toList();

    _state = PlaybackQueueState(
      entries: reordered,
      originalEntries: nextOriginal,
      currentIndex: nextCurrentIndex != null && nextCurrentIndex >= 0
          ? nextCurrentIndex
          : _state.currentIndex,
      repeatMode: _state.repeatMode,
      isShuffleEnabled: _state.isShuffleEnabled,
      contextTitle: _state.contextTitle,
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
      contextTitle: _state.contextTitle,
    );
    final AudioTrack target = _state.entries[index].track;
    return QueueNavigationResult(
      state: _state,
      action: QueueAction.playTrack,
      track: target,
    );
  }

  /// Advances to the next playable track, consuming *Next in Queue* before
  /// continuing *Next from: Album*, respecting `repeatMode`, and skipping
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
      skipUserQueuedOnWrap: true,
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
      contextTitle: _state.contextTitle,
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
  /// - `position < 3000 ms` -> jumps to the previous available track.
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
      contextTitle: _state.contextTitle,
    );

    return QueueNavigationResult(
      state: _state,
      action: prevIndex == currentIdx
          ? QueueAction.restartCurrent
          : QueueAction.playTrack,
      track: _state.entries[prevIndex].track,
    );
  }

  /// Toggles shuffle on/off while preserving the active track AND keeping the
  /// user's explicit *Next in Queue* intact right after it (Spotify behavior).
  PlaybackQueueState toggleShuffle() => setShuffle(!_state.isShuffleEnabled);

  /// Enables or disables shuffle while keeping the currently playing track and
  /// user-added *Next in Queue* untouched.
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
        contextTitle: _state.contextTitle,
      );
      return _state;
    }

    final QueueEntry? current = _state.currentEntry;
    final List<QueueEntry> preservedUserQueue = _state.userQueueEntries;
    final Set<String> preservedUserIds = preservedUserQueue
        .map((QueueEntry e) => e.queueId)
        .toSet();

    if (enabled) {
      final List<QueueEntry> contextPool = _state.entries
          .where(
            (QueueEntry e) =>
                e.queueId != current?.queueId &&
                !e.isUserQueued &&
                !preservedUserIds.contains(e.queueId),
          )
          .toList();
      contextPool.shuffle(_random);

      final List<QueueEntry> shuffled = <QueueEntry>[
        ?current,
        ...preservedUserQueue,
        ...contextPool,
      ];
      _state = PlaybackQueueState(
        entries: shuffled,
        originalEntries: _state.originalEntries,
        currentIndex: 0,
        repeatMode: _state.repeatMode,
        isShuffleEnabled: true,
        contextTitle: _state.contextTitle,
      );
    } else {
      final List<QueueEntry> restoredContext = List<QueueEntry>.of(
        _state.originalEntries,
      );
      if (current == null) {
        _state = PlaybackQueueState(
          entries: restoredContext,
          originalEntries: restoredContext,
          currentIndex: restoredContext.isEmpty ? null : 0,
          repeatMode: _state.repeatMode,
          contextTitle: _state.contextTitle,
        );
        return _state;
      }

      final int anchorInOrig = restoredContext.indexWhere(
        (QueueEntry e) => e.queueId == current.queueId,
      );

      final List<QueueEntry> rebuilt;
      final int nextCurrentIdx;
      if (anchorInOrig >= 0) {
        rebuilt = <QueueEntry>[
          ...restoredContext.sublist(0, anchorInOrig + 1),
          ...preservedUserQueue,
          ...restoredContext.sublist(anchorInOrig + 1),
        ];
        nextCurrentIdx = anchorInOrig;
      } else {
        // Active track was itself a user-queued track: place it at current spot.
        rebuilt = <QueueEntry>[
          current,
          ...preservedUserQueue,
          ...restoredContext,
        ];
        nextCurrentIdx = 0;
      }

      _state = PlaybackQueueState(
        entries: rebuilt,
        originalEntries: restoredContext,
        currentIndex: nextCurrentIdx,
        repeatMode: _state.repeatMode,
        contextTitle: _state.contextTitle,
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
      contextTitle: _state.contextTitle,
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
      contextTitle: _state.contextTitle,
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
    bool skipUserQueuedOnWrap = false,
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
      if (skipUserQueuedOnWrap && list[i].isUserQueued) {
        continue;
      }
      if (list[i].track.isAvailable) {
        return i;
      }
    }
    if (skipUserQueuedOnWrap) {
      for (int i = 0; i < limit; i++) {
        if (list[i].track.isAvailable) {
          return i;
        }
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
