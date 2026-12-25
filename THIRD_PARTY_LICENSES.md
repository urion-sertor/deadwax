# Third-Party Licenses & Open Source Attributions — Deadwax

Deadwax itself is proprietary portfolio software (*Copyright © 2026 Oriol Torres (`urion-sertor`). All Rights Reserved.*).  
However, Deadwax bundles and dynamically links open-source libraries and fonts whose licenses require attribution and, for LGPL components, notice of source availability.

---

## 1. Native Multimedia Engines (LGPL)

Deadwax uses `media_kit_libs_audio` precompiled audio-only native libraries (`libmpv-2.dll` on Windows Desktop, dynamically linked alongside `deadwax.exe`; `libmpv.so` on Android):

| Component | License | Upstream Source & Build Recipes |
| :--- | :--- | :--- |
| **libmpv (mpv)** | GNU Lesser General Public License v2.1 or later (**LGPL-2.1-or-later**, compiled with `-Dgpl=false`) | [mpv-player/mpv](https://github.com/mpv-player/mpv) · Prebuilt recipes: [media-kit/libmpv-win32-audio-build](https://github.com/media-kit/libmpv-win32-audio-build), [media-kit/libmpv-android-audio-build](https://github.com/media-kit/libmpv-android-audio-build) |
| **FFmpeg** *(linked inside libmpv)* | GNU Lesser General Public License v2.1 / v3.0 (**LGPL**, compiled with `--disable-gpl --disable-nonfree`) | [ffmpeg.org](https://ffmpeg.org/) · [FFmpeg/FFmpeg](https://github.com/FFmpeg/FFmpeg) |

### LGPL Compliance Notice
- **Dynamic linking (Windows):** `libmpv-2.dll` is shipped as an independent dynamically linked library alongside `deadwax.exe` and may be replaced with a compatible LGPL build of `libmpv-2.dll` by the end user.
- **Corresponding source code:** The exact source trees, patches, and build scripts used to produce the bundled `libmpv` / `FFmpeg` binaries are publicly available through the upstream repositories linked above (`media-kit/libmpv-win32-audio-build` and `media-kit/libmpv-android-audio-build`, matching the versions locked in [`pubspec.lock`](pubspec.lock)).
- Full license texts: [GNU LGPL v2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html) · [GNU LGPL v3.0](https://www.gnu.org/licenses/lgpl-3.0.html).

---

## 2. Framework & Dart / Flutter Packages

Exact pinned versions are recorded in [`pubspec.lock`](pubspec.lock):

| Package | License |
| :--- | :--- |
| **Flutter SDK & Engine** | BSD 3-Clause License |
| **`media_kit`** / **`media_kit_libs_audio`** (Dart/C++ wrappers) | MIT License |
| **`audio_service`** | MIT License |
| **`audio_session`** | MIT License |
| **`file_picker`** | MIT License |
| **`ffi`** | BSD 3-Clause License |
| **`path`** | BSD 3-Clause License |
| **`flutter_lints`** *(dev)* | BSD 3-Clause License |

---

## 3. Bundled Fonts (SIL Open Font License 1.1)

All bundled fonts live in `assets/fonts/` alongside their complete original license files:

| Font Family | License File |
| :--- | :--- |
| **Syne** | [`assets/fonts/Syne-OFL.txt`](assets/fonts/Syne-OFL.txt) |
| **DM Sans** | [`assets/fonts/DMSans-OFL.txt`](assets/fonts/DMSans-OFL.txt) |
| **JetBrains Mono** | [`assets/fonts/JetBrainsMono-OFL.txt`](assets/fonts/JetBrainsMono-OFL.txt) |
| **Caprasimo** | [`assets/fonts/Caprasimo-OFL.txt`](assets/fonts/Caprasimo-OFL.txt) |
| **IBM Plex Mono** | [`assets/fonts/IBMPlexMono-OFL.txt`](assets/fonts/IBMPlexMono-OFL.txt) |
| **Jost** | [`assets/fonts/Jost-OFL.txt`](assets/fonts/Jost-OFL.txt) |
