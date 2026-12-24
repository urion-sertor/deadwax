# SLICES.md — Plan de Entrega Vertical (Deadwax V1)

> **Regla operativa:** `1 slice = 1 sesión limpia`. Validar el riesgo técnico máximo (build Windows + Android, audio `media_kit` y Discord IPC) en el **Slice 1** antes de maquetar los *skins* artesanales.

---

## 1. Mapa de Slices

| Slice | Título | Estado | Foco Principal |
| :--- | :--- | :--- | :--- |
| **S-01** | *Walking Skeleton*, Audio Nativo y Prueba Discord IPC | `Completado` | `flutter doctor`, proyecto base, `media_kit` + `audio_service`, pipe Discord en Windows y CI base |
| **S-02** | Motor de Biblioteca, Parsers y *SkinResolver* (TDD) | `Completado` | Escáner local, `TPOS` inconsistente, portadas HD vs `APIC`, `.lrc`, `.rtf` y *matching* de skins |
| **S-03** | Cola Editable, *Gapless*, Persistencia y *Deadwax Core* UI | `Completado` | Colección personalizable, reproductor *gapless*, *Up Next*, `.lrc`, *Liner Notes* y *System Tray* Win32 |
| **S-04** | *Theme Engine* + Skins `nostalgia, ULTRA` y `Unreleased, MISC.` | `Completado` | Los 2 primeros skins artesanales probados con biblioteca local real en Windows y Android |
| **S-05** | Skin `Endless`, Capítulos `.cue`, Overrides y Discord RPC | `Completado` | Tercer skin (`Endless`), pistas virtuales `.cue`/timestamps, overrides manuales, featurings limpios y portadas Discord persistentes |
| **S-06** | Pulido Dual (Windows + Android), Branding y Packaging | `Pendiente` | Logo propio (Win/Android), barra de título integrada en Windows, pruebas Android real (lockscreen/BT), RAM/CPU y `README.md` |

---

## 2. Dependencias

```mermaid
flowchart LR
    S01["S-01: Skeleton + Audio + Discord IPC"]
    S02["S-02: Biblioteca + Parsers TDD"]
    S03["S-03: Cola + Core UI + Tray"]
    S04["S-04: Theme Engine + 2 Skins"]
    S05["S-05: Skin Endless + Discord Covers"]
    S06["S-06: Pulido Dual + QA + README"]

    S01 --> S02
    S02 --> S03
    S03 --> S04
    S04 --> S05
    S05 --> S06
```

---

## 3. Definición y Gates por Slice

### S-01 — *Walking Skeleton*, Audio Nativo y Prueba Discord IPC
- **Valor entregable:** Repo Git inicializado (privado, `.gitignore` verificado sin audios), proyecto Flutter compilando en **Windows** y **Android**, capaz de reproducir 1 pista local real con `media_kit` + `audio_service` y mandar un *heartbeat* real a `\\.\pipe\discord-ipc-0` en Windows.
- **Alcance:**
  - `git init` verificando que `git status` **no rastrea** carpetas locales de audio ni ningún archivo multimedia.
  - Creación de estructura Flutter + carpetas `lib/core/`, `lib/services/`, `lib/ui/` y `test/core/`.
  - PoC funcional de `media_kit` reproduciendo una pista local en Windows y Android (verificando segundo plano en Android).
  - PoC funcional del cliente Windows Named Pipe `\\.\pipe\discord-ipc-0` probando `type: 2` (*Listening*) y tolerancia a Discord cerrado.
- **Gate:** `flutter analyze` y `flutter test` en verde; build Windows ejecutada con sonido + presencia visible en Discord; build APK/emulador Android arrancando y sonando.

### S-02 — Motor de Biblioteca, Parsers y *SkinResolver* (TDD)
- **Valor entregable:** Toda la lógica pura en `lib/core/` cubierta con TDD y servicio de escaneo real funcionando sobre carpetas locales.
- **Alcance:**
  - Normalización de metadatos, limpieza de prefijos (`tagmp3_`), agrupación multi-disco con `TPOS` inconsistente (`1/1` + `2/2`).
  - Resolución de portada de mayor calidad (carpeta vs `APIC`).
  - Parsers puros de `.lrc` sincronizado y `.rtf` de libreto (`the thank yous`).
  - `SkinResolver` tolerante + overrides + máquina de estados pura de cola (`PlaybackQueueController`).
  - Adaptador `LibraryScannerService` con persistencia local de índice en SQLite/JSON para arranque instantáneo.
- **Gate:** Suite TDD `flutter test` en verde cubriendo todos los casos `WHEN/THEN` de [SPEC.md](SPEC.md); cero imports de Flutter o plugins dentro de `lib/core/`.

