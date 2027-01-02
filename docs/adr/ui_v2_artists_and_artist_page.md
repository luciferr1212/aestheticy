# ADR: UI v2 Artists (Circle / Square / List) and Artist Page

- **Status:** Accepted (P10 — unwired; gallery-only preview)
- **Date:** 2026-04-19

## Context
Legacy `ArtistsView` (`lib/ui/library/artists_view.dart`) and `ArtistDetailView` (`lib/ui/library/artist_detail_view.dart`) embed repository loading, `LibraryDataCache` synchronization, sort comparators, search cancellation, alias resolution, playback triggers, and `"Treat as one"` (`addNoSplit`) mutations directly inside stateful Flutter widgets. P10 builds the unwired UI v2 equivalents (`V2ArtistsScreen`, `V2ArtistScreen`) while keeping Artist Merge and Artist Rules (`ArtistMerge.dc.html`) scoped to a dedicated later prompt.

## Decisions

1. **Pure UI-agnostic controllers under `lib/features/library/artists/`:**
   - `ArtistsController` manages async loading, `LibraryDataCache` sync, `circle`/`square`/`list` view-mode persistence (`AppSettings.artistsViewMode`), locale-aware Schwartzian `SortKey` sorting (`name`, `mostSongs`, `mostAlbums`, `recentlyAdded`) + direction persistence, live `artistNameMode` (`asTagged`, `alwaysArabic`, `followLanguage`) resolution and re-sorting via `ArtistNameStore`, stale-guarded translated-name search, selection, and `ShellController.openArtistDetail` navigation.
   - `ArtistDetailController` implements `TrackActionsHost` (reusing P8 `showV2TrackContextMenu`) while composing `ArtistPageModel.fromData` (preserving exact legacy `ReleaseKindClassifier` classification into `Albums`, `Singles & EPs`, `Compilations`, `Appears on`, and `Tracks`), section expand/collapse state, persisted track sort (`title`, `album`, `mostPlayed`, `recentlyAdded`, `duration`), normalized track search, `Play`/`Shuffle`, `"Treat as one"` (`repository.addNoSplit` with safe read-only handling), and `ShellController.openAlbumDetail` navigation.
   - Neither controller imports Flutter widget libraries or `dart:io`.

2. **Board-vs-code discipline ("drawn but not in code" vs "in code but not drawn"):**
   - **Omitted (drawn in boards, not in legacy code):**
     - `TIME` column on `ArtistsList.dc.html` list view (`ArtistSummary` carries only `albumCount` and `trackCount`, no duration).
     - `Popular` top-5 tracks section on `Artist.dc.html` (explicitly marked as a new addition in `stage6-03` §6; `ArtistPageModel` exposes only the 5 existing sections).
     - Artist-level favourite heart and artist-level overflow menu button in `Artist.dc.html` header.
   - **Restyled (in legacy code, not drawn in boards):**
     - In-view artist filter field (`V2LibraryFilterField`) on `V2ArtistsScreen`.
     - In-view track search + 5-way track sort toolbar on `V2ArtistScreen`.
     - `"Treat as one"` (`repository.addNoSplit`) rendered as an additive `extraEntries` item in the unified `V2Menu` (`showV2TrackContextMenu`) rather than a separate screen.
   - **Deferred to Artist Merge / Rules prompt:** `Merge into...` dialog, `ArtistRulesSheet`, and `Artist rules...` header button.
   - **No section letters:** Neither legacy `ArtistsView` nor `ArtistsList.dc.html` renders alphabetical section headers; `V2ArtistsScreen` preserves the flat sorted grid/list.

3. **Header portrait shape continuity:**
   - Per `stage6-03` §3, `V2ArtistScreen` mirrors `AppSettings.artistsViewMode`: circular `176×176` (`V2Artwork.round`) for `circle`/`list` and rounded square (`radius 20`, `V2Artwork(customRadius: 20.0)`) for `square`, falling back to `V2PlaceholderPalette` initials when no portrait image is provided.

## Consequences
- Legacy `lib/ui/` views and `lib/main.dart` remain completely untouched until cutover.
- Both screens are inspectable in `lib/main_v2_gallery.dart` (`'artists'`, `'artist-detail'`) and `V2ShellGallery` across all 5 themes, EN/AR, RTL, and all states using pure in-memory fakes.
