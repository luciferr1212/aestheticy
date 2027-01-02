# ADR: `ui_v2` Tracks & Favourites Screens (`TracksController`, `FavouritesController`, `V2TracksScreen`, `V2FavouritesScreen`)

## Status
Accepted (P8 — unwired, previewed via `V2ShellGallery` and `kV2GalleryEntries`).

## Context
Legacy `TracksView` (`lib/ui/library/tracks_view.dart`) and `FavoritesView` (`lib/ui/library/favorites_view.dart`) embed loading, sorting, search-token cancellation, selection, playback forwarding, and collection mutations inside stateful Flutter widgets. For UI v2 (`Tracks.dc.html`, `Favourites.dc.html`, `Library.dc.html`, `LibraryLight.dc.html`, `stage6-03-library-spec.md`), we need pure UI-agnostic controllers and virtualised screens that preserve every existing behaviour while omitting unimplemented board elements.

## Decision
1. **Shared `TracksController` + thin `FavouritesController` (`lib/features/library/tracks/`):**
   - `TracksController` (`ChangeNotifier`, zero Flutter widget or `dart:io` imports) owns both `libraryTracks` and `favourites` modes: `LibraryDataCache`/repository loading, locale-aware Schwartzian `O(N)` sorting via `SortKey` + `SettingsStore` persistence (`trackSort`/`tracksSortReversed` vs. `favoritesSort`/`favoritesSortReversed`), stale-guarded in-view search, single/Ctrl/Shift/Select-All/arrow selection, `PlaybackController` forwarding (`playAt`, `playAll`, `shuffleAll`, `playNext`, `addToQueue`), `UserCollections` mutations (favourite toggle, 1–5 + Clear rating, add to playlist, validated 60-char new playlist), `FolderAvailabilityService` unavailable guards, and context-menu action descriptors (`TrackContextAction`).
   - Selection, rating, and favourite toggles in `libraryTracks` mode do not re-sort `_displayTracks` (`sortRecomputeCount` stays flat for 10,000 tracks); in `favourites` mode, unfavoriting removes the track live immediately.
   - `FavouritesController` subclasses `TracksController` with `TracksScreenMode.favourites`, `source: 'favorites'`, and dedicated empty-state keys (`favorites.empty` / `favorites.emptyDescription`).
2. **Virtualised screens & additive `V2TrackRow` slot (`lib/ui_v2/screens/library/`):**
   - `V2TrackListView` renders a sticky `V2TrackTableHeader` (`showAdded: false`, `showAlbum: true`) over `ListView.builder` with fixed `itemExtent = 50.0` (`48 px` row + `2 px` gap) wrapped in `RepaintBoundary`, building only visible rows even for 10,000 tracks.
   - Added additive optional `persistentAction` and `onSecondaryTapDown` parameters on `V2TrackRow` so Favourites shows its always-visible filled sand heart inside the reserved `68 px` trailing slot alongside the hover-only `...` button without shifting columns in LTR or RTL.
   - `V2LibraryFilterField` wraps `V2TextField` in `Material(type: MaterialType.transparency)` so `V2TracksScreen` works directly inside `V2Shell` without requiring an outer `Scaffold`.
3. **Keyboard & Space global-playback rule:**
   - `V2TrackListView`'s `Focus` node handles `Up`/`Down` (with `Shift` range extension), `Enter` (play), and `Esc` (clear selection) via `app_shortcuts.dart` helpers only (zero `LogicalKeyboardKey` outside shortcut files).
   - Rows are wrapped in `ExcludeFocus` and the list `Focus` node does **not** mix in `ShortcutSensitiveControl`, ensuring `Space` always bubbles cleanly to `GlobalPlaybackKeysHandler` while buttons (`V2Button`, sort triggers) remain `ShortcutSensitiveControl`.
4. **Board vs. code reconciliation:**
   - **Omitted (drawn but not in code):** `ADDED` column (Playlist detail only per prompt), Favourites filter chips (`All`/`Lossless`/`Added this month`), drag-to-reorder rows, `Go to artist`/`Show in folder`/`Track info` context-menu actions, and the `"Removed from Favourites" + Undo` toast.
   - **Retained & restyled (in code but not drawn on `Tracks.dc.html`):** In-view filter field (`V2LibraryFilterField`), sort dropdown + direction controls (`V2LibrarySortToolbar`), and `Rate` (1–5 + Clear) / `Add to playlist` (`New playlist…` `V2ConfirmDialog`) submenus via `V2Menu`.

## Consequences
- Zero edits to legacy `lib/ui/` views or app entry points; zero new pubspec dependencies or design tokens.
- Both screens are registered in `kV2GalleryEntries` (`tracks`, `favourites`) and wired in `V2ShellGallery` across all 5 themes, EN/AR, RTL, and desktop viewport sizes (`1000×600` to `1920×1080`).
