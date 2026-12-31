# Stage 6 · Group 3 — Playlists, Smart playlists, Favourites, Right panel
v0.1. Same rules as `aestheticy-design-rules.md` v0.3 and tokens v0.3.0. All numbers in logical px. Shell numbers (title bar 44, content top 52, gutter 24, matte sidebar) are in `stage6-02`. Board names in the design lab: `Playlists`, `SmartPlaylists`, `RightPanel`, `EQ`. **Favourites has no drawn board yet** (see 3).

## 1. Playlists (grid)
- Header (same `head()` as Library): eyebrow COLLECTIONS 12/700 ls .12em n7; title 40/48/800; meta "14 playlists · 4 smart". Buttons right-aligned: secondary "New smart playlist" (spark icon) then primary "New playlist" (plus icon). Gap 8.
- Filter chips under the header, margin-top 24: All / Yours / Smart. Gap 8. Single select. Same chip as Library chips. **There is no "Shared" filter** (decision: removed).
- Grid margin-top 20. Columns follow the global rule: min card 150, gap 20 horizontal, 24 vertical, columns = clamp(floor((W+20)/170), 3, 6). W=1128 → 6; W=744 (right panel open) → 4.
- First cell is always the dashed "New playlist" tile: aspect 1, radius 12, border 1.5 dashed white 18%, plus icon 24 + label 13/600 n9, centred. Hover: border white 30%, label n10. No fill.
- Playlist card: cover then 10 gap, title 14/600 n10 (1 line, ellipsis), meta 13 n8 ("28 tracks").
- Cover = 2×2 mosaic of the first four album covers: aspect 1, radius 12, padding 6, inner gap 4, inner radius 6, tile fill n3, ring inset white 8%, shadow 0 2px 2px black 35% + 0 10px 24px black 30%. Fewer than 4 distinct covers: repeat from the start; 0 tracks: single n3 tile with a music-note icon 32 n7.
- Smart badge on smart playlists: top-left inset 8, height 22, padding 0 8, radius 11, fill rgba(15,11,9,.62), spark icon 12 + "Smart" 11/700 sand.
- States: hover = cover lifts 2px up (150 ms ease-out) + play button (44 circle, sand fill) appears bottom-right inset 10; focus = 2px sand ring offset 2 on the cover; selected (multi-select with Ctrl/Shift) = sand 2px ring + check badge top-right.
- Context menu (right click): Play, Play next, Add to queue, Rename, Duplicate, Edit rules (smart only), Delete (danger, confirm dialog).
- Empty state: centre block, music-note icon 40 n7, "No playlists yet" 16/700, line 13 n8, primary "New playlist". 

## 2. Smart playlist (editor + preview)
- Breadcrumb row (as drawn): "Playlists › Smart playlists" in 13/600, parent n8 (click goes back), current n9, chevron 14 n7. Margin-top 12 to the header.
- Header: eyebrow SMART PLAYLIST, title = name (inline rename on click), subtitle "Rules decide what is in it; you never add tracks by hand". Buttons: secondary "Duplicate", primary "Play".
- Body margin-top 24, two columns `480px | 1fr`, gap 32, align start. At W=744 (panel open) the columns stack (rules above preview), rules card width 100%.
- **Rules card**: radius 20, fill n2, shadow e1, padding 20/24.
  - Row 1: "Match" 14/600 n9 + pill (all / any) + "of these rules", gap 10.
  - Rule rows: margin-top 12, row height 44, gap 4. Grid `116 | 116 | 1fr | 32`, gap 8: field pill / operator pill / value pill (strong text n10) / remove button 32 (close icon, n8). Value pill has no chevron when the value is free text or a rating picker opens inline.
  - Fields: Title, Artist, Album, Genre, Year, Format, Rating, Play count, Last played, Date added, Duration, Bitrate, Folder. Operators depend on the field type (text: contains / is / starts with; number: is / at least / at most / between; date: is over N days ago / in last N days).
  - "Add rule" ghost button with plus, margin-top 8.
  - Footer block: margin-top 16, padding-top 16, top border white 6%, gap 12: Limit to (pill: No limit / 25 / 50 / 100 / 250 tracks / custom), Sort by (pill: Recently added, Title, Artist, Play count, Last played, Random), Update live (toggle, helper line 12/500 n8 "Re-check the rules whenever your library changes").
  - Pill: height 32, padding 0 12, radius 8, fill n0, inset shadow 0 2 8 black 55% + ring black 35% + bottom highlight white 6%, 13/600, chevron-down 14.
