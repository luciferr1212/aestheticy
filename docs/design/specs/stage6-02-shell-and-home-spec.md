# Stage 6, group 1: Shell and Home

Reference window **1440 x 900**, dark Default theme. Every value is logical pixels. Names in `{braces}` are tokens from `aestheticy-tokens.json`. Where a number is not given here, use the token. Visual reference: the design lab boards Home, Library, PlayerBar, Components. Arabic: see rule at the end of each part.

## A. Window shell

| Part | Spec |
|---|---|
| Ground | {color.dark.bg.ground} (n1 #191512), full window |
| Gutter | 24 on every side between window edge, sidebar, content and player bar |
| Title bar | **height 44 (fixed)**; sidebar and content start at top 52 = 44 + 8. No fill, no glass. Left: back and forward icon buttons 32 at x=24. Centre: search well 420 x 32, radius 10, {bg.well}, inner shadow 0 2 8 black 55% + 1 px black 35% edge + 1 px white 6% below, icon 16, hint "Search your library" 13 {text.tertiary}, "Ctrl K" key chip right (11/600, radius 5, border white 10%). Right: Windows caption buttons 46 wide x full height, close hover red |
| Sidebar | left 24, top 52, w 240, h = window height - 52 - 24 - 84 - 24 (716 at 900), radius 22, padding 16 x 12, gap 2, e3. **Material depends on the theme, see B** |
| Content | left 288 (24 + 240 + 24), top 52, width = window - 288 - 24 (1128 at 1440), padding-top 20, overflow hidden, scrolls inside |
| Player bar | left 24, right 24, bottom 24, height 84, radius 22, glass (adaptive), e3 |
| Floor fade | 56 px layer at the window bottom: {ground} solid for the bottom 24, fades to transparent over the next 32. Under the player bar, above content |

Rules: shell never moves on screen change; only content swaps (300 ms, opacity + 8 px decelerate). Window min 1100 x 700. Below 1280 the right panel overlays; below 1180 the sidebar becomes 72 px icons (items 40 x 40, label as tooltip). Arabic: sidebar on the right, back and forward swap, caption buttons on the left.

## B. Sidebar

- **Material:** in Default, Dark and Light the sidebar is **matte, no BackdropFilter**: fill {bg.surface1} (n2), 1 px white 9% border (ink 12% in Light), top inset highlight white 8%, bottom inset black 30%, shadow e3. Real glass (fill n3 alpha .46, blur 30, saturate 1.25, brightness .72) is used **only when a coloured background exists behind it: Vivid and Following Song** (and never on top of the Full screen). Reason: over a flat ground a blur has nothing to show and costs GPU. The design lab boards draw the glass version everywhere; build the matte version for the three base themes. The player bar and the other floating layers (menus, dialogs, tooltips, toasts) keep real glass in every theme because they sit over content.
- Header: placeholder sand square 20 x 20 radius 6, name "Aestheticy" 18/800 (placeholder until the logo exists), height 40, margin-bottom 8.
- Item: height 40, radius 10, padding 0 12, gap 12, icon 20 (stroke 1.75), label 14/600. Rest {text.secondary}, hover {state.hover} + text primary, press {state.pressed} scale .98, active fill sand 14% + text primary, focus = hover fill + scale .985 + inner shadow.
- Group label: 11/700, tracking .12em, uppercase (EN), {text.tertiary}, padding 14 12 6.
- Order: Home / LIBRARY: Albums, Artists, Tracks / COLLECTIONS: Playlists, Favourites, Stats / SOUND: Audio Lab (sliders icon) / bottom, pinned: Settings.
- Arabic labels: size 12 to 13, 700, no tracking, no case. Icons that have direction mirror.

## C. Player bar

- Three zones: grid `1fr 520px 1fr`, padding 0 20, centre exactly on the window axis.
- Left zone: cover 52 x 52 radius 8 (e2), gap 12, title 14/700 one line ellipsis, artist 13 {text.secondary} (hand cursor on artist name only), quality chip (FLAC 24/96) 20 high, radius 6, 11/700, opens Track info. Like icon button 32.
- Centre: top row transport, centre-aligned, gap 12: shuffle 32, previous 32, **play 44 circle sand** (the only filled circle), next 32, repeat 32. Below: time 12 tabular {text.tertiary} 40 wide, seek track 4 high (6 on hover, thumb 12), time. Seek width 428 (520 minus both time labels and gaps). Always LTR.
- Right zone, right-aligned, gap 4: lyrics, queue (opens panel), volume icon + slider 96 wide, full screen. All icon buttons 32.
- Glass: fill n3 at alpha .46 to .70 (adaptive), blur 30, saturate 1.25, backdrop brightness .72 to .58, 1 px white 9% border, top specular white 12%, bottom inset black 30%.
- States: seek hover shows time tooltip; volume slider same slider spec; play press scale .98.

## D. Home (content column 1128 wide)

Vertical rhythm: greeting block, 20 gap, Continue card, 28 gap, Jump back in, 32 gap, Recently added, 32 gap, optional rows (Rediscover, Smart playlists), max 4 rows in total after Continue.

1. **Greeting:** eyebrow date 12/700, tracking .12em, {text.tertiary} (e.g. FRIDAY, 25 DECEMBER). Title 40/48/800, tracking -.025em, "Good evening, {name}". Right side: **Customise** secondary button 32 with gear icon, baseline aligned to the title.
2. **Continue listening card:** height 200, padding 24, radius 20, {surface1}, e2, grid columns `152px 1fr 300px`, gap 28.
   - Cover 152 radius 12, shadow e2.
   - Middle: overline CONTINUE LISTENING 11/700, title 28/34/800, artist and album 13 {text.secondary}, progress 4 high radius 2 (rest track white 14%, fill sand), elapsed and total 12 tabular. Buttons below, margin-top 16, gap 12: **Resume** primary 40 (radius 10, padding 0 20, 14/700), **Shuffle library** secondary 40.
   - Right: UP NEXT well: radius 14, {bg.well}, inner shadow, padding 10 14. Overline 11/700. Two rows of 40 x 40 cover radius 8, title 14/600, artist 12, duration 12 right. Row gap 4.
3. **Section header:** height 28, title 18/700, right link "See all" 13/600 {text.secondary} (only place with hand cursor besides inline names). Content starts 14 below.
4. **Jump back in:** one row of equal squares, column gap 20, flexible columns (never fixed widths). **Cover radius is 12, fixed** for every grid cover (the 8%-of-side rule is removed).
   - **Column rule (all grids on Home and in Library):** minimum card width 150, gap 20, columns = clamp(floor((W + 20) / 170), 3, 6), where W is the content width. Cards grow to fill the row.
   - W = 1128 (right panel closed, 1440 window) gives 6 columns of 171.33. W = 744 (right panel open: 1440 - 288 - 24 - 360 - 24 gutter) gives 4 columns of 171. W at the minimum window 1100 with the panel closed is 788 and gives 4 columns.
   - When the right panel opens the columns are recomputed live with the 300 ms structural motion; a row shows exactly one line of columns, so Jump back in shows 6 items closed and 4 open (the rest are reachable through See all). Under each: title 14/600 ellipsis, subtitle 13 {text.secondary} ("Album · Artist" or "Playlist · N tracks"). Type mark: 24 x 24 radius 6 glass-free chip with 14 icon, top-left, offset 8. Playlist cover = 2 x 2 mosaic of four different albums, gap 2; fewer than four different albums = one full cover; none = placeholder with note glyph.
5. **Recently added, Rediscover, Smart playlists:** same grid and card as Jump back in; Smart playlists use the playlist mark.
6. **Card states:** rest; hover = cover translateY -2 (shadow static) + a 32 px play button appears bottom-right of the cover (sand circle, 140 ms fade); press scale .98; selected = 2 px sand inset ring on the cover; loading = cover shimmer in {surface2}, no layout change; unavailable = cover opacity .45 with offline glyph.
7. **Hide rows:** each row has a Settings > Appearance > Home sections toggle and appears in Customise; hidden rows remove their gap too.

Right-click menus: track, album, artist and queue row (menu spec in the Sheet; item 32, radius 6, padding 6 around the list, width 224 min).

Home in Arabic: content mirrors (cover right, text left-aligned to the right edge), Continue card columns swap, digits ١٢٣, time and seek stay LTR.

## E. Open points for this group
- The sand square and "Aestheticy" text in the sidebar header are placeholders.
