# Stage 6 · Group 5 — Full screen, Splash/Welcome, Ctrl+K, Folders, empty states, errors, Track info, Mini player, dialogs
v0.3 (2026-12-28). Rewritten sections: 1, 2, 3, 7, 8 (from the owner's decisions and `docs/UI_INVENTORY.md`). **Every number in these sections was read from the board code (.dc.html / the builder that generates it), not from screenshots or by eye. Each section starts with a "Source:" line. Anything not drawn says "not drawn" and has no numbers.** Sections 4, 5, 6, 9 are still v0.1: their numbers were not re-verified against the boards in this round and some behaviour lines are my proposals (marked in their Source line). Same rules as `aestheticy-design-rules.md` v0.3 and tokens v0.3.0. Colour names n0…n10 and sand are tokens.

## 1. Full screen player
**Superseded 2026-12-29: Full screen is now drawn in `FullScreen.dc.html` and specified in `stage6-09-fullscreen-spec.md`. The "not drawn" text below is out of date; use stage6-09.**
Source (old): **no board** (the `Motion` board is not in the lab; shader numbers are in `stage6-01-fullscreen-shader-spec.md`). **Not drawn.**
- Decided by the owner / code: opened with F11; closed with F11 or Esc or the exit button. Fixed look in every theme. Background = the liquid field from `stage6-01`. Code draws blobs with painters, not a shader (the shader spec is a design target; Antigravity decides when to swap).
- Controls that exist in code (inventory): exit, glass-shapes toggle, mini-player button, favourite, seek bar, credit "by mido". Layout, sizes, positions, auto-hide: **not drawn, no numbers**.
- Lyrics inside Full screen follow Settings › Lyrics › "Show lyrics in Full screen" (`SettingsLyrics.dc.html`).
- Q / L / E single-key shortcuts (queue / lyrics / equaliser) are decided; they are drawn in `SettingsShortcuts.dc.html` (rows "Queue panel (single key) Q", "Lyrics panel (single key) L", "Equaliser E"). Whether they work inside Full screen: not decided.
- Previous v0.1 numbers (cover 440, lyrics column 560, scaling by H/900, 32/42 lyric type) came from `release-plan.md`, never from a board. They are withdrawn until a Full screen board exists. Next step: draw the board.

## 2. Splash and Welcome
Source: `Welcome.dc.html` (2 windows, 1440 × 900 each, stacked at top 0 and top 940; board height 1840).
- Differences from the previous spec, stated explicitly: Welcome no longer has LANGUAGE or LOOK groups (the code has none). It now matches the code: title, description, name field with helper, Add folder. The Skip button and "Three quick choices" line are removed. The exact strings in the board are **copy I wrote**, not taken from the code (title "Welcome to Aestheticy", description "Add a folder with your music to get started.", label "WHAT SHOULD WE CALL YOU?", helper "Used for the greeting on Home. You can change it later in Settings."). Replace them with the code's `AppStrings`.
- **Splash window:** background n1; glow ellipse left 470, top 230, 500 × 440, radius 50%, sand 10%, blur 110. Centre block absolute, left 0 right 0, top 340, text-align centre: placeholder logo 72 × 72, radius 20, sand, shadow `0 2px 2px rgba(0,0,0,.35), 0 12px 32px rgba(0,0,0,.4)`; name "Aestheticy" margin-top 20, 28 / 800, letter-spacing -.015em, n10; line "Loading your library" margin-top 10, 12, n7. Bottom edge: 2 px bar, track white 6%, fill sand at 38% width (progress value is an example). Font Manrope.
- **Welcome window:** same background and glow. Card: left 360, top 200, width 720, padding 40, radius 28, fill n2, shadow e2. Header row gap 16: logo tile 56 × 56 radius 16 sand; title 30 / 36 / 800, letter-spacing -.02em, n10; description 14, n8. Label "WHAT SHOULD WE CALL YOU?" margin-top 32, 11 / 700, letter-spacing .12em, n7. Name field: margin-top 10, width 320, height 36, padding 0 12, radius 10, fill n0, inset shadow `inset 0 2px 8px rgba(0,0,0,.55), inset 0 0 0 1px rgba(0,0,0,.35), 0 1px 0 rgba(255,255,255,.06)`, text 14 / 600 n10 (value "Mido" is an example). Helper margin-top 8, 12, n8. Button row margin-top 32, right-aligned: primary "Add folder" with plus icon (large button, same as the empty-library state).
- Max name length 40 (from Settings); the counter is not drawn on Welcome.
- Splash timing rules, Esc behaviour, what happens after Add folder, skipping without a folder: **not drawn / not decided**.

## 3. Ctrl+K search
Source: `Search.dc.html` (one window over the Home board, scrim rgba(10,7,5,.52)).
- Scope decided: grouped results, **Artists, Albums, Tracks only**. No filter chips, no Playlists, no Top result, no recent searches, no Ctrl+Enter, no Tab filter (all drawn in v0.1, removed now). Ctrl+F is not a shortcut. Opens with Ctrl+K or the title-bar field.
- Dialog: left 380, top 96, width 680, radius 22, glass fill at 78%, overflow hidden. Max height and scrolling: **not drawn**.
- Field row: height 60, padding 0 18, gap 12, bottom hairline white 8%, icon colour n8; search icon 20; text 17 / 600 n10 ("slow" + sand caret 1.5 × 20, margin-left 1); right "7 results" 12 (n8). (Count is an example.)
- Results container padding 8 8 4. Group labels (ARTISTS, ALBUMS, TRACKS in this order): 11 / 700, letter-spacing .12em, n7; padding 8 10 4 for the first, 12 10 4 for the others.
- Result row: height 48, grid `36 | 1fr | auto`, column-gap 14, padding 0 10, radius 10. Cover 36, **radius 6 for every kind (artists too, not a circle in this board)**. Title 14 / 600 n10 with the matched text sand 800; sub 12 n8 ("Artist · 3 albums", "Album · Lena Marwan · 2024", "Lena Marwan · Slow Tide"); right: duration 12 n8 for tracks only; selected row: white 9% fill, inset ring white 8%, and an "Enter" key cap.
- Selected row in the board: the first Artist. Row order: 1 artist, 2 albums, 3 tracks (example data).
- Key cap: min-width 18, padding 1 6, radius 5, 11 / 700, n9, fill white 8%, ring white 10%.
- Footer: height 44, padding 0 18, gap 18, top hairline white 8%, 12 n8: "↑ ↓ Navigate" left, "Esc Close" right (margin-left auto). No Enter hint is drawn in the footer.
- What Enter does per kind, translated artist names in results, diacritics, debounce, empty / no-result states: **not drawn**.

## 4. Library folders and empty library (boards `LibraryFolders`, `States`)
Source: v0.1, numbers **not re-verified**. Settings › Library and the Music folders sheet are in `SettingsTabs` spec `stage6-07-settings-tabs-spec.md` / `LibraryFolders.dc.html` and win over this section where they differ.
- Folder row (old board): grid `36 | 1fr | auto`, gap 14, padding 14 0, divider white 6%. Icon tile 36, radius 10, white 6%. Title 14/600, meta 12/18 n8. States ok / scanning / drive missing. (The new sheet uses status chips Available / Unavailable / Needs review.)
- Empty library: block max-width 480 centred: tile 72, title 20/800, line 14/22 n8, buttons primary "Add folder" + secondary "Scan a drive" (the code has no "Scan a drive": remove), line 12 n7 with formats.

## 5. Other empty states
Source: v0.1, not re-verified. Recipe: tile 72 (56 in the right panel), title 20/800 (14/700 in panel), line 14/22 n8 (13/20 in panel), at most one action. Queue / Lyrics empty states are drawn in `PanelStates.dc.html` (spec `stage6-04`).

## 6. Errors
Source: v0.1, not re-verified. **Conflict with code:** the code shows errors as SnackBars through `ErrorPresenter`, not glass toasts; update notice is a top banner; there are 3 startup error screens and a Safe Read-Only banner. The toast kinds and sizes below describe the design's glass toast (`toast_` in `build_g34.py`); whether it replaces the SnackBar is an open point.
- Toast: width 380, radius 16, padding 14 12 14 16, grid `20 | 1fr | auto`, gap 12; title 13/700, line 12/18 n8. Position bottom-centre, bottom 112 (decision 2026-12-30; PatternToast.dc.html).
- Playback-failed dialog: width 420, radius 22, padding 24 (board `States`; PatternConfirm.dc.html).
- Startup error screens, Safe Read-Only banner: **not drawn**.

## 7. Track info
Source: `TrackInfo.dc.html` (1440 × 900 window; popover is the only new element over the player bar).
- Decided: **to be built**. Signal Path lives here (there is no separate Audio Panels page).
- Popover: absolute left 288, bottom 120, width 400, padding 20, radius 20, glass: fill rgba(42,37,33,.66), backdrop blur 30 + saturate 1.25 + brightness .72, ring white 10%, top highlight white 14%, shadows `0 2px 6px rgba(0,0,0,.35), 0 16px 32px rgba(0,0,0,.4), 0 40px 80px rgba(0,0,0,.45)`. Opened from the quality chip in the player bar; **opening gesture, close on Esc/outside click: not drawn** (a close × 28 button is drawn).
- Header: grid `64 | 1fr | 28`, gap 14, centre-aligned. Cover 64, radius 10. Eyebrow "TRACK INFO" 11/700 letter-spacing .12em (colour #A19A94 = n7); title 17/800 n10; line 13 n8 ("Lena Marwan · Salt & Cedar · 2023").
- Section labels QUALITY and SIGNAL PATH: 11/700, .12em, n7, padding 16 0 6.
- QUALITY badges: flex gap 6, padding-bottom 6; each 11/700, letter-spacing .06em, padding 3 8, radius 5, fill white 8%, ring white 8%, text n9 (**all badges use the same neutral style; the sand-tinted style in v0.1 is withdrawn**). Drawn: LOSSLESS, HI-RES.
- QUALITY rows: height 28, 13, label n8 left, value 600 n10 right, tabular numbers: Format FLAC, Bit depth 24-bit, Sample rate 96 kHz, Bitrate 2,304 kbps, Channels Stereo, File size 38.2 MB.
- SIGNAL PATH steps: each padding `0 0 14 24`. Dot 12 × 12 at left 0, top 4, radius 50%, 2 px border, fill (glass colour #2A2521); border sand-light #E5CEA1 for steps that keep the signal, **n10 (#F4EFEB) for the step that changes it** (Equaliser). Connector: left 5, top 16, bottom -14, width 2, radius 1, white 14% (not drawn after the last step). Step title 13/600 n10, detail 12 n8. Steps drawn: Source file "FLAC · 24-bit / 96 kHz", Decoder "Software · no loss", Equaliser "Warm vocal · on", Output "WASAPI exclusive · Speakers (Realtek) · 24-bit / 96 kHz".
- Verdict box: margin-top 4, padding 10 12, radius 10, **recessed field** (fill n0 #0F0B09 with the inset field shadow), 12 n9; bold "Not bit-perfect." then "The equaliser changes the signal. Turn it off for an untouched path." The positive state ("Bit-perfect.") is **not drawn**.
- Footer: path 11 n7, margin-top 14, single line, ellipsis at the end (the old "ellipsis in the middle" is withdrawn); buttons margin-top 10, gap 8: secondary "Show in folder", ghost "Copy path" (height 32, padding 0 14, radius 8).
- Not drawn: Track info in Arabic, from Full screen, from the context menu; how the device name is localised.

## 8. Mini player
Source: `MiniPlayer.dc.html` (1440 × 700 board, windows on a gradient desktop `linear-gradient(130deg,#2F4C52,#5B4A66 55%,#8A6B3F)`; labels 11/700 white 75%). **Board height changed from 480 to 700; `canvas.json` on the lab still says 480 until next publish.**
- Decided: **two fixed sizes, no resize, no strip** (the v0.1 "Standard 420 × 148 / Strip 420 × 72 / resize 320–520" is withdrawn). Settings (shape, position, always on top) are a small card in Settings › General (`SettingsGeneral.dc.html`, group MINI PLAYER).
- Sizes drawn (match the code): Wide 480 × 170; Wide with lyrics 480 × 320; Square 340 × 440; Square with lyrics 340 × 620. Frameless, non-resizable (from the inventory).
- Surface (all four): **matte** fill n2, radius 20, padding 12, ring white 8%, top highlight white 6%, shadow e4.
- **Wide:** grid `146 | 1fr`, column-gap 16. Cover 146, radius 12. Title 16/22/700 n10; artist 13/18 n8; stop-after badge margin-top 6: height 20, padding 0 8, radius 6, 10/700, letter-spacing .04em, sand text on sand 14% ("STOP AFTER THIS"; the string is mine). Transport centred (prev, play, next, gap 8) above the seek row (margin-top 8); seek row grid `30 | 1fr | 30`, gap 8, 11/600 n8, bar 4 high, track white 16%, fill n10. Icon row absolute right 8, top 6: favourite, lyrics, pin, expand, close (32 px buttons, n9).
- **Wide with lyrics:** the same top block; below it a divider (white 8%) with margin-top 12, padding-top 6; the lyric lines 13/22/600 n8 at 50% opacity, the active line 15/22/800 n10 at full opacity. The area height is the remainder up to 320.
- **Square:** top row right-aligned: lyrics, pin, expand, close. Cover 250 × 250, radius 14, centred, margin-top 4 (**the cover does not fill the 316 px width; it is 250 so the whole stack fits 440**). Title row (margin-top 14): title 16/22/700 + artist 13/18 on the left, favourite on the right. Seek row margin-top 12; transport margin-top 8.
- **Square with lyrics:** same stack; lyric area below a white 8% divider (margin-top 12, padding-top 8), height = 620 - 440 - 12.
- Difference to note: in Wide the favourite is in the top icon row, in Square it is next to the title. Intentional because of space, but confirm.
- Not drawn: Arabic mirroring, the pin's active state, the expand button's tooltip, drag area, stop-after badge in Square, window position persistence, behaviour when the main window closes to tray.

## 9. Dialogs
Source: v0.1 (board `Sheet`), not re-verified. Dialog width 420, radius 22, padding 24, glass 78%, scrim rgba(10,7,5,.52); title 17/800, body 13/20 n9 margin-top 8, buttons margin-top 20 right-aligned gap 8 (PatternConfirm.dc.html). Context menu width 220, radius 12, padding 6, items 32 high (Components.dc.html). Tooltip height 28, radius 8. The code has about 22 dialogs and 3 sheets; only a subset is drawn.

## 10. Not drawn / unknown after this rewrite
- Full screen: the whole layout (see 1).
- Splash and Welcome: exact copy, Esc, flow after Add folder.
- Search: Enter behaviour, empty / no-result state, scroll.
- Track info: positive bit-perfect state, Arabic, opening gesture.
- Mini player: Arabic, active pin, tray behaviour.
- Startup error screens, Safe Read-Only banner, Scanning panel, Volume HUD, Drop overlay, Intro overlay.

## 11. Open points (group 5)
1. Full screen board: draw it next (needed before any numbers).
2. Is the glass toast replacing code's SnackBar, or do both exist?
3. Mini player: favourite position in Wide vs Square.
4. Welcome and Search: copy from the code's `AppStrings`.
5. Track info: also from Full screen and the context menu?
