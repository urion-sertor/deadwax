import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../services/services.dart';
import '../theme/deadwax_tokens.dart';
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

/// Settings view covering Theme Mode (*Obsidiana* / *Papel Algodón*),
/// Customizable Album Section Name (`COLECCIÓN` / `ARCHIVO` / `BIBLIOTECA` / Custom),
/// Instant Bilingual Switch (`EN / ES`), Windows System Tray & Shortcuts,
/// and Discord Rich Presence.
class SettingsView extends StatefulWidget {
  const SettingsView({
    required this.settings,
    required this.activeLocale,
    required this.isDesktopPlatform,
    required this.discordSnapshot,
    required this.playbackSnapshot,
    required this.tokens,
    required this.strings,
    required this.onChangeThemeMode,
    required this.onChangeShelfPreset,
    required this.onApplyCustomShelfTitle,
    required this.onChangeLocale,
    required this.onChangeCloseToTray,
    required this.onHideToTrayNow,
    required this.onToggleDiscordEnabled,
    required this.onApplyDiscordAppId,
    required this.onDiscordManualSync,
    required this.onDiscordClear,
    super.key,
  });

  final AppSettings settings;
  final AppLocale activeLocale;
  final bool isDesktopPlatform;
  final DiscordRpcSnapshot discordSnapshot;
  final PlaybackSnapshot playbackSnapshot;
  final DeadwaxTokens tokens;
  final AppStrings strings;
  final ValueChanged<DeadwaxThemeMode> onChangeThemeMode;
  final ValueChanged<ShelfTitlePreset> onChangeShelfPreset;
  final ValueChanged<String> onApplyCustomShelfTitle;
  final ValueChanged<AppLocale> onChangeLocale;
  final ValueChanged<bool> onChangeCloseToTray;
  final VoidCallback onHideToTrayNow;
  final ValueChanged<bool> onToggleDiscordEnabled;
  final ValueChanged<String> onApplyDiscordAppId;
  final VoidCallback onDiscordManualSync;
  final VoidCallback onDiscordClear;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  late final TextEditingController _discordIdController;
  late final TextEditingController _customShelfController;

  @override
  void initState() {
    super.initState();
    _discordIdController = TextEditingController(
      text: widget.settings.discordAppId ?? '',
    );
    _customShelfController = TextEditingController(
      text: widget.settings.customShelfTitle ?? '',
    );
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
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _discordIdController.dispose();
    _customShelfController.dispose();
    super.dispose();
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

            // 1. Appearance: Obsidiana vs Papel Algodón
            _SectionHeader(
              title: strings.settingsAppearanceTitle,
              tokens: tokens,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _ChoicePill(
                  key: const Key('theme-obsidian-button'),
                  label: strings.themeObsidianLabel,
                  selected:
                      widget.settings.themeMode == DeadwaxThemeMode.obsidian,
                  tokens: tokens,
                  onTap: () =>
                      widget.onChangeThemeMode(DeadwaxThemeMode.obsidian),
                ),
                _ChoicePill(
                  key: const Key('theme-cotton-paper-button'),
                  label: strings.themeCottonPaperLabel,
                  selected:
                      widget.settings.themeMode == DeadwaxThemeMode.cottonPaper,
                  tokens: tokens,
                  onTap: () =>
                      widget.onChangeThemeMode(DeadwaxThemeMode.cottonPaper),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // 1b. Customizable Album Section Name (`COLECCIÓN` / `ARCHIVO` / `BIBLIOTECA` / Custom)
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
                          strings.closeToTrayLabel,
                          style: tokens.ui(size: 14, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.closeToTraySubtitle,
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
            ],
            const SizedBox(height: 36),
          ],
        ),
      ),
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
