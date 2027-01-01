# ADR: `ui_v2` Data Components Are Presentational

- **Status:** Accepted
- **Date:** 2026-12-31

## Context

In the legacy `lib/ui/` codebase, several row, card, and toolbar widgets reached directly into `PlaybackController`, `LibraryRepository`, `UserCollections`, `SettingsStore`, or `AppStrings`. That coupling made components harder to test in isolation, blurred UI vs. state responsibilities, and complicated reuse across library views, playlists, search, and the right panel.

## Decision

1. **Pure presentational contract:** All data-display and navigation components under `lib/ui_v2/components/` (`V2TrackRow`, `V2TrackTableHeader`, `V2AlbumCard`, `V2AlbumListRow`, `V2PlaylistCard`, `V2ArtistCard`, `V2Chip`, `V2Tabs`, `V2SeekBar`, `V2Radio`, `V2SectionHeader`, `V2Divider`, `V2ScrollbarTheme`/`V2Scrollbar`, plus P2a primitives) accept only plain data, layout flags, and callbacks. They never import or hold controllers, repositories, audio services, or business logic.
2. **Caller-supplied copy and semantics:** Components never call `AppStrings` internally. All user-visible text and accessibility labels arrive through constructor parameters (with numeric/duration formatting routed through the existing `LocalizedNumberContext` / `localizeDigits` helpers when numeric inputs are passed).
3. **Matte by default, token-only styling:** Data-display components are strictly matte (zero `BackdropFilter`, reusing `V2Surface`, `V2Button`, `V2Artwork`, `V2Badge`, and P2a inputs) and source every colour, typography role, spacing, radius, and motion value from `V2ThemeTokens` / `v2_tokens.g.dart` (enforced by `test/ui_v2/components/v2_components_guard_test.dart`).
4. **Screen-level wiring:** Screen containers (P4+) remain responsible for binding controllers, repositories, `AppStrings`, and context menus onto these components.

## Consequences

- Every component family can be widget-tested deterministically across all 5 themes, LTR/RTL, keyboard focus, and widths `320..1600` without mocks or databases.
- Static guard tests enforce zero `AppStrings`, zero `BackdropFilter`, zero hex/`Colors.*` literals, and zero `LogicalKeyboardKey` inside `lib/ui_v2/components/`.
- Screens built in P4+ compose a single consistent, reusable component family without duplicating layout or interaction states.
