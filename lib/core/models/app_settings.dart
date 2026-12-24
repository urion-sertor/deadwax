import '../l10n/app_strings.dart';
import '../metadata/metadata_normalizer.dart';

/// Visual mode for Deadwax Core (*Archival Museum*, DESIGN.md section 2.1).
///
/// Exclusively Obsidiana dark so every nocturnal album skin blends seamlessly.
enum DeadwaxThemeMode {
  obsidian('obsidian');

  const DeadwaxThemeMode(this.id);

  final String id;

  bool get isDark => true;

  /// Legacy persisted values (e.g. `cotton_paper`) safely migrate to `obsidian`.
  static DeadwaxThemeMode fromId(String? raw) => DeadwaxThemeMode.obsidian;
}

/// Customizable label preset for the primary album collection view.
enum ShelfTitlePreset {
  collection('collection'),
  archive('archive'),
  library('library'),
  custom('custom');

  const ShelfTitlePreset(this.id);

  final String id;

  static ShelfTitlePreset fromId(String? raw) {
    if (raw == null) {
      return ShelfTitlePreset.collection;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final ShelfTitlePreset preset in ShelfTitlePreset.values) {
      if (preset.id == normalized) {
        return preset;
      }
    }
    return ShelfTitlePreset.collection;
  }
}

/// Immutable user preferences persisted locally by `SettingsStorageService`.
final class AppSettings {
  AppSettings({
    this.themeMode = DeadwaxThemeMode.obsidian,
    this.localeOverride,
    this.shelfTitlePreset = ShelfTitlePreset.collection,
    String? customShelfTitle,
    List<String> rootFolders = const <String>[],
    this.closeToTray = true,
    this.artisanalSkinsEnabled = true,
    this.discordRpcEnabled = true,
    this.discordCoverLookupEnabled = false,
    String? discordAppId,
    double volume = 1.0,
    this.isMuted = false,
    double preMuteVolume = 1.0,
    this.schemaVersion = currentSchemaVersion,
  }) : customShelfTitle = _normalizeCustomShelfTitle(customShelfTitle),
       rootFolders = List<String>.unmodifiable(_dedupeFolders(rootFolders)),
       discordAppId = normalizeOptionalText(discordAppId),
       volume = volume.clamp(0.0, 1.0),
       preMuteVolume = preMuteVolume.clamp(0.05, 1.0);

  factory AppSettings.defaults() => AppSettings();

