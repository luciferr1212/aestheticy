# ADR: `ui_v2` Shell Is Controller-Driven with Slots for Title Bar, Player Bar, and Panel

- **Status:** Accepted
- **Date:** 2027-01-01

## Context

The legacy `AppShell` (`lib/ui/shell/app_shell.dart`) directly constructed and coordinated `AppNavigator`, `SidePanelController`, `Sidebar`, `BottomNowPlayingBar`, `SidePanel`, `QuickSearchOverlay`, `FolderManagementSheet`, `LibraryDataCache`, `LyricsController`, `UserCollections`, and window fullscreen state in one stateful widget. As we build `lib/ui_v2` in parallel without disturbing `lib/ui`, the new shell needs clean separation between navigation/chrome state and layout composition so the title bar (P4b), player bar (P4c), docked side panel (P4d), and screens (P5+) can be implemented and tested independently.

## Decision

1. **Pure UI-agnostic `ShellController` (`lib/features/shell/`):**
   - `ShellDestination` mirrors the legacy 21-value `AppDestination` enum 1:1 without inventing new destinations.
   - `ShellSidePanelTab` supports `queue`, `lyrics`, and `eq` (persisted via existing `AppSettings.sidePanelTab` with `'queue'` fallback for unknown values while keeping legacy `SidePanelController` unaffected).
   - `ShellController` (`ChangeNotifier`, zero Flutter widget imports) owns destination switching, the exact 50-entry back/forward/toggle-back history rules from `AppNavigator`, `sidebarCompact` persistence via `SettingsStore`, docked side-panel open/tab persistence, and in-memory quick-search overlay state.
2. **Slot-based `V2Shell` (`lib/ui_v2/shell/v2_shell.dart`):**
   - `V2Shell` accepts plain widget slots for `titleBar` (`44 px`), `playerBar` (`84 px`), and `sidePanel` (`360 px` docked or overlay below `1280 px`), defaulting to matte token placeholders until P4b/P4c/P4d supply real widgets.
   - Main content is resolved from a `destinationBuilders` map keyed by `ShellDestination`, defaulting to a localized placeholder titled with the destination name.
   - Layout geometry is sourced from `V2Layout` tokens (`24 px` gutters, `240 / 72 px` matte `V2Sidebar`, `52 px` content top, `120 / 1296` compact geometry at `1440`) and uses `Directionality` / `PositionedDirectional` / `EdgeInsetsDirectional` for full RTL mirroring.
   - Keyboard focus traversal uses `OrderedTraversalPolicy` (`title bar -> sidebar -> content -> side panel -> player bar`), and interactive sidebar items mix in `ShortcutSensitiveControl` so bare `Space`/`Enter` do not double-fire global playback shortcuts.
3. **Unwired until cutover:** `V2Shell` is exercised via the debug-only `V2ShellGallery` (`kDebugMode`-guarded, unreferenced by app entry points) and widget/guard tests; legacy `AppShell` remains the active production shell until cutover.

## Consequences

- P4b (title bar), P4c (player bar), P4d (docked side panel), and P5+ (screens) plug directly into `V2Shell` slots and `destinationBuilders` without modifying shell layout or navigation logic.
- Shell navigation, persistence, responsive collapse, RTL mirroring, and focus order are unit- and widget-tested in isolation without mocks, databases, or audio engines.
- Legacy `AppShell` stays untouched and green throughout the parallel build.
