# ADR: `ui_v2` Albums & Album Detail Screens (`AlbumsController`, `AlbumDetailController`, `V2AlbumsScreen`, `V2AlbumDetailScreen`)

## Status
Accepted (P9 — unwired, previewed via `V2ShellGallery` and `kV2GalleryEntries`).

## Context
Legacy `AlbumsView` (`lib/ui/library/albums_view.dart`) and `AlbumDetailView` (`lib/ui/library/album_detail_view.dart`) embed repository loading, multi-query translated-artist search, sorting, year grouping, artist chip ordering, summary hydration, and playback mapping inside stateful widgets. For UI v2 (`AlbumsWide.dc.html`, `AlbumsList.dc.html` REFERENCE, `AlbumDetail.dc.html`, `Library.dc.html`, `stage6-03`, `stage6-10`, `stage6-15`), we extract UI-agnostic controllers and compose matte screens reusing P2a/P2b/P3/P8 primitives.

## Decision
1. **Pure controllers (`lib/features/library/albums/`):**
   - `AlbumsController` (`ChangeNotifier`, zero widget/`dart:io` imports) manages `square`/`wide`/`list` view modes (`AppSettings.libraryViewMode`), locale-aware Schwartzian `SortKey` sorting (`recentlyAdded`/`title`/`artist`/`year`) + direction (`albumSort`/`albumsSortReversed`), release-year grouping (`groupAlbumsByYearV2` with `Unknown year` last and descending/ascending matching `SortDirection`), multi-select artist chips (top 12 + floating extra selected + persisted `albumsArtistChipsOrder` + Reset order), All-artists dialog data, stale-guarded translated-artist search, totals (`albumCount`, `totalTrackCount`, `selectedArtistCount`), `ShellController.openAlbumDetail` navigation, and `Play all`/`Shuffle`/`Play album` forwarding.
   - `AlbumDetailController` implements the shared `TrackActionsHost` interface introduced in `lib/features/library/tracks/tracks_models.dart`, enabling zero-duplication reuse of P8's `showV2TrackContextMenu` (Play, Play next, Add to queue, Add to playlist + `V2ConfirmDialog`, Favorite, Rate 1–5 + Clear). It hydrates missing `AlbumSummary` fields from loaded tracks, groups multi-disc albums via existing `Track.discNo` (`hasMultipleDiscs` true only when >1 distinct positive disc exists; single-disc albums stay flat), forwards `Play`/`Shuffle`/`Add to queue`, and resolves artist links honouring `listNoSplit` and `listAliases` before navigating through `ShellController.openArtistDetail`.
2. **Board reconciliation & additive P3 refinements:**
   - Added additive `showArtistColumn` (default `true`) and `rowHeight` (default `48.0`) on `V2TrackRow` / `V2TrackTableHeader` so `V2AlbumDetailScreen` renders `AlbumDetail.dc.html`'s `# | cover | TITLE (stacked artist sub-line) | actions | TIME` at `56 px` without breaking any P3/P8 caller.
   - Followed `AlbumsWide.dc.html` for toolbar, artist chip bar, 3-way view toggle, 3-column wide cards, year headers, and All-artists glass dialog (`V2GlassTier.floating`, width `480`, `Clear`/`Cancel`/`Done`), and `AlbumsList.dc.html` for list rows (`V2AlbumListRow`), `Play all`/`Shuffle`, and totals.
   - Kept `V2AlbumDetailScreen` matte (`tokens.ground`) matching `AlbumDetail.dc.html`; cover-derived tinting remains owned globally by `V2ThemeId.song`/`vivid` tokens rather than an unboarded per-screen gradient.
   - Omitted drawn-not-in-code elements (`All`/`Recently added`/`Lossless`/`Favourites` album filter chips, total GB size, per-album quality/duration columns not on `AlbumSummary`, album-level favourite heart & album more-menu).
3. **Year-group direction alignment:**
   - Switching `Sort` to `Year` sets `albumsSortReversed = true` (descending, down arrow, newest first `2024 -> 2023 -> Unknown year`), matching both `SortDirection.defaultReversedFor('year')` and `AlbumsWide.dc.html` (fixing legacy `AlbumsView`'s inverted `groupAlbumsByYear(reversed: sortReversed)` pass-through).

## Consequences
- Zero modifications to legacy `lib/ui/` views or `lib/main.dart`; zero new pubspec dependencies or design tokens.
- Both screens are registered in `kV2GalleryEntries` (`albums`, `album-detail`) and wired interactively in `V2ShellGallery` (`ShellDestination.albums` <-> `ShellDestination.albumDetail`).
