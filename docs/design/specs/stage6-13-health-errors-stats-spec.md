# Stage 6 · 13 — Library Health, Safe Read-Only, Startup errors, Stats (v0.1)
Code facts from UI_INVENTORY: Library Health = per-folder status cards (Available / Unavailable / Needs review), Rescan, Remove Missing (confirm, DB-only, safety valve >20 and >50 %), 200-item paginated missing list with "Show more"; Safe Read-Only = banner + blocked-write notice (`userdata.safeReadOnlyBlocked`), smart menus hidden; 3 startup error apps (audio, library, fatal) with copy log / copy details / close app; Stats = 4 ranges (week, month, year, all time), 4 KPI tiles, bar chart, 7×24 heatmap, Top 10 tracks/artists/albums, buttons Monthly Wrapped / Weekly Recap.
Patterns used: Confirm danger, Banner (warning, not closable), Toast (warning), Empty, Error page, Tooltip glass.

## 1. Library Health
Source: LibraryHealth.dc.html (4 windows: tab with health group, Remove missing confirm, safety-valve confirm, all-clear).
- Lives in Settings → Library tab, a group "LIBRARY HEALTH" (group label 11/700 .12em n7, card radius 14 fill n2 e1 padding 0 20).
- Folder status row: grid `36 | 1fr | auto`, gap 14, padding 12 0, bottom hairline white 6 %. Tile 36 radius 10, fill status colour 14 %, icon 18 (tick / warn). Name 14/600; path + track count + reason 12 n8 mt 2. Status word right 12/700 in colour: Available #88CA95, Unavailable and Needs review #F2B772.
- Actions row padding 14 0 16, gap 8: secondary "Rescan" (refresh icon), secondary "Remove missing".
- Missing list: label "MISSING FILES · 312"; row height 48, title 13/600, path 11 n8 ellipsis, state word "Missing" 11 n7 right; first page 200 rows (4 drawn), ghost "Show more" at the end.
- Remove missing confirm (Confirm danger): "Remove missing tracks?" + note line n8 "Only the library entries are removed. Your files on disk are not touched." Danger button names the count ("Remove 312 tracks").
- Safety valve (>20 and >50 %): same dialog, title "Remove 4,210 missing tracks?", extra sentence asking to reconnect the drive and rescan first. **Safety-valve behaviour is my reading of the code notes: confirm whether it is a stronger warning or a block.**
- All clear: Empty compact "Everything is in place".
- Wording is mine (not AppStrings keys). Not drawn: scanning state per folder (use Progress card), RTL.

## 2. Safe Read-Only
Source: SafeReadOnly.dc.html (2 windows).
- Banner (Patterns 2): warning tone, **not closable while the state lasts**, pushes content down (banner at top 72, content margin-top 16). Text "Your playlists and settings are read-only right now. Changes will not be saved." + secondary "Learn more" (32 high). Both text and the button are my wording; what "Learn more" opens: not decided.
- Blocked write: warning toast (bottom-centre 112), "Read-only mode: this change was not saved." The code de-duplicates it: show once per 5 s.
- Rule (from code): write actions are hidden, not disabled — smart playlist menus and the New button, Edit button on smart detail. The drawn rows show no remove/drag icons. Which other controls are hidden: not drawn.

## 3. Startup error screens
Source: StartupErrors.dc.html (3 windows 960×600, radius 12, fill #15110E, fixed dark, no theme).
- Own 44 px title strip: "Aestheticy" 12/700 n8, min/max/close 16 icons right. Content centred: Error page pattern (tile 72 danger, h2 28/34/800, text 14/22 n8, code line 12 n7, actions margin-top 22 gap 12).
- Audio: "Audio couldn't start"; Library: "Your library couldn't open"; Fatal: "Something went wrong". Buttons: primary "Copy error log" (Fatal: "Copy details"), secondary "Close app". After copy: toast "Copied" — not drawn (in a standalone app; needs its own tiny toast).
- Texts mine; keys startup.* give the real ones.

## 4. Stats
Source: StatsPage.dc.html (3 windows: top, scrolled, empty). **Replaces `Stats.dc.html`** (Week/Month/Year + Wrapped banner + hours chart), which differs from the code: no heatmap, no All time, no Top 10 lists.
- Header: eyebrow INSIGHTS, h1 40/48/800; right: segmented Week / Month / Year / All time, secondary "Weekly Recap", primary "Monthly Wrapped" (both 40, gap 12).
- KPI tiles: 4 columns, gap 16, margin-top 24, padding 16, radius 14, fill n2 e1. Label 11/700 .12em n7; value 32/38/800; sub 12 n8. KPI names and sub-lines are mine (stats.summary.* not read).
- Bar chart card: margin-top 16, padding 20; label + peak note; bars flex, gap 6, max height 150, radius 4 4 0 0; fill white 18 %, peak sand; day numbers 10 n7 every 5.
- **Heatmap 7 × 24:** card padding 20, margin-top 16. Grid `40 | 24 × 1fr`, gap 4. Cell height 24, radius 5; rows Mon…Sun (the first weekday follows the system, proposal); hour labels 10 n7 every 3 h. Colour = sand at 5 levels: 0 = white 6 %, then sand alpha .22 / .42 / .68 / 1.0 (thresholds by quartiles of non-zero cells: proposal). Legend "Less ▢▢▢▢▢ More" 11 n8, swatch 14 radius 4, at the card top right. Hover: 2 px n10 ring on the cell + glass tooltip "Fri 22:00 · 14 plays" (height 32, radius 10, padding 0 12, 12/600), placed above the cell (drawn beside it).
- Top lists: 3 columns, gap 16, card padding 16 radius 14; label; rows height 40, grid `24 | 32 cover | 1fr | auto`, gap 12; rank 12/800 (1 in sand), count 12 n8 tabular; covers radius 6 (artists round).
- Empty: Empty pattern "No listening data yet" + primary "Browse tracks".
- Not drawn: loading skeleton, error (Error page pattern), Arabic mirror, week / year chart variants (bars become 7 / 12 / all-time months).

## 5. Differences / open points
- Old Stats board superseded. Favourites still not re-aligned to Patterns.
- All figures and strings in the mock data are placeholders.
