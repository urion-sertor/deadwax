import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../core/core.dart';
import '../storage/settings_storage_service.dart';

/// Injectable HTTP lookup adapter returning a verified public `https://` cover
/// URL for `(albumTitle, artist)` or `null` when unavailable/offline.
typedef CoverArtArchiveFetcher = Future<String?> Function({
  required String albumTitle,
  required String artist,
});

enum _ArchiveLookupStatus {
  found,
  notFound,
  transientError,
}

final class _ArchiveLookupOutcome {
  const _ArchiveLookupOutcome._(this.status, [this.url]);

  const _ArchiveLookupOutcome.found(String url)
    : this._(_ArchiveLookupStatus.found, url);
  const _ArchiveLookupOutcome.notFound()
    : this._(_ArchiveLookupStatus.notFound);
  const _ArchiveLookupOutcome.transientError()
    : this._(_ArchiveLookupStatus.transientError);

  final _ArchiveLookupStatus status;
  final String? url;
}

/// Manages the 3-level Discord Rich Presence artwork strategy (SPEC.md §5):
/// 1. User manual cover map (`discord_covers.json` in appData + optional seed
///    beside `.env`).
/// 2. Opt-in MusicBrainz + Cover Art Archive lookup cached locally in
///    `discord_cover_cache.json` (with automatic HTTP 503 retry/backoff and
///    confirmed-miss-only caching so transient rate limits never poison cache).
/// 3. Fallback safe key (`deadwax_vinyl`).
///
/// All I/O and network errors are absorbed silently so playback and IPC never
/// block or crash.
final class DiscordCoverService {
  DiscordCoverService({
    Directory? storageDirectory,
    List<String>? seedCoverFilePaths,
    bool initialArchiveLookupEnabled = false,
    this.archiveFetcher,
    DateTime Function()? clock,
  }) : _storageDirectory = storageDirectory ?? resolveDeadwaxAppDataDirectory(),
       _seedCoverFilePaths = seedCoverFilePaths ?? _defaultSeedFilePaths(),
       _archiveLookupEnabled = initialArchiveLookupEnabled,
       _clock = clock ?? (() => DateTime.now().toUtc());

  static const String manualCoversFileName = 'discord_covers.json';
  static const String archiveCacheFileName = 'discord_cover_cache.json';

  /// Schema v2 ignores stale v1 negative misses caused by transient MusicBrainz 503s.
  static const int archiveCacheSchemaVersion = 2;
  static const Duration missCacheTtl = Duration(days: 7);
  static const Duration _musicBrainzMinSpacing = Duration(milliseconds: 1150);
  static const String _userAgent =
      'Deadwax/1.0 (local-first music player; +https://github.com/deadwax-player)';

  final Directory _storageDirectory;
  final List<String> _seedCoverFilePaths;
  final CoverArtArchiveFetcher? archiveFetcher;
  final DateTime Function() _clock;

  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  bool _archiveLookupEnabled;
  Map<String, String> _seedCovers = const <String, String>{};
  final Map<String, String> _userManualCovers = <String, String>{};
  final Map<String, String> _archiveHits = <String, String>{};
  final Map<String, int> _archiveMissTimestampsMs = <String, int>{};
  final Map<String, Future<String?>> _inFlightLookups =
      <String, Future<String?>>{};
  Future<void> _writeChain = Future<void>.value();
  Future<void> _mbRateLimitChain = Future<void>.value();
  DateTime? _lastMusicBrainzCallAt;
  bool _isBatchFetching = false;
  int _tmpSeq = 0;
  bool _disposed = false;

  File get manualCoversFile =>
      File(p.join(_storageDirectory.path, manualCoversFileName));

  File get archiveCacheFile =>
      File(p.join(_storageDirectory.path, archiveCacheFileName));

  Stream<void> get changesStream => _changesController.stream;

  bool get archiveLookupEnabled => _archiveLookupEnabled;

  bool get isFetchingArchiveCovers =>
      _isBatchFetching || _inFlightLookups.isNotEmpty;

  /// Merged manual covers map (user UI edits take priority over seed file).
  Map<String, String> get manualCovers => Map<String, String>.unmodifiable(
    <String, String>{
      ..._seedCovers,
      ..._userManualCovers,
    },
  );

