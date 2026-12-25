<p align="center">
  <img src="assets/branding/deadwax_mark.svg" alt="Deadwax Run-Out Groove Logo" width="84" height="84" />
</p>

<h1 align="center">DEADWAX</h1>

<p align="center">
  <strong>Local-first, cross-platform music player with an artisanal per-album Theme Engine.</strong><br/>
  Built with Flutter &amp; Dart for <strong>Windows Desktop</strong> and <strong>Android</strong>.
</p>

<p align="center">
  <strong>English</strong> · <a href="README.es.md">Español</a>
</p>

<p align="center">
  <a href="https://github.com/urion-sertor/deadwax/releases/latest"><img src="https://img.shields.io/badge/Download-Windows%20%7C%20Android-F8F8F8?style=flat-square&labelColor=080808&color=F8F8F8" alt="Download Latest Release" /></a>
  <a href=".github/workflows/ci.yml"><img src="https://img.shields.io/badge/CI-Hygiene%20%7C%20Analyze%20%7C%20Tests-0E0E0E?style=flat-square&labelColor=080808&color=33C26A" alt="CI" /></a>
  <img src="https://img.shields.io/badge/Audio-libmpv%20Gapless-0E0E0E?style=flat-square&labelColor=080808&color=8A8A8A" alt="Audio Engine" />
  <img src="https://img.shields.io/badge/Storage-100%25%20Local--First-0E0E0E?style=flat-square&labelColor=080808&color=8A8A8A" alt="Local-First" />
</p>

<p align="center">
  <strong>Download:</strong> <a href="https://github.com/urion-sertor/deadwax/releases/latest">Latest GitHub Release</a> · <sub>Windows installer (<code>.exe</code>), portable <code>.zip</code> &amp; Android <code>.apk</code></sub>
</p>

---

## Interface & Theme Engine Preview

> All showcase screenshots use **original, copyright-free geometric specimen artwork** rendered directly in Deadwax (Windows Desktop & Android).

<p align="center">
  <img src="docs/screenshots/desktop-shelf.png" alt="Deadwax Windows Desktop — Archival Museum Shelf" width="100%" />
</p>

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/desktop-nostalgia.png" alt="nostalgia, ULTRA. Artisanal Skin" width="100%" /><br/>
      <sub><strong><code>nostalgia, ULTRA.</code></strong> — 35mm pine &amp; E30 orange atmosphere, <em>Chrome Type II</em> cassette artifact &amp; direct <code>.rtf</code> liner notes.</sub>
    </td>
    <td width="50%">
      <img src="docs/screenshots/desktop-endless.png" alt="ENDLESS Monochrome Gapless Stream Skin" width="100%" /><br/>
      <sub><strong><code>ENDLESS</code></strong> — Brutalist monochrome VHS scanlines, interactive <code>● GAPLESS STREAM</code> <code>.cue</code> chapters &amp; split tracklist panel.</sub>
    </td>
  </tr>
  <tr>
    <td colspan="2">
      <img src="docs/screenshots/desktop-skins.png" alt="Deadwax Theme Engine Skins Catalog" width="100%" /><br/>
      <sub><strong>Theme Engine Catalog</strong> — Live visual specimens, typography stacks, palettes, and per-album skin overrides.</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="docs/screenshots/mobile-shelf.png" alt="Android Shelf" width="29%" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/mobile-now-playing.png" alt="Android Now Playing Skin" width="29%" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/mobile-queue.png" alt="Android Up Next Queue Sheet" width="29%" />
</p>
<p align="center">
  <sub><strong>Android Mobile</strong> — One-handed 2-column gallery, full-bleed per-album Now Playing, and Spotify-model 3-block <em>Up Next</em> queue.</sub>
</p>

---

## Why Deadwax?

Streaming platforms leave out some of the most culturally important recordings — archival mixtapes, unofficial bootlegs, single-file visual albums, demos, and personal physical rips. Most local players treat those records like sterile spreadsheets.

