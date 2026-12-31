# Stage 6 / 07 - Settings tabs: General, Playback, Library, Lyrics, Shortcuts

**Updated 2026-12-28 after the owner's decisions.** Source: SettingsGeneral.dc.html, SettingsPlayback.dc.html, LibraryFolders.dc.html, SettingsLyrics.dc.html, SettingsShortcuts.dc.html. Numbers: read from the board code only; layout numbers are shared with `stage6-05` (`setpage`: nav 200, gap 32, content 896). Where this text and a board disagree, the board wins; say so. Changes: (1) the Audio group moved out of Playback into Audio Lab (`AudioLab.dc.html`); Playback now has one row "Output, ReplayGain and fades" with an "Open Audio Lab" button, the PLAYBACK group (resume, intro, seek step, open files) and nothing else; "Smooth transitions" moved to Audio Lab. (2) Shortcuts gained three rows in VIEWS AND PANELS: Queue panel (single key) Q, Lyrics panel (single key) L, Equaliser E; Ctrl+F does not exist. What Q/L/E do when a text field is focused: not decided. (3) Mini player settings stay in General as the small card (decided).
Original text follows. Source of truth: docs/UI_INVENTORY.md (current code). Boards: SettingsGeneral, SettingsPlayback, LibraryFolders (4 windows), SettingsLyrics, SettingsShortcuts. Shared layout from spec 05: nav 200 + gap 32 + content 896 = 1128; group titles 11 px, 700, tracking .12em; rows min height 56 (48 for dense lists); card matte; controls right-aligned. Every row maps to one setting key in code. Nothing is drawn that has no setting.

## General
Group LANGUAGE AND PROFILE
- Interface language: segmented English / العربية (language en/ar). Switching mirrors the layout.
- Arabic numerals: switch, disabled (40% opacity) unless language = Arabic (arabicNumerals).
- Your name: text field, max 40 chars, counter "n / 40" (userName). Used in Home greeting and Wrapped.
Group ARTIST NAMES
- Show artist names: segmented As tagged / Follow language / Always Arabic (artistNameMode).
- Translations panel: add form (original / Arabic / English + Add), list capped at 200 rows with Delete per row, edit dialog on row click, Undo snackbar after delete. Display only, tags never change.
Group WINDOWS AND STARTUP (Windows only; hide rows on other platforms)
- Start with Windows, Start minimised, When I close the window (Quit / Minimise to tray; show a hint "Tray is unavailable on this system" and force Quit if trayUnavailable), Show media controls (SMTC), Keep the PC awake while playing.
Group MINI PLAYER (proposal: kept in General because code lists it there)
- Shape Wide / Square, Opens at Bottom right / Top centre / Last position, Always on top.

## Playback
Group AUDIO
- Output device: dropdown (Auto = Windows default) plus refresh button.
- Pause when the device disconnects (default on).
- Exclusive mode: switch. Disabled with a helper line when the device does not support it. On failure: toast "تعذّر فتح الجهاز حصريًا، استخدمنا الوضع المشترك" and the switch reverts.
- ReplayGain: Off / Track / Album.
- Pre-amp: slider -15 to +15 dB, step 1, value label with tabular digits.
- Equaliser and Signal path: Open button, navigates to Audio Panels.
- Crossfade is NOT drawn (placeholder in code, see inventory doc section 4).
Group PLAYBACK
- Resume where I left off (resumeSession), Show intro animation (showIntro).
- Smooth transitions: Off / Soft / Smooth (default Smooth). Durations in ms (start / resume / switch-out / gap / switch-in / pause / stop): Off 0; Soft 250/120/120/60/250/100/100; Smooth 450/280/300/90/450/260/260. Raised-cosine ramp at ~60 Hz. Do not show the numbers in the UI.
- Seek step 1 / 2 / 5 s (default 2).
- When I open audio files: Replace queue and play / Add to queue.
- No gapless toggle (always on).

## Library
- MUSIC FOLDERS: summary row "3 folders - 14,719 tracks" + Manage. Manage opens the Music folders sheet (modal, 680 wide, top 120): title, Rescan all, Add folder, scanning card (progress, current file, Cancel), folder rows with remove (never deletes files).
- LIBRARY HEALTH: Watch folders for changes (watchLibraryFolders); one card row per folder with status chip Available / Unavailable / Needs review, track count, last scan, Rescan, and Remove missing (confirm dialog; safety valve when removal > 20 files and > 50% of the folder). Missing files list: read-only, 200 per page, Show more.
- SORTING: Ignore leading articles; Script order Follow language / Latin first / Arabic first.
- TAG ENCODING: Repair legacy tag encoding (turning on offers a rescan dialog).
- LISTENING HISTORY: "9,284 plays" + Clear history. Design uses a confirm dialog (code currently confirms inline; either is fine, dialog is drawn).

## Lyrics
- Lyrics source dropdown with 5 options: Local first then online (default), Online first then local, Local only, Online only, Off. Online = lrclib.net.
- Highlight: Line / Word (default Word; falls back to line without word timing).
- Show lyrics in Full screen: switch.
- Note line: per-track sync offset (+-15 s, 100 ms step) lives in the lyrics panel/page, not here.

## Shortcuts
- Header: "Shortcuts cheat sheet" button, "Reset all" (confirm dialog), helper text.
- 5 groups: Playback, Volume, Views and panels, Navigation and search, Queue. 29 actions: 23 rebindable, 6 fixed (chord next/prev, media keys, Esc). Fixed rows carry a FIXED tag and no reset.
- Row: label (scope in grey), key caps, per-row reset icon only when changed. Empty = "Not set". Recording state: sand outline, "Press keys...", Esc cancels, Backspace clears.
- Conflict: dialog "Reassign this shortcut?" with Cancel / Reassign. Reserved keys (Alt+F4, Win combos, Tab, Alt+Tab, Esc) are refused with an inline red message.
- Defaults: Space play/pause; Ctrl+Right/Left next/prev; Left/Right seek; Ctrl+Shift+S stop after; Ctrl+Up/Down volume; Mute unbound; F11 full screen; Ctrl+M mini; Ctrl+Shift+Q queue; Ctrl+Shift+L lyrics; Ctrl+Shift+G gallery; Ctrl+K search; Alt+Left/Right back/forward; ? and Ctrl+/ cheat sheet; Alt+Up/Down queue move.

## Open points
1. Mini player settings in General or in their own tab? (Proposal: General.)
2. Appearance tab still needs glass quality, reduce effects, reduce motion, text size, UI font next to the themes.
3. Hide the Windows rows entirely on non-Windows, or show disabled?
4. Lyrics source: keep as a dropdown (code) or a segmented control (design preference)? Drawn as dropdown, matching code.
5. Library: inline confirm (code) vs dialog (design).
