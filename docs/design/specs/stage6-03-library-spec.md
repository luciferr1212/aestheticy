# Stage 6, group 2: Library (Albums, Artists, Artist page, Tracks)

Shell, sidebar, player bar, title bar 44 and the grid column rule are in `stage6-02-shell-and-home-spec.md` and apply here unchanged. Content column W = 1128 with the right panel closed, 744 with it open. Visual reference boards: Library, LibraryLight, ArtistsList, Artist, Tracks.

## Common page header
- Eyebrow LIBRARY 12/700, tracking .12em, {text.tertiary}. Title 40/48/800, tracking -.025em, margin-top 8. Meta line 14 {text.secondary}, margin-top 2 (counts use tabular numerals; Arabic uses ١٢٣).
- Right side (baseline aligned, padding-bottom 6): **Play all** primary 40 + **Shuffle** secondary 40, gap 8. Both act on the current filtered list.
- Toolbar, margin-top 24, one row, gap 8, height 28: filter chips on the left, sort control, **sort direction button** and view switch on the right.
  - Chip 28 high, radius 14, padding 0 12, 12/600. Off: {surface2} fill, 1 px white 8% edge, text n9. On: sand 16% fill, 1 px sand 35% edge, sand text. Chip with menu shows a 14 chevron.
  - Sort: chip-style select 28 high with label "Sort" before it, value + chevron (12/600). **Direction button:** 32 x 28, radius 8, {surface2}, 1 px white 8% edge, 16 icon arrow up (ascending) or down (descending); click toggles, tooltip "Ascending" / "Descending"; the direction is remembered per page and per sort key. Present on Albums, Artists, Tracks (Tracks also toggles by clicking the sorted column) and Playlists. View switch: segmented control in a well (radius 10, padding 2), each segment 32 x 28: Albums grid/list, Artists circle/square/list; active segment {surface3} + e1.
- Content starts 20 below the toolbar. Page scrolls inside the content column; header scrolls away (no sticky header). The list header row of Tracks is the only sticky element (see Tracks).
- Scrollbar 8 px overlay, thumb white 18%, 10 px on hover, hidden after 1 s idle.

## 1. Albums
- Meta: "36 albums · 4,812 tracks · 312 GB". With artists selected the meta becomes "6 albums · 2 artists selected · 131 tracks". Chips: All, Recently added, Lossless, Favourites (single-select; All resets).
- **Artist chips (multi-select), second row** under the filter row, margin-top 12, one line:
  - Label ARTISTS 11/700, tracking .12em, {text.tertiary}, then the chips, then a pinned **All artists · N** button at the right end.
  - Chip: 28 high, radius 14, 12/600, same look as filter chips; selected = sand 16% fill, sand 35% edge, sand text and a 14 tick before the name. Multi-select: click toggles; selected artists combine with OR; combined with the filter chip (AND).
  - **Order:** by track count, highest first (first 12 artists only). **Drag to reorder:** grab anywhere on the chip (a 14 grip appears while dragging), the dragged chip is lifted (e2, translateY -2, scale 1.03, fill {surface3}), a 2 px sand insertion line shows the drop position, neighbours slide in 140 ms. The custom order is remembered and wins over the track-count order; "Reset order" lives in the All artists popover.
  - The row scrolls horizontally with the mouse wheel and keyboard arrows; the right end fades into the ground over 72 px (the pinned button stays visible).
  - **All artists · N** opens a glass popover under the button (w 320, max h 360): search well at the top, then a list of all artists with checkboxes (row 36, artist name, track count right); selected artists float to the top; Apply and Clear actions at the bottom. Artists chosen there that are not in the first 12 are appended to the row as chips.
  - Chips are keyboard reachable (Tab into the row, arrows to move, Space toggles, Alt+arrows reorders).
