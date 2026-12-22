import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../services/services.dart';
import '../theme/deadwax_tokens.dart';

/// Slice 1 Walking Skeleton verifying native audio (`media_kit` + `audio_service`)
/// and Windows Discord Rich Presence (`\\.\pipe\discord-ipc-0`).
class WalkingSkeletonScreen extends StatefulWidget {
  const WalkingSkeletonScreen({
    required this.audioController,
    required this.discordController,
    required this.isDesktopPlatform,
    required this.platformSummary,
    required this.initialLocale,
    required this.onPickAudioFile,
    this.initialDiscordClientId,
    super.key,
  });

  final AudioEngineController audioController;
  final DiscordRpcController discordController;
  final bool isDesktopPlatform;
  final String platformSummary;
  final AppLocale initialLocale;
  final Future<String?> Function() onPickAudioFile;
  final String? initialDiscordClientId;

  @override
  State<WalkingSkeletonScreen> createState() => _WalkingSkeletonScreenState();
}

class _WalkingSkeletonScreenState extends State<WalkingSkeletonScreen> {
  static const DeadwaxTokens _tokens = DeadwaxTokens.obsidian;

  late AppLocale _locale;
  late PlaybackSnapshot _playback;
  late DiscordRpcSnapshot _discord;

  late final TextEditingController _pathController;
  late final TextEditingController _clientIdController;

  StreamSubscription<PlaybackSnapshot>? _playbackSub;
  StreamSubscription<DiscordRpcSnapshot>? _discordSub;
  double? _draggingSeekMs;

  @override
  void initState() {
    super.initState();
    _locale = widget.initialLocale;
    _playback = widget.audioController.currentSnapshot;
    _discord = widget.discordController.currentSnapshot;
    _pathController = TextEditingController();
    _clientIdController = TextEditingController(
      text: widget.initialDiscordClientId ?? '',
    );

    _playbackSub = widget.audioController.snapshotStream.listen((
      PlaybackSnapshot snapshot,
    ) {
      if (!mounted) {
        return;
      }
      setState(() {
        _playback = snapshot;
      });
      unawaited(widget.discordController.syncPlayback(snapshot));
    });

    _discordSub = widget.discordController.snapshotStream.listen((
      DiscordRpcSnapshot snapshot,
    ) {
      if (!mounted) {
        return;
      }
      setState(() {
        _discord = snapshot;
      });
    });
  }

  @override
  void dispose() {
    unawaited(_playbackSub?.cancel());
    unawaited(_discordSub?.cancel());
    _pathController.dispose();
    _clientIdController.dispose();
    super.dispose();
  }

  AppStrings get _strings => AppStrings.of(_locale);

  void _toggleLocale() {
    setState(() {
      _locale = _locale == AppLocale.en ? AppLocale.es : AppLocale.en;
    });
  }

  Future<void> _handlePickFile() async {
    final String? selectedPath = await widget.onPickAudioFile();
    if (selectedPath == null || selectedPath.trim().isEmpty) {
      return;
    }
    _pathController.text = selectedPath;
    await _loadFilePath(selectedPath);
  }

  Future<void> _loadFilePath(String rawPath) async {
    final String trimmed = rawPath.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final AudioTrack track = AudioTrack.fromFilePath(trimmed);
    await widget.audioController.loadAndPlay(track);
  }

  Future<void> _restartCurrentTrack() async {
    if (!_playback.hasTrack) {
      return;
    }
    await widget.audioController.seek(Duration.zero);
  }

