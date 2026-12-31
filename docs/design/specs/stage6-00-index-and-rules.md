# Stage 6 · 00 — Index and source-of-truth rules (2026-12-30, status column fixed 2026-12-31)

## Rules
1. **Design decides LOOK only.** Behaviour comes from the code; text comes from AppStrings.
2. Anything marked "mine", "proposal" or "not drawn" in a spec is NOT a requirement.
3. Not drawn + exists in code = **restyle only** (with the eight Patterns).
4. Neither drawn nor in code = **not built in 1.0**.
5. Every number comes from board code with a "Source:" line. No Antigravity prompt is written from this file; Antigravity work = staged prompts by the reviewer.
6. Decisions file: `ui-final-decisions.md` (owner) wins over any spec.

## Index (board ↔ spec ↔ status)
Status values:
- **CURRENT** = no other board shows the same screen, dialog or component. Copy to `docs/design/boards/`.
- **REFERENCE** = kept only for the one view no other board draws (rule stated in the row). Copy to `docs/design/boards/`; use for that view only.
- **OLD** = another board shows it, or the owner removed it. Do NOT copy to `docs/design/boards/`.
Board files are not edited by this table.

| Board | Spec | Status |
|---|---|---|
| Motion | stage6-09 (v0.3: look and motion numbers; a lab with sliders, not a finished screen) | CURRENT |
| FullScreenStates | stage6-09 (v0.3.1: chrome and states) | CURRENT |
| FullScreen | stage6-09 (v0.1, cancelled) | OLD: superseded by FullScreenStates |
| SidebarCompact | stage6-15 | CURRENT |
| Volume | stage6-15 | CURRENT |
| AlbumsWide | stage6-15 | CURRENT |
| PlaylistsWide | stage6-15 | CURRENT |
| PlaylistDetail | stage6-10, stage6-15 | CURRENT |
| AlbumsList | stage6-03 | REFERENCE: the ONLY drawing of the Albums LIST view (7 columns, Play all / Shuffle, totals line). Toolbar, chips, sort and menus follow AlbumsWide. |
| Playlists | stage6-04 | REFERENCE: the ONLY drawing of the Playlists SQUARE grid (6 columns + smart section). Toolbar, chips, sort and menus follow PlaylistsWide. |
| QueuePage, LyricsPage, RecentlyPlayed | stage6-11 | CURRENT |
| Wrapped | stage6-12 | CURRENT |
| LibraryHealth, SafeReadOnly, StartupErrors, StatsPage | stage6-13 | CURRENT |
| Stats | stage6-05 | OLD: superseded by StatsPage |
| RatingStopAfter, ArtistMerge, M3U | stage6-14 | CURRENT |
| PatternIndex, PatternConfirm, PatternBanner, PatternToast, PatternEmpty, PatternError, PatternLoading, PatternProgress, PatternValidation | stage6-08 | CURRENT |
| Sheet | stage6-06 §9 | OLD: superseded by PatternConfirm (dialogs) and PatternToast (toasts) |
| States | stage6-06 §§5, 6 | OLD: superseded by PatternEmpty, PatternError and PatternToast |
| Updates | stage6-07 | CURRENT |
| Settings, SettingsGeneral, SettingsLyrics, SettingsPlayback, SettingsShortcuts, SettingsLight | stage6-07 | CURRENT |
| AudioLab, EQ | stage6-05 | CURRENT |
| Home, HomeDark, HomeLight, HomeSong, HomeVivid, HomeScroll | stage6-02 | CURRENT |
| PlayerBar | stage6-02 | CURRENT |
| RightPanel, PanelStates | stage6-04 | CURRENT |
| Library, LibraryLight, LibraryFolders, Tracks, Favourites | stage6-03 | CURRENT |
| AlbumDetail, Artist, ArtistsList, SmartDetail | stage6-10 | CURRENT |
| SmartPlaylists | stage6-10 | OLD: old editor with "Update live"; superseded by SmartDetail (editor) and the smart section of PlaylistsWide |
| Search, Welcome, TrackInfo, MiniPlayer | stage6-06 | CURRENT |
| RTL | stage6-06 | CURRENT |
| Colour, Type, Depth, Components | aestheticy-design-rules | CURRENT |
| Shader | stage6-01 | CURRENT |

Boards to copy into the repo = every CURRENT and REFERENCE row. OLD rows (Stats, SmartPlaylists, Sheet, States, FullScreen) are not copied.

## SUPERSEDED
- `FullScreen.dc.html` and the old stage6-09 content (replaced by `FullScreenStates.dc.html` on the Motion look, spec v0.3.1).
- Old `Stats` board (replaced by StatsPage); old Wrapped content (replaced).
- Old `SmartPlaylists` board ("Update live" editor): replaced by SmartDetail; the smart section lives in PlaylistsWide / Playlists.
- Inline volume slider in PlayerBar, Home and every board showing it (replaced by the Volume popup).
- Playlist "Share" button (replaced by Export M3U).
- `Sheet` and `States` boards: use the Pattern boards, Components and tokens instead (their dialog numbers conflict with Patterns: use 420).
- Setting `fullScreenGlassShapes` and its Appearance row: removed.

## Not drawn (restyle from code)
Tray menu, Device picker, Scanning panel, Drop overlay, other dialogs/sheets, Smart presets, Multi-disc in Album. Intro animation: out of scope for 1.0.
