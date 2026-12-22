import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'core/core.dart';
import 'services/services.dart';
import 'ui/screens/walking_skeleton_screen.dart';
import 'ui/theme/deadwax_tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  final MediaKitAudioEngineService audioService =
      await MediaKitAudioEngineService.create();
  final String? discordAppId = await loadLocalDiscordAppId();
  final DiscordRpcService discordService = DiscordRpcService(
    initialClientId: discordAppId,
  );
  unawaited(discordService.start());

  final Locale platformLocale =
      WidgetsBinding.instance.platformDispatcher.locale;
  final AppLocale initialLocale = platformLocale.languageCode.toLowerCase() == 'es'
      ? AppLocale.es
      : AppLocale.en;

  runApp(
    DeadwaxApp(
      audioController: audioService,
      discordController: discordService,
      isDesktopPlatform: Platform.isWindows,
      platformSummary: Platform.isAndroid
          ? 'ANDROID · AUDIO_SERVICE'
          : 'WINDOWS · LIBMPV',
      initialLocale: initialLocale,
      initialDiscordClientId: discordAppId,
      onPickAudioFile: _pickLocalAudioFile,
    ),
  );
}

Future<String?> _pickLocalAudioFile() async {
  final PlatformFile? picked = await FilePicker.pickFile(
    dialogTitle: 'Deadwax',
    type: Platform.isAndroid ? FileType.audio : FileType.custom,
    allowedExtensions:
        Platform.isAndroid ? null : supportedAudioExtensions.toList(),
  );
  return picked?.path;
}

/// Root Flutter application widget for Deadwax.
class DeadwaxApp extends StatefulWidget {
  const DeadwaxApp({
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
  State<DeadwaxApp> createState() => _DeadwaxAppState();
}

class _DeadwaxAppState extends State<DeadwaxApp> {
  @override
  void dispose() {
    unawaited(widget.discordController.dispose());
    unawaited(widget.audioController.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const DeadwaxTokens tokens = DeadwaxTokens.obsidian;
    return MaterialApp(
      title: 'Deadwax',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: tokens.bgCanvas,
        colorScheme: ColorScheme.dark(
          surface: tokens.bgSurface,
          primary: tokens.accentPrimary,
          onPrimary: tokens.accentInverse,
          secondary: tokens.inkSecondary,
          error: tokens.stateError,
        ),
        useMaterial3: true,
      ),
      home: WalkingSkeletonScreen(
        audioController: widget.audioController,
        discordController: widget.discordController,
        isDesktopPlatform: widget.isDesktopPlatform,
        platformSummary: widget.platformSummary,
        initialLocale: widget.initialLocale,
        initialDiscordClientId: widget.initialDiscordClientId,
        onPickAudioFile: widget.onPickAudioFile,
      ),
    );
  }
}
