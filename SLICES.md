# SLICES.md — Plan de Entrega Vertical (Deadwax V1)

> **Regla operativa:** `1 slice = 1 sesión limpia`. Validar el riesgo técnico máximo (build Windows + Android, audio `media_kit` y Discord IPC) en el **Slice 1** antes de maquetar los *skins* artesanales.

---

## 1. Mapa de Slices

| Slice | Título | Estado | Foco Principal |
| :--- | :--- | :--- | :--- |
| **S-01** | *Walking Skeleton*, Audio Nativo y Prueba Discord IPC | `Completado` | `flutter doctor`, proyecto base, `media_kit` + `audio_service`, pipe Discord en Windows y CI base |
| **S-02** | Motor de Biblioteca, Parsers y *SkinResolver* (TDD) | `Completado` | Escáner local, `TPOS` inconsistente, portadas HD vs `APIC`, `.lrc`, `.rtf` y *matching* de skins |
| **S-03** | Cola Editable, *Gapless*, Persistencia y *Deadwax Core* UI | `Pendiente` | Estantería base, reproductor funcional, *Up Next*, letras `.lrc`, *Liner Notes* y *System Tray* Windows |
| **S-04** | *Theme Engine* + Skins `nostalgia, ULTRA` y `Unreleased, MISC.` | `Pendiente` | Los 2 primeros skins artesanales probados con biblioteca local real en Windows y Android |
| **S-05** | Skin `Endless`, Overrides Manuales y Discord RPC Completo | `Pendiente` | Tercer skin (`Endless`), selector manual de skin y portadas Discord (local map + Cover Art Archive) |
| **S-06** | Pulido Dual (Windows + Android), Rendimiento y Packaging | `Pendiente` | Pruebas en Android real (lockscreen/BT), consumo RAM/CPU en Windows, CI básica y `README.md` |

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
  - Onboarding de selección de carpeta local + estantería de álbumes (*Archival Museum*, modo **Obsidiana** + toggle **Papel Algodón**) + selector de idioma **`ES / EN`** + vista de detalle de álbum (con separación `Disc 1 / Disc 2` cuando aplique).
  - Reproducción *gapless*, cola editable (*Play Next*, *Add to Queue*, reordenar, borrar), *shuffle/repeat*, persistencia de sesión.
  - Panel/drawer de **Letras `.lrc`** sincronizadas y **Libreto (*Liner Notes*)** mostrando el texto limpio del `.rtf`/`.txt`.
  - Controles de teclado multimedia + **System Tray** en Windows; notificación y *lockscreen* pulidos en Android.
- **Gate:** Reproducción real de principio a fin en Windows (con bandeja del sistema) y Android (pantalla bloqueada) usando biblioteca local real sin fugas en Git.

### S-04 — *Theme Engine* + Skins `nostalgia, ULTRA` y `Unreleased, MISC.`
- **Valor entregable:** Motor de temas extensible en `lib/ui/themes/` y los 2 primeros skins artesanales completos en escritorio y móvil.
- **Alcance:**
  - Contrato `AlbumSkin` (tokens de color/tipografía/textura + widget protagonista de *Now Playing*).
  - Implementación fiel a `DESIGN.md` del skin **`nostalgia, ULTRA`** (incluyendo acceso integrado a *the thank yous*).
  - Implementación fiel a `DESIGN.md` del skin **`Unreleased, MISC.`** (con navegación limpia de Doble Disco).
- **Gate:** Revisión visual en Windows y Android comprobando legibilidad, contraste, transiciones sin tirones y cero desbordes con títulos largos (`Hero (feat. Mick Jones, Paul Simonon & Diplo)`).

### S-05 — Skin `Endless`, Overrides Manuales y Discord RPC Completo
- **Valor entregable:** Tercer skin artesanal listo (probado con álbum de prueba / override manual), selector de skin por álbum y Discord RPC completo con portadas.
- **Alcance:**
  - Implementación del skin **`Endless`** conforme a `DESIGN.md`.
  - UI para asignar manualmente un skin a cualquier álbum (permite previsualizar y usar `Endless` incluso antes de conseguir el álbum).
  - Integración completa de Discord RPC: mapa local de portadas + lookup opt-in en MusicBrainz/Cover Art Archive con caché local + fallback a `deadwax_vinyl` + toggle en ajustes.
- **Gate:** Tests TDD del constructor de payloads y resolución de portadas Discord; verificación real en cliente Discord de Windows con portada visible y cierre/reapertura de Discord sin fallos.

### S-06 — Pulido Dual, Rendimiento y Packaging de Caso de Estudio
- **Valor entregable:** App estable para uso diario en escritorio y móvil + documentación técnica lista como caso de estudio.
- **Alcance:**
  - Revisión de consumo de RAM/CPU en Windows en reposo y reproduciendo; prueba en Android real con auriculares Bluetooth.
  - Ajuste fino visual (espaciados, estados vacíos/error, animaciones respetando fluidez).
  - Validación de GitHub Actions CI y `README.md` técnico con diagrama de arquitectura (sin ningún asset con copyright).
- **Gate:** `flutter analyze`, `flutter test`, build Release Windows y APK Release Android en verde; `git status` y auditoría de historial confirmando cero archivos de audio o portadas privadas.
