# SPEC.md — Deadwax (V1)

> **Perfil de rigor:** `Perfil 1 — SDD Pragmático` (motor puro en `lib/core/` blindado con TDD + UI artesanal regida por `DESIGN.md`).
> **Plataformas:** Windows Desktop y Android (`Flutter` / `Dart`).

---

## 1. Propósito y Separación Motor vs. Biblioteca

**Deadwax** es un reproductor musical **100 % *local-first*** multiplataforma (**Windows Desktop + Android** desde una única base en **Flutter / Dart**) diseñado para escuchar álbumes, mixtapes y maquetas que el usuario posee en local y que no están disponibles en plataformas de streaming.

Su diferencial es un **Theme Engine artesanal por álbum**: cada disco compatible transforma la paleta, tipografía, textura y pieza protagonista del reproductor (*arrancando con skins dedicados para `nostalgia, ULTRA`, `Unreleased, MISC.` y `Endless`*), mientras cualquier otro álbum de la biblioteca hereda la estética base **Deadwax Core**.

**Regla de arquitectura y propiedad intelectual:**
- El repositorio contiene **exclusivamente** el motor de reproducción, el *Theme Engine* y la interfaz (cero audios, cero portadas privadas, cero "semillas" ni enlaces a descargas).
- La biblioteca musical vive 100 % en las carpetas locales que el usuario elija en su dispositivo (y está bloqueada por [.gitignore](.gitignore)).

---

## 2. Alcance V1 y No-Objetivos Explícitos

### Dentro de V1
- **Multiplataforma real:** compilación nativa **Windows Desktop** (bajo consumo de RAM/CPU) y **Android** (reproducción en segundo plano, controles en notificación/pantalla bloqueada y auriculares Bluetooth vía `audio_service`).
- **Motor de audio de alta fidelidad (`media_kit` / `libmpv`):** soporte nativo para `FLAC`, `ALAC`, `WAV`, `MP3`, `M4A/AAC`, `OGG`, `OPUS`, con **reproducción *gapless*** (sin cortes silenciosos entre pistas continuas).
- **Escáner local robusto:** importación de una o varias carpetas raíz, indexación incremental en caché local (JSON estructurado atómico), tolerante a carpetas anidadas, tags sucios, discos múltiples, archivos únicos divididos por **hojas `.cue` / capítulos con timestamps** y archivos auxiliares. En Android 11+ emplea `MANAGE_EXTERNAL_STORAGE` (con fallback a `READ_MEDIA_AUDIO` + `READ_MEDIA_IMAGES`) para leer audios, portadas HD, `.lrc`, `.cue` y `.rtf` con *gapless* nativo sobre rutas reales.
- **Controles de reproducción y cola:**
  - Play/Pause, barra de progreso con *seek* preciso, volumen (Windows), *shuffle*, *repeat* (`off` / `all` / `one`), persistencia de última pista y posición.
  - **Cola editable (*Up Next*, modelo Spotify):** *"Añadir a la cola"* en bloque *Siguiente en la cola* por delante de las pistas restantes del disco (*Siguiente desde*), botón *Vaciar* independiente, reordenar y quitar pistas.
- **Letras locales y Libreto (*Liner Notes*):**
  - Detección automática de letras locales `.lrc` (sincronizadas por timestamp con auto-scroll y salto al pulsar una línea) y `.txt` estáticas junto a la pista.
  - Detección automática de notas de libreto dentro de la carpeta del álbum (`.txt`, `.md`, `.rtf` — p. ej. `the thank yous.rtf` en *nostalgia, ULTRA*).
- **Theme Engine + 3 Skins artesanales + Skin base:**
  - Resolución automática de skin por metadatos normalizados + override manual por álbum.
  - Skins V1: `nostalgia, ULTRA`, `Unreleased, MISC.`, `Endless` y `Deadwax Core` (fallback para cualquier otro álbum).
- **Idioma bilingüe (`ES / EN`) y sección personalizable:** interfaz completa disponible en **español e inglés** desde V1, con selector instantáneo en *Ajustes* (sin reiniciar reproducción) y nombre personalizable para la sección principal de discos (`COLECCIÓN` / `ARCHIVO` / `BIBLIOTECA` / texto propio en `ES`; `SHELF` por defecto en `EN`).
- **Windows Desktop — Integración de sistema:**
  - Atajos de teclado globales/ventana (Espacio, flechas, volumen, mute) y teclas multimedia de hardware.
  - **Minimizar a bandeja del sistema (*System Tray*)** con menú rápido (*Play/Pause, Siguiente, Anterior, Abrir, Salir*) para escuchar sin ocupar la barra de tareas.
  - **Discord Rich Presence** vía IPC local (`\\.\pipe\discord-ipc-0`) con interruptor ON/OFF, barra de tiempo y soporte limpio de **portadas**.