  factory AppSettings.fromJson(Map<String, Object?> json) {
    final List<String> folders =
        ((json['rootFolders'] as List<Object?>?) ?? const <Object?>[])
            .whereType<String>()
            .toList();

    return AppSettings(
      schemaVersion:
          (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion,
      themeMode: DeadwaxThemeMode.fromId(json['themeMode'] as String?),
      localeOverride: AppLocale.fromCode(json['localeOverride'] as String?),
      shelfTitlePreset: ShelfTitlePreset.fromId(
        json['shelfTitlePreset'] as String?,
      ),
      customShelfTitle: json['customShelfTitle'] as String?,
      rootFolders: folders,
      closeToTray: (json['closeToTray'] as bool?) ?? true,
      artisanalSkinsEnabled: (json['artisanalSkinsEnabled'] as bool?) ?? true,
      discordRpcEnabled: (json['discordRpcEnabled'] as bool?) ?? true,
      discordCoverLookupEnabled:
          (json['discordCoverLookupEnabled'] as bool?) ?? false,
      discordAppId: json['discordAppId'] as String?,
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      isMuted: (json['isMuted'] as bool?) ?? false,
      preMuteVolume: (json['preMuteVolume'] as num?)?.toDouble() ?? 1.0,
    );
  }

  static const int currentSchemaVersion = 1;
  static const int maxCustomShelfTitleLength = 24;

  final int schemaVersion;
  final DeadwaxThemeMode themeMode;
  final AppLocale? localeOverride;
  final ShelfTitlePreset shelfTitlePreset;
  final String? customShelfTitle;
  final List<String> rootFolders;
  final bool closeToTray;

  /// Global toggle allowing the user to disable all artisanal per-album skins
  /// and fall back to *Deadwax Core* across the entire library.
  final bool artisanalSkinsEnabled;

  final bool discordRpcEnabled;

  /// Opt-in flag enabling public MusicBrainz + Cover Art Archive cover lookup
  /// for Windows Discord Rich Presence (defaults to `false`, SPEC.md §5).
  final bool discordCoverLookupEnabled;

  final String? discordAppId;
  final double volume;
  final bool isMuted;
  final double preMuteVolume;

  /// Resolves the active UI locale, falling back to [systemLocale].
  AppLocale effectiveLocale(AppLocale systemLocale) =>
      localeOverride ?? systemLocale;

  /// Effective normalized audio engine volume taking mute state into account.
  double get effectiveVolume => isMuted ? 0.0 : volume;

  /// Returns a copy with [folderPath] appended if non-empty and not yet listed.
  AppSettings addRootFolder(String folderPath) {
    final String trimmed = folderPath.trim();
    if (trimmed.isEmpty) {
      return this;
    }
    return copyWith(rootFolders: <String>[...rootFolders, trimmed]);
  }

  /// Returns a copy without any root folder matching [folderPath].
  AppSettings removeRootFolder(String folderPath) {
    final String targetKey = _folderDedupeKey(folderPath);
    if (targetKey.isEmpty) {
      return this;
    }
    final List<String> remaining = rootFolders
        .where((String f) => _folderDedupeKey(f) != targetKey)
        .toList();
    if (remaining.length == rootFolders.length) {
      return this;
    }
    return copyWith(rootFolders: remaining);
  }

  /// Toggles mute while preserving [preMuteVolume] for seamless restore.
  AppSettings toggleMute() {
    if (isMuted) {
      final double restored = volume > 0.0 ? volume : preMuteVolume;
      return copyWith(
        isMuted: false,
        volume: restored,
      );
    }
    return copyWith(
      isMuted: true,
      preMuteVolume: volume > 0.05 ? volume : preMuteVolume,
    );
  }

  AppSettings copyWith({
    DeadwaxThemeMode? themeMode,
    AppLocale? localeOverride,
    bool clearLocaleOverride = false,
    ShelfTitlePreset? shelfTitlePreset,
    String? customShelfTitle,
    bool clearCustomShelfTitle = false,
    List<String>? rootFolders,
    bool? closeToTray,
    bool? artisanalSkinsEnabled,
    bool? discordRpcEnabled,
    bool? discordCoverLookupEnabled,
    String? discordAppId,
    bool clearDiscordAppId = false,
    double? volume,
    bool? isMuted,
    double? preMuteVolume,
  }) {
    return AppSettings(
      schemaVersion: schemaVersion,
      themeMode: themeMode ?? this.themeMode,
      localeOverride: clearLocaleOverride
          ? null
          : (localeOverride ?? this.localeOverride),
      shelfTitlePreset: shelfTitlePreset ?? this.shelfTitlePreset,
      customShelfTitle: clearCustomShelfTitle
          ? null
          : (customShelfTitle ?? this.customShelfTitle),
      rootFolders: rootFolders ?? this.rootFolders,
      closeToTray: closeToTray ?? this.closeToTray,
      artisanalSkinsEnabled:
          artisanalSkinsEnabled ?? this.artisanalSkinsEnabled,
      discordRpcEnabled: discordRpcEnabled ?? this.discordRpcEnabled,
      discordCoverLookupEnabled:
          discordCoverLookupEnabled ?? this.discordCoverLookupEnabled,
      discordAppId: clearDiscordAppId
          ? null
          : (discordAppId ?? this.discordAppId),
      volume: volume ?? this.volume,
      isMuted: isMuted ?? this.isMuted,
      preMuteVolume: preMuteVolume ?? this.preMuteVolume,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'schemaVersion': schemaVersion,
      'themeMode': themeMode.id,
      if (localeOverride != null) 'localeOverride': localeOverride!.code,
      'shelfTitlePreset': shelfTitlePreset.id,
      if (customShelfTitle != null) 'customShelfTitle': customShelfTitle,
      'rootFolders': rootFolders,
      'closeToTray': closeToTray,
      'artisanalSkinsEnabled': artisanalSkinsEnabled,
      'discordRpcEnabled': discordRpcEnabled,
      'discordCoverLookupEnabled': discordCoverLookupEnabled,
      if (discordAppId != null) 'discordAppId': discordAppId,
      'volume': volume,
      'isMuted': isMuted,
      'preMuteVolume': preMuteVolume,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! AppSettings) {
      return false;
    }
    if (other.schemaVersion != schemaVersion ||
        other.themeMode != themeMode ||
        other.localeOverride != localeOverride ||
        other.shelfTitlePreset != shelfTitlePreset ||
        other.customShelfTitle != customShelfTitle ||
        other.closeToTray != closeToTray ||
        other.artisanalSkinsEnabled != artisanalSkinsEnabled ||
        other.discordRpcEnabled != discordRpcEnabled ||
        other.discordCoverLookupEnabled != discordCoverLookupEnabled ||
        other.discordAppId != discordAppId ||
        other.volume != volume ||
        other.isMuted != isMuted ||
        other.preMuteVolume != preMuteVolume ||
        other.rootFolders.length != rootFolders.length) {
      return false;
    }
    for (int i = 0; i < rootFolders.length; i++) {
      if (other.rootFolders[i] != rootFolders[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    themeMode,
    localeOverride,
    shelfTitlePreset,
    customShelfTitle,
    Object.hashAll(rootFolders),
    closeToTray,
    artisanalSkinsEnabled,
    discordRpcEnabled,
    discordCoverLookupEnabled,
    discordAppId,
    volume,
    isMuted,
    preMuteVolume,
  );

  static String? _normalizeCustomShelfTitle(String? raw) {
    final String? cleaned = normalizeOptionalText(raw);
    if (cleaned == null) {
      return null;
    }
    if (cleaned.length <= maxCustomShelfTitleLength) {
      return cleaned;
    }
    return cleaned.substring(0, maxCustomShelfTitleLength).trimRight();
  }

  static String _folderDedupeKey(String raw) {
    String cleaned = normalizePathSeparators(raw.trim());
    while (cleaned.length > 1 && cleaned.endsWith('/')) {
      if (cleaned.length == 3 && cleaned[1] == ':') {
        break;
      }
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned.toLowerCase();
  }

  static List<String> _dedupeFolders(List<String> input) {
    final List<String> out = <String>[];
    final Set<String> seen = <String>{};
    for (final String raw in input) {
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      final String key = _folderDedupeKey(trimmed);
      if (key.isNotEmpty && seen.add(key)) {
        out.add(trimmed);
      }
    }
    return out;
  }
}