**Deadwax** (named after the smooth *run-out groove* between a vinyl record's final track and its center label) treats local libraries as curated gallery pieces:

- **Zero cloud, zero accounts, zero telemetry, strictly read-only** over your audio files and tags on disk.
- **Archival Museum (`Deadwax Core`)** base aesthetic in pure Obsidiana dark mode (`#080808` / `#F8F8F8`) with `0px` framed cover art and tabular monospaced instrumentation.
- **Artisanal Per-Album Theme Engine:** supported records dynamically transform typography, atmosphere, color tokens, and the *Now Playing* protagonist artifact while preserving identical playback ergonomics.

---

## Key Features (V1.0)

### Audio Engine & Queue
- **High-Fidelity Gapless Playback (`media_kit` / `libmpv`):** native playback for `FLAC`, `ALAC`, `WAV`, `MP3`, `M4A/AAC`, `OGG`, and `OPUS` with zero silent gaps between continuous tracks (`vid=no`, `audio-display=no` audio-only pipeline).
- **Single-File `.cue` & Timestamp Chapters:** splits continuous single-file albums into virtual gapless tracks `(startMs, endMs)` without modifying or duplicating source audio files, supporting direct chapter seeking, queue sync, and live chapter progression.
- **Spotify-Model Editable Queue (*Up Next*):** distinct *Now Playing*, *Next in Queue* (manual user additions with independent *Clear*), and *Next From* album blocks, drag-and-drop reorder, shuffle without audio interruption, repeat (`off / all / one`), `< 3s` previous-track rule, and session persistence.

### Resilient Local Library Scanner
- **Real-World Metadata Normalization:** strips junk prefixes (`tagmp3_`, track numbers), converts empty tags (`""`) to `null`, heals inconsistent multi-disc `TPOS` tags (`1/1` + `2/2` → `2` discs), and ignores archives/junk files (`.zip`, `.DS_Store`, nested unzip folders).
- **Smart Artwork Resolution:** prioritizes high-resolution loose folder artwork (`cover.*`, `folder.*`, single album image) over low-bitrate embedded `APIC` thumbnails, extracting and caching `APIC` when no folder cover exists.
- **Local Lyrics & Liner Notes:** synced `.lrc` parser (multi-timestamp lines, `[offset:]`, click-to-seek, auto-scroll), static `.txt` lyrics, and a pure-Dart `.rtf` / `.txt` / `.md` liner-notes reader for album booklets.

### Artisanal Theme Engine
- **`Deadwax Core` (Fallback):** Archival Museum Obsidiana with a restrained (`<= 12%`) ambient wash sampled from each album cover.
- **`nostalgia, ULTRA.`:** 35mm pine-green & BMW E30 orange atmosphere, cover-faithful `Caprasimo` + `IBM Plex Mono` typography, rotating *Chrome Type II* cassette artifact, and direct access to extracted `.rtf` liner notes.
- **`unreleased, MISC.`:** archival graphite, vermilion & manila palette, *Ampex 456* master-tape artifact with `UNOFFICIAL ARCHIVE` stamp, `REEL 1/2` indicator, and prominent multi-disc switcher.
- **`ENDLESS`:** cold monochrome VHS scanline atmosphere, wide-tracked geometric `Jost` display typography, and an interactive `● GAPLESS STREAM` chapter strip (`CH XX / YY`).
- **Global Toggle & Manual Per-Album Overrides:** assign any skin (or force `Deadwax Core`) to any album in *Settings*.

### Native Platform Craft
- **Windows Desktop:**
  - Pure Win32 **frameless integrated titlebar** (Aero Snap dragging, double-click maximize/restore, native resize borders, custom optically balanced `10×10` window controls).
  - Native **System Tray** integration (close-to-tray by default, localized quick playback menu, global hardware media hotkeys, and automatic `TickerMode` animation pause when hidden to keep background CPU/GPU near zero).
  - Resilient **Discord Rich Presence** via local Windows Named Pipe (`\\.\pipe\discord-ipc-0`) using `Listening` (`type: 2`, `status_display_type: 1`), clean featuring separation, exponential-backoff reconnect when Discord is closed, and persistent local cover mapping (`discord_covers.json`, gitignored).
- **Android Mobile:**
  - One-handed ergonomics: swipe left-to-right to enqueue, swipe right-to-left in queue to remove, internal back-stack navigation, and swipeable mini-player.
  - Background playback, lockscreen artwork, monochrome status-bar icon (`ic_stat_deadwax`), and Bluetooth AVRCP / audio-focus / becoming-noisy handling via `audio_service` + `audio_session`.
  - Adaptive icons (`mipmap-anydpi-v26` + Android 13+ `<monochrome>`) and unified dark `#080808` cold launch splash.
- **Bilingual UI (`EN / ES`):** live language switching without interrupting audio + customizable primary shelf label (`SHELF / ARCHIVE / LIBRARY / custom` in EN; `COLECCIÓN / ARCHIVO / BIBLIOTECA / custom` in ES).

---

## Architecture

Deadwax enforces a strict **3-layer separation** verified automatically by [architecture_boundaries_test.dart](test/core/architecture_boundaries_test.dart):

```mermaid
flowchart TB
    subgraph UI["lib/ui/ — Presentation & Theme Engine (Flutter)"]
        Shell["DeadwaxShellScreen\n(Responsive Desktop / Mobile)"]
        Chrome["DeadwaxTopChromeBar\n(Frameless Win32 + Run-Out Logo)"]
        Themes["ThemeEngine\n(Core · nostalgia, ULTRA · unreleased, MISC · Endless)"]
        Widgets["Transport · Up Next · Synced .lrc · Liner Notes"]
    end

    subgraph Services["lib/services/ — Platform I/O & System Adapters"]
        Coord["PlaybackCoordinator"]
        Audio["MediaKitAudioEngineService\n(libmpv + Android audio_service)"]
        Scanner["LibraryScannerService\n(Incremental Atomic JSON Index)"]
        Discord["DiscordRpcService\n(Windows Named Pipe IPC + Cover Map)"]
        Tray["DesktopTrayService\n(Win32 MethodChannel · Tray · Window Chrome)"]
        Storage["SettingsStorageService\n(Preferences · Overrides · Session)"]
    end

    subgraph Core["lib/core/ — Pure Dart Domain Engine (Strict TDD · Zero Flutter/Plugin Imports)"]
        Models["Immutable Models\n(Track · Album · DiscGroup · Settings · Snapshots)"]
        Parsers["Parsers\n(ID3/Vorbis · .cue · .lrc · .rtf · Image Headers)"]
        Logic["Domain Logic\n(MetadataNormalizer · AlbumGrouper · ArtworkResolver\nSkinResolver · PlaybackQueueController · DiscordPayload)"]
        L10n["Bilingual l10n (EN / ES)"]
    end

    UI --> Services
    UI --> Core
    Services --> Core
```

| Layer | Directory | Responsibility & Constraints |
| :--- | :--- | :--- |
| **Domain Core** | `lib/core/` | **Pure Dart only.** Zero imports of `flutter`, `dart:io`, `media_kit`, `audio_service`, or platform channels. 100% covered by deterministic TDD unit/contract tests (`test/core/`). |
| **Platform Services** | `lib/services/` | Platform adapters for `libmpv` gapless audio, Android `MediaSession`/`AudioSession`, filesystem scanning, atomic JSON caches, Windows Named Pipe Discord IPC, and Win32 window/tray messaging. |
| **Presentation & Skins** | `lib/ui/` | Responsive Desktop (`>= 960px`) & Mobile (`< 960px`) shell, shared playback controls, `AlbumSkinSpec` registry, and custom artisanal album artifacts. |

---

## Copyright & Repository Hygiene

This repository contains **only source code, open-licensed fonts (SIL OFL), and Deadwax's own geometric brand assets**.

- **Zero copyrighted audio, covers, `.lrc`, `.cue`, `.rtf`, secrets, or keystores** are ever committed.
- Enforced at three layers:
  1. Strict [`.gitignore`](.gitignore) rules.
  2. Automated contract tests in [`test/core/architecture_boundaries_test.dart`](test/core/architecture_boundaries_test.dart).
  3. GitHub Actions [`hygiene` workflow](.github/workflows/ci.yml) blocking forbidden extensions and local secret files on every push and pull request.

---

## Getting Started

### Prerequisites
- **Flutter SDK** (stable channel, Dart `>= 3.14`)
- **Windows builds:** Visual Studio with *Desktop development with C++*
- **Android builds:** JDK 17+, Android SDK & platform tools (`adb`)

### Install & Run
```bash
flutter pub get

# Static analysis & full test suite
flutter analyze --fatal-infos --fatal-warnings
flutter test --reporter expanded

# Run on Windows Desktop
flutter run -d windows

# Run on connected Android device
flutter run -d android
```

### Release Builds & Distribution
```bash
# Windows Desktop standalone release bundle
flutter build windows --release

# Optional: install locally with Start Menu & Desktop shortcuts
pwsh -File windows/installer/install-local.ps1

# Optional: compile Windows Inno Setup installer (requires Inno Setup 6)
iscc /DMyAppVersion=1.0.0 windows/installer/deadwax.iss

# Android release APK
flutter build apk --release
```

Pushing a semantic version tag (`v*`, e.g. `git tag v1.0.1 && git push origin v1.0.1`) automatically runs [`.github/workflows/release.yml`](.github/workflows/release.yml) to build and publish a GitHub Release containing:
- `Deadwax-Setup-vX.Y.Z-windows-x64.exe` (Inno Setup per-user installer with Start Menu & Desktop shortcuts)
- `Deadwax-vX.Y.Z-windows-x64-portable.zip`
- `Deadwax-vX.Y.Z-android.apk` (strictly requires `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, and `ANDROID_KEY_ALIAS` repository secrets so releases never fall back to a debug key)
- `SHA256SUMS.txt` (integrity checksums for every release binary)

> **Windows SmartScreen notice:** Because indie GitHub Releases are not signed with a commercial EV certificate, Windows Defender SmartScreen may show a warning on first launch (*More info → Run anyway*). You can verify every download against `SHA256SUMS.txt`.

### Optional: Discord Rich Presence (Windows)
1. Copy `.env.example` to `.env` (gitignored) and set your Discord Application ID:
   ```env
   DISCORD_APP_ID=your_discord_application_id
   ```
   *(You can also configure the Application ID and per-album public cover URLs directly inside Deadwax **Settings**.)*
2. Upload [`assets/branding/deadwax_logo.png`](assets/branding/deadwax_logo.png) to your Discord Developer Portal under **Rich Presence → Art Assets** with the key `deadwax_vinyl` to serve as the default fallback icon.

### Optional: Personal Android Release Signing
To sign local release APKs with your own persistent key (enabling seamless in-place upgrades across future versions without uninstalling), create a gitignored `android/key.properties` file:

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=deadwax
storeFile=deadwax-release.jks
```

When `android/key.properties` is absent (such as on stateless CI runners), [`android/app/build.gradle.kts`](android/app/build.gradle.kts) automatically falls back to debug signing without failing the build.

---

## Documentation & V2 Roadmap

- Product specification & `WHEN / THEN` contracts: [`SPEC.md`](SPEC.md)
- Visual tokens & skin specifications: [`DESIGN.md`](DESIGN.md)
- Delivery slices & V2 backlog: [`SLICES.md`](SLICES.md)

**Planned for V2:** Info & Changelog panel, open synced lyrics & song annotations (LRCLIB / Genius), Liked Songs collection, dedicated Artist pages, listening history with CSV export, additional artisanal mixtape skins (starting with `Owl Pharaoh`), Android pure SAF mode, and floating Windows mini-player.

---

## License & Disclaimers

Copyright © 2026 Oriol Torres (`urion-sertor`). **All Rights Reserved.**

This repository is public as a technical portfolio and engineering case study. You may read the source code, architecture, and tests, and download official releases for personal, non-commercial use, but no license is granted to copy, modify, redistribute, or use this software or its assets commercially without explicit written permission.

- **Third-Party Open Source Licenses:** Deadwax dynamically links `libmpv` / `FFmpeg` (LGPL) via `media_kit` (MIT) and bundles SIL OFL 1.1 fonts. Full attributions and source-code links are listed in [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) and accessible inside the app under **Settings → Licenses**.
- **Non-Affiliation Disclaimer:** Deadwax is an independent, fan-made local audio player. Per-album skin presets react solely to local metadata owned by the user; no copyrighted audio, artwork, or lyrics are bundled or distributed, and this project is not affiliated with or endorsed by any recording artist, record label, or Discord Inc.
