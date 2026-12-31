# Stage 6 · 12 — Wrapped (v0.1)
Replaces the old "Wrapped (shareable)" board (year/Month/Story/Post/Square design), which did not match the code. Code facts (UI_INVENTORY): opened from Stats ("Monthly Wrapped" / "Weekly Recap"); 8 paged story cards; 1080×1350 PNG poster export; overwrite confirm; not-eligible state (<20 plays monthly, <1 weekly); error + Retry; export toasts (refused extension, success + "Open folder", failed); Left/Right paging, RTL-aware.
Patterns used: Confirm danger (overwrite), Toast (success + action), Empty, Error, Loading/skeleton, Progress spinner.

Source: Wrapped.dc.html (6 windows + card overview). Board y 42000.

## 1. Page
- Header: eyebrow STATS, h1 "Wrapped" 40/48/800. Right, gap 12: segmented Monthly / Weekly, month pill "November 2026" (width 168, dropdown), primary "Save image" (40, download icon).
- Stage: margin-top 24, card centred, arrow circles 44 (glass .5, chevrons 20) at gap 32 each side. Dots row margin-top 16: dot 6×6 radius 3, active 18 wide sand, others white 22 %; "n / 8" 12/600 n8, margin-left 10.
- Card: 420×525 (4:5, same ratio as the 1080×1350 poster), radius 24, padding 32, fill #15110E, ring white 8 %, shadow 0 2/2 + 0 18/40. Two blurred colour blobs (blur 50, opacity .55) per card; top-left brand "Aestheticy" 13/800; bottom row 11/700 .1em n8 (month left, "by mido" right). Content vertically centred: eyebrow 12/700 .14em n8, big figure 44–84/800 −.03em, text 15/22 n9.
- Keyboard: Left/Right (mirrored in Arabic). The card fills ignore the theme (like Full screen).
- Exporting: Save image becomes a disabled-look button (sand 40 %) with spinner 18 + "Exporting…".
- Overwrite: Confirm danger "Replace existing image?" / "A file with this name already exists in that folder. Replacing it cannot be undone." Cancel + danger "Replace". (Wording mine, check wrapped.overwrite* keys.)
- Success toast (bottom-centre, 112): "Image saved" + ghost "Open folder". Failed / refused-extension toasts: danger tone, text from keys, not drawn separately.
- Not eligible: Empty page pattern "Not enough plays yet" / "Monthly Wrapped needs at least 20 plays in the month." + secondary "See Weekly Recap". Header keeps the Monthly/Weekly control.
- Error: Error page pattern "Couldn't load your Wrapped" + primary Retry.
- Loading: header + one skeleton card 420×525 (lines 80×13, 260×56, 300×15, 220×15).

## 2. The 8 cards (overview, 294×368 = scale .7)
**Card contents are my proposal, NOT from code** (wrapped_card_pages.dart not read): 1 total minutes, 2 top track (cover 150 r14), 3 top artist (round 150), 4 top 5 tracks, 5 top genres (%), 6 busiest hour with 24 bars (peak in sand), 7 longest streak, 8 listener type (personality). Blob colours per card are from the existing palette (sand, #7A5A86, #4E8A86, #C6785A, #4E6A9A) — proposal.

## 3. Poster
1080×1350 PNG: same layout as a card, scaled ×2.571 (420→1080). Exact poster content: not drawn (code unknown). Only "Save image"; Story/Post/Square formats from the old board are removed.

## 4. Differences / open points
- Old board removed entirely (year, formats, Copy, Share…).
- Please send `wrapped_card_pages.dart` and the wrapped.* strings so I can align the 8 cards and texts.
- Weekly mode visuals: not drawn (same cards, "Weekly Recap" title).
- Arabic mirror: not drawn.