- **Grid:** columns by the rule clamp(floor((W + 20) / 170), 3, 6), gap 20 both ways (row gap 24 when the subtitle wraps is not allowed; titles are one line). 6 columns at 1128, 4 at 744.
- **Album card** (the only card in the library): cover square, radius 12, e2, inset white 10% edge. Title 14/600 margin-top 10, one line ellipsis. Subtitle 13 {text.secondary}: "Artist · 2024", margin-top 1, one line ellipsis. Total card height = cover + 10 + 20 + 1 + 20.
  - Rest: as above. Hover (140 ms): cover translateY -2, bottom gradient scrim (ground 55% to 0 over the lower 55%), **play button 40 circle sand** at left 12 bottom 12, **more** icon 32 at right 8 bottom 8 (white). Press: scale .98. Selected: 2 px sand inset ring on the cover. Focus (keyboard): hover look + scale .985, no halo. Loading: cover shimmer in {surface2}, text bars 60% and 40% width. Unavailable: cover opacity .45 + offline glyph, text {text.disabled}.
  - Single click selects; double click or the play button plays the album; Enter plays; right click opens the context menu (Play, Play next, Add to queue, Add to playlist, Go to artist, Show in folder, Track info).
- **List view** (drawn in the lab, board "Albums list view"): header row 36 (sticky, border-bottom white 8%), rows of **56**, radius 8, padding 0 12, gap 2. Grid `40px 1.5fr 1fr 64px 72px 104px 72px`, gap 16 = cover 40 radius 6 / ALBUM 14/600 / ARTIST 13/600 {text.secondary} / YEAR 12 / TRACKS 12 ("8 tracks") / QUALITY chip (20 high, radius 6, 11/700, 1 px white 14% edge, e.g. FLAC 24/96, MP3 320) / TIME 12 right. Sorted column header is {text.primary} with a 14 arrow. States: rest, hover ({state.hover} + a more icon button appears before the time), selected (sand 12% + 1 px sand 28% edge), playing (sand 8% fill, sand title, equaliser glyph after the title).
- Empty and error states: see Sheet SYSTEM STATES (empty library, scanning, drive not found).

## 2. Artists (list page)
- Meta: "48 artists". Controls (right of the header): Sort select, direction button, and a **three-way shape switch: circle (default) / square / list**. The choice is remembered and also sets the shape of the Artist page header avatar (circle and list use a circle; square uses a rounded square, radius 20).
- **Circle grid (default):** same column rule (min 150, gap 20, 3 to 6 columns). Art is a perfect circle filling the column, shadow e2, 1 px white 10% inset edge. Name 14/600 and "N albums · M tracks" 13 {text.secondary} below, **centred**, margin-top 10.
- **Square grid:** the same card with art radius 12 and text left-aligned.
- **Art source:** the artist's photo if present, else the cover of their most played album, else an **initials tile**: flat colour (no gradient), 1 or 2 initials, weight 800, size 38% of the tile, white 82%, letter-spacing .02em, same shadow and edge as other art. Tile colour comes from a fixed palette of 8 muted colours chosen by a hash of the name: #5C6B7A, #6B7F6A, #8A6A5C, #735F78, #8A7650, #4F7473, #85646B, #78726A. Hash: h = 0; for each UTF-16 unit c: h = (h x 31 + c) mod 2^32; index = h mod 8. The same name always gets the same colour on every device. (Drawn in the lab for three artists.)
- States: same as the album card; hover shows the 40 play button (plays the artist shuffled) at left 12 bottom 12 (for circles at the lower-left inside the circle); selected = 2 px sand ring following the shape.
- **List:** header 36 (sorted column {text.primary} + arrow), rows 56, grid `40px 1.4fr 100px 100px 100px`, art circle 40, name 14/600, albums, tracks, total time (right).

## 3. Artist page
- Header: **avatar 176**, circle by default (square radius 20 when the Artists page shape is Square), gap 28 to the text block. Avatar image = artist photo if present, else the initials tile (same flat palette and hash as section 2) with e2 and a 1 px white 10% edge.
  - Text block: ARTIST overline, name 40/48/800 (up to 2 lines), meta 14 "9 albums · 112 tracks · 7 h 48 min", then margin-top 16: Play primary 40, Shuffle secondary 40, favourite icon button 40, more icon button 40, gap 8.
