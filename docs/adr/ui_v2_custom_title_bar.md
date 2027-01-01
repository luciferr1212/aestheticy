# ADR: Custom Title Bar via `WindowChrome` Abstraction (Native Bar Stays Until Entry-Point Switch)

- **Status:** Accepted
- **Date:** 2027-01-01

## Context

The legacy Aestheticy desktop window uses the native Windows title bar while `lib/ui_v2` specifies a custom `44 px` integrated title bar (`Home.dc.html`, `RTL.dc.html`, `stage6-02-shell-and-home-spec.md`) with drag/double-click maximize, Back/Forward navigation, Search trigger (`Ctrl K`), and Windows 11 caption buttons. Calling `window_manager.setTitleBarStyle(TitleBarStyle.hidden)` during the parallel build would break the live `lib/ui` shell before P13 cutover.

## Decision

1. **`WindowChrome` abstraction (`lib/features/window_chrome/`):**
   - `WindowChrome` exposes UI-agnostic window operations (`minimize`, `toggleMaximize`, `close`, `toggleFullScreen`, `startDragging`, `dispose`) and reactive `ValueListenable<bool>` flags (`isMaximized`, `isFullScreen`, `isFocused`).
   - `WindowManagerChrome` delegates to the existing `WindowService` (`WindowsWindowService` / `NoopWindowService`) and `TrayWindowController.handleCloseRequested()` so close-to-tray behaviour is reused without duplicating `window_manager` or violating `windows_platform_isolation_test.dart`.
   - `FakeWindowChrome` supports deterministic unit, widget, and gallery testing.
2. **Deferred activation via `applyV2WindowChrome()`:**
   - `applyV2WindowChrome()` encapsulates `setFrameless(true)`, `setMinimumSize(1100×700)`, and saved geometry/state restore.
   - It is **never called anywhere in `lib/`** until the P13 entry-point switch (enforced by `test/ui_v2/shell/title_bar/v2_title_bar_guard_test.dart`).
3. **Custom title-bar widgets (`lib/ui_v2/shell/title_bar/`):**
   - `V2TitleBar` (`44 px`, no glass/Mica) wraps non-interactive space in a drag + double-click maximize region while interactive children absorb pointer events.
   - `V2CaptionButtons` renders `46 × 44` Windows 11 minimize, maximize/restore, and close buttons (`tokens.danger` on Close hover, dimmed via `tokens.textDisabled` when unfocused, Tab-reachable with `ShortcutSensitiveControl`).
   - In fullscreen (`isFullScreen == true`), `V2TitleBar` collapses and `V2Shell` reserves `0` height for the title bar slot.
   - **TODO (post-1.0 / deferred):** Windows 11 Snap Layouts hover flyout on the Maximize button (`WM_NCHITTEST` `HTMAXBUTTON` integration) is deferred.

## Consequences

- The native Windows title bar remains untouched in the current app until P13 calls `applyV2WindowChrome()`.
- Title-bar interaction, RTL layout, fullscreen hiding, and focus dimming are fully tested without OS window dependencies.
- At P13 cutover, Windows native resize borders, DPI scaling, and maximized frame offset should be verified on real Windows hardware when `TitleBarStyle.hidden` is activated.
