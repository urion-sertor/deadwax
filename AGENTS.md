# AGENTS.md

Instructions for any AI agent working in **Deadwax**. Keep this file concise (`<= 60` lines); product rules live in `SPEC.md`, delivery slices in `SLICES.md`, and visual tokens in `DESIGN.md`.

## What this repo is

Local-first cross-platform music player (`Flutter` / `Dart` targeting **Windows Desktop** and **Android**) with an artisanal per-album **Theme Engine**, gapless playback (`media_kit` + `audio_service`), and Windows Discord Rich Presence (`\\.\pipe\discord-ipc-0`).

## Language

- Agent instructions (`AGENTS.md`), code, identifiers, paths, and tests: **English**.
- Project docs (`SPEC.md`, `SLICES.md`, `DESIGN.md`) and commit messages: **Spanish (neutral)**.
- App UI strings: **Bilingual (`en` / `es`)** via centralized l10n dictionaries (switchable in Settings without restarting playback).

## Architecture boundaries

- `lib/core/`: **pure Dart only** (domain models, metadata/filename normalizer, multi-disc grouper, artwork priority resolver, `.lrc`/`.rtf` parsers, `SkinResolver`, queue state machine, Discord payload builder). **Never import `package:flutter/*`, `media_kit`, `audio_service`, or platform IPC/filesystem plugins.**
- `lib/services/`: platform I/O adapters (`media_kit`, `audio_service`, filesystem scanner, local index cache, Windows Named Pipe Discord RPC with persistent local cover map, Windows system tray).
- `lib/ui/`: Flutter screens, `ThemeEngine`, shared player controls, and artisanal album skins. Follow `DESIGN.md` strictly.

## Non-negotiable rules

- **Zero copyrighted media in Git:** NEVER commit audio files (`*.mp3`, `*.flac`, `*.wav`, `*.m4a`, etc.), local covers, `music-example/`, `.lrc`, `.rtf`, `.zip`, `.env`, or `discord_covers.json`. Verify `git status` before every commit.
- **TDD (`flutter test`) is mandatory** for `lib/core/` (all `WHEN/THEN` rules in `SPEC.md`). **Zero TDD** on visual skins, animations, layout, or shaders.
- **Resilient IPC:** Discord RPC failures (Discord closed, pipe error, unreachable cover URL) must NEVER block, delay, or crash audio playback.
- **Read-only audio files:** never modify or overwrite the user's audio files or tags on disk in V1.
- **Anti-AI-slop UI:** follow `DESIGN.md` tokens and per-album craft; no generic neon glow, no nested cards inside cards, no silent truncation bugs on long track titles; verify both Windows Desktop and Android Mobile layouts.

## Commands

- `flutter doctor -v` — verify Windows + Android toolchains.
- `flutter analyze` — static Dart/Flutter lint checks.
- `flutter test` — unit & contract tests (`test/core/`).
- `flutter run -d windows` — launch Windows Desktop build.
- `flutter run -d android` — launch Android device/emulator build.
