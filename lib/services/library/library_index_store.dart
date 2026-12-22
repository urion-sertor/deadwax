import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../core/core.dart';

/// Local persistent JSON store for Deadwax's library index, extracted APIC
/// artwork cache, and manual album skin overrides.
///
/// Uses atomic write-then-rename operations so crashes or power loss never
/// leave a half-written cache file.
final class LibraryIndexStore {
  LibraryIndexStore({
    Directory? storageDirectory,
  }) : _storageDirectory = storageDirectory ?? resolveDefaultStorageDirectory();

  static const String indexFileName = 'library_index.json';
  static const String skinOverridesFileName = 'skin_overrides.json';
  static const String artworkCacheFolderName = 'artwork_cache';

  final Directory _storageDirectory;

  Directory get storageDirectory => _storageDirectory;

  File get indexFile => File(p.join(_storageDirectory.path, indexFileName));

  File get skinOverridesFile =>
      File(p.join(_storageDirectory.path, skinOverridesFileName));

  Directory get artworkCacheDirectory =>
      Directory(p.join(_storageDirectory.path, artworkCacheFolderName));

  /// Resolves a sensible platform-local directory when none is injected.
  static Directory resolveDefaultStorageDirectory() {
    if (Platform.isWindows) {
      final String? localAppData = Platform.environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.trim().isNotEmpty) {
        return Directory(p.join(localAppData.trim(), 'Deadwax', 'library'));
      }
    } else {
      final String? xdgCache = Platform.environment['XDG_CACHE_HOME'];
      if (xdgCache != null && xdgCache.trim().isNotEmpty) {
        return Directory(p.join(xdgCache.trim(), 'deadwax', 'library'));
      }
      final String? home = Platform.environment['HOME'];
      if (home != null && home.trim().isNotEmpty) {
        return Directory(p.join(home.trim(), '.deadwax', 'library'));
      }
    }
    return Directory(p.join(Directory.systemTemp.path, 'deadwax_library'));
  }

  /// Loads the persisted [LibrarySnapshot] for instant cold startup.
  ///
  /// Returns [LibrarySnapshot.empty] if the cache does not exist or is corrupt.
  Future<LibrarySnapshot> loadSnapshot() async {
    try {
      if (!await indexFile.exists()) {
        return LibrarySnapshot.empty();
      }
      final String raw = await indexFile.readAsString();
      if (raw.trim().isEmpty) {
        return LibrarySnapshot.empty();
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return LibrarySnapshot.empty();
      }
      return LibrarySnapshot.fromJson(
        decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    } catch (_) {
      return LibrarySnapshot.empty();
    }
  }

  /// Persists [snapshot] atomically to `library_index.json`.
  Future<void> saveSnapshot(LibrarySnapshot snapshot) async {
    await _ensureStorageDirectory();
    final String encoded = jsonEncode(snapshot.toJson());
    await _writeTextAtomically(indexFile, encoded);
  }

  /// Loads persisted manual skin overrides (`albumId -> AlbumSkinId`).
  Future<Map<String, AlbumSkinId>> loadSkinOverrides() async {
    try {
      if (!await skinOverridesFile.exists()) {
        return const <String, AlbumSkinId>{};
      }
      final String raw = await skinOverridesFile.readAsString();
      if (raw.trim().isEmpty) {
        return const <String, AlbumSkinId>{};
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return const <String, AlbumSkinId>{};
      }
      final Map<String, AlbumSkinId> overrides = <String, AlbumSkinId>{};
      for (final MapEntry<Object?, Object?> entry in decoded.entries) {
        final AlbumSkinId? skinId = AlbumSkinId.fromId(entry.value?.toString());
        final String key = entry.key.toString().trim();
        if (key.isNotEmpty && skinId != null) {
          overrides[key] = skinId;
        }
      }
      return overrides;
    } catch (_) {
      return const <String, AlbumSkinId>{};
    }
  }

  /// Persists manual skin overrides atomically to `skin_overrides.json`.
  Future<void> saveSkinOverrides(Map<String, AlbumSkinId> overrides) async {
    await _ensureStorageDirectory();
    final Map<String, String> serialized = overrides.map(
      (String k, AlbumSkinId v) => MapEntry<String, String>(k, v.id),
    );
    await _writeTextAtomically(skinOverridesFile, jsonEncode(serialized));
  }

  /// Caches raw embedded cover bytes (`APIC` / `PICTURE` / `covr`) on disk and
  /// returns the cached file path. Reuses existing files when size matches.
  Future<String> cacheEmbeddedArtwork({
    required String cacheKey,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    await artworkCacheDirectory.create(recursive: true);
    final String ext = _extensionForMimeType(mimeType);
    final String hash = _fnv1a64Hex('$cacheKey::${bytes.length}');
    final File target = File(p.join(artworkCacheDirectory.path, '$hash.$ext'));

    if (await target.exists()) {
      final FileStat stat = await target.stat();
      if (stat.size == bytes.length) {
        return target.path;
      }
    }

    await _writeBytesAtomically(target, bytes);
    return target.path;
  }

  /// Deletes the local index and artwork cache safely.
  Future<void> clearCache() async {
    if (await indexFile.exists()) {
      await indexFile.delete();
    }
    if (await artworkCacheDirectory.exists()) {
      await artworkCacheDirectory.delete(recursive: true);
    }
  }

  Future<void> _ensureStorageDirectory() async {
    if (!await _storageDirectory.exists()) {
      await _storageDirectory.create(recursive: true);
    }
  }

  Future<void> _writeTextAtomically(File target, String content) async {
    await _writeBytesAtomically(
      target,
      Uint8List.fromList(utf8.encode(content)),
    );
  }

  Future<void> _writeBytesAtomically(File target, Uint8List bytes) async {
    final File tmpFile = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    await tmpFile.writeAsBytes(bytes, flush: true);
    try {
      await tmpFile.rename(target.path);
    } on FileSystemException {
      // On Windows, rename fails if target already exists; replace safely.
      if (await target.exists()) {
        await target.delete();
      }
      await tmpFile.rename(target.path);
    }
  }

  static String _extensionForMimeType(String mimeType) {
    final String lower = mimeType.trim().toLowerCase();
    return switch (lower) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'image/bmp' => 'bmp',
      _ => 'jpg',
    };
  }

  static String _fnv1a64Hex(String input) {
    // 64-bit FNV-1a implemented with two 32-bit halves (safe across all VMs).
    int hash1 = 0x811C9DC5;
    int hash2 = 0x01000193;
    final List<int> units = utf8.encode(input);
    for (final int byte in units) {
      hash1 ^= byte;
      hash1 = (hash1 * 0x01000193) & 0xFFFFFFFF;
      hash2 ^= (byte + 0x5A) & 0xFF;
      hash2 = (hash2 * 0x01000193) & 0xFFFFFFFF;
    }
    return hash1.toRadixString(16).padLeft(8, '0') +
        hash2.toRadixString(16).padLeft(8, '0');
  }
}
