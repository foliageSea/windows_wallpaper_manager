# Agent Instructions (windows_wallpaper_manager)

This repository is a Flutter application (Dart SDK `^3.11.0`) targeting
Windows desktop (and also contains the default Android/iOS/macOS/Linux/Web
scaffolding). Agents should prefer small, surgical changes and keep the
project runnable on Windows.

If you are looking for additional agent rules:
- Cursor rules: none found (`.cursor/rules/` and `.cursorrules` do not exist)
- Copilot rules: none found (`.github/copilot-instructions.md` does not exist)

## Quick Commands

### Setup

- Install deps: `flutter pub get`
  - Note: in this environment `pub.dev` network access may be blocked.
  - If you only need to run analysis/tests against existing lockfile/cache,
    you can often use `--no-pub` to skip `pub get`.

### Format

- Format all: `dart format .`
- Check formatting (CI-style): `dart format --set-exit-if-changed .`

### Lint / Static Analysis

- Analyze (runs `pub get`): `flutter analyze`
- Analyze without fetching deps: `flutter analyze --no-pub`

Lints are configured via `analysis_options.yaml` and currently include:
- `include: package:flutter_lints/flutter.yaml`

### Tests

- Run all tests: `flutter test`
- Run tests without `pub get`: `flutter test --no-pub`

This repo currently does not contain any `test/**/*_test.dart` files in the
default `test/` directory. If you add tests, follow the naming pattern.

### Run App

- Run on Windows: `flutter run -d windows`
- Run on a specific device: `flutter devices` then `flutter run -d <id>`

### Build

- Build Windows desktop: `flutter build windows`
- Build Android APK: `flutter build apk`
- Build Web: `flutter build web`

## Running A Single Test

Flutter test selection supports both regex and plain substring filters.

- Run a single test file:
  - `flutter test test/some_feature_test.dart`

- Run a single test by name (substring match):
  - `flutter test --plain-name "does X"`

- Run tests by regex name:
  - `flutter test --name "^MyWidget.*renders$"`

Tips:
- Prefer `--plain-name` when you know an exact phrase.
- Prefer `--name` for precise matching using regex.
- Use `-j 1` when debugging flaky/ordering issues: `flutter test -j 1 ...`.

## Project Structure (Observed)

- `lib/main.dart`: app entrypoint (Cupertino-first UI)
- `lib/screens/main_screen.dart`: main window UI + Win32/COM integration
- `lib/widgets/*`: UI components and background image processing
- `lib/database_helper.dart`: SQLite (sqflite_common_ffi) persistence
- `lib/models/*`: simple data models

The app uses Windows-specific APIs via `win32` and COM (`IDesktopWallpaper`).

## Code Style Guidelines

These guidelines reflect the current codebase and should be followed unless
the repo adds stricter tooling later.

### Imports

- Group imports in this order, separated by blank lines:
  1. Dart SDK (`dart:*`)
  2. Packages (`package:*`)
  3. Relative project imports (`../...` or `./...`)

- Avoid redundant imports.
  - Example currently flagged by analyzer: importing both
    `package:flutter/material.dart` and `package:flutter/cupertino.dart` when
    only Cupertino symbols are used.

- Prefer `package:` imports for your own library code only if/when a
  consistent convention is adopted. Current code uses relative imports.

### Formatting

- Use `dart format` as the source of truth.
- Keep line lengths idiomatic; let the formatter decide.

### Naming

- Files and directories: `snake_case.dart`.
- Types (classes/enums/typedefs): `UpperCamelCase`.
- Members, methods, locals: `lowerCamelCase`.
- Private members: prefix with `_`.
- Constants: `lowerCamelCase` for `const` values; `kFoo` style only if the
  codebase adopts it consistently.

### Types and Null Safety

- Prefer explicit types at public boundaries and for fields.
- Use non-nullable types where possible and encode absence with `?`.
- Avoid `dynamic` unless interacting with APIs that inherently return
  untyped maps (e.g. `sqflite` query results). When you must use maps:
  - Cast carefully: `map['brightness'] as double`
  - Consider defensive conversion if schema might drift.

### State Management

- Keep widget state local unless it needs sharing.
- Before calling `setState` after `await`, check `mounted`.
  - This codebase already follows that pattern in several places.

### Error Handling

- UI actions should fail gracefully.
  - Use `try/catch` around file IO, database IO, and Win32 calls.
  - Prefer showing a user-visible dialog for actionable failures.
  - Use `debugPrint(...)` for diagnostic logs.

- Prefer early returns for invalid state.
  - Example pattern: if no selected image, show dialog and `return`.

### Windows / Win32 / COM / FFI Safety

- COM initialization:
  - Use `CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED)` on the calling
    thread if needed.
  - Only call `CoUninitialize()` if you initialized successfully on that
    thread. Track with a boolean (current code does this).

- Memory management:
  - Free pointers you allocate (`calloc`, `toNativeUtf16`, etc.) in `finally`.
  - For `IDesktopWallpaper` from `win32`, do not call `.release()` if the
    package uses a Finalizer to auto-release (the code documents a
    double-free risk).

- Keep FFI/COM interactions out of tight UI build methods.
  - Put them behind event handlers or initialization functions.

### Concurrency / Isolates

- For CPU-heavy image work, use `compute(...)` with a top-level function.
  - Current code uses `processImageInBackground(...)`.
- The function passed to `compute` must be top-level or static and accept a
  single argument.

### Database Usage

- DB is managed via `sqflite_common_ffi` (Windows-friendly).
- Keep schema changes versioned (see `OpenDatabaseOptions(version: ...)`).
- Prefer simple CRUD methods in `DatabaseHelper` over raw SQL scattered
  throughout UI.

### UI Conventions

- The app is Cupertino-themed with a dark aesthetic.
- Keep interactions responsive:
  - Set `_isLoading` for long operations
  - Use overlays/spinners for background work

### Deprecated APIs

`Color.withOpacity(...)` is deprecated in current Flutter; analyzer suggests
`.withValues()` to avoid precision loss. If you touch UI colors, prefer the
non-deprecated alternative and keep behavior identical.

## Git Hygiene For Agents

- Do not commit unless explicitly requested.
- Do not revert unrelated local changes you didn’t make.
- Avoid touching generated/ephemeral platform files unless the change
  intentionally targets them.
