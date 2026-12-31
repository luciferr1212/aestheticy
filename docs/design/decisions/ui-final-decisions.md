# UI final decisions (owner, 2026-12-30, updated 2026-12-31 afternoon)

Source of truth rules: design decides LOOK only (layout, sizes, colours, tokens, patterns, motion). Behaviour, content and every string come from the code and AppStrings. Anything marked "mine", "proposal", "not drawn" in a stage6 spec is NOT a requirement. Not drawn + in code = restyle only. Neither = not built in 1.0.

## Full screen
- Board `FullScreenStates.dc.html` now EXISTS (6 windows on the Motion look): 1 controls visible, 2 controls hidden (2 px hairline), 3 long line wraps, 4 Arabic/RTL, 5 lyrics off (artwork only), 6 word-by-word. Spec = stage6-09 v0.3.1. `Motion.dc.html` stays the visual base (a lab with sliders, not a finished screen). `FullScreen.dc.html` is OLD.
- Controls (updated 2026-12-31): Exit, Mini player, Favourite, Seek, "by mido" **plus a small transport row above the seek bar: previous, pause/play, next** (owner request, drawn in FullScreenStates windows 1, 3-6). No shuffle, repeat or volume. No glass-shapes button; remove setting `fullScreenGlassShapes` and its Appearance row. Top buttons use the quiet style (fill white .06, ring white .10, no blur).
- Hidden state: the 2 px hairline is also an interactive thin seek bar in code (hit area taller than the drawn bar, grows on hover, controls do not reappear on hover over it). This part is a PROPOSAL in the spec (not drawn): confirm before P12.
- Lyrics follow `showLyricsInFullScreen`. RTL: text mirrors, transport and seek stay LTR.
- Q/E ignored silently in Full screen; L toggles lyrics; Q/L/E single keys ignored while a text field has focus.
- P12 can start after the shader GPU test on the owner's hardware and the Settings/Lyrics prompts. Open items inside the spec (do not invent): title/artist text in chrome, Arabic size adjust, word-sweep feather/timing, artwork-only size 560, RTL mirror numbers (mine).

## Word-by-word lyrics (decided 2026-12-31)
- Existing code behaviour (setting `lyricsHighlight` = word, falls back to line when no word timing; widget WordHighlightedLineText); STAYS in 1.0. Now drawn once in FullScreenStates window 6 (sung words full, current word soft-edge sweep, upcoming at .45). Soft fade, no hard edge, no ticker while paused. The 30% feather in the board is the designer's proposal, not read from Motion.

## Boards: old vs new (verified by comparing board contents, 2026-12-31)
- OLD, do not copy to docs/design/boards: `Stats` (replaced by StatsPage), `SmartPlaylists` (old editor with "Update live"; replaced by SmartDetail, and the smart section in PlaylistsWide), `FullScreen` (replaced by FullScreenStates), `States`, `Sheet` (covered by Patterns boards, Components and tokens; dialog = 420 from Patterns).
- REFERENCE (copy, use only for the view they uniquely show):
  - `AlbumsList.dc.html` = the only drawing of the Albums LIST view (7 columns, Play all / Shuffle, totals line). AlbumsWide draws cards, year groups, chips and the all-artists dialog only.
  - `Playlists.dc.html` = the only drawing of the Playlists SQUARE grid (6 columns) with the smart section. PlaylistsWide draws the wide view only.
  - Toolbar, chips, sort and menus follow AlbumsWide / PlaylistsWide.
- The status column in stage6-00 matches this (fixed 2026-12-31).

## Build in 1.0 (items 1-13 of the diff list)
Themes (5), tabbed Settings, Settings search, Home rows and toggles, Track info popover, glass Toast replaces SnackBar/ErrorPresenter, Lyrics timing badge + stop-after badge in player bar, Expand button in the side panel opens full Queue/Lyrics page, Playlist ADDED column, Recently played with Last-30-days and Clear history, Stats KPIs/heatmap numbers from stats_controller.dart, Updates "Last checked" and "Skip this version" (updateLastCheckMs, updateSkippedVersion), Q/L/E single keys.
- Playlist "Share" button: bind to Export M3U or remove (no dead buttons).

## Boards still to draw
None blocking. Already drawn: Sidebar compact; Volume popup + HUD; Albums wide; Playlists wide; FullScreenStates.
No board: Tray menu (native), Device picker, Scanning panel, Drop overlay (restyle from code with Patterns). Intro animation: out of scope for 1.0.

## Restyle from code
Other dialogs/sheets, Artist "Treat as one", Smart presets (7) + hide built-ins, Wrapped (8 real cards, Weekly, Poster, Arabic mirror, in the Wrapped board style), Multi-disc in Album.

## Behaviour
Design Gallery hidden in release; Smart editor Save/Cancel (no Update live); Clear history via Dialog; Lyrics source = Dropdown; Windows rows hidden on non-Windows; safety valve = code behaviour with new Dialog style; Rate submenu from code (1-5 + Clear); all sample strings replaced by AppStrings keys. Windows file association row in Settings > General, backend to be built for 1.0 (separate prompt).

## Process
Antigravity work = a series of staged prompts (foundation first, then screens), written by the reviewer, not one final prompt. References and precedence: design-handoff-read-first.md.
