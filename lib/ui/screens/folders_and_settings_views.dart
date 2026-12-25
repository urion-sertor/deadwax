import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../services/services.dart';
import '../theme/deadwax_tokens.dart';
import '../themes/theme_engine.dart';
import '../widgets/smooth_scroll_area.dart';

/// Root music folders management view (including Android 11+ storage access banner).
class FoldersManagerView extends StatelessWidget {
  const FoldersManagerView({
    required this.rootFolders,
    required this.isScanning,
    required this.isAndroidPlatform,
    required this.androidStorageState,
    required this.tokens,
    required this.strings,
    required this.onAddFolder,
    required this.onRemoveFolder,
    required this.onRescan,
    required this.onForceFullRescan,
    required this.onRequestAndroidStorage,
    super.key,
  });

  final List<String> rootFolders;
  final bool isScanning;
  final bool isAndroidPlatform;
  final AndroidStorageAccessState androidStorageState;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onAddFolder;
  final ValueChanged<String> onRemoveFolder;
  final VoidCallback onRescan;
  final VoidCallback onForceFullRescan;
  final VoidCallback onRequestAndroidStorage;

  @override
  Widget build(BuildContext context) {
    return DeadwaxScrollArea(
      builder: (BuildContext context, ScrollController controller) {
        return SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.navFolders,
              style: tokens.display(),
            ),
            const SizedBox(height: 8),
            Text(
              strings.foldersSectionSubtitle,
              style: tokens.ui(size: 13, color: tokens.inkSecondary),
            ),
            const SizedBox(height: 22),
            if (isAndroidPlatform) ...<Widget>[
              _AndroidStorageBanner(
                accessState: androidStorageState,
                tokens: tokens,
                strings: strings,
                onRequestAccess: onRequestAndroidStorage,
              ),
              const SizedBox(height: 22),
            ],
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                SizedBox(
                  height: 40,
                  child: FilledButton.icon(
                    key: const Key('folders-add-button'),
                    onPressed: isScanning ? null : onAddFolder,
                    style: FilledButton.styleFrom(
                      enabledMouseCursor: SystemMouseCursors.click,
                      backgroundColor: tokens.accentPrimary,
                      foregroundColor: tokens.accentInverse,
                      disabledBackgroundColor: tokens.bgElevated,
                      disabledForegroundColor: tokens.inkMuted,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 17,
                    ),
                    label: Text(
                      strings.addMusicFolder,
                      style: tokens.mono(
                        size: 11,
                        weight: FontWeight.w600,
                        color: tokens.accentInverse,
                      ),
                    ),
                  ),
                ),
                if (rootFolders.isNotEmpty) ...<Widget>[
                  SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      onPressed: isScanning ? null : onRescan,
                      style: _outlinedStyle(tokens),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(
                        strings.rescanLibrary,
                        style: tokens.mono(size: 11, color: tokens.inkPrimary),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton(
                      onPressed: isScanning ? null : onForceFullRescan,
                      style: _outlinedStyle(tokens),
                      child: Text(
                        strings.forceFullRescan,
                        style: tokens.mono(
                          size: 11,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            Container(height: 1, color: tokens.borderHairline),
            if (rootFolders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  strings.emptyShelfTitle,
                  style: tokens.ui(size: 14, color: tokens.inkSecondary),
                ),
              )
            else
              for (final String folder in rootFolders)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: tokens.borderHairline),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.folder_outlined,
                        size: 18,
                        color: tokens.inkSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          folder,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.mono(
                            size: 12,
                            color: tokens.inkPrimary,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      IconButton(
                        mouseCursor: SystemMouseCursors.click,
                        onPressed: isScanning
                            ? null
                            : () => onRemoveFolder(folder),
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
      },
    );
  }

  ButtonStyle _outlinedStyle(DeadwaxTokens tokens) {
    return OutlinedButton.styleFrom(
      enabledMouseCursor: SystemMouseCursors.click,
      foregroundColor: tokens.inkPrimary,
      side: BorderSide(color: tokens.borderHairline),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)),
      ),
    );
  }
}

class _AndroidStorageBanner extends StatelessWidget {
  const _AndroidStorageBanner({
    required this.accessState,
    required this.tokens,
    required this.strings,
    required this.onRequestAccess,
  });

  final AndroidStorageAccessState accessState;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onRequestAccess;

