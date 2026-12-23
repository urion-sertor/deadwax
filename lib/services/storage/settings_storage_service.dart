import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../core/core.dart';

/// Resolves the persistent root application data directory for Deadwax across
/// Windows (`%LOCALAPPDATA%\Deadwax`) and Android (`context.filesDir/deadwax`).
Directory resolveDeadwaxAppDataDirectory({
  String? platformFilesDir,
}) {
  if (platformFilesDir != null && platformFilesDir.trim().isNotEmpty) {
    return Directory(p.join(platformFilesDir.trim(), 'deadwax'));
  }

  if (Platform.isWindows) {
    final String? localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData != null && localAppData.trim().isNotEmpty) {
      return Directory(p.join(localAppData.trim(), 'Deadwax'));
    }
  } else if (Platform.isAndroid) {
    // Fallback to standard private filesDir if native channel was not queried.
    const String fallbackAndroidDir = '/data/data/dev.deadwax.deadwax/files';
    if (Directory(fallbackAndroidDir).existsSync()) {
      return Directory(p.join(fallbackAndroidDir, 'deadwax'));
    }
  } else {
    final String? xdgConfig = Platform.environment['XDG_CONFIG_HOME'];
    if (xdgConfig != null && xdgConfig.trim().isNotEmpty) {
      return Directory(p.join(xdgConfig.trim(), 'deadwax'));
    }
    final String? home = Platform.environment['HOME'];
    if (home != null && home.trim().isNotEmpty) {
      return Directory(p.join(home.trim(), '.deadwax'));
    }
  }

  return Directory(p.join(Directory.systemTemp.path, 'deadwax_appdata'));
}

/// Persistent local JSON storage for [AppSettings] and [PlaybackSessionSnapshot].
///
/// Uses atomic temporary-file writes + rename so interrupted shutdowns never
/// corrupt user settings or playback session state.
final class SettingsStorageService {
  SettingsStorageService({
    Directory? storageDirectory,
  }) : _storageDirectory = storageDirectory ?? resolveDeadwaxAppDataDirectory();

  static const String settingsFileName = 'settings.json';
  static const String sessionFileName = 'playback_session.json';

  final Directory _storageDirectory;
  Future<void> _writeChain = Future<void>.value();
  int _tmpSequence = 0;

  Directory get storageDirectory => _storageDirectory;

  File get settingsFile =>
      File(p.join(_storageDirectory.path, settingsFileName));

  File get sessionFile =>
      File(p.join(_storageDirectory.path, sessionFileName));

  /// Loads persisted [AppSettings], returning [AppSettings.defaults] if absent
  /// or unreadable.
  Future<AppSettings> loadSettings() async {
    try {
      if (!await settingsFile.exists()) {
        return AppSettings.defaults();
      }
      final String raw = await settingsFile.readAsString();
      if (raw.trim().isEmpty) {
        return AppSettings.defaults();
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return AppSettings.defaults();
      }
      return AppSettings.fromJson(
        decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    } catch (_) {
      return AppSettings.defaults();
    }
  }

  /// Atomically persists [settings] to `settings.json`.
  Future<void> saveSettings(AppSettings settings) {
    return _enqueueWrite(() async {
      await _ensureDirectory();
      await _writeTextAtomically(settingsFile, jsonEncode(settings.toJson()));
    });
  }

  /// Loads the persisted [PlaybackSessionSnapshot], or [PlaybackSessionSnapshot.empty]
  /// if none exists.
  Future<PlaybackSessionSnapshot> loadSession() async {
    try {
      if (!await sessionFile.exists()) {
        return PlaybackSessionSnapshot.empty();
      }
      final String raw = await sessionFile.readAsString();
      if (raw.trim().isEmpty) {
        return PlaybackSessionSnapshot.empty();
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return PlaybackSessionSnapshot.empty();
      }
      return PlaybackSessionSnapshot.fromJson(
        decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    } catch (_) {
      return PlaybackSessionSnapshot.empty();
    }
  }

  /// Atomically persists [session] to `playback_session.json`.
  Future<void> saveSession(PlaybackSessionSnapshot session) {
    return _enqueueWrite(() async {
      await _ensureDirectory();
      await _writeTextAtomically(sessionFile, jsonEncode(session.toJson()));
    });
  }

  Future<void> _enqueueWrite(Future<void> Function() action) {
    final Future<void> next = _writeChain.catchError((_) {}).then((_) {
      return action();
    });
    _writeChain = next.catchError((_) {});
    return next;
  }

  Future<void> _ensureDirectory() async {
    if (!await _storageDirectory.exists()) {
      await _storageDirectory.create(recursive: true);
    }
  }

  Future<void> _writeTextAtomically(File target, String content) async {
    final Uint8List bytes = Uint8List.fromList(utf8.encode(content));
    final int seq = ++_tmpSequence;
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
}
