# Stage 6 · 11 — Queue page and Lyrics page (v0.1)

Rule: only the eight Patterns (stage6-08). No custom dialog or banner.
Not in the sidebar: both open from the player bar (Queue, Lyrics buttons) and from the Q / L keys. Sidebar shows no active item.

## 1. Queue page
Source: QueuePage.dc.html (5 windows: default+hover, multi-select + Undo toast, Clear all confirm, Save as playlist, empty)

- Main: left 288, top 52, width 1128, padding-top 20.
- Header: eyebrow QUEUE 12/700 .12em n7; h1 "Queue" 40/48/800; meta 14 n8 "23 tracks · 1 h 42 min". Actions right, gap 8: "Save as playlist" (secondary, 40) and "Clear all" (danger button, 40).
- Section labels: height 32, margin-top 16, padding 0 12, 11/700 .12em n7. "NOW PLAYING" then "NEXT UP · 22 TRACKS".
- Row: height 56, radius 8, padding 0 12, gap 16, grid `28px 40px 1.3fr 1fr 72px 72px` = lead | cover 40 r6 | title 14/600 + artist 12 n8 | album 13 n9 | actions | time 13 n8 tabular, right.
  - Lead: row number 12 n8 (rest), drag handle 16 (hover), equaliser bars (playing).
  - Hover: fill HOV, actions remove (x) + more at 32 px, opacity 1.
  - Playing: fill sand 8 %, title sand. The playing row has no checkbox and is not removable here.
- Multi-select: lead becomes checkbox 18, radius 5; off = 1.5 px ring white 30 %, on = sand fill + ink tick 14. Selected row fill sand 10 %. Header actions are replaced by a selection bar: margin-top 20, height 48, radius 12, fill n3, 1 px inset white 8 %, padding 0 12 0 16; "3 selected" 14/700, then ghost "Select all", danger "Remove", ghost "Done". Other bulk actions: not drawn.
- Remove (single or bulk) is reversible: no confirm, success toast "3 tracks removed from the queue" with Undo (Patterns 3, bottom-centre 112 above the player bar).
- Clear all: Confirm danger (Patterns 1): "Clear the queue?" / "All 23 tracks are removed from the queue. The song that is playing keeps playing." Actions Cancel + danger "Clear queue". Focus starts on Cancel.
- Save as playlist: Confirm with field (new variant, Patterns 1): title "Save queue as playlist", text, field full width, Cancel + primary Save. Empty name → Inline validation error "Give the playlist a name." (validated on Save or blur).
- Empty: Empty pattern, one action "Browse tracks". "Save as playlist" shown but disabled (not drawn disabled; build with the standard disabled 40 %).
- Drag to reorder: handle in hover state; drop indicator and drag ghost: not drawn.

## 2. Lyrics page
Source: LyricsPage.dc.html (3 windows: synced with offset, unsynced, loading; plus 4 state frames: off, not found, instrumental, error)

- Header row: padding-bottom 20, 1 px bottom line white 8 %. Cover 64 r10, gap 20; title 20/26/800; artist · album 14 n8; badges row margin-top 8 gap 6.
- Badge: height 22, padding 0 8, radius 5, 11/700 .06em n9, fill white 8 %, inset ring white 8 %. Source badge: LOCAL FILE / EMBEDDED / LRCLIB.NET. Timing badge: values SYNCED · LINES, UNSYNCED are my wording: **not taken from code** — confirm against the code's timing enum.
- Sync offset control (right): label SYNC 11/700 .12em n7; box height 36, radius 10, inset field fill n0; − and + icon buttons 32; value 14/700 tabular, width 64, "+0.3 s"; value turns sand when not 0. Step 100 ms, range ±15 s, per track. Ghost "Reset" appears only when offset ≠ 0.
- Lines column: width 720, centred, margin-top 28. Synced: 32/42/800, active n10, neighbours white-ish 45 %, others 24 %; blur 1.2 / 2.4, scale .94 (same numbers as Full screen). Unsynced: plain text 20/32/600 n9, no highlight, no blur; hover notice glass chip "These lyrics are not synced to the music." (height 32, radius 10, padding 0 14, 12/600) at top 12 of the lyrics area — wording mine.
- Loading: SYNC control shown at 0.0, source badge "SEARCHING…" (mine), six skeleton lines 28 high radius 8, widths 360–520, gap 22.
- States (Patterns 4/5, compact variant 300 wide, inside the lyrics area): Off "Lyrics are off" + secondary "Turn on"; Not found "No lyrics found"; Instrumental "Instrumental"; Error "Couldn't load lyrics" + primary "Retry". Frame 560×420 radius 16 fill n1 in the board is only a presentation frame, not a component.
- Not drawn: manual lyrics search (not in code), line click-to-seek, font size control.

## 3. Recently played
Source: RecentlyPlayed.dc.html (3 windows: list + hover, Clear history confirm, empty). Sidebar highlight: Home (my choice, no own sidebar entry).
- Header as Queue (eyebrow RECENTLY PLAYED, h1 40/48/800, meta "Last 30 days" — the 30-day figure is mine, not from code), one action: danger "Clear history" (40).
- Day groups: label 32 high, 11/700 .12em n7 (TODAY, YESTERDAY, then dates).
- Row: height 56, radius 8, padding 0 12, gap 16, grid `40 | 40 cover r6 | 1.3fr title+artist | 1fr album | 120 time-of-day | 72 actions`. Time of day 13 n8 right. Hover: fill HOV, play icon 18 replaces the number, heart + more shown.
- Clear history: Confirm danger "Clear listening history?" / "Recently played and your Stats are reset. Your music, playlists and favourites stay." Cancel + danger "Clear history" (same wording as the Settings confirm; to be checked against AppStrings).
- Empty: Empty pattern "Nothing played yet" / "Tracks you listen to will show up here." + primary "Browse tracks".
- Not drawn: paging/"load more", per-row remove.

## 4. Differences / open points
- The Queue and Lyrics pages have no sidebar entry. Open point: confirm with the owner.
- Timing badge values and the unsynced notice text are my wording.
- Playing row is not selectable (my decision).
- Pattern Confirm now has a third variant (with field); stage6-08 §1 updated.