### S-03 — Cola Editable, *Gapless*, Persistencia y *Deadwax Core* UI
- **Valor entregable:** Reproductor completo y usable a diario en Windows y Android bajo la estética base elegida en `DESIGN.md`.
- **Alcance:**
  - Onboarding de selección de carpeta local + vista de colección (*Archival Museum*, modo **Obsidiana** + toggle **Papel Algodón**, nombre personalizable `COLECCIÓN / ARCHIVO / BIBLIOTECA / personalizado` en `ES` y `SHELF` por defecto en `EN`) + selector de idioma **`ES / EN`** + vista de detalle de álbum (con separación `Disc 1 / Disc 2` cuando aplique).
  - Interacción dual pulida: en Windows cursor `click`, sin *tooltips* redundantes, doble clic + clic derecho en filas de canciones y 1 clic en álbumes; en Android 1 toque y *seek* exacto sin caché de disco en `libmpv`.
  - Reproducción *gapless*, cola editable estilo Spotify (*Sonando ahora*, *Siguiente en la cola* por delante del álbum con vaciado independiente, *Siguiente desde*, reordenar y quitar), *shuffle/repeat*, persistencia de sesión.
  - Panel/drawer de **Letras `.lrc`** sincronizadas y **Libreto (*Liner Notes*)** mostrando el texto limpio del `.rtf`/`.txt` (incluyendo carpetas anidadas y permiso `MANAGE_EXTERNAL_STORAGE` con re-escaneo automático en Android).
  - Controles de teclado multimedia + **System Tray** Win32 nativo en Windows (cerrar con `X` minimiza a bandeja por defecto); notificación y *lockscreen* pulidos con carátula en Android.
- **Gate:** Reproducción real de principio a fin en Windows (con bandeja del sistema) y Android (pantalla bloqueada) usando biblioteca local real sin fugas en Git.

### S-04 — *Theme Engine* + Skins `nostalgia, ULTRA` y `Unreleased, MISC.`
- **Valor entregable:** Motor de temas extensible en `lib/ui/themes/` y los 2 primeros skins artesanales completos en escritorio y móvil.
- **Alcance:**
  - Contrato `AlbumSkinSpec` (`AlbumThemeTokens`, backdrop atmosférico, *wordmark* de carátula y artefacto protagonista de *Sonando*) y catálogo `Skins` (en sidebar en PC y dentro de *Ajustes* en Android).
  - **Refinación tipográfica consensuada:** fuentes SIL OFL locales `Caprasimo`, `IBM Plex Mono`, `DM Sans` y `JetBrains Mono` fieles a las portadas físicas (`nostalgia, ULTRA.` y `unreleased, MISC.`).
  - Implementación de **`nostalgia, ULTRA.`** (atmósfera 35mm verde pino + naranja E30, cassette mecánico *Chrome Type II* en escritorio y acceso integrado a *the thank yous*) y **`unreleased, MISC.`** (atmósfera grafito + bermellón + manila, tarjeta *Ampex 456* con sello `UNOFFICIAL ARCHIVE`, `REEL`, `EMBEDDED APIC` y Doble Disco).
  - Refinamiento UX dual: estética base consolidada en modo oscuro único (**Obsidiana**), vista protagonista limpia por defecto en **`SONANDO`** (con panel lateral plegable desde iconos de la barra inferior), botones compactos en ficha de álbum, portadas decodificadas a alta nitidez (`FilterQuality.high`), *Now Playing* móvil sin artefactos intrusivos, y corrección TDD del bug de *skip* rápido y sincronización ligera de `MediaSession` en Android.
- **Gate:** Revisión visual en Windows y Android comprobando legibilidad, contraste, transiciones sin tirones y cero desbordes con títulos largos (`Hero (feat. Mick Jones, Paul Simonon & Diplo)`).

