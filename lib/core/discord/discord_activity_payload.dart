import '../metadata/title_featuring_parser.dart';
import '../models/audio_track.dart';

/// Supported Discord Rich Presence activity types.
///
/// Deadwax defaults to [listening] (`type: 2`) and supports falling back to
/// [playing] (`type: 0`) if a Discord client rejects `type: 2`.
enum DiscordActivityType {
  playing(0),
  listening(2);

  const DiscordActivityType(this.wireValue);

  final int wireValue;
}

/// Controls which field Discord displays in member lists and compact status.
///
/// - [name] (`0`): Application name (e.g. `Deadwax`).
/// - [state] (`1`): Activity `state` field (artist name, e.g. `Frank Ocean`).
/// - [details] (`2`): Activity `details` field (track title).
enum DiscordStatusDisplayType {
  name(0),
  state(1),
  details(2);

  const DiscordStatusDisplayType(this.wireValue);

  final int wireValue;
}

/// Immutable Discord Rich Presence activity payload.
final class DiscordActivityPayload {
  const DiscordActivityPayload({
    required this.details,
    required this.state,
    required this.type,
    required this.largeImageKey,
    this.statusDisplayType = DiscordStatusDisplayType.state,
    this.startTimestampSec,
    this.endTimestampSec,
    this.largeImageText,
    this.smallImageKey,
    this.smallImageText,
  });

  final String details;
  final String state;
  final DiscordActivityType type;
  final DiscordStatusDisplayType statusDisplayType;
  final int? startTimestampSec;
  final int? endTimestampSec;
  final String largeImageKey;
  final String? largeImageText;
  final String? smallImageKey;
  final String? smallImageText;

  /// Serializes only the `activity` object expected inside `SET_ACTIVITY.args`.
  Map<String, Object?> toActivityJson() {
    final Map<String, Object?> assets = <String, Object?>{
      'large_image': largeImageKey,
    };
    if (largeImageText != null && largeImageText!.isNotEmpty) {
      assets['large_text'] = largeImageText;
    }
    if (smallImageKey != null && smallImageKey!.isNotEmpty) {
      assets['small_image'] = smallImageKey;
    }
    if (smallImageText != null && smallImageText!.isNotEmpty) {
      assets['small_text'] = smallImageText;
    }

    final Map<String, Object?> json = <String, Object?>{
      'type': type.wireValue,
      'status_display_type': statusDisplayType.wireValue,
      'details': details,
      'state': state,
      'assets': assets,
      'instance': false,
    };

    if (startTimestampSec != null) {
      final Map<String, Object?> timestamps = <String, Object?>{
        'start': startTimestampSec,
      };
      if (endTimestampSec != null && endTimestampSec! >= startTimestampSec!) {
        timestamps['end'] = endTimestampSec;
      }
      json['timestamps'] = timestamps;
    }

    return json;
  }

  /// Wraps this activity inside a full Discord IPC `SET_ACTIVITY` command.
  Map<String, Object?> toSetActivityCommandJson({
    required int pid,
    required String nonce,
  }) {
    return <String, Object?>{
      'cmd': 'SET_ACTIVITY',
      'args': <String, Object?>{
        'pid': pid,
        'activity': toActivityJson(),
      },
      'nonce': nonce,
    };
  }

  /// Builds a `SET_ACTIVITY` command that clears the user's current activity.
  static Map<String, Object?> buildClearActivityCommandJson({
    required int pid,
    required String nonce,
  }) {
    return <String, Object?>{
      'cmd': 'SET_ACTIVITY',
      'args': <String, Object?>{
        'pid': pid,
        'activity': null,
      },
      'nonce': nonce,
    };
  }
}

/// Pure builder converting playback state into a spec-compliant Discord payload.
abstract final class DiscordActivityBuilder {
  static const String defaultLargeImageKey = 'deadwax_vinyl';
  static const int minFieldLength = 2;
  static const int maxFieldLength = 128;

