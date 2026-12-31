# Aestheticy design rules (v0.3)

Companion to `aestheticy-tokens.json`. Direction: **Gallery at Dusk**. Warm charcoal ground, the cover is the only source of colour, one fixed sand accent, hairline light on edges. If a rule here conflicts with a number elsewhere, the token file wins for values and this file wins for behaviour.

## 1. Native feel (hard rules)
1. **Desktop density.** Body text 13 px, secondary 12 px, nothing below 11 px. Controls 28/32/40 px high. Minimum pointer hit target 32 px.
2. **Cursor.** Arrow everywhere, including buttons, rows and cards. Hand only on inline text links (artist and album names inside sentences, "See all"). Clickability is shown by hover (state.hover overlay) and press, never by cursor shape. Text cursor on inputs, resize cursors only on real resize edges.
3. **No web patterns.** No hero banners, no scroll-reveal or fade-in-on-scroll, no card lift with growing shadow, no parallax, no sticky marketing headers, no big rounded "pill" nav tabs.
4. **Window.** Custom title bar 44 px (fixed; sidebar and content start at top 52) with Windows 11 caption buttons (46 px wide, full bar height, red close hover, Snap Layouts on maximize hover). Drag area = empty title bar. Double-click title bar toggles maximize. Mica-style flat title bar, no glass on it.
5. **Keyboard first.** Every control reachable by Tab. Focus ring = 2 px accent ring + 2 px ground gap, offset 0, visible on every focusable element. Menus, lists and the queue support arrow keys, Home/End, Enter, Delete. Shortcuts shown in tooltips and menus.
6. **Right-click menus** on tracks, albums, artists, queue rows. Menu = elevation e4, items 32 px high, 12 px horizontal padding, shortcut text right-aligned, separators 1 px border.subtle.
7. **Tooltips** appear after 600 ms, hide instantly, 12 px text, e4, never cover the pointer.
8. **Scrollbars.** 8 px thin overlay, auto-hide after 1 s idle, thumb border.strong, widens to 10 px on hover. Never the default grey bar.
9. **Text selection** allowed in metadata and lyrics panels, disabled on controls.
10. **Drag and drop** with a visible insertion line (2 px accent) and a lifted row (e2). Files dropped on the window show a full-window drop veil.
11. **Resize.** Layout works from 1100×700 up. Below 1280 the docked panel overlays instead of pushing. Sidebar collapses to 72 px icons below 1180.
12. **Transitions between screens** replace content, they do not slide the whole window. The shell (title bar, sidebar, player bar) never moves.

## 2. Symmetry (strict, 100%)
1. One gutter value, **24 px**, used for: window edge to sidebar, sidebar to content, content to window edge, window edge to player bar, bottom of player bar to window edge.
2. Content is centred on its own axis. Page titles and grids start and end on the same two vertical lines.
3. The player bar is **three equal-weight zones**: left (cover, title, like), centre (transport + seek, fixed 520 px, exactly centred on the window axis), right (queue, lyrics, volume, full screen). Left and right zones are `1fr` each so the centre never shifts.
4. Controls come in mirrored pairs around the axis: previous/next, shuffle/repeat, back/forward, minimize/close. Primary play sits on the axis.
5. Rhythm is a multiple of 4 px; section gaps 32 px, header-to-content 14 px (rounded to 16 in code), card gaps 20 px. Equal gaps between equal things, always.
6. In Arabic the **whole layout mirrors**: sidebar on the right, back/forward swap, title bar buttons swap sides. Transport and seek bar stay LTR (play, previous/next, time left-to-right). **Numerals:** Arabic-Indic digits (١٢٣) in the Arabic UI, including seek times, counts and dates; technical values (FLAC, 24-bit / 96 kHz, versions, shortcuts) stay Latin. Settings > Language > "Numerals in Arabic" reverts to 123. Icons with direction (back, forward, queue arrow, chevrons) mirror; play, shuffle and volume do not.
7. Verify symmetry by overlay: draw the window centre line and the two gutter lines; nothing may cross unintentionally.

