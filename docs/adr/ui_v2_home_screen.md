# ADR: `ui_v2` Home Screen (`HomePresentationController` & `V2HomeScreen`)

## Status
Accepted (P7 — unwired, previewed via debug-only `V2ShellGallery`).

## Context
Aestheticy's legacy Home screen (`lib/ui/home/home_view.dart`) shows a greeting, a single hero card, a recently-played albums row, and one daily rotating row. The UI v2 redesign (`Home.dc.html`, `HomeScroll.dc.html`, `stage6-02-shell-and-home-spec.md`) introduces a richer Continue listening hero card (with progress and an UP NEXT recessed well) and four individually toggleable rows (`jumpBackIn`, `recentlyAdded`, `rediscover`, `smartPlaylists`) backed by `AppSettings.homeSections` (schema 9 from P1), while reusing the P0b `HomeController` actions (`resumeSavedSession`, `playTrack`, `playTracks`).

## Decision
1. **Wrapper presentation controller (`lib/features/home/`):** Rather than modifying legacy `lib/ui/home/home_controller.dart`, we wrap it in pure UI-agnostic `HomePresentationController` + immutable `HomePresentationState`. It delegates playback/resume actions to `HomeController`, queries only existing read-only `LibraryRepository` APIs (`recentAlbumsPlayed`, `recentlyAddedAlbums`, `forgottenFavorites`, `listSmartPlaylists`, `trackCount`, `listTracks`), isolates per-section `loading`/`loaded`/`empty`/`error` states, detects stale sessions when saved files are missing, uses an injectable clock for greeting/date formatting, and reads/listens/writes `settings.homeSections` via `setSectionVisible` (leaving the toggle UI for Settings).
2. **Board/spec reconciliation without inventing data:**
   - **Smart playlists row:** Uses P3 `V2PlaylistCard(isSmart: true)` inside a horizontal scrolling row (`stage6-02` §D.5 + P7 prompt) rather than the 72 px 3-column horizontal cards drawn in `Home.dc.html`.
   - **Omitted drawn-only items:** The `"Customise"` header button (no toggle sheet exists yet), mixed recently-played playlists in `Jump back in` (no playlist last-played query in SQLite), `"Last played N months ago"` subtitles on `Rediscover` cards (`forgottenFavorites()` returns `Track` without `lastPlayedAt`), and Vivid/Song ambient blobs (belong to the theme/shell layer, not the screen).
   - **Inline volume slider:** Remains removed on Home per owner decisions.
3. **Pure-token screen & zero-key-literal arrow traversal (`lib/ui_v2/screens/home/`):** `V2HomeScreen`, `V2HomeHeroCard`, and `V2HomeSectionRow` consume only `V2ThemeTokens` (zero per-theme branches, zero blur layers), mirror cleanly in RTL while keeping time/progress LTR, and handle Left/Right row arrow traversal via Flutter's `DirectionalFocusIntent` without referencing `LogicalKeyboardKey` outside the shortcut registry.
4. **Gallery wiring without regressing P6:** `V2ShellGallery` adds a `V2GalleryHomeMode` (`welcome` / `home`) switcher in its `ShellDestination.home` destination builder (defaulting to `welcome` to preserve existing P6 tests) and hosts `V2HomeGalleryPreview` with Loaded/Loading/Empty/Error/Stale states across all 5 themes and EN/AR.

## Consequences
- Zero changes to legacy `lib/ui/` views or app entry points; zero new SQL queries or pubspec dependencies.
- All 5 themes, RTL/Arabic-Indic numerals, keyboard arrow/Enter navigation, and 4 desktop viewport sizes are verified independently before P13 cutover.