  /// Builds a [DiscordActivityPayload] following SPEC.md section 5 rules.
  ///
  /// For [DiscordActivityType.listening] (`type: 2`), Discord renders 3 lines:
  /// - Line 1 (`details`): track title.
  /// - Line 2 (`state`): track artist (falls back to album if artist is empty).
  /// - Line 3 (`assets.large_text`): album title (omitted if already in `state`
  ///   so the album is never duplicated).
  ///
  /// For [DiscordActivityType.playing] (`type: 0`), `state` combines
  /// `"artist — album"` because Discord does not render `large_text` as line 3.
  static DiscordActivityPayload fromPlayback({
    required AudioTrack track,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
    required DateTime nowUtc,
    DiscordActivityType activityType = DiscordActivityType.listening,
    String? largeImageKey,
  }) {
    final ParsedTrackTitle parsedTitle = TitleFeaturingParser.parse(
      track.title,
    );
    final String details = _clampField(
      parsedTitle.cleanTitle,
      fallback: 'Untitled Track',
    );

    final String cleanArtist = TitleFeaturingParser.formatCommaSeparatedArtists(
      artist: track.artist,
      featuredArtists: parsedTitle.featuredArtists,
    );
    final String cleanAlbum = track.album.trim();

    final String rawState;
    final String? rawLargeText;
    if (activityType == DiscordActivityType.listening) {
      if (cleanArtist.isNotEmpty) {
        rawState = cleanArtist;
        rawLargeText = cleanAlbum.isNotEmpty ? cleanAlbum : null;
      } else if (cleanAlbum.isNotEmpty) {
        rawState = cleanAlbum;
        rawLargeText = null;
      } else {
        rawState = 'Deadwax';
        rawLargeText = null;
      }
    } else {
      rawState = _formatCombinedState(artist: cleanArtist, album: cleanAlbum);
      rawLargeText = cleanAlbum.isNotEmpty ? cleanAlbum : 'Deadwax';
    }

    final String state = _clampField(
      rawState,
      fallback: 'Deadwax',
    );
    final String resolvedLargeImage =
        (largeImageKey != null && largeImageKey.trim().isNotEmpty)
            ? largeImageKey.trim()
            : defaultLargeImageKey;
    final String? largeText = rawLargeText != null
        ? _clampField(rawLargeText, fallback: 'Deadwax')
        : null;

    int? startSec;
    int? endSec;
    if (isPlaying) {
      final int safePositionMs = positionMs < 0
          ? 0
          : (durationMs > 0 && positionMs > durationMs
              ? durationMs
              : positionMs);
      final int startEpochMs =
          nowUtc.toUtc().millisecondsSinceEpoch - safePositionMs;
      startSec = startEpochMs ~/ 1000;
      if (durationMs > 0) {
        endSec = (startEpochMs + durationMs) ~/ 1000;
      }
    }

    return DiscordActivityPayload(
      details: details,
      state: state,
      type: activityType,
      statusDisplayType: activityType == DiscordActivityType.listening
          ? DiscordStatusDisplayType.state
          : DiscordStatusDisplayType.name,
      startTimestampSec: startSec,
      endTimestampSec: endSec,
      largeImageKey: resolvedLargeImage,
      largeImageText: largeText,
    );
  }

  static String _formatCombinedState({
    required String artist,
    required String album,
  }) {
    if (artist.isNotEmpty && album.isNotEmpty) {
      return '$artist — $album';
    }
    if (artist.isNotEmpty) {
      return artist;
    }
    if (album.isNotEmpty) {
      return album;
    }
    return 'Deadwax';
  }

  static String _clampField(
    String value, {
    required String fallback,
  }) {
    String normalized = value.trim();
    if (normalized.isEmpty) {
      normalized = fallback;
    }
    if (normalized.length < minFieldLength) {
      normalized = normalized.padRight(minFieldLength);
    }
    if (normalized.length > maxFieldLength) {
      normalized = '${normalized.substring(0, maxFieldLength - 3)}...';
    }
    return normalized;
  }
}