  /// Only the entries saved through Deadwax's appData `discord_covers.json`.
  Map<String, String> get userEditedManualCovers =>
      Map<String, String>.unmodifiable(_userManualCovers);

  /// Count of positively resolved Cover Art Archive URLs currently cached.
  int get cachedArchiveCoverCount => _archiveHits.length;

  /// Loads `discord_covers.json` (seed + appData) and `discord_cover_cache.json`.
  Future<void> initialize() async {
    await _loadSeedCovers();
    await _loadUserManualCovers();
    await _loadArchiveCache();
  }

  /// Toggles opt-in public MusicBrainz + Cover Art Archive lookups.
  Future<void> setArchiveLookupEnabled(bool enabled) async {
    if (_disposed || _archiveLookupEnabled == enabled) {
      return;
    }
    _archiveLookupEnabled = enabled;
    _notifyChange();
  }

  /// Synchronously resolves the active cover key using in-memory Level 1/2/3
  /// state with zero latency.
  DiscordCoverResolution resolveSync({
    required String albumTitle,
    String artist = '',
    String? albumId,
  }) {
    return DiscordCoverResolver.resolve(
      albumId: albumId,
      albumTitle: albumTitle,
      artist: artist,
      manualCovers: manualCovers,
      archiveCacheCovers: _archiveHits,
      allowArchiveLookup: _archiveLookupEnabled,
    );
  }

  /// Resolves the cover key, performing an async opt-in MusicBrainz + Cover
  /// Art Archive lookup when enabled and not yet cached.
  Future<DiscordCoverResolution> resolveAndLookup({
    required String albumTitle,
    String artist = '',
    String? albumId,
    bool ignoreCachedMiss = false,
  }) async {
    final DiscordCoverResolution immediate = resolveSync(
      albumId: albumId,
      albumTitle: albumTitle,
      artist: artist,
    );
    if (_disposed ||
        !immediate.isFallback ||
        !_archiveLookupEnabled ||
        albumTitle.trim().isEmpty) {
      return immediate;
    }

    final String lookupKey = DiscordCoverResolver.buildLookupKey(
      albumTitle: albumTitle,
      artist: artist,
    );
    if (lookupKey.isEmpty) {
      return immediate;
    }

    if (!ignoreCachedMiss) {
      final int? missAtMs = _archiveMissTimestampsMs[lookupKey];
      if (missAtMs != null) {
        final int nowMs = _clock().millisecondsSinceEpoch;
        if ((nowMs - missAtMs) < missCacheTtl.inMilliseconds) {
          return immediate;
        }
      }
    }

    final bool wasFetching = isFetchingArchiveCovers;
    final Future<String?> lookupFuture = _inFlightLookups.putIfAbsent(
      lookupKey,
      () => _performArchiveLookup(
        lookupKey: lookupKey,
        albumTitle: albumTitle,
        artist: artist,
      ),
    );
    if (!wasFetching && isFetchingArchiveCovers) {
      _notifyChange();
    }

    try {
      await lookupFuture;
    } finally {
      if (identical(_inFlightLookups[lookupKey], lookupFuture)) {
        unawaited(_inFlightLookups.remove(lookupKey));
      }
      if (!isFetchingArchiveCovers) {
        _notifyChange();
      }
    }

    return resolveSync(
      albumId: albumId,
      albumTitle: albumTitle,
      artist: artist,
    );
  }

  /// Gently looks up Cover Art Archive covers sequentially for [albums] that
  /// do not yet have a manual or cached cover, respecting MusicBrainz's 1 req/s
  /// rate limit.
  Future<void> prefetchLibraryCovers(
    List<Album> albums, {
    bool ignoreCachedMisses = false,
  }) async {
    if (_disposed || !_archiveLookupEnabled || _isBatchFetching) {
      return;
    }
    _isBatchFetching = true;
    _notifyChange();
    try {
      for (final Album album in albums) {
        if (_disposed || !_archiveLookupEnabled) {
          break;
        }
        final DiscordCoverResolution existing = resolveSync(
          albumId: album.id,
          albumTitle: album.title,
          artist: album.artist,
        );
        if (!existing.isFallback) {
          continue;
        }
        await resolveAndLookup(
          albumId: album.id,
          albumTitle: album.title,
          artist: album.artist,
          ignoreCachedMiss: ignoreCachedMisses,
        );
      }
    } finally {
      _isBatchFetching = false;
      _notifyChange();
    }
  }

