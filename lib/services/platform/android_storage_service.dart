import 'dart:io';

import 'package:flutter/services.dart';

/// Snapshot of Android storage access permissions.
final class AndroidStorageAccessState {
  const AndroidStorageAccessState({
    required this.hasAllFilesAccess,
    required this.hasMediaAudioAccess,
    required this.sdkInt,
  });

  const AndroidStorageAccessState.desktopSupported()
    : hasAllFilesAccess = true,
      hasMediaAudioAccess = true,
      sdkInt = 0;

  final bool hasAllFilesAccess;
  final bool hasMediaAudioAccess;
  final int sdkInt;
}

/// Platform bridge querying Android persistent `filesDir` and requesting
/// `MANAGE_EXTERNAL_STORAGE` (with fallback to `READ_MEDIA_AUDIO` /
/// `READ_MEDIA_IMAGES` + `POST_NOTIFICATIONS`).
final class AndroidStorageService {
  AndroidStorageService({
    MethodChannel? channel,
    bool? isAndroidPlatform,
  }) : _isAndroid = isAndroidPlatform ?? Platform.isAndroid,
       _channel =
           channel ?? const MethodChannel('dev.deadwax.deadwax/android_storage');

  final bool _isAndroid;
  final MethodChannel _channel;

  bool get isAndroid => _isAndroid;

  /// Resolves `applicationContext.filesDir` on Android, or `null` on desktop.
  Future<String?> getAppFilesDirectoryPath() async {
    if (!_isAndroid) {
      return null;
    }
    try {
      final String? path = await _channel.invokeMethod<String>(
        'getAppFilesDir',
      );
      if (path != null && path.trim().isNotEmpty) {
        return path.trim();
      }
    } catch (_) {}
    return null;
  }

  /// Queries current storage access permissions on Android.
  Future<AndroidStorageAccessState> getAccessState() async {
    if (!_isAndroid) {
      return const AndroidStorageAccessState.desktopSupported();
    }
    try {
      final Map<Object?, Object?>? raw = await _channel
          .invokeMapMethod<Object?, Object?>('getStorageAccessState');
      if (raw != null) {
        return AndroidStorageAccessState(
          hasAllFilesAccess: (raw['hasAllFilesAccess'] as bool?) ?? false,
          hasMediaAudioAccess: (raw['hasMediaAudioAccess'] as bool?) ?? false,
          sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (_) {}
    return const AndroidStorageAccessState(
      hasAllFilesAccess: false,
      hasMediaAudioAccess: false,
      sdkInt: 0,
    );
  }

  /// Requests Android notification/media runtime permissions and optionally
  /// opens the system "All files access" toggle for Deadwax on Android 11+.
  Future<AndroidStorageAccessState> requestStorageAccess({
    bool openAllFilesSettings = true,
  }) async {
    if (!_isAndroid) {
      return const AndroidStorageAccessState.desktopSupported();
    }
    try {
      await _channel.invokeMethod<Object?>(
        'requestStorageAccess',
        <String, Object?>{'openAllFilesSettings': openAllFilesSettings},
      );
    } catch (_) {}
    return getAccessState();
  }
}
