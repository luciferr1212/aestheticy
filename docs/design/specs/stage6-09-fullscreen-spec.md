# Stage 6 · 09 — Full screen player (v0.3.1, from FullScreenStates.dc.html)
**v0.3.1 (2026-12-31) changes, on the user's request:** (a) small transport row above the seek bar: previous, pause/play, next (§2; this **adds to the owner's list of 2026-12-30, which had no transport buttons: confirm in `ui-final-decisions.md`**); (b) top buttons redrawn quieter (§2); (c) sample lyrics now centred so the visible block is symmetric around the cover centre (§2); (d) hidden state keeps a thin seek bar, interactive in code (§3).
**Replaces v0.2.** Board: `FullScreenStates.dc.html` (6 windows, 1440 × 900 each, stacked 960 apart, board height 5760, canvas x 0 / y 72000). It re-uses the look of `Motion.dc.html` exactly (liquid field, cover, lyric styling, scrim, dimming) and takes the chrome from the old `FullScreen.dc.html` (now OLD). Decisions: `ui-final-decisions.md`.
Rules: every number is read from the code of `FullScreenStates.dc.html`, `Motion.dc.html` or `FullScreen.dc.html` (no PNG, no estimates). Behaviour, text and settings come from the app code and AppStrings. "Mine" / "proposal" / "not drawn" = not a requirement. **Token check** at the end of each section: FOUND (token name) or NOT FOUND in `aestheticy-tokens.json` v0.4.0.

