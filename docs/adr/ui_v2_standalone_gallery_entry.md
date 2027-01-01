# ADR: Standalone `ui_v2` Gallery Entry Point

## Status
Accepted (G1 — standalone preview executable and manual Windows CI workflow; zero effect on `lib/main.dart` or `AestheticyApp`).

## Context
During the parallel `ui_v2` build on branch `ui-v2`, individual components (`V2ComponentsGallery`) and the shell/screen previews (`V2ShellGallery`, `V2WelcomeGalleryPreview`, `V2HomeGalleryPreview`) were gated behind `kDebugMode` so they would never ship in production release builds. However, reviewing real Windows release builds side by side with the `.dc.html` design boards requires launching those galleries in a real Windows build without modifying `lib/main.dart`, touching the real support directory or music folders, or initializing `libmpv` / SQLite.

## Decision
1. **Separate entry point & single registry (`lib/main_v2_gallery.dart`, `lib/ui_v2/gallery/gallery_registry.dart`):**
   - `lib/main_v2_gallery.dart` starts only `V2GalleryApp` (`MaterialApp` using `buildV2Theme`), with global EN/AR `Directionality` + `Locale` switching, a 5-theme switcher (`V2ThemeId.values`), and a home chooser backed by `kV2GalleryEntries` in `lib/ui_v2/gallery/gallery_registry.dart` so future screen galleries append one entry.
   - `lib/main.dart` and everything reachable from `AestheticyApp` never import `lib/ui_v2/gallery/` or `lib/main_v2_gallery.dart`; static guard tests enforce that `lib/main_v2_gallery.dart` is the sole importer of `gallery_registry.dart` outside `lib/ui_v2/gallery/` and `test/`.
2. **Release-safe `V2GalleryHost` gate (`lib/ui_v2/gallery/v2_gallery_host.dart`):**
   - Replaced raw `if (!kDebugMode)` guards in gallery widgets with `V2GalleryHost.isAllowed(context)`, which permits rendering when nested inside `V2GalleryHost` (mounted by `V2GalleryApp`, including in `--release` builds) or when `kDebugMode` is `true` (preserving all existing widget tests).
3. **Pure in-memory fakes & window minimum size (`lib/ui_v2/gallery/gallery_fakes.dart`):**
   - Replaced direct `SettingsStore`, `EqStore`, `SessionStore`, and lyrics store instantiations inside the galleries with in-memory `GallerySettingsStore`, `GalleryEqStore`, `GallerySessionStore`, `GalleryLyricsOffsetStore`, and `GalleryLyricsRepository` so no gallery can ever call `path_provider` or touch disk, SQLite, or `libmpv`.
   - Applies the `1000×600` (`kV2DefaultWindowMinSize`) minimum window size strictly through the existing `PlatformServices.createWindowService()` / `WindowService` abstraction (`setPreventClose(false)` + `setMinimumSize(...)`) without importing `window_manager` directly or calling `applyV2WindowChrome`.
4. **Manual-only Windows workflow (`.github/workflows/v2-gallery.yml`):**
   - Uses `workflow_dispatch` only, `permissions: contents: read`, zero secrets, the exact Flutter `3.47.9` + `unzip` + Rust (`smtc_windows`) setup from `build-windows.yml`, builds `flutter build windows --release -t lib/main_v2_gallery.dart`, zips `build/windows/x64/runner/Release`, and uploads a 7-day artifact.

## Consequences
- Reviewers can download a standalone Windows release zip via **Actions → v2-gallery → Run workflow → pick branch `ui-v2`** and inspect `ui_v2` screens without risking user data or altering the production app or release workflow.
- Adding future screen galleries requires only appending one `V2GalleryEntry` to `kV2GalleryEntries`.
