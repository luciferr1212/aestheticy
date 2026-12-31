# Stage 6 · 14 — Rating, Stop after current, Artist merge and rules, M3U (v0.1)
Code facts (UI_INVENTORY): track menu "Rate" submenu 1–5 stars + Clear rating (shown when rated > 0; hidden if the file is missing/unavailable); Stop after this track in the queue-row menu and Now Playing overflow (check when armed), badge `player.stopAfterBadge`, shortcut Ctrl+Shift+S; Artist menu "Merge into…" + "Artist rules…"; Merge picker (search, target list, empty) → Confirm merge; Rules sheet (Merged and Never split sections, delete icons apply immediately, empty text per section); M3U: Import button on Playlists, Export in playlist menu, overwrite confirm, toasts (exportSuccess 3 s, exportRefused 4 s, importResult 4 s with added/missing/skipped, failed).
Patterns used: Confirm (normal for merge, danger for overwrite), Toast, Empty compact, Inline field.
Shared menu component (new, drawn here, glass floating layer): width 220 (Components.dc.html; 220–280 by content), padding 6, radius 12, glass n3 at 66 % + blur 30 + 1 px inset white 9 % + e4 shadow; row height 32, radius 6, padding 0 10, gap 10, 13/600, icon 16 in a 16 px slot, shortcut 11 n7 right; hover fill HOV; disabled n7; danger #E47C75; separator 1 px white 10 % margin 4 6. Same numbers as Components.dc.html.

## 1. Rating and Stop after
Source: RatingStopAfter.dc.html (2 windows).
- Menu on a track: Play next / Add to queue / Add to favourites / **Rate ›** / separator / Go to album / Go to artist. Submenu width 220, to the right of Rate, top aligned with the Rate row: five rows "★★★ n stars" (stars 14 px, 2 px gap; filled = sand fill + sand stroke, empty = no fill + n7 stroke 1.6), check 14 at the right for the current rating, separator, "Clear rating" (only when rated). Menu items other than Rate are my sample list; the real list is in the code.
- Rating is not shown in rows (not drawn; code: stars only in the menu). Disabled/hidden when the track is missing.
- Stop after: queue-row menu "Stop after this track" with check icon + shortcut Ctrl+Shift+S (menu width 280). Armed state: badge "STOP AFTER" on the playing queue row (height 20, padding 0 8, radius 5, 11/700 .06em, sand text, sand 14 % fill, sand 30 % ring) in the actions slot; same badge in the player bar beside the heart (left 236 / top 820 in the 1440×900 frame, i.e. 12 px right of the heart). Position in the bar is my choice (the code uses bottom_bar_track_info). Mini player badge and Now Playing overflow menu: not drawn.
- Behaviour from the code: armed for the current entry; cancels gapless preload; at the end of the track opens the next one paused (or stops at the queue end).

## 2. Artist merge and rules
Source: ArtistMerge.dc.html (6 windows: menu, picker, picker empty, confirm, success toast, rules sheet).
- Artist row (list shape): height 64, radius 8, padding 0 12, grid `48 cover (round) | 1fr | 40`, gap 16; name 14/600, meta 12 n8; "more" shows on hover. Merged badge "MERGED": height 20, padding 0 8, radius 5, 11/700 .06em n9, fill white 8 %, ring white 8 %, margin-left 10.
- Menu: "Merge into…", "Artist rules…" (width 220). The "Soon" picture items are removed (decision 12-28).
- Picker (glass dialog): width 480, padding 24, radius 22; title 17/800 "Merge “X” into…"; search field 36 focus ring sand; list rows 48, radius 8, cover 32 round, name 13/600, first row hover; Cancel ghost at bottom right. Empty: Empty compact "No matching artists" (height 200).
- Confirm (Patterns 1 normal): "Merge “Salt & Cedar” into “Salt and Cedar”?" / body says files are unchanged and that it can be undone in Artist rules; Cancel + primary "Merge". (Wording mine, `artists.confirmMerge*`.)
- Success toast "Merged into “Salt and Cedar”" (bottom-centre 112). Failures (`mergeNoOther`, `mergeFailed`) = warning / danger toasts, not drawn.
- Rules sheet: left 380, top 120, width 680, padding 24, radius 22, glass .82; title 20/800; subtitle 13 n8; close icon; section labels 11/700 .12em n7 (margin-top 20) MERGED and NEVER SPLIT; rows height 48, bottom hairline, name 13/600 + "→ target" n8, delete icon 32. Deleting applies at once, no confirm (as the code). Empty texts per section: "No merged artists." / "No never-split rules." (drawn in the builder as `rules(True)`, not in a window).
- Never-split entry from Artist detail ("Treat as one"): not drawn.

## 3. M3U
Source: M3U.dc.html (3 windows + toast sheet).
- Playlists header: secondary "Import M3U" (download icon) + primary "New playlist" (plus), 40 high, gap 8. Playlist cards 150 cover radius 12 mosaic, name 14/700, meta 12 n8, gap 24.
- Import result toast: success tone, title "Playlist imported", line "12 added · 2 not in your library · 1 skipped" (the three numbers come from the code's {added}/{missing}/{skipped}).
- Playlist menu: Rename / Export as M3U / Delete (danger). Overwrite: Confirm danger "Replace existing file?" + danger "Replace" (wording mine).
- Toasts (Patterns 3): exported (success), refused audio file / refused other file (warning), export failed and import failed (danger). Texts mine.
- Not drawn: the file picker (native OS dialog), Safe Read-Only variant (Import and New hidden like the other write actions).

## 4. Open points
- Real menu contents (track menu) should be taken from the code when the strings arrive.
- Stop-after badge position in the bar, and the Rate submenu opening direction in RTL, are proposals.