- **Sections, in this order (each only if it has content), margin-top 28 between sections, header 28 high (18/700, "See all" or count 13/600 right), content starts 14 below:**
  1. **Popular** (new, **optional addition**, can be hidden in Settings > Appearance > Artist page, default on). Five rows of **56**, radius 8, padding 0 12, gap 2. Columns `32px 40px 1.4fr 1fr 88px 72px 72px`, gap 16 = number / cover 40 radius 6 / title 14/600 / album 13/600 {text.secondary} / play count 12 right / actions (heart, more 32 each, visible only on hover) / duration 12 right. States: rest, hover, playing (sand 8% fill + equaliser glyph), selected. "Show all" expands to 10 rows.
  2. **Albums:** album cards in one row by the column rule, "Album · 2024", newest first; "See all" opens the full grid.
  3. **Singles and EPs:** same card, subtitle "Single · 2024" or "EP · 2021".
  4. **Compilations:** same card, subtitle "Compilation · 2024".
  5. **Appears on:** albums by other artists that contain this artist, subtitle "Other artist · year".
  6. **Tracks:** all tracks of the artist with the standard Tracks table (header 36 sticky, rows 48, columns `32px 40px 1.5fr 1fr 110px 64px` = # / art / TITLE / ALBUM / ADDED / TIME), sortable by column, same selection and states as the Tracks page. Header right shows the count ("112 tracks").
- The lab board "Artist page: sections" shows the page in three scroll positions.
- Right-click on any row or card opens the standard context menu.

## 4. Tracks
- Meta: "4,812 tracks · 13 days 4 h". Chips none; the toolbar has the sort select replaced by column sorting.
- **Selection bar** (appears when 1 or more rows are selected, replaces the toolbar, height 40, radius 10, padding 0 8 0 14): sand 12% fill, 1 px sand 25% edge, "N selected" 13/700, spacer, ghost buttons Play next, Add to queue, Add to playlist, favourite, and a close icon button. Enter/Del/Esc act on the selection.
- **List header** (sticky at the top of the scrolling list, ground fill, height 36, border-bottom 1 px white 8%): grid `36px 40px 1.5fr 1fr 1fr 110px 56px`, gap 16, padding 0 12. Labels 11/700, tracking .12em, uppercase (EN), {text.tertiary}; the sorted column is {text.primary} with a 14 up/down chevron; click toggles asc/desc; right-aligned TIME. Columns: # / (art) / TITLE / ARTIST / ALBUM / ADDED / TIME. Column set is user-configurable later; default as listed.
- **Track row:** height **48**, radius 8, padding 0 12, gap 2 between rows, same grid as the header. Number 12 centred. Cover 40 radius 6. Title 14/600, artist 13/600 {text.secondary}, album 13, added 12, time 12 right. States as in the Sheet: rest / hover (play icon replaces the number, fill {state.hover}) / selected (sand 12% + 1 px sand 28% edge) / playing (sand 8% fill, sand title, equaliser glyph) / unavailable (text {text.disabled}, warning glyph) / dragging (lifted e2, 2 px sand insertion line).
- Multi-select: click, Ctrl+click, Shift+click range, Ctrl+A. Double click plays from this row with the sorted list as the queue.
- Virtualise the list; row heights are fixed so the scrollbar is exact. Width below 900: hide ALBUM first, then ADDED.
- Right panel open: ALBUM and ADDED hide first (W = 744 shows # / art / TITLE / ARTIST / TIME).

## 5. Arabic
Whole content mirrors: grid starts at the right edge, header text right-aligned, buttons swap sides, table columns reverse (number on the right), sort chevron stays. Digits ١٢٣ in counts and times; technical values (FLAC, 24-bit) stay Latin. Scrollbar on the left.

## 6. Notes
1. Popular is an addition that the earlier build did not have; the other five sections were already in the build.
2. Sidebar is matte in Default, Dark and Light (see the shell spec); every library board is drawn that way.
