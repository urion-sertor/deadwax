<p align="center">
  <img src="assets/branding/deadwax_mark.svg" alt="Logo Run-Out Groove de Deadwax" width="84" height="84" />
</p>

<h1 align="center">DEADWAX</h1>

<p align="center">
  <strong>Reproductor musical <em>local-first</em> multiplataforma con <em>Theme Engine</em> artesanal por álbum.</strong><br/>
  Desarrollado con Flutter y Dart para <strong>Windows Desktop</strong> y <strong>Android</strong>.
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>Español</strong>
</p>

<p align="center">
  <a href="https://github.com/urion-sertor/deadwax/releases/latest"><img src="https://img.shields.io/badge/Descargar-Windows%20%7C%20Android-F8F8F8?style=flat-square&labelColor=080808&color=F8F8F8" alt="Descargar última versión" /></a>
  <a href=".github/workflows/ci.yml"><img src="https://img.shields.io/badge/CI-Higiene%20%7C%20Analyze%20%7C%20Tests-0E0E0E?style=flat-square&labelColor=080808&color=33C26A" alt="CI" /></a>
  <img src="https://img.shields.io/badge/Audio-libmpv%20Gapless-0E0E0E?style=flat-square&labelColor=080808&color=8A8A8A" alt="Motor de Audio" />
  <img src="https://img.shields.io/badge/Datos-100%25%20Local--First-0E0E0E?style=flat-square&labelColor=080808&color=8A8A8A" alt="Local-First" />
</p>

<p align="center">
  <strong>Descarga:</strong> <a href="https://github.com/urion-sertor/deadwax/releases/latest">Última Release en GitHub</a> · <sub>Instalador Windows (<code>.exe</code>), <code>.zip</code> portable y <code>.apk</code> Android</sub>
</p>

---

## Vista previa de interfaz y *Theme Engine*

> Todas las capturas utilizan **carátulas geométricas originales de muestra 100 % libres de derechos**, renderizadas directamente en Deadwax (Windows Desktop y Android).

<p align="center">
  <img src="docs/screenshots/desktop-shelf.png" alt="Deadwax Windows Desktop — Colección Archival Museum" width="100%" />
</p>

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/desktop-nostalgia.png" alt="Skin artesanal nostalgia, ULTRA." width="100%" /><br/>
      <sub><strong><code>nostalgia, ULTRA.</code></strong> — Atmósfera 35mm pino y naranja E30, cassette <em>Chrome Type II</em> y acceso directo al libreto <code>.rtf</code>.</sub>
    </td>
    <td width="50%">
      <img src="docs/screenshots/desktop-endless.png" alt="Skin monocromo ENDLESS Gapless Stream" width="100%" /><br/>
      <sub><strong><code>ENDLESS</code></strong> — Monocromo brutalista con <em>scanlines</em> VHS, capítulos <code>.cue</code> clicables (<code>● GAPLESS STREAM</code>) y panel dividido.</sub>
    </td>
  </tr>
  <tr>
    <td colspan="2">
      <img src="docs/screenshots/desktop-skins.png" alt="Catálogo Theme Engine Skins" width="100%" /><br/>
      <sub><strong>Catálogo del Theme Engine</strong> — Especímenes visuales en vivo, tipografías, paletas y <em>overrides</em> manuales por álbum.</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="docs/screenshots/mobile-shelf.png" alt="Colección Android" width="29%" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/mobile-now-playing.png" alt="Sonando Android con skin" width="29%" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/mobile-queue.png" alt="Cola A continuación Android" width="29%" />
</p>
<p align="center">
  <sub><strong>Android Mobile</strong> — Estantería a una mano en 2 columnas, <em>Sonando</em> a pantalla completa con skin activo y cola editable en 3 bloques.</sub>
</p>

---

## ¿Por qué Deadwax?

Las plataformas de streaming dejan fuera discos clave de la cultura musical: mixtapes de archivo, *bootlegs*, álbumes visuales en archivo único, maquetas y ripeos propios. La mayoría de reproductores locales tratan esas obras como hojas de cálculo frías.

**Deadwax** (en referencia a la banda lisa interior —*dead wax / run-out groove*— entre el último surco de un vinilo y su etiqueta central) trata tu biblioteca local como una colección expuesta en galería:

- **Cero nube, cero cuentas, cero telemetría y estrictamente solo lectura** sobre tus archivos y etiquetas en disco.
- **Estética base *Archival Museum* (`Deadwax Core`)** en modo oscuro Obsidiana (`#080808` / `#F8F8F8`), carátulas enmarcadas a `0px` e instrumentación monoespaciada tabular.
- ***Theme Engine* artesanal por álbum:** los discos compatibles transforman dinámicamente paleta, tipografía, atmósfera y artefacto protagonista de *Sonando* manteniendo intacta la ergonomía de reproducción.