### No-Objetivos de V1 (Fuera de alcance · Reservado para V2)
- Distribución de música, descargas, "semillas", cuentas en la nube o sincronización de archivos entre PC y Android.
- **Mini-reproductor flotante compacto** en Windows *(V2)*.
- **Migración a SAF puro (`content://` tree URI)** en Android para compatibilidad con publicación en Google Play Store *(en V1 se prioriza APK local/directo vía `MANAGE_EXTERNAL_STORAGE`)* *(V2)*.
- **Letras online, créditos, *featurings* estructurados y anotaciones por canción:** integración de letras sincronizadas abiertas (p. ej. **LRCLIB**) junto con **API de Genius** (y/o notas locales por pista) para mostrar créditos, artistas invitados (*featurings*) estructurados y anotaciones independientes por canción — diferenciando notas del álbum (*Liner Notes*) de notas/anotaciones por pista *(V2; en V1 los títulos con `feat.` se muestran íntegros)* .
- Edición/escritura destructiva de tags ID3/Vorbis en disco *(V1 es estrictamente solo lectura sobre los archivos de audio)*.
- Ecualizador paramétrico avanzado, ReplayGain DSP o reproducción de vídeo completo *(V2)*.

---

## 3. Arquitectura de 3 Capas (`lib/`)

Separación estricta heredada de `Perfil 1`:

1. **`lib/core/` — Dominio y lógica pura (Dart puro; cero imports de `flutter`, `dart:io` de red/IPC ni plugins):**
   - Modelos inmutables: `Track`, `Album`, `DiscGroup`, `PlaybackQueue`, `LrcLine`, `LinerNote`, `AlbumSkinId`, `DiscordActivityPayload`.
   - Normalizador de metadatos y parser de nombres de fichero/carpeta.
   - Resolvedor de portadas por prioridad y extractor de texto limpio desde `.rtf` y `.lrc`.
   - Motor de *matching* de skins (`SkinResolver`).
   - Máquina de estados pura de cola (`PlaybackQueueController`), *shuffle*, *repeat* y regla de retroceso (`< 3s` vs `>= 3s`).
   - Constructor de payload de Discord Rich Presence.
   - **TDD obligatorio (`flutter test`)** sobre toda esta capa.
2. **`lib/services/` — Adaptadores de plataforma y E/S:**
   - `AudioEngineService` (`media_kit` + `audio_service` en Android / SMTC en Windows).
   - `LibraryScannerService` (recorrido recursivo de carpetas, lectura de tags con librería Dart/nativa o `media_kit`, caché local de índice y portadas extraídas).
   - `DiscordRpcService` (cliente Windows Named Pipe `\\.\pipe\discord-ipc-0` + caché de resolución de portadas HTTPS).
   - `DesktopTrayService` (bandeja de sistema en Windows).
   - `SettingsStorageService` (preferencias locales, overrides de skin y mapa local de portadas Discord).
3. **`lib/ui/` — Interfaz Flutter y *Theme Engine*:**
   - Estantería / Biblioteca (*Deadwax Core*), vista *Now Playing*, panel *Queue / Lyrics / Liner Notes*, pantalla de *Ajustes*.
   - Registro de skins (`ThemeEngine`) con los 3 skins dedicados y el fallback.
   - **Cero TDD en widgets/animaciones/layout**; validación real en ventana Windows y dispositivo/emulador Android.

---

## 4. Reglas del Escáner, Metadatos y *Theme Engine* (`WHEN / THEN`)

Todas estas reglas nacen de casos reales de bibliotecas locales y requieren cobertura TDD obligatoria en `test/core/`:

### 4.1 Escaneo de carpetas y limpieza de archivos
1. **Archivos ignorados y carpetas anidadas:**
   - `WHEN` una carpeta raíz contiene archivos `.zip`, `.rar`, `.7z`, `.DS_Store`, `Thumbs.db` o carpetas vacías/duplicadas producidas al descomprimir (ej. `nostalgia, ULTRA/nostalgia, ULTRA/`) `THEN` el escáner ignora archivos no soportados y agrupa las pistas reales sin crear álbumes fantasma ni duplicados.