  @override
  Widget build(BuildContext context) {
    final bool granted = accessState.hasAllFilesAccess;
    final Color statusColor = granted ? tokens.stateLive : tokens.stateWarn;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border.all(
          color: granted ? tokens.borderHairline : tokens.stateWarn,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  strings.settingsAndroidStorageTitle,
                  style: tokens.mono(
                    size: 11,
                    color: tokens.inkSecondary,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                granted
                    ? strings.androidAllFilesGranted
                    : strings.androidAllFilesMissing,
                style: tokens.mono(size: 10, color: statusColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            strings.androidStorageExplanation,
            style: tokens.ui(size: 13, color: tokens.inkSecondary),
          ),
          if (!granted) ...<Widget>[
            const SizedBox(height: 14),
            SizedBox(
              height: 38,
              child: OutlinedButton(
                onPressed: onRequestAccess,
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.inkPrimary,
                  side: BorderSide(color: tokens.stateWarn),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                child: Text(
                  strings.grantAndroidStorageButton,
                  style: tokens.mono(size: 11, color: tokens.inkPrimary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Settings view covering Customizable Album Section Name, Theme Engine Skins
/// (global toggle + per-album overrides), Instant Bilingual Switch (`EN / ES`),
/// Windows System Tray & Shortcuts, and Discord Rich Presence (with persistent
/// per-album cover URL/asset map).
class SettingsView extends StatefulWidget {
  const SettingsView({
    required this.settings,
    required this.albums,
    required this.activeLocale,
    required this.isDesktopPlatform,
    required this.discordSnapshot,
    required this.playbackSnapshot,
    required this.tokens,
    required this.strings,
    required this.onChangeShelfPreset,
    required this.onApplyCustomShelfTitle,
    required this.onChangeLocale,
    required this.onToggleArtisanalSkins,
    required this.onSetAlbumSkinOverride,
    required this.onOpenSkinsCatalog,
    required this.onOpenAlbum,
    required this.onChangeCloseToTray,
    required this.onHideToTrayNow,
    required this.onToggleDiscordEnabled,
    required this.onApplyDiscordAppId,
    required this.onSaveDiscordCover,
    required this.onDiscordManualSync,
    required this.onDiscordClear,
    this.desktopIntegration = const DesktopIntegrationState(),
    this.onToggleDesktopShortcut,
    this.onToggleStartMenuShortcut,
    this.onOpenInstallDirectory,
    this.discordCoverService,
    super.key,
  });

  final AppSettings settings;
  final List<Album> albums;
  final AppLocale activeLocale;
  final bool isDesktopPlatform;
  final DiscordRpcSnapshot discordSnapshot;
  final PlaybackSnapshot playbackSnapshot;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<ShelfTitlePreset> onChangeShelfPreset;
  final ValueChanged<String> onApplyCustomShelfTitle;
  final ValueChanged<AppLocale> onChangeLocale;
  final ValueChanged<bool> onToggleArtisanalSkins;
  final Future<void> Function(String albumId, AlbumSkinId? skinId)
  onSetAlbumSkinOverride;
  final VoidCallback onOpenSkinsCatalog;
  final ValueChanged<Album> onOpenAlbum;
  final ValueChanged<bool> onChangeCloseToTray;
  final VoidCallback onHideToTrayNow;
  final DesktopIntegrationState desktopIntegration;
  final ValueChanged<bool>? onToggleDesktopShortcut;
  final ValueChanged<bool>? onToggleStartMenuShortcut;
  final VoidCallback? onOpenInstallDirectory;
  final ValueChanged<bool> onToggleDiscordEnabled;
  final ValueChanged<String> onApplyDiscordAppId;
  final Future<bool> Function(String albumId, String? rawValue)
  onSaveDiscordCover;
  final VoidCallback onDiscordManualSync;
  final VoidCallback onDiscordClear;
  final DiscordCoverService? discordCoverService;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  late final TextEditingController _discordIdController;
  late final TextEditingController _customShelfController;
  final Map<String, TextEditingController> _coverControllers =
      <String, TextEditingController>{};
  final Set<String> _invalidCoverAlbumIds = <String>{};

  @override
  void initState() {
    super.initState();
    _discordIdController = TextEditingController(
      text: widget.settings.discordAppId ?? '',
    );
    _customShelfController = TextEditingController(
      text: widget.settings.customShelfTitle ?? '',
    );
    _syncCoverControllers();
  }

  @override
  void didUpdateWidget(covariant SettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.discordAppId != widget.settings.discordAppId &&
        (widget.settings.discordAppId ?? '') != _discordIdController.text) {
      _discordIdController.text = widget.settings.discordAppId ?? '';
    }
    if (oldWidget.settings.customShelfTitle !=
            widget.settings.customShelfTitle &&
        (widget.settings.customShelfTitle ?? '') !=
            _customShelfController.text) {
      _customShelfController.text = widget.settings.customShelfTitle ?? '';
    }
    _syncCoverControllers();
  }

  void _syncCoverControllers() {
    final DiscordCoverService? coverService = widget.discordCoverService;
    final Set<String> activeAlbumIds = widget.albums
        .map((Album a) => a.id)
        .toSet();
    final List<String> stale = _coverControllers.keys
        .where((String id) => !activeAlbumIds.contains(id))
        .toList();
    for (final String id in stale) {
      _coverControllers.remove(id)?.dispose();
      _invalidCoverAlbumIds.remove(id);
    }
    for (final Album album in widget.albums) {
      final DiscordCoverResolution? resolved = coverService?.resolveSync(
        albumId: album.id,
        albumTitle: album.title,
        artist: album.artist,
      );
      final String? existingManual = (resolved != null && resolved.isManual)
          ? resolved.largeImageKey
          : null;
      final TextEditingController? existing = _coverControllers[album.id];
      if (existing == null) {
        _coverControllers[album.id] = TextEditingController(
          text: existingManual ?? '',
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _discordIdController.dispose();
    _customShelfController.dispose();
    for (final TextEditingController ctrl in _coverControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  String _skinDisplayLabel(AlbumSkinId id, AppStrings strings) {
    return switch (id) {
      AlbumSkinId.deadwaxCore => strings.skinModeCoreDisabled,
      AlbumSkinId.nostalgiaUltra => ThemeEngine.nostalgiaUltra.displayName,
      AlbumSkinId.unreleasedMisc => ThemeEngine.unreleasedMisc.displayName,
      AlbumSkinId.endless => ThemeEngine.endless.displayName,
    };
  }

  Future<void> _handleSaveDiscordCover(Album album) async {
    final TextEditingController ctrl = _coverControllers[album.id]!;
    final String raw = ctrl.text.trim();
    final bool ok = await widget.onSaveDiscordCover(album.id, raw);
    if (!mounted) {
      return;
    }
    setState(() {
      if (ok) {
        _invalidCoverAlbumIds.remove(album.id);
      } else {
        _invalidCoverAlbumIds.add(album.id);
      }
    });
  }

  Future<void> _handleClearDiscordCover(Album album) async {
    _coverControllers[album.id]?.clear();
    await widget.onSaveDiscordCover(album.id, null);
    if (!mounted) {
      return;
    }
    setState(() {
      _invalidCoverAlbumIds.remove(album.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final DiscordRpcSnapshot discord = widget.discordSnapshot;

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.navSettings,
              style: tokens.display(),
            ),
            const SizedBox(height: 24),

            // 1. Customizable Album Section Name (`COLECCIÓN` / `ARCHIVO` / `BIBLIOTECA` / Custom)
            _SectionHeader(
              title: strings.settingsShelfNameTitle,
              tokens: tokens,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _ChoicePill(
                  key: const Key('shelf-preset-collection'),
                  label: strings.shelfPresetCollection,
                  selected:
                      widget.settings.shelfTitlePreset ==
                      ShelfTitlePreset.collection,
                  tokens: tokens,
                  onTap: () =>
                      widget.onChangeShelfPreset(ShelfTitlePreset.collection),
                ),
                _ChoicePill(
                  key: const Key('shelf-preset-archive'),
                  label: strings.shelfPresetArchive,
                  selected:
                      widget.settings.shelfTitlePreset ==
                      ShelfTitlePreset.archive,
                  tokens: tokens,
                  onTap: () =>
                      widget.onChangeShelfPreset(ShelfTitlePreset.archive),
                ),
                _ChoicePill(
                  key: const Key('shelf-preset-library'),
                  label: strings.shelfPresetLibrary,
                  selected:
                      widget.settings.shelfTitlePreset ==
                      ShelfTitlePreset.library,
                  tokens: tokens,
                  onTap: () =>
                      widget.onChangeShelfPreset(ShelfTitlePreset.library),
                ),
                _ChoicePill(
                  key: const Key('shelf-preset-custom'),
                  label: strings.shelfPresetCustom,
                  selected:
                      widget.settings.shelfTitlePreset ==
                      ShelfTitlePreset.custom,
                  tokens: tokens,
                  onTap: () =>
                      widget.onChangeShelfPreset(ShelfTitlePreset.custom),
                ),
              ],
            ),
            if (widget.settings.shelfTitlePreset ==
                ShelfTitlePreset.custom) ...<Widget>[
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('custom-shelf-title-input'),
                        controller: _customShelfController,
                        maxLength: AppSettings.maxCustomShelfTitleLength,
                        onSubmitted: widget.onApplyCustomShelfTitle,
                        style: tokens.mono(size: 12, color: tokens.inkPrimary),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: strings.customShelfHint,
                          hintStyle: tokens.mono(
                            size: 11,
                            color: tokens.inkMuted,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: tokens.bgSurface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(2),
                            ),
                            borderSide: BorderSide(
                              color: tokens.borderHairline,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(2),
                            ),
                            borderSide: BorderSide(color: tokens.inkSecondary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 38,
                      child: OutlinedButton(
                        key: const Key('apply-custom-shelf-button'),
                        onPressed: () => widget.onApplyCustomShelfTitle(
                          _customShelfController.text,
                        ),
                        style: OutlinedButton.styleFrom(
                          enabledMouseCursor: SystemMouseCursors.click,
                          foregroundColor: tokens.inkPrimary,
                          side: BorderSide(color: tokens.borderHairline),
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(2)),
                          ),
                        ),
                        child: Text(
                          strings.applyCustomShelfLabel,
                          style: tokens.mono(
                            size: 11,
                            color: tokens.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 28),
            Container(height: 1, color: tokens.borderHairline),
            const SizedBox(height: 24),

            // 1c. Theme Engine & Artisanal Skins (global toggle + per-album overrides)
            _SectionHeader(
              title: strings.settingsSkinsTitle,
              tokens: tokens,
            ),
            const SizedBox(height: 8),
            Text(
              strings.settingsSkinsSubtitle,
              style: tokens.ui(
                size: 12.5,
                color: tokens.inkSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        strings.artisanalSkinsGlobalToggleLabel,
                        style: tokens.ui(size: 14, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.artisanalSkinsGlobalToggleSubtitle,
                        style: tokens.ui(
                          size: 12,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const Key('global-artisanal-skins-switch'),
                  mouseCursor: SystemMouseCursors.click,
                  value: widget.settings.artisanalSkinsEnabled,
                  activeThumbColor: tokens.accentInverse,
                  activeTrackColor: tokens.accentPrimary,
                  inactiveThumbColor: tokens.inkSecondary,
                  inactiveTrackColor: tokens.bgElevated,
                  onChanged: widget.onToggleArtisanalSkins,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final AlbumSkinSpec spec in ThemeEngine.catalog.where(
                  (AlbumSkinSpec s) => s.id.isArtisanal,
                ))
                  _SettingsSkinChip(
                    spec: spec,
                    matchedAlbums: widget.albums
                        .where((Album a) => a.resolvedSkinId == spec.id)
                        .toList(),
                    tokens: tokens,
                    strings: strings,
                    onTap: () {
                      final List<Album> matches = widget.albums
                          .where((Album a) => a.resolvedSkinId == spec.id)
                          .toList();
                      if (spec.isImplemented && matches.isNotEmpty) {
                        widget.onOpenAlbum(matches.first);
                      } else {
                        widget.onOpenSkinsCatalog();
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 38,
              child: OutlinedButton.icon(
                key: const Key('settings-open-skins-catalog-button'),
                onPressed: widget.onOpenSkinsCatalog,
                style: OutlinedButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  foregroundColor: tokens.inkPrimary,
                  side: BorderSide(color: tokens.borderHairline),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                icon: const Icon(Icons.layers_outlined, size: 16),
                label: Text(
                  strings.openSkinsCatalogAction,
                  style: tokens.mono(
                    size: 11,
                    weight: FontWeight.w600,
                    color: tokens.inkPrimary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              strings.perAlbumSkinsHeader,
              style: tokens.mono(
                size: 10,
                weight: FontWeight.w600,
                color: tokens.inkMuted,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 8),
            if (widget.albums.isEmpty)
              Text(
                strings.perAlbumSkinsEmpty,
                style: tokens.ui(size: 12.5, color: tokens.inkMuted),
              )
            else
              Opacity(
                opacity: widget.settings.artisanalSkinsEnabled ? 1.0 : 0.55,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(height: 1, color: tokens.borderHairline),
                    for (final Album album in widget.albums)
                      _AlbumSkinOverrideRow(
                        key: ValueKey<String>('skin-override-row-${album.id}'),
                        album: album,
                        tokens: tokens,
                        strings: strings,
                        skinDisplayLabel: (AlbumSkinId id) =>
                            _skinDisplayLabel(id, strings),
                        onChanged: (AlbumSkinId? chosen) =>
                            widget.onSetAlbumSkinOverride(album.id, chosen),
                      ),
                  ],
                ),
              ),

            const SizedBox(height: 28),
            Container(height: 1, color: tokens.borderHairline),
            const SizedBox(height: 24),

            // 2. Bilingual Language Selector (EN / ES)
            _SectionHeader(
              title: strings.settingsLanguageTitle,
              tokens: tokens,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _ChoicePill(
                  key: const Key('settings-locale-en'),
                  label: strings.languageEnglishLabel,
                  selected: widget.activeLocale == AppLocale.en,
                  tokens: tokens,
                  onTap: () => widget.onChangeLocale(AppLocale.en),
                ),
                _ChoicePill(
                  key: const Key('settings-locale-es'),
                  label: strings.languageSpanishLabel,
                  selected: widget.activeLocale == AppLocale.es,
                  tokens: tokens,
                  onTap: () => widget.onChangeLocale(AppLocale.es),
                ),
              ],
            ),

            if (widget.isDesktopPlatform) ...<Widget>[
              const SizedBox(height: 28),
              Container(height: 1, color: tokens.borderHairline),
              const SizedBox(height: 24),

              // 3. Windows Desktop System Tray & Keyboard Shortcuts
              _SectionHeader(
                title: strings.settingsDesktopTitle,
                tokens: tokens,
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.settings.closeToTray
                              ? strings.closeToTrayLabel
                              : strings.closeToTrayDisabledLabel,
                          style: tokens.ui(size: 14, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.settings.closeToTray
                              ? strings.closeToTraySubtitle
                              : strings.closeToTrayDisabledSubtitle,
                          style: tokens.ui(
                            size: 12,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('close-to-tray-switch'),
                    mouseCursor: SystemMouseCursors.click,
                    value: widget.settings.closeToTray,
                    activeThumbColor: tokens.accentInverse,
                    activeTrackColor: tokens.accentPrimary,
                    inactiveThumbColor: tokens.inkSecondary,
                    inactiveTrackColor: tokens.bgElevated,
                    onChanged: widget.onChangeCloseToTray,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('hide-to-tray-now-button'),
                onPressed: widget.onHideToTrayNow,
                style: OutlinedButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  foregroundColor: tokens.inkPrimary,
                  side: BorderSide(color: tokens.borderHairline),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                icon: const Icon(Icons.vertical_align_bottom, size: 16),
                label: Text(
                  strings.hideToTrayNow,
                  style: tokens.mono(size: 11, color: tokens.inkPrimary),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.desktopShortcutLabel,
                          style: tokens.ui(size: 14, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.desktopShortcutSubtitle,
                          style: tokens.ui(
                            size: 12,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('desktop-shortcut-switch'),
                    mouseCursor: SystemMouseCursors.click,
                    value: widget.desktopIntegration.hasDesktopShortcut,
                    activeThumbColor: tokens.accentInverse,
                    activeTrackColor: tokens.accentPrimary,
                    inactiveThumbColor: tokens.inkSecondary,
                    inactiveTrackColor: tokens.bgElevated,
                    onChanged: widget.onToggleDesktopShortcut,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.startMenuShortcutLabel,
                          style: tokens.ui(size: 14, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.startMenuShortcutSubtitle,
                          style: tokens.ui(
                            size: 12,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('start-menu-shortcut-switch'),
                    mouseCursor: SystemMouseCursors.click,
                    value: widget.desktopIntegration.hasStartMenuShortcut,
                    activeThumbColor: tokens.accentInverse,
                    activeTrackColor: tokens.accentPrimary,
                    inactiveThumbColor: tokens.inkSecondary,
                    inactiveTrackColor: tokens.bgElevated,
                    onChanged: widget.onToggleStartMenuShortcut,
                  ),
                ],
              ),
              if (widget.desktopIntegration.installDir.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            strings.installLocationLabel,
                            style: tokens.mono(
                              size: 10,
                              color: tokens.inkMuted,
                              letterSpacing: 0.9,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.desktopIntegration.installDir,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.mono(
                              size: 11.5,
                              color: tokens.inkSecondary,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      key: const Key('open-install-dir-button'),
                      onPressed: widget.onOpenInstallDirectory,
                      style: OutlinedButton.styleFrom(
                        enabledMouseCursor: SystemMouseCursors.click,
                        foregroundColor: tokens.inkPrimary,
                        side: BorderSide(color: tokens.borderHairline),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                        ),
                      ),
                      icon: const Icon(Icons.folder_open_outlined, size: 15),
                      label: Text(
                        strings.openInstallFolderAction,
                        style: tokens.mono(size: 10.5, color: tokens.inkPrimary),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Text(
                strings.shortcutsSummary,
                style: tokens.mono(
                  size: 11,
                  color: tokens.inkMuted,
                  height: 1.45,
                  letterSpacing: 0.3,
                ),
              ),
            ],

            const SizedBox(height: 28),
            Container(height: 1, color: tokens.borderHairline),
            const SizedBox(height: 24),

            // 4. Discord Rich Presence
            Row(
              children: <Widget>[
                Expanded(
                  child: _SectionHeader(
                    title: strings.discordSectionTitle,
                    tokens: tokens,
                  ),
                ),
                Text(
                  _discordStatusLabel(discord.status, strings),
                  style: tokens.mono(
                    size: 10,
                    color: _discordStatusColor(discord.status, tokens),
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (discord.status == DiscordRpcStatus.unsupportedPlatform)
              Text(
                strings.discordAndroidNote,
                style: tokens.ui(size: 13, color: tokens.inkSecondary),
              )
            else ...<Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    strings.discordEnabledLabel,
                    style: tokens.mono(size: 12, color: tokens.inkPrimary),
                  ),
                  Switch(
                    key: const Key('discord-enabled-switch'),
                    mouseCursor: SystemMouseCursors.click,
                    value: discord.enabled,
                    activeThumbColor: tokens.accentInverse,
                    activeTrackColor: tokens.accentPrimary,
                    inactiveThumbColor: tokens.inkSecondary,
                    inactiveTrackColor: tokens.bgElevated,
                    onChanged: widget.onToggleDiscordEnabled,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('discord-app-id-input'),
                      controller: _discordIdController,
                      onSubmitted: widget.onApplyDiscordAppId,
                      style: tokens.mono(size: 12, color: tokens.inkPrimary),
                      decoration: InputDecoration(
                        hintText: strings.discordAppIdHint,
                        hintStyle: tokens.mono(
                          size: 11,
                          color: tokens.inkMuted,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: tokens.bgSurface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(2),
                          ),
                          borderSide: BorderSide(color: tokens.borderHairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(2),
                          ),
                          borderSide: BorderSide(color: tokens.inkSecondary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton(
                      key: const Key('apply-discord-id-button'),
                      onPressed: () =>
                          widget.onApplyDiscordAppId(_discordIdController.text),
                      style: OutlinedButton.styleFrom(
                        enabledMouseCursor: SystemMouseCursors.click,
                        foregroundColor: tokens.inkPrimary,
                        side: BorderSide(color: tokens.borderHairline),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                        ),
                      ),
                      child: Text(
                        strings.applyAppId,
                        style: tokens.mono(size: 11, color: tokens.inkPrimary),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                strings.discordIdlePolicyNote,
                style: tokens.ui(size: 12, color: tokens.inkSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  OutlinedButton(
                    onPressed:
                        discord.enabled &&
                            discord.clientIdConfigured &&
                            widget.playbackSnapshot.isPlaying
                        ? widget.onDiscordManualSync
                        : null,
                    style: OutlinedButton.styleFrom(
                      enabledMouseCursor: SystemMouseCursors.click,
                      foregroundColor: tokens.inkPrimary,
                      disabledForegroundColor: tokens.inkMuted,
                      side: BorderSide(color: tokens.borderHairline),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                    child: Text(
                      strings.syncPresence,
                      style: tokens.mono(size: 11),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: discord.status == DiscordRpcStatus.connected
                        ? widget.onDiscordClear
                        : null,
                    style: OutlinedButton.styleFrom(
                      enabledMouseCursor: SystemMouseCursors.click,
                      foregroundColor: tokens.inkPrimary,
                      disabledForegroundColor: tokens.inkMuted,
                      side: BorderSide(color: tokens.borderHairline),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                    child: Text(
                      strings.clearPresence,
                      style: tokens.mono(size: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'PIPE: ${discord.pipeName ?? 'NONE'} · ${discord.lastEventMessage ?? ''}',
                style: tokens.mono(
                  size: 10,
                  color: tokens.inkMuted,
                  letterSpacing: 0.3,
                ),
              ),
              if (widget.discordCoverService != null) ...<Widget>[
                const SizedBox(height: 20),
                Container(height: 1, color: tokens.borderHairline),
                const SizedBox(height: 16),
                Text(
                  strings.discordCustomCoversTitle,
                  style: tokens.mono(
                    size: 10,
                    weight: FontWeight.w600,
                    color: tokens.inkMuted,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.discordCustomCoversSubtitle,
                  style: tokens.ui(
                    size: 12,
                    color: tokens.inkSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                if (widget.albums.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(height: 1, color: tokens.borderHairline),
                      for (final Album album in widget.albums)
                        _DiscordAlbumCoverRow(
                          key: ValueKey<String>(
                            'discord-cover-row-${album.id}',
                          ),
                          album: album,
                          controller: _coverControllers[album.id]!,
                          resolution: widget.discordCoverService!.resolveSync(
                            albumId: album.id,
                            albumTitle: album.title,
                            artist: album.artist,
                          ),
                          hasError: _invalidCoverAlbumIds.contains(album.id),
                          tokens: tokens,
                          strings: strings,
                          onSave: () => _handleSaveDiscordCover(album),
                          onClear: () => _handleClearDiscordCover(album),
                        ),
                    ],
                  ),
              ],
            ],
            const SizedBox(height: 28),
            Container(height: 1, color: tokens.borderHairline),
            const SizedBox(height: 24),

            // 5. Third-Party Licenses & Legal Attributions
            _SectionHeader(
              title: strings.licensesSectionTitle,
              tokens: tokens,
            ),
            const SizedBox(height: 8),
            Text(
              strings.licensesSectionSubtitle,
              style: tokens.ui(
                size: 12.5,
                color: tokens.inkSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const Key('open-licenses-button'),
                onPressed: () => _showThirdPartyLicensesDialog(
                  context: context,
                  tokens: tokens,
                  strings: strings,
                ),
                style: OutlinedButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  foregroundColor: tokens.inkPrimary,
                  side: BorderSide(color: tokens.borderHairline),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                icon: const Icon(Icons.description_outlined, size: 15),
                label: Text(
                  strings.openLicensesAction,
                  style: tokens.mono(size: 10.5, color: tokens.inkPrimary),
                ),
              ),
            ),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  Future<void> _showThirdPartyLicensesDialog({
    required BuildContext context,
    required DeadwaxTokens tokens,
    required AppStrings strings,
  }) {
    const List<({String name, String license, String detail})> entries =
        <({String name, String license, String detail})>[
          (
            name: 'libmpv (mpv) & FFmpeg',
            license: 'LGPL-2.1-or-later / LGPL-3.0',
            detail:
                'Audio-only native libraries bundled dynamically via media_kit_libs_audio (libmpv-2.dll / libmpv.so). Source & build recipes: github.com/mpv-player/mpv, ffmpeg.org, github.com/media-kit/libmpv-win32-audio-build & libmpv-android-audio-build.',
          ),
          (
            name: 'media_kit · audio_service · audio_session · file_picker',
            license: 'MIT License',
            detail:
                'Cross-platform Dart/Flutter plugins for playback, background audio, and folder selection.',
          ),
          (
            name: 'Flutter SDK · Dart ffi · path',
            license: 'BSD 3-Clause License',
            detail: 'UI toolkit, rendering engine, and core Dart packages.',
          ),
          (
            name: 'Syne · DM Sans · JetBrains Mono · Caprasimo · IBM Plex Mono · Jost',
            license: 'SIL Open Font License 1.1',
            detail:
                'Bundled offline typography with full OFL texts included in assets/fonts/.',
          ),
        ];

    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: tokens.bgSurface,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(2)),
            side: BorderSide(color: tokens.borderHairline),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 540),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    strings.licensesDialogTitle,
                    style: tokens.mono(
                      size: 11,
                      weight: FontWeight.w600,
                      color: tokens.inkPrimary,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(height: 1, color: tokens.borderHairline),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (final entry in entries) ...<Widget>[
                            Text(
                              entry.name,
                              style: tokens.ui(
                                size: 13,
                                weight: FontWeight.w600,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.license,
                              style: tokens.mono(
                                size: 10,
                                color: tokens.stateLive,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              entry.detail,
                              style: tokens.ui(
                                size: 12,
                                color: tokens.inkSecondary,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(height: 1, color: tokens.borderHairline),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: OutlinedButton.styleFrom(
                        enabledMouseCursor: SystemMouseCursors.click,
                        foregroundColor: tokens.inkPrimary,
                        side: BorderSide(color: tokens.borderHairline),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                        ),
                      ),
                      child: Text(
                        strings.licensesCloseAction,
                        style: tokens.mono(size: 10.5, color: tokens.inkPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _discordStatusLabel(DiscordRpcStatus status, AppStrings s) {
    return switch (status) {
      DiscordRpcStatus.connected => s.discordConnected,
      DiscordRpcStatus.connecting => s.discordConnecting,
      DiscordRpcStatus.disconnected => s.discordDisconnected,
      DiscordRpcStatus.disabled => s.discordDisabled,
      DiscordRpcStatus.missingClientId => s.discordMissingAppId,
      DiscordRpcStatus.unsupportedPlatform => s.discordUnsupported,
    };
  }

  Color _discordStatusColor(DiscordRpcStatus status, DeadwaxTokens t) {
    return switch (status) {
      DiscordRpcStatus.connected => t.stateLive,
      DiscordRpcStatus.connecting ||
      DiscordRpcStatus.missingClientId => t.stateWarn,
      DiscordRpcStatus.disconnected ||
      DiscordRpcStatus.disabled ||
      DiscordRpcStatus.unsupportedPlatform => t.inkMuted,
    };
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.tokens,
  });

  final String title;
  final DeadwaxTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: tokens.mono(
        size: 11,
        weight: FontWeight.w600,
        color: tokens.inkSecondary,
        letterSpacing: 1.3,
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.tokens,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final DeadwaxTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? tokens.accentPrimary : tokens.bgSurface,
          border: Border.all(
            color: selected ? tokens.accentPrimary : tokens.borderHairline,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        child: Text(
          label,
          style: tokens.mono(
            size: 11,
            weight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.accentInverse : tokens.inkPrimary,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}

class _SettingsSkinChip extends StatelessWidget {
  const _SettingsSkinChip({
    required this.spec,
    required this.matchedAlbums,
    required this.tokens,
    required this.strings,
    required this.onTap,
  });

  final AlbumSkinSpec spec;
  final List<Album> matchedAlbums;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color dotColor = spec.previewSwatches.length >= 3
        ? spec.previewSwatches[2]
        : tokens.inkSecondary;
    final String status = !spec.isImplemented
        ? strings.skinStatusComingSoon
        : (matchedAlbums.isNotEmpty
              ? '${matchedAlbums.length}'
              : strings.skinStatusAvailable);

    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: tokens.bgSurface,
          border: Border.all(color: tokens.borderHairline),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                border: Border.all(color: tokens.borderHairline),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                spec.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.mono(
                  size: 11,
                  weight: FontWeight.w600,
                  color: tokens.inkPrimary,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.mono(
                size: 9.5,
                color: spec.isImplemented && matchedAlbums.isNotEmpty
                    ? tokens.stateLive
                    : tokens.inkMuted,
                letterSpacing: 0.7,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumSkinOverrideRow extends StatelessWidget {
  const _AlbumSkinOverrideRow({
    required this.album,
    required this.tokens,
    required this.strings,
    required this.skinDisplayLabel,
    required this.onChanged,
    super.key,
  });

  final Album album;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final String Function(AlbumSkinId id) skinDisplayLabel;
  final Future<void> Function(AlbumSkinId? skinId) onChanged;

  static const String _autoValue = '__auto__';

  @override
  Widget build(BuildContext context) {
    final String currentValue = album.isSkinOverridden
        ? album.resolvedSkinId.id
        : _autoValue;
    final AlbumSkinId autoDetected = SkinResolver.detectAutomaticSkin(
      albumTitle: album.title,
      artist: album.artist,
    );
    final String autoLabel = autoDetected.isArtisanal
        ? '${strings.skinModeAutomatic} (${ThemeEngine.specForId(autoDetected).displayName})'
        : strings.skinModeAutomatic;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool compact = constraints.maxWidth < 520;
          final Widget titleCol = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    album.catalogNumber ?? 'DW-000',
                    style: tokens.mono(
                      size: 9.5,
                      color: tokens.inkMuted,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: album.isSkinOverridden
                            ? tokens.inkPrimary.withValues(alpha: 0.45)
                            : tokens.borderHairline,
                      ),
                    ),
                    child: Text(
                      album.isSkinOverridden
                          ? strings.skinManualOverrideBadge
                          : strings.skinAutoBadge,
                      style: tokens.mono(
                        size: 8.5,
                        color: album.isSkinOverridden
                            ? tokens.inkPrimary
                            : tokens.inkMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                album.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.ui(
                  size: 13.5,
                  weight: FontWeight.w600,
                  color: tokens.inkPrimary,
                ),
              ),
              if (album.artist.trim().isNotEmpty)
                Text(
                  album.artist.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.ui(size: 12, color: tokens.inkSecondary),
                ),
            ],
          );

          final Widget selector = Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: tokens.bgSurface,
              border: Border.all(color: tokens.borderHairline),
              borderRadius: const BorderRadius.all(Radius.circular(2)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: ValueKey<String>('skin-override-dropdown-${album.id}'),
                value: currentValue,
                isExpanded: true,
                dropdownColor: tokens.bgSurface,
                iconEnabledColor: tokens.inkSecondary,
                style: tokens.mono(size: 11, color: tokens.inkPrimary),
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: _autoValue,
                    child: Text(
                      autoLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.mono(size: 11, color: tokens.inkPrimary),
                    ),
                  ),
                  for (final AlbumSkinId skinId in AlbumSkinId.values)
                    DropdownMenuItem<String>(
                      value: skinId.id,
                      child: Text(
                        skinDisplayLabel(skinId),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.mono(size: 11, color: tokens.inkPrimary),
                      ),
                    ),
                ],
                onChanged: (String? next) {
                  if (next == null) {
                    return;
                  }
                  if (next == _autoValue) {
                    onChanged(null);
                  } else {
                    final AlbumSkinId? parsed = AlbumSkinId.fromId(next);
                    if (parsed != null) {
                      onChanged(parsed);
                    }
                  }
                },
              ),
            ),
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                titleCol,
                const SizedBox(height: 8),
                selector,
              ],
            );
          }

          return Row(
            children: <Widget>[
              Expanded(child: titleCol),
              const SizedBox(width: 14),
              SizedBox(
                width: 250,
                child: selector,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DiscordAlbumCoverRow extends StatelessWidget {
  const _DiscordAlbumCoverRow({
    required this.album,
    required this.controller,
    required this.resolution,
    required this.hasError,
    required this.tokens,
    required this.strings,
    required this.onSave,
    required this.onClear,
    super.key,
  });

  final Album album;
  final TextEditingController controller;
  final DiscordCoverResolution resolution;
  final bool hasError;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final VoidCallback onSave;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final String sourceLabel = switch (resolution.source) {
      DiscordCoverSource.manual => strings.discordCoverSourceManual,
      DiscordCoverSource.coverArtArchive => strings.discordCoverSourceArchive,
      DiscordCoverSource.fallback => strings.discordCoverSourceFallback,
    };
    final Color sourceColor = switch (resolution.source) {
      DiscordCoverSource.manual => tokens.stateLive,
      DiscordCoverSource.coverArtArchive => tokens.inkPrimary,
      DiscordCoverSource.fallback => tokens.inkMuted,
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${album.catalogNumber ?? 'DW-000'} · ${album.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.ui(
                    size: 13,
                    weight: FontWeight.w600,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: sourceColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  sourceLabel,
                  style: tokens.mono(
                    size: 8.5,
                    weight: FontWeight.w600,
                    color: sourceColor,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: ValueKey<String>('discord-cover-input-${album.id}'),
                  controller: controller,
                  onSubmitted: (_) => onSave(),
                  style: tokens.mono(size: 11, color: tokens.inkPrimary),
                  decoration: InputDecoration(
                    hintText: strings.discordCoverUrlHint,
                    hintStyle: tokens.mono(size: 10.5, color: tokens.inkMuted),
                    isDense: true,
                    filled: true,
                    fillColor: tokens.bgSurface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                      borderSide: BorderSide(
                        color: hasError
                            ? tokens.stateWarn
                            : tokens.borderHairline,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                      borderSide: BorderSide(
                        color: hasError
                            ? tokens.stateWarn
                            : tokens.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 36,
                child: OutlinedButton(
                  key: ValueKey<String>('discord-cover-save-${album.id}'),
                  onPressed: onSave,
                  style: OutlinedButton.styleFrom(
                    enabledMouseCursor: SystemMouseCursors.click,
                    foregroundColor: tokens.inkPrimary,
                    side: BorderSide(color: tokens.borderHairline),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                  child: Text(
                    strings.discordCoverSaveAction,
                    style: tokens.mono(size: 10.5, color: tokens.inkPrimary),
                  ),
                ),
              ),
              if (resolution.isManual || controller.text.trim().isNotEmpty) ...<Widget>[
                const SizedBox(width: 6),
                SizedBox(
                  height: 36,
                  child: OutlinedButton(
                    key: ValueKey<String>('discord-cover-clear-${album.id}'),
                    onPressed: onClear,
                    style: OutlinedButton.styleFrom(
                      enabledMouseCursor: SystemMouseCursors.click,
                      foregroundColor: tokens.inkSecondary,
                      side: BorderSide(color: tokens.borderHairline),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                    child: Text(
                      strings.discordCoverClearAction,
                      style: tokens.mono(
                        size: 10.5,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (hasError) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              strings.discordCoverInvalidNotice,
              style: tokens.mono(size: 10, color: tokens.stateWarn),
            ),
          ],
        ],
      ),
    );
  }
}