---

## Funcionalidades clave (V1.0)

### Motor de audio y cola
- **Reproducción *gapless* de alta fidelidad (`media_kit` / `libmpv`):** soporte nativo para `FLAC`, `ALAC`, `WAV`, `MP3`, `M4A/AAC`, `OGG` y `OPUS` sin cortes silenciosos entre pistas continuas (tubería estrictamente de audio con `vid=no` y `audio-display=no`).
- **Hojas `.cue` y capítulos en archivo único:** descompone álbumes continuos en pistas virtuales `(startMs, endMs)` con transición *gapless* real al cruzar marcas de tiempo, *seek* directo por capítulo y sincronización completa con cola y Discord RPC, sin duplicar archivos en disco.
- **Cola editable estilo Spotify (*A continuación*):** bloques diferenciados (*Sonando ahora*, *Siguiente en la cola* con vaciado independiente y *Siguiente desde*), reordenación, *shuffle* sin interrumpir la canción actual, repetición (`off / all / one`), regla de retroceso (`< 3s` vs `>= 3s`) y persistencia de sesión.

### Escáner local robusto
- **Normalización ante bibliotecas reales:** limpia prefijos basura (`tagmp3_`, numeración), normaliza campos vacíos a `null`, corrige discos múltiples con `TPOS` inconsistente (`1/1` + `2/2` → `2` discos) e ignora archivos comprimidos y carpetas duplicadas al descomprimir.
- **Resolución inteligente de portadas:** prioriza carátulas sueltas en alta resolución frente a miniaturas embebidas `APIC` de bajo peso, extrayendo y cacheando `APIC` cuando no existe imagen en carpeta.
- **Letras locales y libreto (*Liner Notes*):** parser `.lrc` sincronizado (múltiples timestamps por línea, `[offset:]`, salto al pulsar y auto-scroll), letras `.txt` estáticas y parser puro en Dart para leer libretos `.rtf` / `.txt` / `.md` limpios.

### *Theme Engine* artesanal
- **`Deadwax Core` (base):** *Archival Museum* en Obsidiana con velo ambiental sutil (`<= 12 %`) muestreado de la carátula del álbum.
- **`nostalgia, ULTRA.`:** atmósfera 35mm verde pino y naranja E30, tipografía fiel a la portada (`Caprasimo` + `IBM Plex Mono`), cassette mecánico *Chrome Type II* con rotación controlada y acceso directo al libreto `.rtf`.
- **`unreleased, MISC.`:** paleta grafito de archivo, bermellón y papel manila, tarjeta *Ampex 456* con sello `UNOFFICIAL ARCHIVE`, indicador `REEL 1/2` y conmutador de doble disco.
- **`ENDLESS`:** atmósfera monocroma fría tipo VHS con *scanlines* sutiles, tipografía geométrica `Jost` en mayúsculas y barra continua interactiva `● GAPLESS STREAM` (`CH XX / YY`).
- **Control global y *overrides* por álbum:** activa o desactiva skins globalmente o asigna manualmente cualquier skin (o `Deadwax Core`) a cualquier disco desde *Ajustes*.

### Integración nativa dual
- **Windows Desktop:**
  - **Barra de título integrada sin bordes** en Win32 puro (arrastre nativo con *Aero Snap*, doble clic para maximizar/restaurar, redimensionado nativo y botones de ventana dibujados en rejilla óptica `10×10`).
  - **Bandeja del sistema (*System Tray*)** nativa: cerrar con `×` minimiza a bandeja por defecto, menú rápido localizado, teclas multimedia globales de hardware y pausa automática de tickers (`TickerMode`) al ocultar la ventana para mantener consumo cercano a 0 %.
  - **Discord Rich Presence** resiliente mediante Named Pipe local (`\\.\pipe\discord-ipc-0`) con tipo `Listening` (`type: 2`, `status_display_type: 1`), separación limpia de *featurings*, reconexión silenciosa con *backoff* exponencial y mapa local persistente de portadas (`discord_covers.json`, fuera de Git).
- **Android Mobile:**
  - Ergonomía a una mano: gesto deslizar izquierda → derecha para añadir a la cola, derecha → izquierda en cola para quitar, historial interno con el botón Atrás y mini-reproductor expandible.
  - Reproducción en segundo plano, carátula en pantalla bloqueada, icono monocromo en barra de estado (`ic_stat_deadwax`) y control completo de auriculares Bluetooth AVRCP / foco de audio vía `audio_service` + `audio_session`.
  - Iconos adaptativos (`mipmap-anydpi-v26` + capa `<monochrome>` Android 13+) y *splash* de arranque oscuro `#080808`.