## 0. Build notes about the board
Source: FullScreenStates.dc.html (`<style>` classes `.fsbg`, `.fscov`) and the builder.
- The colour field is a **baked frame** (192 × 120 canvas output of Motion's 2D fallback maths, palette of "White Paper", t = 20, 3 layers, stretched to 1440 × 900). It is a still of Motion's field, not the live shader. Grain (overlay, opacity .04 at runtime, random tile) is **not drawn** in the board.
- Sample data: cover = Motion's "White Paper" artwork; lyrics = Motion's `LYRICS`; title "White Paper" / artist "Mara Ellis" and the Arabic lines are placeholders (real text: AppStrings / track data).
- Token: field colours come from the cover at runtime, not from tokens (by design).

## 1. Layers (all windows except where noted)
Source: FullScreenStates.dc.html (`field()`), Motion.dc.html (root, vignette, scrim).
- Frame 1440 × 900, ground #0F0B09, text #F4EFEB, font Manrope. Fixed look in every theme.
- Order: colour field → vignette `radial-gradient(ellipse at 50% 45%, rgba(0,0,0,0) 55%, rgba(0,0,0,.34) 100%)` → lyrics scrim → cover → lyrics → chrome / hairline.
- Lyrics scrim: left 720, top 0, width 720, height 900, `linear-gradient(to right, rgba(0,0,0,0), rgba(0,0,0,.208))` (.208 = .32 × .65). Not drawn in window 5 (no lyrics).
- Token: #0F0B09 = n0 FOUND; #F4EFEB = n10 FOUND; vignette 34% = `ambient.shader.vignette` FOUND; scrim .32 = `ambient.fullScreen.lyricsScrim.rightHalfDarken` FOUND, the ×.65 factor (.208) NOT FOUND.

## 2. Window 1 — controls visible, synced lyrics
Source: FullScreenStates.dc.html window 1; Motion.dc.html (cover, lyrics); FullScreen.dc.html (chrome).
- **Cover:** left 156, top 230, 440 × 440, radius 20, shadow `0 1px 2px rgba(0,0,0,.26), 0 8px 20px rgba(0,0,0,.22), 0 26px 64px rgba(0,0,0,.28), inset 0 0 0 1px rgba(255,255,255,.07)`.
- **Lyrics column:** left 784, top 190, 560 × 520, overflow hidden. Line: absolute, left 0, top 239, width 560, min-height 42, 32/42/800, letter-spacing −.02em, `overflow-wrap:anywhere`, `text-shadow: 0 1px 2px rgba(0,0,0,.2)`, transform-origin 0 50%.
- Dimming by distance d from the current line: opacity 1 / .45 / .24 (d = 0 / 1 / 2; ≥3 not drawn); scale 1 / .94 / .94; blur 0 / 1.2 / 2.4 px. Position: translateY = top(i) − top(current) − (height(current) − 42) / 2, height = ceil(chars × 17.2 / 560) × 42, gap 28. In this window (current = line 6 of 8, all neighbours one row) the translateY values are −140, −70, 0, 70, 140.
- **Vertical alignment with the artwork:** the current line is centred on y = 190 + 239 + 21 = 450, the cover centre (230 + 440 / 2 = 450), in Motion too. The block looked "too high" only when a wrapped (3-row) line sat above the current one. With neighbours of equal height the 5 visible lines span 289–611 and are centred on the cover (59 px margin above and below). Rule: keep the current line on y = 450; the block is symmetric only when neighbour heights match (a long line above shifts the block up; accepted).
- **Top chrome (strip 88 high):** Exit at left 24, top 24; Mini player at right 24, top 24. Each = circle 40 × 40, icon 20 (stroke 1.75) colour #F4EFEB, **quiet style (v0.3.1): fill rgba(255,255,255,.06), ring `inset 0 0 0 1px rgba(255,255,255,.10)`, no blur, no shadow** (the old glass circle with the e4 shadow looked heavy). Exit icon = arrows pointing inward (`M4 14h6v6 M20 10h-6V4 M14 10l7-7 M3 21l7-7`); Mini player icon = small window with a filled corner (picture-in-picture shape). **No glass-shapes control.** Hover / pressed: not drawn (use `state.hover` / `state.pressed`).
- **Transport row (v0.3.1, new):** above the seek row, centred in the 520 column, `dir=ltr`, gap 8, margin-bottom 8: previous 32 × 32, pause/play 40 × 40, next 32 × 32. Icons 20, no fill, no ring. Previous and next colour n8 #B7B0A9; pause/play colour n10 #F4EFEB (pause shown = playing). Icons: previous = bar + left triangle, next = bar + right triangle, pause = two rounded bars (filled). Nothing else (no shuffle, repeat, volume). Hover/pressed: not drawn.
- **Bottom chrome:** left 48, right 48, bottom 40; grid `1fr | 520px | 1fr`, centred vertically. Left cell: title 18/24/800 #F4EFEB, artist 14/20 rgba(244,239,235,.7); Favourite = 40 × 40 button, radius 8, heart icon 20, sand #E5CEA1 when on, margin 0 12. Centre: Seek, `dir=ltr`, grid `36px | 1fr | 36px`, gap 12, times 12/600 rgba(244,239,235,.7) tabular (elapsed right-aligned), bar 4 high radius 2, track rgba(255,255,255,.2), fill #F4EFEB (38% is example data). Right: "by mido" 12, rgba(244,239,235,.5), right-aligned.
- Token (v0.3.1 additions): 32 / 40 button sizes = `layout.controlHeight.md` / `lg` FOUND; gap 8 = `space.2` FOUND; n8 / n10 FOUND; fill white .06 = `color.dark.state.hover` FOUND; ring white .10 = `color.dark.border.default` FOUND.
- Token: 32/42/800 = `ambient.lyrics` FOUND; .45 / .24 / .94 / 1.2 / 2.4 = `ambient.lyrics.inactive` FOUND; line spacing 28 = `ambient.lyrics.lineSpacing` 70 − 42 FOUND; cover radius 20 = `radius.lg` FOUND; 40 circle = `layout.controlHeight.lg` FOUND; margins 24 = `layout.gutter` FOUND; gap 12 = `space.3` FOUND; glass base rgba(42,37,33) = n3 FOUND, **alpha .5 ≠ `glass.full.fill.alpha` .46 (mismatch, board wins)**; shadow = `elevation.e4` FOUND; inset rings white .10 / .14 vs `glass.full.border` .09 / `specularTop` .12 (NOT FOUND as drawn); sand = `accent.sand-500` FOUND; artist 14/20 = `font.scale.bodyL` FOUND; title 18/24/800 NOT FOUND; times 12/600 NOT FOUND; "by mido" 12 ≈ `bodyS` FOUND (weight not drawn); text n10 at .7 / .5 alpha NOT FOUND; seek track white .20 NOT FOUND (`border.strong` is .18); bar radius 2 NOT FOUND; text-shadow, letter-spacing −.02em, cover shadow, scrim .208 NOT FOUND.
- Title and artist: not in Motion; kept from the old board's chrome (confirm with the owner whether the track text stays).

## 3. Window 2 — controls hidden after inactivity
Source: FullScreenStates.dc.html window 2; Motion.dc.html (hairline `#seekfill` parent).
- Same cover and lyrics as window 1. Top and bottom chrome at opacity 0. Visible: progress hairline at the bottom edge: left 0, right 0, bottom 0, height 2, track rgba(255,255,255,.08), fill rgba(244,239,235,.5) (38% example).
- **Thin seek bar, interactive in the code (not in the artifact).** What is drawn = Motion's 2 px bar. Behaviour to build (**proposals, not drawn; confirm**): the visual bar stays 2 px; the touch/hit area is taller than the drawn bar (suggest the bottom 16 px of the window) so it is easy to hit; on hover of that area the bar grows to the visible-state bar (4 px, same radius 2) and the controls do not appear; click or drag seeks, and the controls fade in again only on normal pointer movement elsewhere; no time labels in this state; Arrow Left/Right keys keep seeking as in the app. Reduced motion: no growth animation (instant change).
- Not drawn: the inactivity delay and the fade timing (from code; proposal in v0.1 of 3 s was withdrawn).
- Token: hairline height 2 and white .08 NOT FOUND (`border.subtle` is .06); fill n10 at .5 alpha NOT FOUND.

## 4. Window 3 — long line wraps
Source: FullScreenStates.dc.html window 3; Motion.dc.html (line height rule).
- The current line is Motion's line 2 ("The harbour lights go slow and the whole bay holds its breath until morning", 75 chars): wraps to 3 rows (height 126). Current = line 2 of 8: translateY = −112, −42, 112, 182 for lines 1–4 (line 5 is d = 3, not drawn). The wrapped current line keeps opacity 1, scale 1, blur 0.
- Token: same as window 1.

## 5. Window 4 — Arabic / RTL
Source: FullScreenStates.dc.html window 4. **Not drawn in Motion or the old board with these numbers: derived by mirroring Motion's numbers around the 1440 axis (mine; confirm).**
- Cover left 844 (= 1440 − 156 − 440), top 230. Lyrics column left 96 (= 1440 − 784 − 560), top 190, 560 × 520; text-align right, `direction: rtl`, transform-origin 100% 50%, font IBM Plex Sans Arabic weight 800, same 32/42, same dimming and positions.
- Scrim mirrored: left 0, width 720, `linear-gradient(to left, rgba(0,0,0,0), rgba(0,0,0,.208))`.
- Chrome: Exit at right 24, Mini player at left 24; bottom grid `dir=rtl` (title and favourite on the right, "by mido" on the left, left-aligned). **Seek row stays `dir=ltr`**, identical to window 1.
- Arabic lyric lines in the board are placeholders. Arabic-Indic digits in times: from the language setting (not drawn: the board shows 1:36 / 4:12 in Latin).
- Token: `font.family.ar` FOUND; `font.arabicAdjust` (size +1, line ×1.12) **not applied in the board** (lyrics keep 32/42; decide).

## 6. Window 5 — lyrics off or none (artwork only)
Source: FullScreenStates.dc.html window 5; numbers from FullScreen.dc.html (window 5: cover 560 at left 440, top 170).
- Cover 560 × 560 at left 440, top 170, radius 20, same shadow as window 1. No lyrics column and **no scrim**. Chrome as in window 1.
- Used when Settings › Lyrics › "Show lyrics in Full screen" is off, the track has no lyrics, or it is instrumental (no message). L toggles (see §9).
- Not in Motion: the 560 size comes from the old board (secondary source).
- Token: radius.lg FOUND; 560 NOT FOUND.

## 7. Window 6 — word-by-word highlight
Source: FullScreenStates.dc.html window 6 (word spans in the current line).
- Layout, typography and dimming identical to window 1 (current line 32/42/800, scale 1, blur 0; neighbours .45 / .24). Sample line = Motion line 6 ("Let the long night settle"); sung "Let the", current "long", upcoming "night settle".
- Inside the current line each word is a span: **sung words** colour #F4EFEB (opacity 1); **upcoming words** rgba(244,239,235,.45) (= the inactive-line opacity of d = 1 in Motion); **the current word** is painted with `linear-gradient(90deg, #F4EFEB 0%, #F4EFEB a%, rgba(244,239,235,.45) b%, rgba(244,239,235,.45) 100%)` with `background-clip: text` and transparent text colour, so the front of the sweep has a soft edge (no hard edge). Drawn example: "Somewhere the" sung, "tide" at 55% of the word, "keeps time" upcoming; a = frac − 15, b = frac + 15 (percent of the word width).
- **The feather (30% of the word width) is mine, not read from Motion (proposal).** The sweep position is driven by word timestamps (behaviour from code; if the lyric has no word timing, use the line-level look of window 1).
- Not drawn: sweep timing/easing, RTL word order, line-to-line transition while sweeping.
- Token: n10 FOUND; .45 FOUND (`ambient.lyrics.inactive.opacity`); the gradient/feather NOT FOUND.

## 8. Motion (unchanged from v0.2)
Source: Motion.dc.html `go()` and `renderVals()`.
- Track change: text out 160 ms `cubic-bezier(.3,0,.8,.15)`; colours crossfade 1 000 ms `cubic-bezier(.4,0,.2,1)`; incoming cover opacity 0→1 + scale 1.035→1, 560 ms `cubic-bezier(.2,0,0,1)`; outgoing opacity 1→0 + scale 1→.97, 420 ms `cubic-bezier(.3,0,.8,.15)`; text in translateY 8→0, 420 ms `cubic-bezier(.2,0,0,1)`.
- Lyrics: transform 1150 ms, opacity and filter 850 ms, `cubic-bezier(.2,0,0,1)`, delay min(offset, 4) × 65 ms for lines after the current. Reduced motion: opacity 140 ms linear, no blur; cover 140 ms opacity; colours 300 ms; field static.
- Token: `motion.duration.*`, `motion.easing.*`, `ambient.coverTransition`, `ambient.lyrics` FOUND.
- Colour field numbers (7 blobs, σ .30–.45, periods 38–70 s, dim .84, chroma ×1.10, ripple ±.026, ground .13 at L .25, 3 layers): see `stage6-01-fullscreen-shader-spec.md` and `aestheticy-tokens.json` `ambient.shader` FOUND. Flutter: separate uniforms `uC0…uC6` / `uP0…uP6`, no arrays; **never compiled with `FragmentProgram` on a real GPU** (open).

## 9. Keyboard and settings
Source: `ui-final-decisions.md`.
- Esc exits. **L** toggles lyrics for the session (window 1 ↔ window 5); the persisted setting stays `showLyricsInFullScreen`. **Q and E are ignored silently** (no toast). Q / L / E single keys are ignored while any text field has focus.
- Controls: Exit, Mini player, Favourite, Seek, "by mido" only. Setting `fullScreenGlassShapes` and its Appearance row are removed.

## 10. Differences with v0.2 and open points
- New: chrome drawn on the Motion look (windows 1–2), long line, RTL, artwork only, word-by-word.
- Differences stated: chrome glass alpha .5 vs token .46; hairline track white .08 and fill n10 .5 are Motion's values (old board had white .14 and a sand fill, withdrawn); the glass-shapes circle is gone.
- Open: title/artist text in the chrome; RTL numbers are mirrored by me; Arabic size adjust; word-sweep feather and timing; artwork-only 560; the baked field is a still of the 2D fallback, not the real shader; the real viewer was not run.
