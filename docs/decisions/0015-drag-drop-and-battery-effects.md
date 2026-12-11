# ADR 0015: Windows Drag-and-Drop, Battery-Aware Effects, and Deferring Taskbar Buttons

- **Status:** Accepted
- **Date:** 2026-12-11
- **Task:** QW3b-1 (plus version bump to `0.9.0+1`)

## Context

1. **Drag-and-Drop (`desktop_drop`):** Users expect to drag audio files or music folders from Windows Explorer onto the main Aestheticy window to play/queue tracks or add library folders without copying, moving, or modifying any files on disk.
2. **Battery-Aware Visual Effects (`win32`):** Full glass quality (`BackdropFilter` blur + saturation boost) and continuous 30 fps full-screen ambient shaders increase GPU/CPU power draw when a Windows laptop runs unplugged on battery.
3. **Windows Taskbar Thumbnail Buttons:** A previous backlog item considered adding native Windows taskbar thumbnail toolbar buttons (`ITaskbarList3::ThumbBarAddButtons`).

## Decisions

### 1. `desktop_drop` (`0.8.0`) Behind `FileDropService` (Main Window Only)
- Chose `desktop_drop` (`0.8.0`, pinned in `pubspec.yaml`, Apache 2.0) isolated strictly inside `lib/platform/windows/windows_file_drop_service.dart` behind the abstract `FileDropService` interface (`lib/platform/file_drop_service.dart`), with `NoopFileDropService` for non-Windows hosts and `FakeFileDropService` for deterministic unit/widget testing.
- `WindowsFileDropService` uses `desktop_drop`'s `DropTarget` widget only around the main window (`AestheticyApp` when `!_miniPlayerController.isMini`), leaving `MiniPlayerView` completely excluded.
- Dropped paths are classified read-only by `DropClassification.classify` (`lib/features/integration/file_drop_handler.dart`):
  - **Audio files:** allowlisted extensions (`LibraryScanner.supportedExtensions`), existing regular files only, canonical-key deduplicated, capped at 500, and routed through the existing `OpenFilesCoalescer` -> `OpenFilesHandler` so one drop produces one `openPaths` call and respects `openFilesBehavior` (`replaceQueueAndPlay` / `addToQueue`).
  - **Folders:** never auto-added; each folder prompts sequentially (`"Add <folder name> to your library?"` with Add / Cancel) and delegates confirmed folders to `ScanService.addFolderResult`.
  - **Non-audio / missing items:** ignored; if nothing usable was dropped, a calm non-blocking floating SnackBar is displayed.
- `DropOverlay` (`lib/ui/shell/drop_overlay.dart`) renders a calm dim layer with a centered `"Drop to play"` label, ~100 ms exit debounce to avoid hover flicker, transform/opacity-only animation respecting `reduceMotion`, and zero `BackdropFilter` surfaces.

### 2. `win32` (`6.4.0`) `GetSystemPowerStatus` Behind `PowerStatusService`
- Chose `win32` (`6.4.0`, pinned in `pubspec.yaml`, BSD 3-Clause) isolated strictly inside `lib/platform/windows/win32_power_status_service.dart` behind `PowerStatusService` (`lib/platform/power_status_service.dart`), calling `GetSystemPowerStatus` with heap-allocated `SYSTEM_POWER_STATUS` (`GetProcessHeap` / `HeapAlloc` / `HeapFree`).
- Desktops without a system battery (`BatteryFlag` bit `128`), unknown values (`255`), and API/query errors are all treated as `PowerSourceStatus.pluggedIn`, with errors logged once per instance via `AppLogger`.
- Added `AppSettings.reduceEffectsOnBattery` (default `true`, `SettingsStore` schema v5 -> v6 preserving unknown keys) and `BatteryEffectsController` (`lib/features/integration/battery_effects_controller.dart`), which polls every 30 s **only** while `reduceEffectsOnBattery` is `true` and the window is visible (stopping timers on setting OFF, window hide/minimize, and dispose).
- On battery, `GlassController` exposes an effective runtime quality of `GlassQuality.light` (or preserves `GlassQuality.off` if chosen) and pauses ambient animations (including `FullScreenView`'s blob ticker) without ever overwriting or persisting `AppSettings.glassQuality`. Every widget reading `GlassQuality` (`GlassSurface`, `GlassButton`, `AmbientBackground`, `DitherOverlay`, `NowPlayingView`, `FullScreenView`, `MiniPlayerView`, and diagnostics) reads the effective value. Settings -> Appearance displays `"Currently on battery: effects reduced"` only while active.

### 3. Architecture Enforcement & Why `desktop_drop` + `win32` Are Isolated
- Extended `test/architecture/windows_platform_isolation_test.dart` and `test/architecture/ui_layer_boundaries_test.dart` so importing `package:desktop_drop/` or `package:win32/` anywhere outside `lib/platform/windows/` fails CI automatically.

### 4. Why Windows Taskbar Thumbnail Buttons Were Deferred to v1.1
- Windows System Media Transport Controls (**SMTC**, via `smtc_windows` behind `MediaSessionService`) and the system tray context menu (`TrayService`) already provide play/pause, next, and previous media controls cleanly across the lock screen, flyout, and taskbar/tray workflows.
- Implementing `ITaskbarList3` thumbnail buttons requires hooking the native runner `HWND` message loop (`WM_COMMAND` / `TaskbarButtonCreated`), embedding icon resources, and synchronizing button state across window recreate/tray-hide cycles—disproportionate native risk for v0.9/v1.0 given SMTC already covers OS media control. Taskbar buttons are therefore deferred to **v1.1**.

## Consequences
- `pubspec.yaml` version bumped to `0.9.0+1`; `SettingsStore` schema bumped to v6.
- `desktop_drop: 0.8.0` and `win32: 6.4.0` are pinned and documented in `THIRD_PARTY_LICENSES`.
- No user audio files or dropped files are ever written, copied, moved, or deleted.