## 3. Depth and material
1. **Matte for content.** Cards, rows, shelves: surface1/surface2 with elevation e1/e2. Opaque, no blur, no transparency.
2. **Glass only on floating layers**: player bar, dialogs, menus, tooltips, toasts, and the sidebar **only in Vivid and Following Song** (where a coloured background sits behind it). In Default, Dark and Light the sidebar is matte (surface1, no BackdropFilter). Never glass on glass, never glass for a card or a row. Glass sits over coloured content or the ambient background, otherwise it is invisible and pointless.
3. **Recessed wells** for inputs, search, queue and "up next" lists: well fill + inner shadow + 1 px light edge below.
4. **Edge light**: every raised or floating surface has a 1 px inset top highlight (white 6–12%) and a darker bottom inset. This is what removes the "flat sticker" and the "plastic" look.
5. **Shadows are static.** Multi-layer (contact, mid, ambient). Never animate blur or spread. Hover feedback = overlay tint, optional 2 px translate on cover art.
6. **Cover art** always carries: e2 shadow, 1 px inset light border (white 8%), radius from the cover rule, no gloss sheen overlay.
7. **Grain** ≤ 1%, static, only on the ambient background and glass. If the pattern is noticeable at 100% zoom, lower it. If banding appears at 0%, add it back at 0.5%.
8. Glass is intentionally see-through: alpha .46 at Full. The player bar is adaptive: alpha .46 to .70 and backdrop brightness .72 to .58 as the content under it gets brighter, so a white cover turns into clean deep charcoal, not washed grey. Other glass keeps .46 / .72.
8b. **Floor fade:** content scrolling under the 24 px gap below the player bar fades into the ground colour (solid for the bottom 24 px, fading out over the next 32 px), so nothing looks cut off.
9. Quality modes: Glass quality Full / Light / Off swaps only glass tokens (blur 30 → 14 → 0, fill alpha .46 → .66 → .94). Layout and elevation never change.