- **Interfaz bilingüe (`ES / EN`):** cambio instantáneo sin detener la música y título personalizable para la sección principal (`COLECCIÓN / ARCHIVO / BIBLIOTECA / propio` en ES; `SHELF / ARCHIVE / LIBRARY / custom` en EN).

---

## Arquitectura

Deadwax aplica una **separación estricta en 3 capas**, verificada automáticamente por [architecture_boundaries_test.dart](test/core/architecture_boundaries_test.dart):

```mermaid
flowchart TB
    subgraph UI["lib/ui/ — Presentación y Theme Engine (Flutter)"]
        Shell["DeadwaxShellScreen\n(Shell Responsivo Escritorio / Móvil)"]
        Chrome["DeadwaxTopChromeBar\n(Cabecera Win32 Sin Bordes + Logo Run-Out)"]
        Themes["ThemeEngine\n(Core · nostalgia, ULTRA · unreleased, MISC · Endless)"]
        Widgets["Transporte · Cola · Letras .lrc · Libreto"]
    end

    subgraph Services["lib/services/ — Adaptadores de Plataforma y E/S"]
        Coord["PlaybackCoordinator"]
        Audio["MediaKitAudioEngineService\n(libmpv + Android audio_service)"]
        Scanner["LibraryScannerService\n(Índice JSON Atómico Incremental)"]
        Discord["DiscordRpcService\n(Named Pipe Windows IPC + Portadas)"]
        Tray["DesktopTrayService\n(MethodChannel Win32 · Tray · Ventana)"]
        Storage["SettingsStorageService\n(Ajustes · Overrides · Sesión)"]
    end

    subgraph Core["lib/core/ — Motor de Dominio Dart Puro (TDD Estricto · Cero Imports Flutter/Plugins)"]
        Models["Modelos Inmutables\n(Track · Album · DiscGroup · Settings · Snapshots)"]
        Parsers["Parsers\n(ID3/Vorbis · .cue · .lrc · .rtf · Cabeceras Imagen)"]
        Logic["Lógica de Dominio\n(MetadataNormalizer · AlbumGrouper · ArtworkResolver\nSkinResolver · PlaybackQueueController · DiscordPayload)"]
        L10n["Localización Bilingüe (ES / EN)"]
    end

    UI --> Services
    UI --> Core
    Services --> Core
```

| Capa | Carpeta | Responsabilidad y límites |
| :--- | :--- | :--- |
| **Dominio puro** | `lib/core/` | **Solo Dart puro.** Cero imports de `flutter`, `dart:io`, `media_kit`, `audio_service` ni canales de plataforma. Cubierto con TDD obligatorio (`test/core/`). |
| **Servicios** | `lib/services/` | Adaptadores de audio *gapless* (`libmpv`), `MediaSession`/`AudioSession` en Android, escáner local, caché JSON atómica, Named Pipe de Discord y canal Win32 de bandeja/ventana. |
| **Interfaz y Skins** | `lib/ui/` | Shell adaptable Escritorio (`>= 960px`) / Móvil (`< 960px`), controles compartidos, contrato `AlbumSkinSpec` y artefactos visuales por álbum. |

---

## Propiedad intelectual e higiene del repositorio

Este repositorio contiene **exclusivamente código fuente, tipografías libres (SIL OFL) e identidad gráfica propia de Deadwax**.

- **Cero audios, carátulas privadas, `.lrc`, `.cue`, `.rtf`, secretos ni *keystores*** en el historial Git.
- Blindado en tres niveles:
  1. Reglas estrictas en [`.gitignore`](.gitignore).
  2. Tests automáticos de contrato en [`test/core/architecture_boundaries_test.dart`](test/core/architecture_boundaries_test.dart).
  3. Job [`hygiene`](.github/workflows/ci.yml) en GitHub Actions que bloquea binarios multimedia y secretos locales en cada *push* y *pull request*.

---

## Puesta en marcha

### Requisitos
- **Flutter SDK** (canal estable, Dart `>= 3.14`)
- **Windows:** Visual Studio con *Desarrollo de escritorio con C++*
- **Android:** JDK 17+, Android SDK y `adb`

### Instalación y verificación
```bash
flutter pub get

# Análisis estático estricto y suite completa de tests
flutter analyze --fatal-infos --fatal-warnings
flutter test --reporter expanded

# Ejecutar en Windows Desktop
flutter run -d windows

# Ejecutar en dispositivo Android conectado
flutter run -d android
```

