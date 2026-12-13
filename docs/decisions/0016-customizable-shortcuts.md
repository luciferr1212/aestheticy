# ADR 0016: Customizable Keyboard Shortcuts Registry, Focus Guards, and Conflict Rules

- **Status:** Accepted
- **Date:** 2026-12-13
- **Task:** QW3b-2

## Context

Aestheticy previously defined keyboard shortcuts in `kAppShortcuts` (`lib/ui/settings/app_shortcuts.dart`) as compile-time constants (`SingleActivator`) with read-only display in Settings and the cheat sheet dialog. Users need to customize in-app keyboard bindings without breaking:
1. Single-key typing safety inside search bars and other `EditableText` fields.
2. Focus activation of `GlassIconButton` / `GlassPillButton` via `Space` (S5 Space guard).
3. Mini player, Full Screen, and Queue reordering behavior.
4. OS-reserved combinations and SMTC hardware media keys.
5. `SettingsStore` schema compatibility and resilience against hand-edited or corrupt overrides.

## Decisions

### 1. Stable-ID `ShortcutRegistry` & `LogicalKeyboardKey` Isolation
- Created `ShortcutRegistry`, `ShortcutActionDefinition`, `ShortcutArea`, `ShortcutValidationResult`, and `ShortcutRecordKeyResult` in `lib/ui/settings/shortcut_registry.dart` alongside `ShortcutBinding` and key-spec tables in `lib/ui/settings/app_shortcuts.dart`.
- Enforced via `test/ui/settings/app_shortcuts_source_test.dart` that `LogicalKeyboardKey` is referenced **only** inside `lib/ui/settings/app_shortcuts.dart` and `lib/ui/settings/shortcut_registry.dart`.
- Every customizable action uses a stable serialized string ID (`playback.togglePause`, `playback.next`, `playback.prev`, `playback.seekBackward`, `playback.seekForward`, `playback.stopAfterCurrent`, `volume.up`, `volume.down`, `volume.mute`, `volume.overlayUp`, `volume.overlayDown`, `view.fullScreen`, `view.miniPlayer`, `panel.queue`, `panel.lyrics`, `view.designGallery`, `search.quick`, `navigation.back`, `navigation.forward`, `help.shortcuts`, `help.shortcutsAlt`, `queue.moveUp`, `queue.moveDown`) with defaults verified to match pre-existing bindings by `test/ui/settings/shortcut_characterization_test.dart`. `volume.mute` starts unbound (`null`) so no existing binding is stolen by default.
- Hardware media keys (`media.playPause`, `media.next`, `media.prev`) remain SMTC-backed and non-customizable, alongside `Esc` (`navigation.dismiss`) and the `Space + →` / `Space + ←` chord hints (active only while `playback.togglePause` is bare `Space`).

### 2. Persistent `SettingsStore` v6 → v7 Migration & Safe Sanitization
- Added `AppSettings.shortcutOverrides` (`Map<String, String>`, default `const {}`) and bumped `SettingsStore.currentSchemaVersion` from `6` to `7`, adding migration `6` while preserving unknown JSON keys (`VersionedJsonStoreHelper`).
- Cleared shortcuts with non-null defaults persist as `''`; bindings matching defaults are omitted to keep `ui_settings.json` minimal.
- `ShortcutRegistry.sanitizeRawOverrides` validates loaded overrides and ignores unknown action IDs, non-customizable IDs, non-string values, malformed strings, reserved/unsupported keys, and colliding overrides—logging once per invalid entry via `AppLogger` without throwing.

### 3. Conflict Resolution & Reserved Combination Rejection
- `ShortcutRegistry.validateBinding` and `interpretRecordKeyEvent` reject: `Alt + F4`, any combination with the Windows/Meta key, `Ctrl + Alt + Delete`, `Tab` and `Shift + Tab`, `Alt + Tab`, bare modifier/lock keys, bare `Escape`, and hardware media keys.
- In `SettingsShortcutsSection` (`lib/ui/settings/widgets/settings_shortcuts_section.dart`), clicking any binding pill enters focus-isolated recording mode (absorbing all `KeyEvent`s so parent `Esc` / `Space` handlers cannot fire), `Esc` cancels, `Backspace` clears to `Not set`, per-row Reset restores defaults (prompting on conflicts if the default key was moved), and `Reset all` clears all overrides.
- If a recorded key matches another customizable action (`findConflict`), a localized dialog names the conflicting action and offers **Reassign** (moving the binding and clearing the previous owner) or **Cancel**.
- Key chips render inside `Directionality(textDirection: TextDirection.ltr)` in both English and Arabic RTL UIs.

### 4. Text-Field Focus & Glass Button Guard Rules
Implemented uniformly in `GlobalPlaybackKeysHandler._canTriggerAction` (`lib/ui/shell/global_playback_keys.dart`), `AestheticyApp._handleRootKeyEvent`, and `QuickSearchOverlay._handleKeyEvent`:
1. **EditableText focus rule:** When an `EditableText` has focus, **all** single-key and Shift-only non-function shortcuts (`!control && !alt && !meta && !isFunctionKey`, including `Space`, letters, digits, punctuation, and arrows) are blocked (`return false`) regardless of which action they are bound to. Panel, help, history-navigation, and overlay-volume actions (`panel.queue`, `panel.lyrics`, `playback.stopAfterCurrent`, `help.shortcuts`, `help.shortcutsAlt`, `navigation.back`, `navigation.forward`, `volume.overlayUp`, `volume.overlayDown`) also remain blocked in text fields as before, while `Ctrl` combinations (`Ctrl + Up/Down` volume, `Ctrl + Left/Right` skip, `Ctrl + K` quick search, `Ctrl + M` mini player, `Ctrl + Shift + G` gallery, etc.) and `F11` behave identically to before.
2. **Glass / Material button guard:** Bare `Space` and bare `Enter` are blocked for global actions whenever a `GlassIconButton`, `GlassPillButton`, `ButtonStyleButton`, or `IconButton` holds primary focus, preserving S5 button activation even if `Space` is reassigned (e.g., to `volume.mute`).
3. **Slider & Dialog/Popup guards:** Unmodified arrows yield to focused `Slider` widgets, and popups/dialogs restrict shortcuts identically to pre-existing behavior.
4. **Cheat sheet (`ShortcutsCheatSheetDialog`):** Reads live from `ShortcutRegistry` (displaying overridden keys, omitting cleared bindings, and listing active SMTC media keys).

## Consequences
- `SettingsStore` schema version bumped to `7`.
- All user-facing shortcut strings added with strict EN + AR parity in `AppStrings`.
- Existing behavior is 100% preserved when no overrides exist, verified by pre-change characterization tests and runtime widget tests across `AppShell`, `MiniPlayerView`, `FullScreenView`, `QueueContent`, `QuickSearchOverlay`, and `ShortcutsCheatSheetDialog`.