### S-05 — Skin `Endless`, Capítulos `.cue`, Overrides Manuales y Discord RPC Completo
- **Valor entregable:** Tercer skin artesanal listo, soporte genérico de álbumes en archivo único con `.cue`/timestamps, selector manual de skin por álbum y Discord RPC completo con portadas persistentes.
- **Alcance:**
  - **Parser puro `.cue` / capítulos (TDD en `lib/core/`):** descomposición de archivos de audio continuos en pistas virtuales `(startMs, endMs)` con transición *gapless* real al cruzar timestamps, *seek* directo por capítulo y sincronización con cola, barra de capítulos y Discord RPC.
  - Implementación del skin **`Endless`** conforme a `DESIGN.md` (tipografía geométrica `Jost`, monocromo frío B&N con *scanlines* sutiles y barra continua `● GAPLESS STREAM` con segmentos `CH XX / YY`).
  - UI centralizada en *Ajustes* para activar/desactivar skins de forma global y asignar manualmente cualquier skin (o *Deadwax Core*) a cualquier álbum.
  - Separación visual no destructiva de *(feat. ...)* con *marquee* horizontal fluido en *Now Playing* móvil y formato limpio en Discord (`título` limpio + artistas separados por comas).
  - Integración completa de Discord RPC: mapa local persistente de portadas por álbum desde *Ajustes* (`discord_covers.json`) + fallback seguro al icono base (`deadwax_vinyl`) + atajos globales de teclado en Windows y etiqueta dinámica de cierre/bandeja.
- **Gate:** Tests TDD del parser `.cue`/capítulos, parser de *featurings*, constructor de payloads y resolución de portadas Discord; verificación real en Windows (incluyendo cliente Discord con portada visible y cierre/reapertura sin fallos) y Android.

### S-06 — Pulido Dual, Branding, Rendimiento y Packaging de Caso de Estudio
- **Valor entregable:** App estable para uso diario en escritorio y móvil con identidad de marca propia (logo + ventana integrada en Windows) y documentación técnica lista como caso de estudio.
- **Alcance:**
  - **Logo e iconos oficiales de Deadwax:** diseño y generación del icono de app para Windows (`.ico` en `windows/runner/resources/app_icon.ico`, barra de tareas y System Tray) e iconos adaptativos para Android (`mipmap-*` / foreground + background).
  - **Barra de título integrada sin bordes en Windows Desktop:** sustituir la cabecera nativa de Windows por una cabecera integrada en la propia UI de Deadwax con zona de arrastre de ventana, doble clic para maximizar/restaurar y controles propios de minimizar, maximizar/restaurar y cerrar (respetando la preferencia de minimizar a bandeja).
  - Revisión de consumo de RAM/CPU en Windows en reposo y reproduciendo; prueba en Android real con auriculares Bluetooth.
  - Ajuste fino visual (espaciados, estados vacíos/error, animaciones respetando fluidez).
  - Validación de GitHub Actions CI y `README.md` técnico con diagrama de arquitectura (sin ningún asset con copyright).
- **Gate:** `flutter analyze`, `flutter test`, build Release Windows y APK Release Android en verde; `git status` y auditoría de historial confirmando cero archivos de audio o portadas privadas.

---

## 4. Backlog V2 (Post-V1 · Decisiones registradas)

Elementos acordados para entregas futuras tras cerrar V1 (`S-06`), entregables de forma incremental mediante funcionalidades intermedias según prioridad:
- **Letras sincronizadas abiertas + Créditos y anotaciones por canción:** integración opt-in de **LRCLIB** (letras `.lrc` abiertas) y **API de Genius** (y/o notas locales por pista) para mostrar créditos y anotaciones independientes por canción, diferenciándolas de las notas globales del álbum (*Liner Notes*).
- **Lista de canciones favoritas (*Me gusta*):** colección rápida estilo Spotify para marcar/desmarcar pistas favoritas y reproducirlas directamente en Windows y Android.
- **Página del artista:** vista dedicada por artista estilo Spotify que agrupa sus álbumes, mixtapes y pistas presentes en la biblioteca local.
- **Historial de reproducciones + exportación CSV:** bloque de reproducciones recientes a corto plazo (para volver rápidamente a canciones escuchadas) junto a un registro histórico persistente en segundo plano exportable a `.csv` (al estilo *Exportify*).
- **Buzón de solicitudes directo a correo:** formulario integrado tanto en escritorio como en móvil para enviar peticiones de nuevos álbumes, *skins* o funcionalidades directamente al correo del autor.
- **Exploración de versión Web (PWA *local-first*):** investigar una versión web apoyada en carga local del navegador (*File System Access API*) que conserve el principio 100 % libre de alojamiento de audio con copyright.
- **Nuevos *skins* artesanales para futuros mixtapes locales:** catálogo extensible empezando por **`Owl Pharaoh`** (*Travis Scott*, 2013) y otros proyectos no publicados en plataformas de streaming.
- **Almacenamiento Android vía SAF puro (`content://` tree URI):** alternativa opcional a `MANAGE_EXTERNAL_STORAGE` si Deadwax se distribuye en Google Play Store.
- **Mini-reproductor flotante compacto** en Windows.
- **Audio avanzado:** ecualizador paramétrico, ReplayGain DSP y soporte opcional de vídeo.