2. **Tags vacíos o ausentes (`TYER`, `TCON`, `TIT2`):**
   - `WHEN` un archivo trae campos vacíos (`""`) como `TYER` o `TCON` (observado en `nostalgia, ULTRA`) `THEN` se normalizan a `null` (nunca `0`, `1970` ni `"Unknown Genre"`).
   - `WHEN` falta `TIT2` (título) `THEN` se deriva del nombre de archivo limpiando prefijos basura comunes (`tagmp3_`, numeración `01-`, `1-01 `), convirtiendo `-`/`_` en espacios o apóstrofes conocidos y capitalizando limpiamente.
3. **Discos múltiples con `TPOS` inconsistente:**
   - `WHEN` las pistas de un álbum declaran `TPOS` inconsistente entre discos (observado en `Unreleased, MISC`: Disco 1 etiquetado como `1/1` y Disco 2 como `2/2`, junto a nombres `1-01`..`1-15` y `2-01`..`2-18`) `THEN` el agrupador confía en el índice de disco (`1`, `2`), recalcula `totalDiscs = max(discNumbers)` (`2`) y ordena determinísticamente por `(discNumber, trackNumber, filename)`.
4. **Resolución de portada de mayor calidad:**
   - `WHEN` una carpeta de álbum contiene imágenes sueltas (`cover.*`, `folder.*`, `front.*` o una imagen única como `nostalcover.png` de `1417×1417` / `2.9 MB`) y las pistas además traen portada embebida `APIC` de baja calidad (`52 KB` en `nostalgia, ULTRA`) `THEN` el resolvedor prioriza la imagen de mayor resolución/tamaño válido; si no hay imagen suelta en carpeta (como en `Unreleased, MISC`), extrae y cachea la portada embebida `APIC` (`337 KB`).

### 4.2 Letras `.lrc` y Notas de Libreto (`.rtf` / `.txt` / `.md`)
5. **Parser `.lrc` sincronizado:**
   - `WHEN` existe `<nombre_pista>.lrc` junto al audio `THEN` se parsean timestamps `[mm:ss.xx]` / `[mm:ss.xxx]` (incluyendo múltiples timestamps por línea como `[00:12.00][01:05.50]Estribillo`), se ordenan cronológicamente y se ignoran tags de cabecera (`[ar:]`, `[ti:]`, `[offset:]` aplicando `offset` en ms si existe).
6. **Parser de notas de libreto `.rtf`:**
   - `WHEN` la carpeta del álbum contiene archivos `.txt`, `.md` o `.rtf` (observado: `the thank yous (Autosaved) (1).rtf` en `nostalgia, ULTRA`) `THEN` se detectan como *Liner Notes* del álbum; para `.rtf`, el parser en `lib/core/` elimina cabeceras (`{\fonttbl...}`, `{\colortbl...}`), palabras de control (`\pard`, `\fs26`, `\cf0`) y decodifica saltos de línea y escapes hexadecimales `\'xx` devolviendo texto plano limpio.

### 4.3 Resolución de *Skins* (`SkinResolver`)
7. **Normalización tolerante:**
   - `WHEN` se evalúa un álbum para asignar skin `THEN` se normalizan `albumTitle` y `artist` (minúsculas, eliminación de signos `, . ! ? - _`, eliminación de sufijos de edición entre paréntesis/corchetes como `(CDQ)`, `[Remastered]`, `(Deluxe)`, colapso de espacios).
   - `nostalgia, ULTRA`, `Nostalgia, Ultra.` y `nostalgia ultra` resuelven a `AlbumSkinId.nostalgiaUltra`.
   - `Unreleased, MISC`, `Unreleased, MISC.` y `unreleased misc` resuelven a `AlbumSkinId.unreleasedMisc`.
   - `Endless`, `ENDLESS` y `Endless (CDQ)` resuelven a `AlbumSkinId.endless`.
   - Cualquier otro álbum resuelve a `AlbumSkinId.deadwaxCore`.
8. **Override manual:**
   - `WHEN` el usuario asigna manualmente un skin a un álbum (o desactiva el skin dedicado para verlo en *Deadwax Core*) `THEN` el override local prevalece sobre la detección automática.

