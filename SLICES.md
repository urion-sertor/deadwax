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
| **S-06** | Pulido Dual (Windows + Android), Branding y Packaging | `Completado` | Logo oficial *Run-Out Groove* (Win/Android/Discord), cabecera integrada sin bordes Win32, optimización RAM/CPU, keystore Android, CI y `README.md` / `README.es.md` |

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
- **Valor entregable:** App estable para uso diario en escritorio y móvil con identidad de marca propia (*Run-Out Groove*), ventana integrada en Windows, firma release Android, instalador de escritorio y documentación bilingüe lista como caso de estudio (`v1.0.0`).
- **Alcance:**
  - **Branding oficial (*Run-Out Groove*):** icono multi-resolución Windows (`app_icon.ico` en ejecutable, barra de tareas y *System Tray*), iconos adaptativos + `<monochrome>` Android, icono monocromo de notificación (`ic_stat_deadwax.xml` blindado con `keep.xml`), *splash* oscuro `#080808` y PNG `1024×1024` para Discord (`deadwax_vinyl`).
  - **Barra de título integrada sin bordes en Windows Desktop:** Win32 nativo (`WM_NCCALCSIZE`, *Aero Snap*, doble clic maximizar/restaurar, controles `10×10` ópticamente equilibrados, gestión `SIZE_MINIMIZED`) y gestión en *Ajustes* de accesos directos (Escritorio / Menú Inicio) y ubicación de instalación.
  - **Optimización y QA real:** `TickerMode` en bandeja, `libmpv` solo-audio (`vid=no`, `audio-display=no`), decodificación responsiva de portadas, medición real RAM/CPU en Release Windows y prueba en Android 16 físico (lockscreen/Bluetooth).
  - **Packaging, CI y caso de estudio:** instalador Windows Inno Setup (`windows/installer/deadwax.iss`), firma release Android (`key.properties` con *fallback* en CI), workflow automático de **GitHub Releases** (`release.yml`), higiene reforzada en `ci.yml` y documentación bilingüe (`README.md` + `README.es.md`).
- **Gate:** `dart analyze --fatal-infos --fatal-warnings`, `flutter test` (`141/141`), build Release Windows, APK Release firmado verificado en Android real y auditoría de historial Git limpia.

---

## 4. Hoja de Ruta V2 (Post-`v1.0.0` · Estructura de Slices)

Tras cerrar `v1.0.0` (y desplegar la web personal del autor `myweb`), la evolución continúa con entregas pequeñas (`1 slice = 1 release menor`):

| Slice | Versión | Foco | Alcance resumido |
| :--- | :--- | :--- | :--- |
| **S-07** | `v1.1.0` | **Identidad, Actualizaciones y Uso Diario** | Botón **Info** junto a `ES/EN` (*Changelog*, comprobador de actualizaciones vía GitHub Releases con descarga *in-place*, enlaces a `myweb`, LinkedIn y GitHub, y buzón de solicitudes por correo) + **Favoritos (*Me gusta*)** + **Historial reciente y exportación CSV** |
| **S-08** | `v1.2.0` | **Catálogo Profundo y Letras Abiertas** | **Página de Artista** (álbumes, mixtapes y pistas locales) + **letras sincronizadas abiertas (LRCLIB)** + créditos y anotaciones por canción (API Genius opt-in y/o notas locales por pista) |
| **S-09** | `v1.3.0` | **Tienda Compacta de Skins + Nueva Oleada** | Rediseño de `Skins` a **catálogo compacto expandible (*Skin Store*)** con instalación/activación bajo demanda + primera tanda de 2–3 *skins* artesanales nuevos |
| **S-10** | `v2.0.0` | **Power-User y Plataforma** | **Mini-reproductor flotante** en Windows, **EQ / ReplayGain DSP** y evaluación de **Android SAF puro** (Play Store) o **PWA web *local-first*** (*File System Access API*) |

- **Candidatos de nuevos *skins* artesanales (por confirmar):** `Owl Pharaoh` (*Travis Scott*), `Yandhi`, `Cruel Winter` y `Good Ass Job` (*Kanye West*), `The Noise` (*The Weeknd*), `The Lonny Breaux Collection` (*Frank Ocean*), `LOVE'S` (*C. Tangana / Agorazein*), además de futuros discos en español y de *Drake*.
