import 'audio_track.dart';

/// Lifecycle states of the Deadwax audio playback engine.
enum PlaybackStatus {
  idle,
  loading,
  playing,
  paused,
  completed,
  error,
}

/// Formats a duration in milliseconds as `mm:ss` or `h:mm:ss`.
String formatDurationMs(int milliseconds) {
  final int safeMs = milliseconds < 0 ? 0 : milliseconds;
  final int totalSeconds = safeMs ~/ 1000;
  final int hours = totalSeconds ~/ 3600;
  final int minutes = (totalSeconds % 3600) ~/ 60;
  final int seconds = totalSeconds % 60;

  final String paddedSeconds = seconds.toString().padLeft(2, '0');
  final String paddedMinutes = minutes.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$paddedMinutes:$paddedSeconds';
  }
  return '$paddedMinutes:$paddedSeconds';
}

/// Immutable snapshot of current audio engine playback state.
final class PlaybackSnapshot {
  const PlaybackSnapshot({
    required this.status,
    required this.track,
    required this.positionMs,
    required this.durationMs,
    required this.volume,
    this.errorMessage,
  });

  const PlaybackSnapshot.idle()
      : status = PlaybackStatus.idle,
        track = null,
        positionMs = 0,
        durationMs = 0,
        volume = 1.0,
        errorMessage = null;

  final PlaybackStatus status;
  final AudioTrack? track;
  final int positionMs;
  final int durationMs;
  final double volume;
  final String? errorMessage;

  bool get isPlaying => status == PlaybackStatus.playing;
  bool get hasTrack => track != null;

  double get progress {
    if (durationMs <= 0) {
      return 0.0;
    }
    final double ratio = positionMs / durationMs;
    if (ratio < 0.0) {
      return 0.0;
    }
    if (ratio > 1.0) {
      return 1.0;
    }
    return ratio;
  }

  PlaybackSnapshot copyWith({
    PlaybackStatus? status,
    AudioTrack? track,
    bool clearTrack = false,
    int? positionMs,
    int? durationMs,
    double? volume,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaybackSnapshot(
      status: status ?? this.status,
      track: clearTrack ? null : (track ?? this.track),
      positionMs: positionMs ?? this.positionMs,
      durationMs: durationMs ?? this.durationMs,
      volume: volume ?? this.volume,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