### Compilación Release y Distribución
```bash
# Ejecutable Release de Windows Desktop
flutter build windows --release

# Opcional: instalar en local con accesos directos en Menú Inicio y Escritorio
pwsh -File windows/installer/install-local.ps1

# Opcional: compilar instalador de Windows con Inno Setup 6
iscc /DMyAppVersion=1.0.0 windows/installer/deadwax.iss

# APK Release de Android
flutter build apk --release
```

Al subir un tag semántico (`v*`, p. ej. `git tag v1.0.1 && git push origin v1.0.1`), [`.github/workflows/release.yml`](.github/workflows/release.yml) compila y publica automáticamente una **GitHub Release** con:
- `Deadwax-Setup-vX.Y.Z-windows-x64.exe` (instalador Inno Setup por usuario con accesos directos en Menú Inicio y Escritorio)
- `Deadwax-vX.Y.Z-windows-x64-portable.zip`
- `Deadwax-vX.Y.Z-android.apk` (exige los secretos `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` y `ANDROID_KEY_ALIAS` para impedir publicar un APK firmado con clave debug)
- `SHA256SUMS.txt` (hashes de integridad de cada binario publicado)

> **Aviso de Windows SmartScreen:** Al ser una release independiente sin certificado comercial EV de firma de código, Windows Defender SmartScreen puede mostrar un aviso inicial (*Más información → Ejecutar de todas formas*). Puedes comprobar la integridad de cualquier descarga con `SHA256SUMS.txt`.

### Opcional: Discord Rich Presence (Windows)
1. Copia `.env.example` a `.env` (ignorado por Git) y añade tu *Application ID* de Discord:
   ```env
   DISCORD_APP_ID=tu_discord_application_id
   ```
   *(También puedes configurar el ID y las URLs públicas de portadas por álbum directamente desde **Ajustes** en Deadwax.)*
2. Sube [`assets/branding/deadwax_logo.png`](assets/branding/deadwax_logo.png) a tu *Discord Developer Portal* (**Rich Presence → Art Assets**) con la clave `deadwax_vinyl` como icono base de respaldo.

### Opcional: Firma Release propia en Android
Para firmar tus APKs locales con tu propia clave persistente (y poder instalar futuras actualizaciones encima sin perder datos ni desinstalar), crea el archivo local `android/key.properties` (ignorado por Git):

```properties
storePassword=TU_PASSWORD
keyPassword=TU_PASSWORD
keyAlias=deadwax
storeFile=deadwax-release.jks
```

Si `android/key.properties` no existe (por ejemplo en GitHub Actions CI), [`android/app/build.gradle.kts`](android/app/build.gradle.kts) realiza automáticamente *fallback* a la firma debug sin romper el build.

---

## Documentación y Hoja de Ruta V2

- Especificación funcional y reglas `WHEN / THEN`: [`SPEC.md`](SPEC.md)
- Sistema visual y tokens de skins: [`DESIGN.md`](DESIGN.md)
- Plan de slices y backlog V2: [`SLICES.md`](SLICES.md)

**Previsto para V2:** panel de *Info* y *Changelog*, letras sincronizadas abiertas y anotaciones por canción (LRCLIB / Genius), canciones favoritas (*Me gusta*), páginas dedicadas por artista, historial de reproducciones exportable a CSV, nuevos *skins* artesanales (empezando por `Owl Pharaoh`), modo Android SAF puro y mini-reproductor flotante en Windows.

---

## Licencia y Avisos Legales

Copyright © 2026 Oriol Torres (`urion-sertor`). **Todos los derechos reservados (*All Rights Reserved*).**

Este repositorio es público como pieza de portfolio técnico y caso de estudio. Puedes revisar el código fuente, la arquitectura y los tests, así como descargar las *releases* oficiales para uso personal y no comercial, pero no se concede licencia para copiar, modificar, redistribuir ni utilizar comercialmente este software o sus recursos sin autorización expresa por escrito.

- **Licencias Open Source de terceros:** Deadwax enlaza dinámicamente `libmpv` / `FFmpeg` (LGPL) mediante `media_kit` (MIT) e incluye tipografías libres SIL OFL 1.1. Las atribuciones completas y enlaces al código fuente están documentados en [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) y disponibles dentro de la app en **Ajustes → Licencias**.
- **Aviso de no afiliación:** Deadwax es un reproductor local independiente sin ánimo de lucro. Los *skins* por álbum reaccionan únicamente a los metadatos locales de archivos que ya posee el usuario; no se incluye ni distribuye audio, carátulas ni letras con copyright, y el proyecto no tiene afiliación ni respaldo de ningún artista, discográfica ni Discord Inc.