- **Preview**: header row "PREVIEW · 86 MATCH" 11/700 ls .12em n7 (left) and "updated just now" 12 n8 (right), padding 0 12 8. Rows 48: grid `28 | 40 | 1fr | .8fr | 48`, gap 14, padding 0 12, radius 8; index 12 n8, cover 40 r6, title 14/600 n10, artist 13 n8, duration 12 n8 right. Hover fill white 6%. Shows the first 9 rows, then virtual scroll (same table behaviour as Tracks, no column sort here because "Sort by" is a rule).
- Behaviour: preview recomputes 300 ms after the last rule change (debounce), with a 2 px sand progress line on top of the preview header while computing. Invalid rule (empty value) = pill ring 1.5 danger, preview ignores it. Changes autosave; no Save button. "Update live" off = the list is a snapshot until "Refresh" (ghost button replaces "updated just now").

## 3. Favourites (drawn: board `Favourites`, 3 windows: list, empty, remove + Undo toast)
Built from the Tracks screen, nothing new in components.
- Table columns `36 | 40 | 1.5fr | 1fr | 1fr | 110 | 40 | 56`, gap 16, row 48, header 36. Columns: #, cover, TITLE, ARTIST, ALBUM, ADDED (sorted by default, bold header), heart (filled sand, 18), TIME right-aligned. Playing row: sand 8% fill, title sand, 3-bar glyph in the # cell. Hover row: white 6% fill, play icon in the # cell.
- Toolbar margin-top 24: chips All / Lossless / Added this month on the left; "Sort" label 12/600 n8 + sort pill + direction button (32×28) on the right.
- Sidebar entry "Favourites" (heart icon) under Library. Title "Favourites", eyebrow COLLECTIONS, meta "<n> tracks · <h> h".
- Same toolbar as Tracks (search, sort chip + direction button, filter chips: All / Lossless / Recently added). Same table columns, plus heart column always filled sand.
- Un-heart in this list: row fades out and collapses (200 ms) with a toast "Removed from Favourites · Undo".
- Primary "Play", secondary "Shuffle". Empty state: heart icon 40 n7, "No favourites yet", line "Tap the heart on any track to keep it here".
- Toast text when un-hearting: title "Removed from Favourites", line = track title, button Undo. Toast is closable and auto-hides after 6 s.

