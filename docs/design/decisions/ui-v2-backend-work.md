# ui_v2: decisions that need logic/backend work (2026-12-30)

Source: owner decisions (ui-final-decisions.md) checked against docs/UI_V2_AUDIT.md. These are NOT pure UI. Each gets its own small prompt or is folded into the named P-prompt.

## Needs real new work
1. **Windows file association** (decided for 1.0): `WindowsFileAssociationService` is a no-op stub (isSupported false). Needs HKCU ProgID/registry write (or installer `[Registry]` + `ChangesAssociations` in installer/aestheticy.iss), a Settings > General row under the Windows group, and use of the existing OpenFilesHandler. Own prompt (Neon). Check the installer script read-only first.
2. **Settings schema 8 -> 9:** new keys `themeId` (default | dark | light | song | vivid) and `homeSections` (visibility map). `fullScreenGlassShapes`: stop using and hide the UI row; keep the field in the codec so old files still load. Part of P1.
3. **Shortcuts:** Q / L / E single keys (+ new action for Equaliser, e.g. panel.eq) in the registry and app_shortcuts.dart, ignored while a text field has focus (isSingleKeyOrShiftOnly guard already exists). In Full screen Q and E are silently ignored, L toggles lyrics. Existing Ctrl+Shift+Q/L stay. Part of P4/P8.
4. **Side panel:** third tab "eq" in SidePanelController (persisted `sidePanelTab`), Expand button opens the full page (Queue, Lyrics, Equaliser). Part of P8/P9.
5. **Toast system:** AppNotifier abstraction (done in P0a) + ToastController in ui_v2 (P2); at the switch (P13) the app provides the Toast notifier instead of SnackBar.
6. **Design Gallery** hidden in release builds (kReleaseMode check at the Ctrl+Shift+G handler).
7. **Audio Lab page (new):** composes existing settings (device, ReplayGain +-15/1 dB, Exclusive, fade profiles Off/Soft/Smooth, gapless note), Coming soon card (Crossfeed, Parametric EQ, Crossfade), and the diagnostics bench as a collapsed section. Sidebar entry. No new engine features.

## Verify in code before building (do not assume)
- Multi-disc in Album: does Track/AlbumSummary carry a disc number? If not, a data change is needed (scanner + schema) or the feature is dropped.
- Smart playlists: the 7 built-in presets and hide/unhide of built-ins (inventory says they exist; audit did not list them).
- Recently played: "Last 30 days" filter and Clear history on that screen (clearPlayEvents exists).
- Stats KPIs and heatmap values come from stats_controller.dart (decided).
- Playlist ADDED column: date_added exists in DB; check it is exposed in the playlist entry model.
- Settings search index (UI only, but needs a list of rows with their AppStrings keys).

## Already exists (no backend work)
Volume HUD and volume popup, sidebar compact (sidebarCompact), lyrics timing badge, stop-after badge, updateLastCheckMs / updateSkippedVersion, Export M3U (replaces the Share button), Smart editor Save/Cancel, Rate submenu, artist "Treat as one" (addNoSplit), Wrapped 8 cards + weekly + PNG, Clear history.

## Out of scope for 1.0
New Intro animation (current one stays), Tray menu restyle (native), Snap Layouts, glass shapes in Full screen.