## 4. Colour
1. The UI chrome is neutral warm charcoal plus **one** accent: sand. Never a second accent, never a gradient on buttons.
2. In the Default, Dark and Light themes cover colour appears only in the ambient background, Full screen and the soft glow behind large cover art. In Following Song and Vivid it also tints the chrome (see 6b).
3. Cover-driven accent (Following Song, Vivid) is built in OKLCH with fixed lightness per role and capped chroma, then corrected until it reaches 4.5:1 against its surface. If extraction fails, fall back to sand.
4. Text on any cover-tinted area uses the lyrics scrim rule (tokens → ambient.fullScreen.lyricsScrim). Active text must stay ≥ 4.5:1.
5. Status colours (danger, success, warning) are muted and used only for status, never decoration.
6. Light theme uses the `color.light` set: paper ground, white surface2, bronze accent (#845922) so accent text passes 4.5:1. Same elevation logic, shadows alpha × 0.4.

## 5. Typography
1. One sans family per language. Hierarchy by weight (500 / 700 / 800), size and tracking. No third family, no italics for emphasis.
2. Tabular numerals for all time, counts and sizes.
3. Titles of albums/tracks truncate with an ellipsis, one line in grids, two lines max in headers. Full title in tooltip after 600 ms.
4. Overline labels (11 px, 700, +12% tracking, uppercase) in English only. In Arabic: same size, weight 700, no tracking, no case.
5. Arabic: size +1 px, line-height × 1.12, light tashkeel on UI strings only (never on user data).

## 6. Motion
1. Three tiers: **Micro** 140 ms (hover, press, focus), **Structural** 300 ms (panels, screen change, menus), **Atmospheric** 900–1000 ms (ambient colour change, Full screen).
2. Springs (critically damped) for interruptible structural motion; timed curves for colour crossfades. Never bounce, never overshoot, never linear.
3. Animate `transform` and `opacity` (and colour crossfades). Never animate layout size or shadow blur.
4. Entrances use the decelerate curve, exits the accelerate curve, exits 30% shorter than entrances.
5. Press = scale .98 over 140 ms. **Focus has no halo:** hover fill + scale .985 + soft inner shadow, so it looks like something is about to press it.
6. Cover to Now Playing transition is a shared-element move over ~560 ms with the standard curve, shadow stays static.
7. Anything that can be interrupted (panel toggle, track skip) retargets from its current value, never restarts.
8. Motion setting: Full / Reduced (opacity only, ambient static) / Off (instant).

## 6b. Themes (Settings only)
1. Five options: Default (warm charcoal + sand), Dark (near-black neutral), Light (paper), Following Song, Vivid. All live only in Settings > Appearance. The separate "Accent colour" setting is removed; Following Song and Vivid are what make colour follow the cover.
2. Dark and Light are full token sets with the same elevation, glass and depth logic. Following Song and Vivid need a dark base.
3. Following Song: a calm tint that changes softly with the song, no motion. Vivid: same pipeline with a larger colour range plus a slow moving colour layer behind most screens, calmer than Full screen (3 blobs, 60-88 s loops, opacity .20-.30). Cards, rows and wells stay matte in every theme.
4. Text colours never come from the cover. They are fixed per theme and tested at >= 4.5:1 over sample covers (white, black, yellow, red, grey, none).
5. **The Full screen player is fixed and unaffected by the theme.**
6. Theme switch = 300 ms crossfade. Cover-driven chrome changes take about 1 s and never run during seek or hover drags.
7. tokens.json is the single source; the Dart file is generated from it with a parity test.
8. Wrapped is entered only from Stats, not from Home.

## 6c. Home, Track info, Full screen (v0.2)
1. **Home** = greeting, then Continue listening (one card: cover 152, progress, Resume, Shuffle library, Up next well) and at most **4 rows**: Jump back in, Recently added, Rediscover, Smart playlists. Each row hides from Settings > Appearance > Home sections (and from the Customise button). No artist circles anywhere on Home (they break the square rhythm). No Wrapped button; Wrapped opens only from Stats.
2. **Jump back in** = one row of 6 equal squares, albums and playlists mixed by recency. A 24 px type mark sits on the cover (top-left): album or playlist glyph. Playlist cover = 2x2 mosaic of 4 different albums; fewer than 4 different albums = one full cover instead of empty squares; no cover at all = neutral placeholder with a note glyph. Subtitle: "Album · Artist" or "Playlist · N tracks".
3. **Rediscover** uses library items only (never streamed or suggested), not played for a long time. Recently added is by date added.
4. **Standalone Now Playing page is removed from the plan.** Cover, title, artist and transport live in the player bar and Full screen. Quality details live in **Track info**.
5. **Track info** is a popover above the player bar, opened by the quality chip (FLAC 24/96) next to the artist name in the bar, by Ctrl+I, and from the Full screen (Ctrl+I or right-click, centred on the Full screen as a glass dialog). It shows Quality (format, bit depth, sample rate, bitrate, channels, size), Signal path (source, decoder, equaliser, output device and mode) with a bit-perfect verdict, the file path, Show in folder and Copy path. Never glass on glass: when it would sit over the sidebar it aligns to the content column instead.
6. **Full screen lyrics wrap** normally (line-height 42, wrapped lines count as one lyric; active line is centred as a block, gap 28 px between lyrics) instead of nowrap.
7. **Full screen in Arabic (RTL):** columns swap (cover right, lyrics left), lyrics are right-aligned and use the Arabic font with Arabic digits where they appear. The 2 px progress hairline, seek and transport stay left to right. The lyric scrim gradient flips to the lyrics side.
8. Name, logo and app icon are placeholders for now (a sand square in the sidebar header).

## 6d. Audio Lab, system screens and states (v0.3)
1. **Sidebar** has four groups: Home / LIBRARY (Albums, Artists, Tracks) / COLLECTIONS (Playlists, Favourites, Stats) / SOUND (**Audio Lab**, icon sliders-horizontal, 20 px, stroke 1.75) and Settings pinned at the bottom. Every screen, theme and the RTL layout shows the same sidebar.
2. **Audio Lab** is a standalone page for sound control and processing only. Cards: Transitions (Gapless on by default, Crossfade with 0 to 12 s slider, auto-skip on continuous albums), ReplayGain (Off / Track / Album, pre-amp, prevent clipping), Audio output (device select, Exclusive mode, status line), Equaliser shortcut (mini curve, preset, Open Equaliser), and one text-only **Coming soon** card holding only audio tools that are on the roadmap: Crossfeed and Parametric EQ. Nothing else goes there (no Room correction, no per-device profiles, no upsampling, no spatial audio). No sleep timer or non-audio items, no disabled buttons. EQ page breadcrumb: Audio Lab > Equaliser.
3. **Search (Ctrl+K)** is a glass dialog 680 wide, centred over a 52% scrim: input with live caret, filter chips (All, Tracks, Albums, Artists, Playlists), groups TOP RESULT / TRACKS / ALBUMS AND ARTISTS / PLAYLISTS, matched text in sand, selected row, footer with key hints. Enter plays, Ctrl+Enter plays next, Tab cycles the filter, Esc closes.
4. **Artists** is a 6-column grid of rounded squares (never circles), name plus "N albums, M tracks", Grid/List and sort controls.
5. **Library folders** (Settings > Library): rows in three states, OK (watching), Scanning (progress bar, counts, current file), Missing (danger chip "Drive not found", tracks hidden until the drive returns, Locate and Remove). Nothing is deleted when a drive is missing.
6. **Empty and error states** show a recessed well icon, one line title, one line help, one primary action. Missing file = dimmed row with a warning glyph, danger-red "File missing" and Locate / Remove. Playback failure = glass dialog with the reason, a recessed technical detail line and up to three actions (Show in folder, Use shared mode, Try again).
7. **Toasts** are glass, 380 wide at right 24 / bottom 120. Kinds: info, success, error, update. Info and success auto-dismiss after 5 s; error and update stay until closed. Update toast actions: Restart (primary), Later.
8. **Updates** live in Settings > About: version row, ready-to-install card with release notes, auto-download toggle, Stable / Beta channel, Check now.
9. **Splash and Welcome** use a placeholder sand square (no logo yet). Splash = mark, name, hairline progress at the bottom. Welcome = language, look (Default, Dark, Light) and music folder, with Skip and Start listening.
10. **Neutral covers in Full screen** (white, grey, black): the extracted colour gets a light warm bias (hue 62, chroma +0.05 scaled by how neutral the cover is) so the field is never flat grey. Lightness 0.30 to 0.78, chroma capped at 0.14.

## 7. Never
- Gradient washes behind content as decoration; neon or saturated chroma above .20 anywhere; emoji as icons; icons from mixed families (one stroke family, 1.6 px at 18 px, round caps); box shadows that change on hover; text on glass without a defined scrim; more than one accent; hover-only essential actions on touchless paths (every hover action must exist in the context menu or keyboard).