  /// Saves (or removes when [rawValue] is empty/`null`) a manual Discord cover
  /// mapping for [albumKey]. Returns `false` when a non-empty [rawValue] fails
  /// validation (e.g., local file path or insecure `http://`).
  Future<bool> setManualCover(String albumKey, String? rawValue) async {
    final String key = albumKey.trim();
    if (key.isEmpty || _disposed) {
      return false;
    }

    final String trimmed = rawValue?.trim() ?? '';
    if (trimmed.isEmpty) {
      final bool removed = _userManualCovers.remove(key) != null;
      if (removed) {
        await _saveUserManualCovers();
        _notifyChange();
      }
      return true;
    }

    final String? validated = DiscordCoverValidator.normalizeValidValue(
      trimmed,
    );
    if (validated == null) {
      return false;
    }

    _userManualCovers[key] = validated;
    await _saveUserManualCovers();
    _notifyChange();
    return true;
  }

  /// Clears all cached Cover Art Archive URLs and negative miss entries.
  Future<void> clearArchiveCache() async {
    if (_disposed) {
      return;
    }
    _archiveHits.clear();
    _archiveMissTimestampsMs.clear();
    await _saveArchiveCache();
    _notifyChange();
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _changesController.close();
  }

  Future<String?> _performArchiveLookup({
    required String lookupKey,
    required String albumTitle,
    required String artist,
  }) async {
    try {
      final _ArchiveLookupOutcome outcome;
      if (archiveFetcher != null) {
        final String? rawUrl = await archiveFetcher!(
          albumTitle: albumTitle,
          artist: artist,
        );
        final String? validUrl =
            rawUrl != null && DiscordCoverValidator.isValidHttpsCoverUrl(rawUrl)
            ? rawUrl.trim()
            : null;
        outcome = validUrl != null
            ? _ArchiveLookupOutcome.found(validUrl)
            : const _ArchiveLookupOutcome.notFound();
      } else {
        outcome = await _defaultFetchCoverArtArchive(
          albumTitle: albumTitle,
          artist: artist,
        );
      }

      switch (outcome.status) {
        case _ArchiveLookupStatus.found:
          _archiveHits[lookupKey] = outcome.url!;
          _archiveMissTimestampsMs.remove(lookupKey);
          await _saveArchiveCache();
          _notifyChange();
          return outcome.url;

        case _ArchiveLookupStatus.notFound:
          _archiveMissTimestampsMs[lookupKey] =
              _clock().millisecondsSinceEpoch;
          await _saveArchiveCache();
          return null;

        case _ArchiveLookupStatus.transientError:
          // Never poison the 7-day miss cache on HTTP 503 / rate-limit / offline!
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  /// Serializes outgoing MusicBrainz requests with >= 1.15s spacing to honor
  /// MusicBrainz's 1 req/s policy and minimize `503` global throttling.
  Future<T> _scheduleMusicBrainzCall<T>(Future<T> Function() task) {
    final Completer<T> completer = Completer<T>();
    _mbRateLimitChain = _mbRateLimitChain.catchError((_) {}).then((_) async {
      try {
        final DateTime? last = _lastMusicBrainzCallAt;
        if (last != null) {
          final Duration elapsed = DateTime.now().difference(last);
          if (elapsed < _musicBrainzMinSpacing) {
            await Future<void>.delayed(_musicBrainzMinSpacing - elapsed);
          }
        }
        _lastMusicBrainzCallAt = DateTime.now();
        final T result = await task();
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      } catch (err, st) {
        if (!completer.isCompleted) {
          completer.completeError(err, st);
        }
      }
    });
    return completer.future;
  }

  Future<_ArchiveLookupOutcome> _defaultFetchCoverArtArchive({
    required String albumTitle,
    required String artist,
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent = _userAgent;

    try {
      final Uri searchUri = CoverArtArchiveQuery.buildMusicBrainzSearchUri(
        albumTitle: albumTitle,
        artist: artist,
      );

      // Retry up to 4 times when MusicBrainz's global Lua limiter returns
      // HTTP 503 / 429 (`Retry-After: 1`).
      String? mbBody;
      bool sawTransientError = false;
      for (int attempt = 0; attempt < 4; attempt++) {
        if (_disposed) {
          return const _ArchiveLookupOutcome.transientError();
        }
        final ({int? statusCode, String? body, int retryAfterSec}) res =
            await _scheduleMusicBrainzCall(() => _httpGetText(client, searchUri));

        if (res.statusCode == HttpStatus.ok && res.body != null) {
          mbBody = res.body;
          sawTransientError = false;
          break;
        }
        if (res.statusCode == HttpStatus.serviceUnavailable ||
            res.statusCode == HttpStatus.tooManyRequests ||
            res.statusCode == null) {
          sawTransientError = true;
          final int waitSec = res.retryAfterSec.clamp(1, 4);
          await Future<void>.delayed(Duration(seconds: waitSec));
          continue;
        }
        // Definitive client error (e.g. 400 / 404).
        return const _ArchiveLookupOutcome.notFound();
      }

      if (mbBody == null) {
        return sawTransientError
            ? const _ArchiveLookupOutcome.transientError()
            : const _ArchiveLookupOutcome.notFound();
      }

      final List<String> mbids =
          CoverArtArchiveQuery.extractCandidateReleaseGroupIds(
            responseBody: mbBody,
            albumTitle: albumTitle,
            artist: artist,
          );
      if (mbids.isEmpty) {
        return const _ArchiveLookupOutcome.notFound();
      }

      bool caaTransientFailure = false;
      for (final String mbid in mbids.take(2)) {
        if (_disposed) {
          return const _ArchiveLookupOutcome.transientError();
        }
        final Uri jsonUri = CoverArtArchiveQuery.buildCoverArtArchiveJsonUri(
          mbid,
        );
        final ({int? statusCode, String? body, int retryAfterSec}) caaRes =
            await _httpGetText(client, jsonUri);

        if (caaRes.statusCode == HttpStatus.ok && caaRes.body != null) {
          final String? coverUrl =
              CoverArtArchiveQuery.extractFrontCoverUrlFromArchiveJson(
                caaRes.body!,
              );
          if (coverUrl != null) {
            return _ArchiveLookupOutcome.found(coverUrl);
          }
        } else if (caaRes.statusCode == null ||
            caaRes.statusCode! >= HttpStatus.internalServerError) {
          caaTransientFailure = true;
        }
      }

      return caaTransientFailure
          ? const _ArchiveLookupOutcome.transientError()
          : const _ArchiveLookupOutcome.notFound();
    } catch (_) {
      return const _ArchiveLookupOutcome.transientError();
    } finally {
      client.close(force: true);
    }
  }

  static Future<({int? statusCode, String? body, int retryAfterSec})>
  _httpGetText(HttpClient client, Uri uri) async {
    try {
      final HttpClientRequest req = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 9));
      req.followRedirects = true;
      req.maxRedirects = 6;
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.userAgentHeader, _userAgent);

      final HttpClientResponse res = await req
          .close()
          .timeout(const Duration(seconds: 10));
      final int retryAfter =
          int.tryParse(res.headers.value(HttpHeaders.retryAfterHeader) ?? '') ??
          2;

      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        return (
          statusCode: res.statusCode,
          body: null,
          retryAfterSec: retryAfter,
        );
      }

      final String body = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 10));
      return (
        statusCode: res.statusCode,
        body: body,
        retryAfterSec: retryAfter,
      );
    } catch (_) {
      return (statusCode: null, body: null, retryAfterSec: 2);
    }
  }

  Future<void> _loadSeedCovers() async {
    final Map<String, String> merged = <String, String>{};
    for (final String path in _seedCoverFilePaths) {
      try {
        final File file = File(path);
        if (!await file.exists()) {
          continue;
        }
        final String raw = await file.readAsString();
        merged.addAll(DiscordCoverMapCodec.decode(raw));
      } catch (_) {
        // Ignore unreadable optional seed files.
      }
    }
    _seedCovers = Map<String, String>.unmodifiable(merged);
  }

  Future<void> _loadUserManualCovers() async {
    try {
      if (!await manualCoversFile.exists()) {
        return;
      }
      final String raw = await manualCoversFile.readAsString();
      _userManualCovers
        ..clear()
        ..addAll(DiscordCoverMapCodec.decode(raw));
    } catch (_) {
      // Ignore corrupt local file safely.
    }
  }

  Future<void> _saveUserManualCovers() {
    return _enqueueWrite(() async {
      await _ensureStorageDirectory();
      await _writeTextAtomically(
        manualCoversFile,
        DiscordCoverMapCodec.encode(_userManualCovers),
      );
    });
  }

  Future<void> _loadArchiveCache() async {
    try {
      if (!await archiveCacheFile.exists()) {
        return;
      }
      final String raw = await archiveCacheFile.readAsString();
      if (raw.trim().isEmpty) {
        return;
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return;
      }
      final int schemaVersion = (decoded['schemaVersion'] as num?)?.toInt() ?? 1;
      final Object? hitsObj = decoded['hits'];
      if (hitsObj is Map<Object?, Object?>) {
        for (final MapEntry<Object?, Object?> entry in hitsObj.entries) {
          final String key = entry.key.toString().trim();
          final String? val = entry.value?.toString().trim();
          if (key.isNotEmpty &&
              val != null &&
              DiscordCoverValidator.isValidHttpsCoverUrl(val)) {
            _archiveHits[key] = val;
          }
        }
      }
      // Only load negative misses from schema v2+ so stale v1 transient 503
      // failures are automatically discarded.
      if (schemaVersion >= archiveCacheSchemaVersion) {
        final Object? missesObj = decoded['misses'];
        if (missesObj is Map<Object?, Object?>) {
          for (final MapEntry<Object?, Object?> entry in missesObj.entries) {
            final String key = entry.key.toString().trim();
            final int? ts = (entry.value as num?)?.toInt();
            if (key.isNotEmpty && ts != null && ts > 0) {
              _archiveMissTimestampsMs[key] = ts;
            }
          }
        }
      }
    } catch (_) {
      // Ignore corrupt cache safely.
    }
  }

  Future<void> _saveArchiveCache() {
    final Map<String, Object?> payload = <String, Object?>{
      'schemaVersion': archiveCacheSchemaVersion,
      'hits': Map<String, String>.of(_archiveHits),
      'misses': Map<String, int>.of(_archiveMissTimestampsMs),
    };
    return _enqueueWrite(() async {
      await _ensureStorageDirectory();
      await _writeTextAtomically(
        archiveCacheFile,
        const JsonEncoder.withIndent('  ').convert(payload),
      );
    });
  }

  void _notifyChange() {
    if (!_disposed) {
      _changesController.add(null);
    }
  }

  Future<void> _enqueueWrite(Future<void> Function() action) {
    final Future<void> next = _writeChain.catchError((_) {}).then((_) {
      return action();
    });
    _writeChain = next.catchError((_) {});
    return next;
  }

  Future<void> _ensureStorageDirectory() async {
    if (!await _storageDirectory.exists()) {
      await _storageDirectory.create(recursive: true);
    }
  }

  Future<void> _writeTextAtomically(File target, String content) async {
    final Uint8List bytes = Uint8List.fromList(utf8.encode(content));
    final int seq = ++_tmpSeq;
    final File tmpFile = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}.$seq.tmp',
    );
    await tmpFile.writeAsBytes(bytes, flush: true);
    try {
      await tmpFile.rename(target.path);
    } on FileSystemException {
      if (await target.exists()) {
        await target.delete();
      }
      await tmpFile.rename(target.path);
    }
  }

  static List<String> _defaultSeedFilePaths() {
    final List<String> paths = <String>[
      p.join(Directory.current.path, manualCoversFileName),
    ];
    try {
      final String besideExe = p.join(
        p.dirname(Platform.resolvedExecutable),
        manualCoversFileName,
      );
      if (!paths.contains(besideExe)) {
        paths.add(besideExe);
      }
    } catch (_) {
      // Best-effort only.
    }
    return paths;
  }
}
