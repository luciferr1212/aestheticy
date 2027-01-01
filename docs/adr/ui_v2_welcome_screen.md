# ADR: `ui_v2` Welcome Screen Controller Over Existing Library & Scan Services

- **Status:** Accepted
- **Date:** 2027-01-01

## Context

In the legacy UI, `WelcomeView` (`lib/ui/library/welcome_view.dart`) performed 40-character user-name clamping directly in widget state while `AppShell` (`lib/ui/shell/app_shell.dart`) owned folder loading, directory picking, `ScanService.addFolderResult`, and `ScanningPanel` visibility. The `Welcome.dc.html` board also draws a static Splash screen (`"Loading your library"`), whereas `docs/UI_V2_AUDIT.md` §22 confirms the legacy app has no splash screen (`Splash screen: NOT FOUND`; the Intro overlay animation is out of scope for 1.0).

## Decision

1. **Pure Welcome controller (`lib/features/welcome/`):**
   - `WelcomeController` (`ChangeNotifier`, zero Flutter widget or `dart:io` imports) composes `LibraryRepository`, `ScanService`, `SettingsStore`, and an injectable `WelcomeDirectoryPicker` into an immutable `WelcomeState` covering `noFolders`, `scanning`, `scanError`, `emptyLibrary`, and `ready`.
   - Centralizes 40-character user-name normalization (`saveUserName`) and forwards Add folder, Rescan, and Cancel directly to `ScanService` without duplicating any scanning or filesystem logic.
2. **Matte `V2WelcomeScreen` (`lib/ui_v2/screens/welcome/`):**
   - Matches `Welcome.dc.html` (`720 px` matte `surface1` + `e2` card, `radius 28`, `40 px` padding, `56×56` sand logo mark, `320×36` `V2TextField` hidden once a name is saved, end-aligned `V2Button` CTAs) with zero blur layers.
   - Uses P2b `V2Progress.card` for scanning progress, P2b `V2ErrorState.inline` for scan/folder-add errors, a recessed well notice for `emptyLibrary`, and a calm restyled drag-and-drop hint from code.
   - Reuses existing `AppStrings` (`welcome.*`, `scan.*`, `folders.*`, `tracks.emptyLibrary`, `drop.*`, `error.*`) over board placeholder copy.
3. **No `V2SplashScreen`:** Omitted because the legacy app has no splash screen (recorded under "drawn but not in code").
4. **Unwired until cutover:** Hosted in debug-only `V2ShellGallery` via `V2Shell`'s `destinationBuilders[ShellDestination.home]` with an interactive state switcher across all themes and EN/AR RTL.

## Consequences

- Zero scanning logic is duplicated, `WelcomeView` and `AppShell` remain untouched, and all Welcome states are unit-, widget-, RTL-, viewport-, and guard-tested.
