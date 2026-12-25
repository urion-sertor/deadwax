import '../models/album.dart';
import '../models/app_settings.dart';

/// Supported UI languages for Deadwax V1 (bilingual ES / EN).
enum AppLocale {
  en('EN'),
  es('ES');

  const AppLocale(this.code);

  final String code;

  static AppLocale? fromCode(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toUpperCase();
    for (final AppLocale locale in AppLocale.values) {
      if (locale.code == normalized) {
        return locale;
      }
    }
    return null;
  }
}

/// Centralized bilingual UI strings for Deadwax (`EN` / `ES`).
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

  bool get isEs => locale == AppLocale.es;
  bool get _isEs => locale == AppLocale.es;

  // Brand & chrome
  String get appTitle => 'DEADWAX';
  String get gaplessBadge => 'GAPLESS';
  String get coreSkinBadge => 'CORE';
  String get customSkinBadge => 'SKIN';

  // Primary navigation
  String get navShelf => _isEs ? 'COLECCIÓN' : 'SHELF';
  String get navTracks => _isEs ? 'PISTAS' : 'TRACKS';
  String get navUpNext => _isEs ? 'A CONTINUACIÓN' : 'UP NEXT';
  String get navSkins => 'SKINS';
  String get navFolders => _isEs ? 'CARPETAS' : 'FOLDERS';
  String get navSettings => _isEs ? 'AJUSTES' : 'SETTINGS';
  String get navNowPlaying => _isEs ? 'SONANDO' : 'NOW PLAYING';
  String get backToShelf => _isEs ? 'COLECCIÓN' : 'SHELF';

  /// Resolves the user-selected or customized title for the primary album shelf.
  String resolveShelfTitle(AppSettings settings) {
    return switch (settings.shelfTitlePreset) {
      ShelfTitlePreset.collection => _isEs ? 'COLECCIÓN' : 'SHELF',
      ShelfTitlePreset.archive => _isEs ? 'ARCHIVO' : 'ARCHIVE',
      ShelfTitlePreset.library => _isEs ? 'BIBLIOTECA' : 'LIBRARY',
      ShelfTitlePreset.custom =>
        (settings.customShelfTitle != null &&
                settings.customShelfTitle!.trim().isNotEmpty)
            ? settings.customShelfTitle!.trim().toUpperCase()
            : (_isEs ? 'COLECCIÓN' : 'SHELF'),
    };
  }

  // Onboarding & empty library states
  String get emptyShelfEyebrow => 'DW-000 // LOCAL ARCHIVE';
  String get emptyShelfTitle => _isEs
      ? 'Tu colección local está vacía'
      : 'Your local shelf is empty';
  String get emptyShelfBody => _isEs
      ? 'Deadwax reproduce álbumes, mixtapes y archivos que posees en tu dispositivo. Añade una carpeta local para indexar carátulas, discos múltiples, letras .lrc y libretos .rtf.'
      : 'Deadwax plays albums, mixtapes, and archival recordings stored on your device. Add a local music folder to index artwork, multi-disc sets, .lrc lyrics, and .rtf liner notes.';
  String get addMusicFolder =>
      _isEs ? 'AÑADIR CARPETA DE MÚSICA' : 'ADD MUSIC FOLDER';
  String get rescanLibrary => _isEs ? 'RE-ESCANEAR' : 'RESCAN';
  String get forceFullRescan =>
      _isEs ? 'RE-ESCANEO COMPLETO' : 'FULL RESCAN';
  String get removeFolderTooltip =>
      _isEs ? 'Quitar carpeta' : 'Remove folder';
  String get foldersSectionSubtitle => _isEs
      ? 'Lectura estrictamente no destructiva. Deadwax jamás modifica tus archivos ni etiquetas en disco.'
      : 'Strictly read-only indexing. Deadwax never alters your audio files or tags on disk.';

  // Scan progress
  String get scanDiscovering =>
      _isEs ? 'DESCUBRIENDO ARCHIVOS...' : 'DISCOVERING FILES...';
  String get scanGrouping =>
      _isEs ? 'CATALOGANDO ÁLBUMES...' : 'CATALOGING ALBUMS...';
  String get scanSaving =>
      _isEs ? 'GUARDANDO ÍNDICE...' : 'SAVING INDEX...';
  String get scanErrorPrefix =>
      _isEs ? 'ERROR DE ESCANEO' : 'SCAN ERROR';

  String formatScanningFiles(int scanned, int total) => _isEs
      ? 'ESCANEANDO $scanned / $total'
      : 'SCANNING $scanned / $total';

  // Shelf & Album metadata formatting
  String get unknownArtist => _isEs ? 'Artista desconocido' : 'Unknown Artist';
  String get untitledAlbum => _isEs ? 'Álbum sin título' : 'Untitled Album';
  String get allDiscsLabel => _isEs ? 'TODOS' : 'ALL DISCS';

  String formatDiscLabel(int discNumber) =>
      _isEs ? 'DISCO $discNumber' : 'DISC $discNumber';

  String formatDiscFraction(int discNumber, int totalDiscs) =>
      _isEs ? 'DISCO $discNumber/$totalDiscs' : 'DISC $discNumber/$totalDiscs';

  String formatTrackCount(int count) {
    if (_isEs) {
      return count == 1 ? '1 PISTA' : '$count PISTAS';
    }
    return count == 1 ? '1 TRACK' : '$count TRACKS';
  }

  String formatAlbumCount(int count) {
    if (_isEs) {
      return count == 1 ? '1 ÁLBUM' : '$count ÁLBUMES';
    }
    return count == 1 ? '1 ALBUM' : '$count ALBUMS';
  }

  String formatAlbumTechLine(Album album) {
    final List<String> parts = <String>[];
    if (album.isMultiDisc) {
      parts.add(
        _isEs ? '${album.totalDiscs} DISCOS' : '${album.totalDiscs} DISCS',
      );
    }
    if (album.isSingleFileCueAlbum) {
      parts.add(
        _isEs ? '${album.trackCount} CAPÍTULOS' : '${album.trackCount} CHAPTERS',
      );
      parts.add('CUE');
    } else {
      parts.add(formatTrackCount(album.trackCount));
    }
    if (album.hasLinerNotes) {
      final String ext = album.linerNotes.first.format.extension.toUpperCase();
      parts.add(ext);
    }
    return parts.join(' · ');
  }

  // Album Detail & Track actions
  String get playAlbum => _isEs ? 'REPRODUCIR' : 'PLAY';
  String get shuffleAlbum => _isEs ? 'ALEATORIO' : 'SHUFFLE';
  String get playNextAction =>
      _isEs ? 'Reproducir a continuación' : 'Play Next';
  String get addToQueueAction =>
      _isEs ? 'Añadir a la cola' : 'Add to Queue';
  String get addedPlayNextNotice =>
      _isEs ? 'Añadida a continuación' : 'Queued to play next';
  String get addedToQueueNotice =>
      _isEs ? 'Añadida a la cola' : 'Added to queue';
  String get openAlbumAction => _isEs ? 'Ir al álbum' : 'Go to Album';
  String get trackUnavailableBadge =>
      _isEs ? 'NO DISPONIBLE' : 'UNAVAILABLE';
  String get skipUnavailableAction =>
      _isEs ? 'SALTAR PISTA' : 'SKIP TRACK';

  // Unified Now Playing / Drawer tabs (DESIGN.md section 3)
  String get tabTracklist => _isEs ? 'PISTAS' : 'TRACKLIST';
  String get tabLyrics => _isEs ? 'LETRAS (.LRC)' : 'LYRICS (.LRC)';
  String get tabLyricsShort => 'LRC';
  String get tabLinerNotes => _isEs ? 'LIBRETO' : 'LINER NOTES';
  String get tabLinerNotesShort => _isEs ? 'NOTAS' : 'NOTES';
  String get tabUpNext => _isEs ? 'A CONTINUACIÓN' : 'UP NEXT';
  String get tabUpNextShort => _isEs ? 'COLA' : 'QUEUE';

  // Lyrics & Liner Notes panels
  String get syncedLyricsBadge => _isEs ? 'SINCRONIZADA · LRC' : 'SYNCED · LRC';
  String get staticLyricsBadge => _isEs ? 'TEXTO ESTÁTICO' : 'STATIC TEXT';
  String get tapLineToSeekHint =>
      _isEs ? 'Pulsa una línea para saltar' : 'Tap any line to seek';
  String get noLyricsTitle =>
      _isEs ? 'Sin letras locales' : 'No local lyrics';
  String get noLyricsBody => _isEs
      ? 'Coloca un archivo .lrc o .txt con el mismo nombre junto a la pista de audio para mostrar letras locales.'
      : 'Place a matching .lrc or .txt file next to the audio file to display local lyrics.';
  String get noLinerNotesTitle =>
      _isEs ? 'Sin notas de libreto' : 'No liner notes found';
  String get noLinerNotesBody => _isEs
      ? 'Los archivos .rtf, .md o .txt dentro de la carpeta del álbum aparecen aquí automáticamente.'
      : 'Any .rtf, .md, or .txt documents inside the album folder appear here automatically.';

  // Queue / Up Next panel
  String get emptyQueueTitle => _isEs ? 'La cola está vacía' : 'Queue is empty';
  String get emptyQueueBody => _isEs
      ? 'Elige un álbum de tu colección o añade pistas para comenzar a escuchar.'
      : 'Choose an album from the shelf or add tracks to begin listening.';
  String get nowPlayingHeader =>
      _isEs ? 'SONANDO AHORA' : 'NOW PLAYING';
  String get nextInQueueHeader =>
      _isEs ? 'SIGUIENTE EN LA COLA' : 'NEXT IN QUEUE';
  String get upNextHeader =>
      _isEs ? 'SIGUIENTE EN LA COLA' : 'NEXT IN QUEUE';
  String get clearUpNext =>
      _isEs ? 'VACIAR' : 'CLEAR';
  String get removeFromQueueTooltip =>
      _isEs ? 'Quitar de la cola' : 'Remove from queue';

  String formatNextFrom(String? contextTitle) {
    final String? clean = contextTitle?.trim();
    if (clean != null && clean.isNotEmpty) {
      return _isEs ? 'SIGUIENTE DESDE: $clean' : 'NEXT FROM: $clean';
    }
    return _isEs ? 'A CONTINUACIÓN' : 'NEXT UP';
  }

  // Transport controls & tooltips
  String get audioSectionTitle => _isEs ? 'MOTOR DE AUDIO' : 'AUDIO ENGINE';
  String get discordSectionTitle => 'DISCORD RICH PRESENCE';
  String get pickAudioFile =>
      _isEs ? 'SELECCIONAR ARCHIVO LOCAL' : 'PICK LOCAL AUDIO FILE';
  String get loadPath => _isEs ? 'CARGAR RUTA' : 'LOAD PATH';
  String get pathHint => _isEs
      ? 'Ruta local de pista (.mp3, .flac, .wav, .m4a...)'
      : 'Local track path (.mp3, .flac, .wav, .m4a...)';
  String get noTrackLoaded =>
      _isEs ? 'Ninguna pista cargada' : 'No track loaded';
  String get selectLocalTrackHint => _isEs
      ? 'Elige un álbum o archivo de audio local para comenzar.'
      : 'Select an album or local audio file to start listening.';
  String get volumeLabel => _isEs ? 'VOLUMEN' : 'VOLUME';
  String get muteTooltip => _isEs ? 'Silenciar / Activar sonido' : 'Mute / Unmute';
  String get playTooltip => _isEs ? 'Reproducir' : 'Play';
  String get pauseTooltip => _isEs ? 'Pausar' : 'Pause';
  String get previousTrackTooltip =>
      _isEs ? 'Pista anterior / reiniciar' : 'Previous track / restart';
  String get nextTrackTooltip =>
      _isEs ? 'Pista siguiente' : 'Next track';
  String get shuffleTooltip =>
      _isEs ? 'Orden aleatorio' : 'Shuffle';
  String get repeatOffTooltip =>
      _isEs ? 'Repetir: desactivado' : 'Repeat: off';
  String get repeatAllTooltip =>
      _isEs ? 'Repetir: toda la cola' : 'Repeat: all';
  String get repeatOneTooltip =>
      _isEs ? 'Repetir: pista actual' : 'Repeat: one';
  String get expandPlayerTooltip =>
      _isEs ? 'Abrir vista Sonando' : 'Open Now Playing';
  String get openSidePanelAction => _isEs ? 'PANEL' : 'PANEL';
  String get closeSidePanelAction => _isEs ? 'VISTA LIMPIA' : 'FOCUS VIEW';

  // Settings screen
  String get settingsShelfNameTitle =>
      _isEs ? 'NOMBRE DE LA SECCIÓN DE DISCOS' : 'ALBUM SECTION TITLE';
  String get shelfPresetCollection => _isEs ? 'COLECCIÓN' : 'SHELF';
  String get shelfPresetArchive => _isEs ? 'ARCHIVO' : 'ARCHIVE';
  String get shelfPresetLibrary => _isEs ? 'BIBLIOTECA' : 'LIBRARY';
  String get shelfPresetCustom => _isEs ? 'PERSONALIZADO' : 'CUSTOM';
  String get customShelfHint =>
      _isEs ? 'Ej. VINILOS, CAJA, DISCOS...' : 'E.g. CRATE, VAULT, RECORDS...';
  String get applyCustomShelfLabel => _isEs ? 'APLICAR' : 'APPLY';
  String get settingsLanguageTitle =>
      _isEs ? 'IDIOMA DE INTERFAZ' : 'INTERFACE LANGUAGE';
  String get languageEnglishLabel => 'ENGLISH (EN)';
  String get languageSpanishLabel => 'ESPAÑOL (ES)';
  String get settingsDesktopTitle =>
      _isEs ? 'ESCRITORIO WINDOWS · BANDEJA Y TECLADO' : 'WINDOWS DESKTOP · TRAY & SHORTCUTS';
  String get closeToTrayLabel => _isEs
      ? 'Pulsar X minimiza a la bandeja del sistema'
      : 'Closing window (X) minimizes to system tray';
  String get closeToTrayDisabledLabel => _isEs
      ? 'Pulsar X cierra completamente la aplicación'
      : 'Closing window (X) completely closes the application';
  String get closeToTraySubtitle => _isEs
      ? 'Mantiene la reproducción activa en segundo plano sin ocupar la barra de tareas.'
      : 'Keeps gapless playback alive in the background without cluttering the taskbar.';
  String get closeToTrayDisabledSubtitle => _isEs
      ? 'Detiene la reproducción y cierra Deadwax por completo al pulsar X.'
      : 'Stops playback and exits Deadwax completely when closing the window.';
  String get hideToTrayNow =>
      _isEs ? 'MINIMIZAR A BANDEJA AHORA' : 'MINIMIZE TO TRAY NOW';
  String get desktopShortcutLabel =>
      _isEs ? 'Acceso directo en el Escritorio' : 'Desktop shortcut';
  String get desktopShortcutSubtitle => _isEs
      ? 'Crea o elimina Deadwax.lnk en tu Escritorio de Windows.'
      : 'Creates or removes Deadwax.lnk on your Windows Desktop.';
  String get startMenuShortcutLabel =>
      _isEs ? 'Acceso directo en el Menú Inicio' : 'Start Menu shortcut';
  String get startMenuShortcutSubtitle => _isEs
      ? 'Permite abrir Deadwax desde Inicio y anclarlo a la barra de tareas.'
      : 'Makes Deadwax searchable in Start and ready to pin to the Taskbar.';
  String get installLocationLabel =>
      _isEs ? 'UBICACIÓN DE INSTALACIÓN' : 'INSTALLATION LOCATION';
  String get openInstallFolderAction =>
      _isEs ? 'ABRIR CARPETA' : 'OPEN FOLDER';
  String get shortcutsSummary => _isEs
      ? 'Atajos: Espacio (Play/Pausa) · ←/→ (Buscar ±5s) · Ctrl+←/→ (Anterior/Siguiente) · ↑/↓ (Volumen) · M (Silencio)'
      : 'Shortcuts: Space (Play/Pause) · ←/→ (Seek ±5s) · Ctrl+←/→ (Prev/Next) · ↑/↓ (Volume) · M (Mute)';
  String get settingsAndroidStorageTitle =>
      _isEs ? 'ACCESO A ARCHIVOS EN ANDROID' : 'ANDROID STORAGE ACCESS';
  String get androidAllFilesGranted =>
      _isEs ? 'ACCESO COMPLETO ACTIVO' : 'FULL ACCESS GRANTED';
  String get androidAllFilesMissing =>
      _isEs ? 'MODO LIMITADO' : 'LIMITED ACCESS';
  String get androidStorageExplanation => _isEs
      ? 'Activa "Acceso a todos los archivos" para que Deadwax detecte portadas HD sueltas (.png/.jpg), letras .lrc y libretos .rtf junto a tus audios.'
      : 'Grant "All files access" so Deadwax can index loose HD covers (.png/.jpg), .lrc lyrics, and .rtf liner notes alongside your audio tracks.';
  String get grantAndroidStorageButton =>
      _isEs ? 'CONCEDER ACCESO A ARCHIVOS' : 'GRANT FILE ACCESS';

  // Windows System Tray native menu strings
  String get trayPlay => _isEs ? 'Reproducir' : 'Play';
  String get trayPause => _isEs ? 'Pausar' : 'Pause';
  String get trayNext => _isEs ? 'Siguiente pista' : 'Next Track';
  String get trayPrevious => _isEs ? 'Pista anterior' : 'Previous Track';
  String get trayOpen => _isEs ? 'Abrir Deadwax' : 'Open Deadwax';
  String get trayQuit => _isEs ? 'Salir' : 'Quit';

  // Discord Rich Presence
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

  // Theme Engine & Skins Gallery (S-04 / S-05)
  String get skinsGalleryTitle => 'THEME ENGINE · SKINS';
  String get skinsGallerySubtitle => _isEs
      ? 'Cada álbum compatible transforma la paleta, tipografía, textura y artefacto protagonista del reproductor manteniendo intacta la ergonomía.'
      : 'Each supported album transforms the player palette, typography, texture, and tactile artifact while keeping playback ergonomics intact.';
  String get skinsAutoDetectionNote => _isEs
      ? 'Detección automática activa por metadatos normalizados. Puedes desactivar los skins de forma global o asignar manualmente cualquier skin por disco desde Ajustes.'
      : 'Automatic normalized metadata matching is active. You can toggle skins globally or assign any skin per album from Settings.';
  String get skinStatusAvailable => _isEs ? 'DISPONIBLE' : 'AVAILABLE';
  String get skinStatusComingSoon => _isEs ? 'PRÓXIMAMENTE' : 'COMING SOON';
  String get skinStatusComingS05 =>
      _isEs ? 'PRÓXIMAMENTE · S-05' : 'COMING IN S-05';
  String get skinStatusFallback => _isEs ? 'BASE · FALLBACK' : 'BASE · FALLBACK';
  String get skinTypographyLabel => _isEs ? 'TIPOGRAFÍA' : 'TYPOGRAPHY';
  String get skinPaletteLabel => _isEs ? 'PALETA' : 'PALETTE';
  String get skinMatchedSectionLabel =>
      _isEs ? 'DETECTADO EN TU BIBLIOTECA' : 'DETECTED IN YOUR LIBRARY';
  String get skinNoMatchedAlbums => _isEs
      ? 'Sin discos locales coincidentes todavía'
      : 'No matching local album detected yet';
  String get skinOpenAlbumAction => _isEs ? 'ABRIR ÁLBUM' : 'OPEN ALBUM';
  String get skinPlayAlbumAction => _isEs ? 'REPRODUCIR' : 'PLAY';
  String get settingsSkinsTitle =>
      _isEs ? 'THEME ENGINE · SKINS ARTESANALES' : 'THEME ENGINE · ARTISANAL SKINS';
  String get settingsSkinsSubtitle => _isEs
      ? 'Activa o desactiva los skins de forma global, o asigna manualmente cualquier skin (o Deadwax Core) a discos concretos de tu colección.'
      : 'Enable or disable handcrafted skins globally, or manually assign any skin (or Deadwax Core) to specific albums in your shelf.';
  String get artisanalSkinsGlobalToggleLabel =>
      _isEs ? 'Activar skins artesanales por álbum' : 'Enable per-album artisanal skins';
  String get artisanalSkinsGlobalToggleSubtitle => _isEs
      ? 'Si lo desactivas, todos los discos usan la estética base Deadwax Core (Obsidiana).'
      : 'When off, every album renders in the base Deadwax Core (Obsidian) theme.';
  String get perAlbumSkinsHeader =>
      _isEs ? 'ASIGNACIÓN POR ÁLBUM' : 'PER-ALBUM SKIN ASSIGNMENT';
  String get perAlbumSkinsEmpty => _isEs
      ? 'Añade una carpeta de música para asignar skins a tus discos.'
      : 'Add a local music folder to configure skins per album.';
  String get skinModeAutomatic => _isEs ? 'Automático' : 'Automatic';
  String get skinModeCoreDisabled =>
      _isEs ? 'Deadwax Core (Sin skin)' : 'Deadwax Core (No skin)';
  String get skinManualOverrideBadge => _isEs ? 'MANUAL' : 'MANUAL';
  String get skinAutoBadge => _isEs ? 'AUTO' : 'AUTO';
  String get openSkinsCatalogAction =>
      _isEs ? 'EXPLORAR CATÁLOGO DE SKINS' : 'EXPLORE SKINS CATALOG';

  // Discord Covers (S-05)
  String get discordCoverLookupLabel => _isEs
      ? 'Buscar portadas públicas para Discord (Cover Art Archive)'
      : 'Fetch public covers for Discord (Cover Art Archive)';
  String get discordCoverLookupSubtitle => _isEs
      ? 'Consulta MusicBrainz y Cover Art Archive bajo demanda (sin API key) y guarda el resultado en caché local.'
      : 'Queries MusicBrainz and Cover Art Archive on demand (no API key) and caches URLs locally.';
  String get discordClearCoverCache =>
      _isEs ? 'LIMPIAR CACHÉ DE PORTADAS' : 'CLEAR COVER CACHE';
  String get discordFetchCoversNow =>
      _isEs ? 'BUSCAR PORTADAS AHORA' : 'FETCH COVERS NOW';
  String get discordFetchingCovers =>
      _isEs ? 'BUSCANDO EN COVER ART ARCHIVE...' : 'SEARCHING COVER ART ARCHIVE...';
  String get discordCustomCoversTitle =>
      _isEs ? 'PORTADAS PERSONALIZADAS PARA DISCORD' : 'CUSTOM DISCORD COVERS';
  String get discordCustomCoversSubtitle => _isEs
      ? 'Pega una URL pública https:// o una clave de asset por álbum. Se guarda automáticamente para siempre y, si queda vacío, se usa el icono base de Deadwax.'
      : 'Paste a public https:// image URL or Discord asset key per album. Saved persistently across restarts; blank entries fall back to the Deadwax icon.';
  String get discordCoverUrlHint => _isEs
      ? 'https://... o clave de asset (ej. deadwax_vinyl)'
      : 'https://... or Discord asset key (e.g. deadwax_vinyl)';
  String get discordCoverSaveAction => _isEs ? 'GUARDAR' : 'SAVE';
  String get discordCoverClearAction => _isEs ? 'QUITAR' : 'CLEAR';
  String get discordCoverInvalidNotice => _isEs
      ? 'Usa una URL https:// válida o una clave de asset alfanumérica (sin rutas locales).'
      : 'Enter a valid https:// URL or alphanumeric Discord asset key (local file paths are rejected by Discord).';
  String get discordCoverSourceManual => _isEs ? 'MANUAL' : 'MANUAL';
  String get discordCoverSourceArchive => 'COVER ART ARCHIVE';
  String get discordCoverSourceFallback => 'FALLBACK';
  String formatDiscordCoverCacheCount(int count) {
    if (_isEs) {
      return count == 1 ? '1 PORTADA EN CACHÉ' : '$count PORTADAS EN CACHÉ';
    }
    return count == 1 ? '1 CACHED COVER' : '$count CACHED COVERS';
  }

  String formatSkinAlbumMatches(int count) {
    if (_isEs) {
      return count == 1 ? '1 ÁLBUM ACTIVO' : '$count ÁLBUMES ACTIVOS';
    }
    return count == 1 ? '1 ACTIVE ALBUM' : '$count ACTIVE ALBUMS';
  }

  String get skinNostalgiaDescription => _isEs
      ? 'Atmósfera nocturna analógica 35mm: bosque oscuro, naranja BMW E30, ventana mecánica de cassette Chrome Type II y acceso directo a the thank yous.'
      : 'Warm nocturnal 35mm analog mood: pine shadows, BMW E30 orange, mechanical Chrome Type II cassette window, and direct access to the thank yous.';
  String get skinUnreleasedDescription => _isEs
      ? 'Atmósfera oscura inspirada en la portada de la moto: grafito cálido, naranja bermellón, tonos arena manila, tarjeta Ampex y navegación Doble Disco.'
      : 'Dark atmosphere inspired by the motorcycle cover: warm graphite, vermilion orange, manila sand accents, Ampex master card, and Dual-Disc navigation.';
  String get skinEndlessDescription => _isEs
      ? 'Monocromo brutalista, tipografía geométrica inspirada en la portada física, scanlines VHS sutiles y barra continua gapless por capítulos clicables.'
      : 'Brutalist monochrome, geometric display typography faithful to the physical cover, subtle VHS scanlines, and continuous clickable gapless chapter stream.';
  String get endlessGaplessStreamLabel => 'GAPLESS STREAM';
  String get endlessMonochromeVhsLabel => 'MONOCHROME VHS · CONTINUOUS';
  String formatEndlessChapterCount(int count) =>
      _isEs ? '$count CAPÍTULOS' : '$count CHAPTERS';
  String formatEndlessChapterBadge(int current, int total) =>
      'CH ${current.toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}';
  String get skinCoreDescription => _isEs
      ? 'Minimalismo oscuro de galería Archival Museum (Obsidiana) con velo ambiental sutil extraído de la carátula.'
      : 'Dark Archival Museum gallery minimalism (Obsidian) with a subtle ambient veil sampled from album artwork.';
  String get readLinerNotesCta => _isEs ? 'ABRIR LIBRETO' : 'OPEN LINER NOTES';
  String get cassetteTapeRunning => _isEs ? 'EN MARCHA' : 'RUNNING';
  String get cassetteTapeStandby => _isEs ? 'EN ESPERA' : 'STANDBY';
  String get artworkSourceEmbeddedApic => 'EMBEDDED APIC';
  String get artworkSourceFolderCover =>
      _isEs ? 'PORTADA LOCAL HD' : 'FOLDER COVER';
  String get artworkSourceNone => _isEs ? 'SIN PORTADA' : 'NO ARTWORK';

  // Status labels & error messages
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

  // Third-Party Licenses & About
  String get licensesSectionTitle =>
      _isEs ? 'LICENCIAS Y CÓDIGO DE TERCEROS' : 'LICENSES & THIRD-PARTY NOTICES';
  String get licensesSectionSubtitle => _isEs
      ? 'Deadwax es software propietario (All Rights Reserved) y enlaza dinámicamente motores multimedia LGPL y tipografías libres SIL OFL.'
      : 'Deadwax is proprietary software (All Rights Reserved) and dynamically links LGPL multimedia engines and SIL OFL fonts.';
  String get openLicensesAction =>
      _isEs ? 'VER LICENCIAS DE TERCEROS' : 'VIEW THIRD-PARTY LICENSES';
  String get licensesDialogTitle =>
      _isEs ? 'LICENCIAS DE TERCEROS' : 'THIRD-PARTY LICENSES';
  String get licensesCloseAction => _isEs ? 'CERRAR' : 'CLOSE';
}
