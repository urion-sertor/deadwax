import '../queue/playback_queue_controller.dart';
import 'audio_track.dart';

/// Persisted snapshot of the last active playback queue and seek position
/// so Deadwax restores the listener's exact place on startup.
final class PlaybackSessionSnapshot {
  const PlaybackSessionSnapshot({
    required this.queueState,
    this.positionMs = 0,
    this.savedAtMs = 0,
    this.schemaVersion = currentSchemaVersion,
  }) : assert(positionMs >= 0, 'positionMs must be non-negative');

  factory PlaybackSessionSnapshot.empty() => PlaybackSessionSnapshot(
    queueState: PlaybackQueueState.empty(),
  );

  factory PlaybackSessionSnapshot.fromJson(Map<String, Object?> json) {
    final int version =
        (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion;
    if (version != currentSchemaVersion) {
      return PlaybackSessionSnapshot.empty();
    }

    final Object? rawQueue = json['queueState'];
    final PlaybackQueueState queueState = rawQueue is Map<Object?, Object?>
        ? PlaybackQueueState.fromJson(
            rawQueue.map(
              (Object? k, Object? v) => MapEntry<String, Object?>(
                k.toString(),
                v,
              ),
            ),
          )
        : PlaybackQueueState.empty();

    final int rawPos = (json['positionMs'] as num?)?.toInt() ?? 0;

    return PlaybackSessionSnapshot(
      schemaVersion: version,
      queueState: queueState,
      positionMs: rawPos < 0 ? 0 : rawPos,
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final PlaybackQueueState queueState;
  final int positionMs;
  final int savedAtMs;

  bool get hasActiveTrack => queueState.currentTrack != null;

  AudioTrack? get activeTrack => queueState.currentTrack;

  PlaybackSessionSnapshot copyWith({
    PlaybackQueueState? queueState,
    int? positionMs,
    int? savedAtMs,
  }) {
    final int nextPos = positionMs ?? this.positionMs;
    return PlaybackSessionSnapshot(
      schemaVersion: schemaVersion,
      queueState: queueState ?? this.queueState,
      positionMs: nextPos < 0 ? 0 : nextPos,
      savedAtMs: savedAtMs ?? this.savedAtMs,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'schemaVersion': schemaVersion,
      'queueState': queueState.toJson(),
      'positionMs': positionMs,
      'savedAtMs': savedAtMs,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PlaybackSessionSnapshot &&
        other.schemaVersion == schemaVersion &&
        other.queueState == queueState &&
        other.positionMs == positionMs &&
        other.savedAtMs == savedAtMs;
  }

  @override
  int get hashCode =>
      Object.hash(schemaVersion, queueState, positionMs, savedAtMs);
}
