/// Supported UI languages for Deadwax V1 (bilingual ES / EN).
enum AppLocale {
  en('EN'),
  es('ES');

  const AppLocale(this.code);

  final String code;
}

/// Centralized bilingual UI strings for Deadwax.
final class AppStrings {
  const AppStrings._(this.locale);

  factory AppStrings.of(AppLocale locale) {
    return switch (locale) {
      AppLocale.en => _en,
      AppLocale.es => _es,
    };
  }

  final AppLocale locale;

  static const AppStrings _en = AppStrings._(AppLocale.en);
  static const AppStrings _es = AppStrings._(AppLocale.es);

  bool get _isEs => locale == AppLocale.es;

  String get appTitle => 'DEADWAX';
  String get sliceBadge => 'S-01 // WALKING SKELETON';
  String get audioSectionTitle => _isEs ? 'MOTOR DE AUDIO' : 'AUDIO ENGINE';
  String get discordSectionTitle =>
      _isEs ? 'DISCORD RICH PRESENCE' : 'DISCORD RICH PRESENCE';
  String get pickAudioFile =>
      _isEs ? 'SELECCIONAR ARCHIVO LOCAL' : 'PICK LOCAL AUDIO FILE';
  String get loadPath => _isEs ? 'CARGAR RUTA' : 'LOAD PATH';
  String get pathHint => _isEs
      ? 'Ruta local de pista (.mp3, .flac, .wav, .m4a...)'
      : 'Local track path (.mp3, .flac, .wav, .m4a...)';
  String get noTrackLoaded =>
      _isEs ? 'Ninguna pista cargada' : 'No track loaded';
  String get selectLocalTrackHint => _isEs
      ? 'Elige un archivo de audio local para validar media_kit y reproducción nativa.'
      : 'Pick a local audio file to verify media_kit and native playback.';
  String get volumeLabel => _isEs ? 'VOLUMEN' : 'VOLUME';
  String get playTooltip => _isEs ? 'Reproducir' : 'Play';
  String get pauseTooltip => _isEs ? 'Pausar' : 'Pause';
  String get previousTrackTooltip =>
      _isEs ? 'Pista anterior / reiniciar' : 'Previous track / restart';
  String get nextTrackTooltip =>
      _isEs ? 'Pista siguiente' : 'Next track';
  String get discordEnabledLabel =>
      _isEs ? 'IPC ACTIVO' : 'IPC ENABLED';
  String get discordAppIdLabel => 'DISCORD_APP_ID';
  String get discordAppIdHint => _isEs
      ? 'ID de tu Discord App (o defínelo en .env local)'
      : 'Your Discord App ID (or set in local .env)';
  String get applyAppId => _isEs ? 'APLICAR ID' : 'APPLY ID';
  String get syncPresence =>
      _isEs ? 'SINCRONIZAR PRESENCIA' : 'SYNC PRESENCE';
  String get clearPresence => _isEs ? 'LIMPIAR' : 'CLEAR';
  String get discordIdlePolicyNote => _isEs
      ? 'Presencia activa solo mientras suena audio; al pausar o detener se limpia automáticamente.'
      : 'Presence is shown only while audio is playing; pausing or stopping clears it automatically.';
  String get discordAndroidNote => _isEs
      ? 'Discord IPC por Named Pipe es exclusivo de Windows Desktop. En Android la reproducción continúa en segundo plano vía audio_service.'
      : 'Named Pipe Discord IPC runs on Windows Desktop only. On Android, playback runs in the background via audio_service.';
  String get statusIdle => _isEs ? 'EN ESPERA' : 'IDLE';
  String get statusLoading => _isEs ? 'CARGANDO' : 'LOADING';
  String get statusPlaying => _isEs ? 'REPRODUCIENDO' : 'PLAYING';
  String get statusPaused => _isEs ? 'EN PAUSA' : 'PAUSED';
  String get statusCompleted => _isEs ? 'FINALIZADA' : 'COMPLETED';
  String get statusError => _isEs ? 'ERROR' : 'ERROR';
  String get discordConnected => _isEs ? 'CONECTADO' : 'CONNECTED';
  String get discordConnecting => _isEs ? 'CONECTANDO' : 'CONNECTING';
  String get discordDisconnected => _isEs ? 'DESCONECTADO' : 'DISCONNECTED';
  String get discordDisabled => _isEs ? 'DESACTIVADO' : 'DISABLED';
  String get discordMissingAppId =>
      _isEs ? 'FALTA APP ID' : 'MISSING APP ID';
  String get discordUnsupported =>
      _isEs ? 'SOLO WINDOWS' : 'WINDOWS ONLY';
  String get fileMissingError => _isEs
      ? 'El archivo ya no existe en disco o no se puede leer.'
      : 'The audio file no longer exists on disk or cannot be read.';
  String get unsupportedFormatError => _isEs
      ? 'Formato de archivo no soportado.'
      : 'Unsupported audio file format.';
}