### 4.4 Reproducción, Cola y Resiliencia
9. **Regla de pista anterior (`< 3s` vs `>= 3s`):**
   - `WHEN` el usuario pulsa *Anterior* con `position >= 3000 ms` `THEN` reinicia la pista actual a `00:00`; `WHEN` `position < 3000 ms` `THEN` salta a la pista anterior de la cola.
10. **Archivo movido o borrado:**
    - `WHEN` una pista indexada deja de existir en disco al intentar reproducirla `THEN` el reproductor la marca como no disponible con aviso inline discreto (sin crash ni bloqueo) y permite re-escanear la biblioteca o avanzar a la siguiente pista válida.
11. **Archivo de audio único con hoja `.cue` / capítulos por timestamp:**
    - `WHEN` una carpeta de álbum contiene un archivo de audio continuo junto a una hoja `.cue` estándar (o archivo de capítulos `.chapters.json` / `.txt` con marcas `mm:ss` / `hh:mm:ss`) `THEN` el parser puro en `lib/core/` descompone el audio en pistas virtuales ordenadas con `(startMs, endMs)`, sin duplicar el archivo fuente en disco ni crear un álbum duplicado, y la reproducción continua actualiza pista activa, barra de capítulos, cola y Discord RPC en *gapless* real al cruzar cada marca de tiempo (permitiendo *seek* directo a cualquier capítulo).

---

## 5. Contrato Discord Rich Presence (Windows) y Portadas

El protocolo IPC local de Discord (`\\.\pipe\discord-ipc-0`) **no acepta rutas locales (`C:\...`) ni subida de bytes locales** para `assets.large_image`, pero **sí acepta URLs públicas `https://`** o **claves de assets** de la propia aplicación Discord del usuario.

### Estrategia de Portadas en Discord (portadas visibles + repo 100 % limpio)
1. **Nivel 1 — Mapa local del usuario (prioridad máxima, gitignored):** el usuario puede asignar por álbum (desde los ajustes de Deadwax o `discord_covers.json` local) una URL `https://` de portada o una clave de asset de su propia Discord Developer App. Garantiza portada incluso en bootlegs raros como *Unreleased, MISC.*.
2. **Nivel 2 — Búsqueda automática opt-in (caché local):** si no hay override manual y el usuario activa *"Buscar portadas públicas para Discord"*, Deadwax consulta la API abierta de **MusicBrainz + Cover Art Archive** (`coverartarchive.org`, sin API key) por `artist + album` y guarda la URL resultante en caché local para no repetir peticiones.
3. **Nivel 3 — Fallback seguro:** si no hay red, no hay coincidencia o las portadas están desactivadas, se envía la clave de asset genérica `deadwax_vinyl`.

### Reglas del cliente IPC (`WHEN / THEN`)
- `WHEN` Discord no está abierto, se cierra en mitad de una sesión o falla el Named Pipe `THEN` el error se absorbe silenciosamente, el reproductor sigue intacto al 100 % y el cliente reintenta con *backoff* exponencial (máx. cada 30 s).
- `WHEN` está reproduciendo `THEN` se envía actividad (`type: 2`, `status_display_type: 1` para que la lista de miembros muestre `🎵 <Artista>` en vez del nombre de la app, validado en S-01) con `details = track.title`, `state = track.artist`, `assets.large_text = album.title` (sin duplicar el álbum; si falta artista usa el álbum en `state` sin repetirlo en `large_text`; fallback silencioso a `type: 0` con `state = "${track.artist} — ${album.title}"` solo si un cliente lo rechaza), `timestamps = { start, end }` y `assets.large_image` resuelto según los 3 niveles.
- `WHEN` no está sonando música (pausa, detenido, pista finalizada o sin pista) `THEN` se limpia completamente el Rich Presence (`activity: null`) para que no aparezca presencia en Discord cuando no suena audio.
- `DISCORD_APP_ID` se configura localmente (`.env` / ajustes locales; `.env.example` documentado), nunca con secretos privados en Git.

---

## 6. Idioma y Convenciones de Proyecto

- **Código, tests, identificadores y `AGENTS.md`:** inglés.
- **Documentación (`SPEC.md`, `DESIGN.md`, `SLICES.md`) y mensajes de commit:** español.
- **Interfaz de la app (UI):** **bilingüe `ES / EN`** desde V1 (con detección inicial del idioma del sistema y selector manual en *Ajustes*, gestionado vía capa centralizada de localización `l10n`).