## 4. Right panel
- Geometry: `aside` right 24, top 52, width 360, height 716 (= content area; bottom stays 24 above the player bar), radius 22, padding 16/12/12. Content width shrinks to 744 while open (4 grid columns).
- **Material (decision):** the panel is **matte** (same recipe as the matte sidebar: fill #221D19 in Default, theme n2 in Dark/Light, ring inset white 9%, e3 shadow) in Default, Dark and Light, because in that mode it sits beside the content and does not float over anything. It becomes **real glass** only (a) when it opens as an **overlay** over the content (window width under 1280, content no longer reflows) or (b) in Vivid / Following Song, where there is a coloured background behind it. Never glass on glass: in overlay mode the player bar stays above it and is not blurred through the panel.
- Overlay mode: panel floats at the same position, no scrim, content keeps its full width underneath; same animation. The overlay look is specced only (not drawn). Opening: panel slides 24 px from the right + fades in, 320 ms ease-out, content reflows in the same 320 ms. Closing: 240 ms ease-in. Only one panel at a time; the tab is remembered.
- Header: tabs segmented control (Queue / Lyrics / EQ) left; on the right, the expand icon (EQ tab only, opens the Equaliser page) and close. Padding 0 4 12.
- Shortcuts: Q = Queue, L = Lyrics, E = EQ; pressing the same key again closes.

### 4a. Queue
- "NOW PLAYING" label 11/700 ls .12em n7, padding 8/8/6. Row height 56: grid `40 | 1fr | auto`, gap 12, padding 0 8, radius 8, fill sand 10%; cover 40 r6, title 13/700 sand, artist 12 n9, 3-bar equaliser glyph (2 px bars, 6/12/8 tall, sand) at the end; bars freeze when paused.
- "NEXT UP · 6" label left, "Clear" 12/600 n8 right (hover n10), padding 16/8/6.
- Queue rows 52: grid `16 | 40 | 1fr | 32`, gap 10, padding 0 8, radius 8. Drag handle (16, n7) only on hover; cover 40 r6; title 13/600 n10; artist 12 n8; trailing duration 12 n8, replaced on hover by a remove button 28. Hover fill white 6%.
- Drag to reorder: row lifts (shadow e3, scale 1.02, fill n3), sand 2 px insertion line between rows, list auto-scrolls near the top/bottom edge (40 px zone). Double click = play from here. Context menu: Play now, Move to top, Remove, Go to album, Go to artist.
- Empty queue: "Nothing queued" 14/600, line "Add tracks with Play next or Add to queue" 13 n8, centred.

### 4b. Lyrics
- Container padding 28/12/0, line gap 22. Line 22/28 weight 800 ls -.015em n10.
- Focus effect: current line opacity 1, blur 0. Distance 1: opacity .5-.55, blur .8. Distance 2: opacity .4/.3, blur 1.2-1.6. Distance 3+: opacity .2, blur 2.2 (blur radii in logical px; they are a flattened approximation of the real falloff curve in the shader/stage notes).
- Current line is vertically anchored at 38% of the panel height. Scroll to the next line: 420 ms ease-in-out. Manual scroll pauses auto-follow for 4 s; a "Sync" chip (sand text, 28 high) appears at the bottom until follow resumes. Click a line = seek to its timestamp.
- Synced lyrics (LRC) only get the focus effect; unsynced lyrics are plain text, 16/26/600, no blur, no auto-scroll. Instrumental / not found: centred "No lyrics for this track" + secondary "Search again".
- RTL: Arabic lyrics align right with the same sizes; line text direction auto per line.

### 4c. EQ tab
- Row 40: "Equaliser" 14/600 n10 + toggle. Row 40: "Preset" 13 n8 + pill 150 wide ("Warm vocal").
- "BANDS · dB" label 11/700 ls .12em n7, margin-top 14. 10 bands in a 10-column grid; each column: gain value 11/600 (n9 when non-zero, n8 at 0) with "+" prefix, vertical slider 28 wide × 150 high, frequency 11/600 n8. Gap between value/slider/label 8.
- Vertical slider: track 4 wide, radius 2, fill n0 with inset shadow; active part from the 0 line (centre) to the thumb in sand; thumb 14 circle n10 + shadow 0 1 3 black 50%. Range ±12 dB; step 0.5; double click resets a band; arrow keys ±0.5, Shift ±3. Value label shows live while dragging.
- Preamp: margin-top 22, grid `56 | 1fr | 40`, gap 10; horizontal slider 200 wide, track 4, thumb 14; value "−2 dB" tabular nums.
- Buttons margin-top 26: secondary "Reset", ghost "Save as preset". Editing a preset flips the pill label to "Custom" (italic not used, just text).
- EQ off: sliders at 40% opacity and non-interactive, the curve is hidden.
- "Expand" opens the full Equaliser page (breadcrumb Audio Lab › Equaliser) with 240 high sliders and the response curve.

## 5b. Missing in design (compared with what you told me the current code has)
I cannot see the code, so this list holds only what you named or what the design itself lacks. I did not guess anything else. Resolved this round: Favourites, the 3-tab panel on one board, empty queue, lyrics not found, lyrics not synced (board `PanelStates`).
- Queue: no drawn state for drag-reorder or the context menu (text only).
- Lyrics: no drawn Sync chip (text only).
- Right panel overlay (glass) variant: text only.
- Smart playlist: only one rule example drawn; no drawn invalid-rule or narrow (W=744 stacked) layout.
- Playlists: no drawn empty state, hover/selected card, or context menu.
- Anything else in your code for these screens: when you send `docs/UI_INVENTORY.md` I will mark each item present or missing. I did not assume any.

## 5c. Decisions taken and open points (group 3)
Decided: Shared filter removed; custom playlist cover image is not in v1; Favourites drawn.
Open:
1. Is the queue "Clear" destructive enough to need a confirm? Spec says no confirm, with an Undo toast.
2. Smart playlist field list (Folder, Bitrate) and operators: confirm against what the engine supports.
3. Lyrics blur values are flattened approximations; the real curve is decided in code.
4. Right panel opens at W=744 with 4 columns; confirm the smart-editor stack at that width.
5. Overlay breakpoint 1280: confirm it is the window width, not the content width.

## 5. Notes for implementation
- Panel glass (overlay mode and Vivid/Following Song only) needs a real `BackdropFilter` (sigma 28, saturation 1.15, per `aestheticy-design-rules.md`); in the other cases it is a plain matte container, no `BackdropFilter`. The cover mosaic and rows are always matte. Never put a second blur layer inside the panel.
- All hover/press timings follow the global motion rules (120-200 ms, no bounce).
- All text goes through the EN/AR string tables; counts use Arabic digits in AR. In AR the panel docks on the LEFT (mirror), rules card moves to the right column, sliders and transport stay LTR.
