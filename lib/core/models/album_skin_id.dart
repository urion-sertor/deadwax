/// Identifiers for Deadwax V1 album skins supported by the Theme Engine.
enum AlbumSkinId {
  deadwaxCore('deadwax_core'),
  nostalgiaUltra('nostalgia_ultra'),
  unreleasedMisc('unreleased_misc'),
  endless('endless');

  const AlbumSkinId(this.id);

  /// Stable serialization identifier for local settings and index caches.
  final String id;

  /// Whether this skin is a custom artisanal skin rather than the fallback.
  bool get isArtisanal => this != AlbumSkinId.deadwaxCore;

  /// Resolves an [AlbumSkinId] from its serialized [id], or `null` if unknown.
  static AlbumSkinId? fromId(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final AlbumSkinId value in AlbumSkinId.values) {
      if (value.id == normalized) {
        return value;
      }
    }
    return null;
  }
}