  Future<void> _applyDiscordAppId() async {
    await widget.discordController.setClientId(_clientIdController.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _tokens.bgCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWide = constraints.maxWidth >= 900;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildHeader(),
                Container(height: 1, color: _tokens.borderHairline),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 36 : 16,
                      vertical: isWide ? 32 : 20,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    flex: 6,
                                    child: _buildAudioSection(),
                                  ),
                                  const SizedBox(width: 32),
                                  Container(
                                    width: 1,
                                    height: 460,
                                    color: _tokens.borderHairline,
                                  ),
                                  const SizedBox(width: 32),
                                  Expanded(
                                    flex: 5,
                                    child: _buildDiscordSection(),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _buildAudioSection(),
                                  const SizedBox(height: 28),
                                  Container(
                                    height: 1,
                                    color: _tokens.borderHairline,
                                  ),
                                  const SizedBox(height: 28),
                                  _buildDiscordSection(),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      color: _tokens.bgSurface,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                _strings.appTitle,
                style: TextStyle(
                  color: _tokens.inkPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                ),
              ),
              Text(
                _strings.sliceBadge,
                style: DeadwaxTokens.monoBase.copyWith(
                  color: _tokens.inkMuted,
                  fontSize: 11,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _StatusTag(
                label: widget.platformSummary,
                dotColor: _tokens.stateLive,
              ),
              OutlinedButton(
                key: const Key('locale-toggle-button'),
                onPressed: _toggleLocale,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _tokens.inkPrimary,
                  side: BorderSide(color: _tokens.borderHairline),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                  minimumSize: const Size(52, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(
                  _locale.code,
                  style: DeadwaxTokens.monoBase.copyWith(
                    color: _tokens.inkPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAudioSection() {
    final AudioTrack? track = _playback.track;
    final double maxDurationMs =
        _playback.durationMs > 0 ? _playback.durationMs.toDouble() : 1.0;
    final double displayPosMs = (_draggingSeekMs ?? _playback.positionMs.toDouble())
        .clamp(0.0, maxDurationMs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _strings.audioSectionTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DeadwaxTokens.monoBase.copyWith(
                  color: _tokens.inkSecondary,
                  fontSize: 11,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _StatusTag(
              label: _playbackStatusLabel(_playback.status),
              dotColor: _playbackStatusColor(_playback.status),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 44,
          child: FilledButton.icon(
            key: const Key('pick-audio-button'),
            onPressed: _handlePickFile,
            style: FilledButton.styleFrom(
              backgroundColor: _tokens.accentPrimary,
              foregroundColor: _tokens.accentInverse,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
            ),
            icon: const Icon(Icons.folder_open_outlined, size: 18),
            label: Text(
              _strings.pickAudioFile,
              style: DeadwaxTokens.monoBase.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.9,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('audio-path-input'),
                controller: _pathController,
                onSubmitted: _loadFilePath,
                style: DeadwaxTokens.monoBase.copyWith(
                  color: _tokens.inkPrimary,
                  fontSize: 12,
                ),
                decoration: _inputDecoration(_strings.pathHint),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 42,
              child: OutlinedButton(
                key: const Key('load-path-button'),
                onPressed: () => _loadFilePath(_pathController.text),
                style: _outlinedButtonStyle(),
                child: Text(
                  _strings.loadPath,
                  style: DeadwaxTokens.monoBase.copyWith(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _tokens.bgSurface,
            border: Border.all(color: _tokens.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    track?.formatLabel ?? 'NO MEDIA',
                    style: DeadwaxTokens.monoBase.copyWith(
                      color: _tokens.inkMuted,
                      fontSize: 11,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'LIBMPV',
                    style: DeadwaxTokens.monoBase.copyWith(
                      color: _tokens.inkMuted,
                      fontSize: 11,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                track?.title ?? _strings.noTrackLoaded,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _tokens.inkPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                track != null
                    ? _formatTrackSubtitle(track)
                    : _strings.selectLocalTrackHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _tokens.inkSecondary,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: 2,
                  activeTrackColor: _tokens.accentPrimary,
                  inactiveTrackColor: _tokens.borderHairline,
                  thumbColor: _tokens.accentPrimary,
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 5,
                  ),
                ),
                child: Slider(
                  value: displayPosMs,
                  max: maxDurationMs,
                  onChanged: _playback.durationMs > 0
                      ? (double value) {
                          setState(() {
                            _draggingSeekMs = value;
                          });
                        }
                      : null,
                  onChangeEnd: _playback.durationMs > 0
                      ? (double value) async {
                          setState(() {
                            _draggingSeekMs = null;
                          });
                          await widget.audioController.seek(
                            Duration(milliseconds: value.round()),
                          );
                        }
                      : null,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    formatDurationMs(displayPosMs.round()),
                    style: DeadwaxTokens.monoBase.copyWith(
                      color: _tokens.inkSecondary,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    formatDurationMs(_playback.durationMs),
                    style: DeadwaxTokens.monoBase.copyWith(
                      color: _tokens.inkMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  IconButton(
                    tooltip: _strings.previousTrackTooltip,
                    onPressed:
                        _playback.hasTrack ? _restartCurrentTrack : null,
                    icon: const Icon(Icons.skip_previous, size: 24),
                    color: _tokens.inkPrimary,
                    disabledColor: _tokens.inkMuted,
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: FilledButton(
                      key: const Key('play-pause-button'),
                      onPressed: _playback.hasTrack
                          ? () => widget.audioController.togglePlayPause()
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _tokens.accentPrimary,
                        foregroundColor: _tokens.accentInverse,
                        disabledBackgroundColor: _tokens.bgElevated,
                        disabledForegroundColor: _tokens.inkMuted,
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(),
                      ),
                      child: Icon(
                        _playback.isPlaying ? Icons.pause : Icons.play_arrow,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    tooltip: _strings.nextTrackTooltip,
                    onPressed: null,
                    icon: const Icon(Icons.skip_next, size: 24),
                    color: _tokens.inkPrimary,
                    disabledColor: _tokens.inkMuted,
                  ),
                ],
              ),
              if (widget.isDesktopPlatform) ...<Widget>[
                const SizedBox(height: 14),
                Container(height: 1, color: _tokens.borderHairline),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Text(
                      _strings.volumeLabel,
                      style: DeadwaxTokens.monoBase.copyWith(
                        color: _tokens.inkMuted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 2,
                          activeTrackColor: _tokens.inkSecondary,
                          inactiveTrackColor: _tokens.borderHairline,
                          thumbColor: _tokens.inkPrimary,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 4,
                          ),
                        ),
                        child: Slider(
                          value: _playback.volume.clamp(0.0, 1.0),
                          onChanged: (double value) {
                            unawaited(widget.audioController.setVolume(value));
                          },
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 42,
                      child: Text(
                        '${(_playback.volume * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: DeadwaxTokens.monoBase.copyWith(
                          color: _tokens.inkSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (_playback.errorMessage != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _tokens.bgSurface,
              border: Border.all(color: _tokens.stateError),
            ),
            child: Text(
              _playback.errorMessage!,
              style: DeadwaxTokens.monoBase.copyWith(
                color: _tokens.stateError,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDiscordSection() {
    final bool supported =
        _discord.status != DiscordRpcStatus.unsupportedPlatform;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _strings.discordSectionTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DeadwaxTokens.monoBase.copyWith(
                  color: _tokens.inkSecondary,
                  fontSize: 11,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _StatusTag(
              label: _discordStatusLabel(_discord.status),
              dotColor: _discordStatusColor(_discord.status),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (!supported)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _tokens.bgSurface,
              border: Border.all(color: _tokens.borderHairline),
            ),
            child: Text(
              _strings.discordAndroidNote,
              style: TextStyle(
                color: _tokens.inkSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          )
        else ...<Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _tokens.bgSurface,
              border: Border.all(color: _tokens.borderHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      _strings.discordEnabledLabel,
                      style: DeadwaxTokens.monoBase.copyWith(
                        color: _tokens.inkPrimary,
                        fontSize: 12,
                      ),
                    ),
                    Switch(
                      key: const Key('discord-enabled-switch'),
                      value: _discord.enabled,
                      activeThumbColor: _tokens.accentInverse,
                      activeTrackColor: _tokens.accentPrimary,
                      inactiveThumbColor: _tokens.inkSecondary,
                      inactiveTrackColor: _tokens.bgElevated,
                      onChanged: (bool value) {
                        unawaited(widget.discordController.setEnabled(value));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _strings.discordAppIdLabel,
                  style: DeadwaxTokens.monoBase.copyWith(
                    color: _tokens.inkMuted,
                    fontSize: 10,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('discord-app-id-input'),
                        controller: _clientIdController,
                        onSubmitted: (_) => _applyDiscordAppId(),
                        style: DeadwaxTokens.monoBase.copyWith(
                          color: _tokens.inkPrimary,
                          fontSize: 12,
                        ),
                        decoration: _inputDecoration(_strings.discordAppIdHint),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 42,
                      child: OutlinedButton(
                        key: const Key('apply-discord-id-button'),
                        onPressed: _applyDiscordAppId,
                        style: _outlinedButtonStyle(),
                        child: Text(
                          _strings.applyAppId,
                          style: DeadwaxTokens.monoBase.copyWith(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _strings.discordIdlePolicyNote,
                  style: TextStyle(
                    color: _tokens.inkSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton(
                      key: const Key('discord-heartbeat-button'),
                      onPressed: _discord.enabled &&
                              _discord.clientIdConfigured &&
                              _playback.isPlaying
                          ? () {
                              unawaited(
                                widget.discordController.sendManualHeartbeat(
                                  _playback,
                                ),
                              );
                            }
                          : null,
                      style: _outlinedButtonStyle(),
                      child: Text(
                        _strings.syncPresence,
                        style: DeadwaxTokens.monoBase.copyWith(fontSize: 11),
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('discord-clear-button'),
                      onPressed: _discord.status == DiscordRpcStatus.connected
                          ? () {
                              unawaited(
                                widget.discordController.clearActivity(),
                              );
                            }
                          : null,
                      style: _outlinedButtonStyle(),
                      child: Text(
                        _strings.clearPresence,
                        style: DeadwaxTokens.monoBase.copyWith(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(height: 1, color: _tokens.borderHairline),
                const SizedBox(height: 12),
                Text(
                  'PIPE: ${_discord.pipeName ?? 'NONE'}',
                  style: DeadwaxTokens.monoBase.copyWith(
                    color: _tokens.inkSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _discord.lastEventMessage ?? '',
                  style: DeadwaxTokens.monoBase.copyWith(
                    color: _tokens.inkMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: DeadwaxTokens.monoBase.copyWith(
        color: _tokens.inkMuted,
        fontSize: 11,
      ),
      isDense: true,
      filled: true,
      fillColor: _tokens.bgCanvas,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: _tokens.borderHairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: _tokens.inkSecondary),
      ),
    );
  }

  ButtonStyle _outlinedButtonStyle() {
    return OutlinedButton.styleFrom(
      foregroundColor: _tokens.inkPrimary,
      disabledForegroundColor: _tokens.inkMuted,
      side: BorderSide(color: _tokens.borderHairline),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
  }

  String _formatTrackSubtitle(AudioTrack track) {
    final String artist = track.artist.trim();
    final String album = track.album.trim();
    if (artist.isNotEmpty && album.isNotEmpty) {
      return '$artist — $album';
    }
    if (artist.isNotEmpty) {
      return artist;
    }
    if (album.isNotEmpty) {
      return album;
    }
    return _strings.selectLocalTrackHint;
  }

  String _playbackStatusLabel(PlaybackStatus status) {
    return switch (status) {
      PlaybackStatus.idle => _strings.statusIdle,
      PlaybackStatus.loading => _strings.statusLoading,
      PlaybackStatus.playing => _strings.statusPlaying,
      PlaybackStatus.paused => _strings.statusPaused,
      PlaybackStatus.completed => _strings.statusCompleted,
      PlaybackStatus.error => _strings.statusError,
    };
  }

  Color _playbackStatusColor(PlaybackStatus status) {
    return switch (status) {
      PlaybackStatus.playing => _tokens.stateLive,
      PlaybackStatus.loading || PlaybackStatus.paused => _tokens.stateWarn,
      PlaybackStatus.error => _tokens.stateError,
      PlaybackStatus.idle || PlaybackStatus.completed => _tokens.inkMuted,
    };
  }

  String _discordStatusLabel(DiscordRpcStatus status) {
    return switch (status) {
      DiscordRpcStatus.connected => _strings.discordConnected,
      DiscordRpcStatus.connecting => _strings.discordConnecting,
      DiscordRpcStatus.disconnected => _strings.discordDisconnected,
      DiscordRpcStatus.disabled => _strings.discordDisabled,
      DiscordRpcStatus.missingClientId => _strings.discordMissingAppId,
      DiscordRpcStatus.unsupportedPlatform => _strings.discordUnsupported,
    };
  }

  Color _discordStatusColor(DiscordRpcStatus status) {
    return switch (status) {
      DiscordRpcStatus.connected => _tokens.stateLive,
      DiscordRpcStatus.connecting ||
      DiscordRpcStatus.missingClientId =>
        _tokens.stateWarn,
      DiscordRpcStatus.disconnected ||
      DiscordRpcStatus.disabled ||
      DiscordRpcStatus.unsupportedPlatform =>
        _tokens.inkMuted,
    };
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.label,
    required this.dotColor,
  });

  final String label;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    const DeadwaxTokens tokens = DeadwaxTokens.obsidian;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        border: Border.all(color: tokens.borderHairline),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeadwaxTokens.monoBase.copyWith(
                color: tokens.inkPrimary,
                fontSize: 10,
                letterSpacing: 0.9,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
