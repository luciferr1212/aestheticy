# Stage 6 · 15 — Compact sidebar, Volume, Albums wide, Playlists wide
Sources: `SidebarCompact.dc.html`, `Volume.dc.html`, `AlbumsWide.dc.html`, `PlaylistsWide.dc.html` (board code). Behaviour and strings: from code / AppStrings (strings in the boards are placeholders).

## 1. Sidebar compact
Source: SidebarCompact.dc.html. Nav left 24, width 72, padding 16 12; items 48 × 40 radius 10, icon only; 1 px separators (24 wide, margin 10) replace section labels; header toggle button; tooltip = glass chip height 32, radius 8, padding 0 10, 12/600, at left 104. Main area left 120, width 1296 (6 columns of 196). Expanded state = window 1.

## 2. Volume popup and HUD
Source: Volume.dc.html. The bar's inline 96 px slider is removed; volume = icon button only (**older boards PlayerBar/Home etc. still show the inline slider: SUPERSEDED for volume**). Popup: glass, 232 × 48, radius 14, padding 0 16, gap 12; icon 20, slider 120 (track 4, fill n10, thumb 14), value "65%" 12/700; anchored above the button (left 1184, top 732). HUD: 200 × 56, radius 16, glass, top-centre (left 620, top 72), slider 88 + value 13/700, "Muted" at 0. HUD timing: **not drawn**.

## 3. Albums wide + year grouping + Reset order + All artists
Source: AlbumsWide.dc.html. Chip bar with "All artists ▾" pill, chips (on = sand), dragging chip (e3, scale 1.04, sand ring), "…" menu with Reset order. Toolbar: Sort pill "Year", direction button 32 × 28, 3-way view control (square / wide / list). Year group header "2024 · 3 albums" 20/26/800 + 13 n8. Wide cards 360 × 202 (16:9, radius 12, 3 columns, gap 24); "Unknown year" group. All-artists dialog: glass, width 480, padding 24, radius 22, search field, checkbox rows 40 high with counts, footer Clear (ghost) + Cancel + primary Done. **Assumption (mine):** year grouping shows when Sort = Year (from `album_year_grouping.dart`; verify).

## 4. Playlists wide + Sort
Source: PlaylistsWide.dc.html. Header: Import M3U + New playlist. Toolbar: Name sort + wide view. "SMART PLAYLISTS" section with ghost "New" and Smart badge cards; "PLAYLISTS" section with dashed New tile and 4-tile mosaic wide covers (16:9, padding 6, gap 4, radius 12). Sort menu: Name ✓ / Track count / Recently added (from code).

## 5. Playlist detail header
Play, Shuffle, **Export M3U** (labelled secondary button, download icon), more. The "Share" button is gone (bound to Export M3U). Source: PlaylistDetail.dc.html.

## 6. No board (restyle from code with Patterns)
Tray menu (native Windows menu), Device picker, Scanning panel, Drop overlay. Intro animation: out of scope for 1.0.
