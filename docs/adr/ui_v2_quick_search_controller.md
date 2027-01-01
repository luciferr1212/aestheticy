# ADR — QuickSearch logic extracted into QuickSearchController

- **Status:** Accepted (P4e)
- **Context:** In the legacy UI (`lib/ui/quick_search/quick_search_overlay.dart`), debouncing (`120 ms`), stale-query token cancellation, parallel Artist/Album/Track + translated artist-name queries, result capping (`4/4/8`), keyboard navigation, and activation forwarding lived directly inside `_QuickSearchOverlayState`. UI v2 forbids business logic inside `lib/ui_v2/`.
- **Decision:**
  1. Extract `QuickSearchController` and `QuickSearchItem` / `QuickSearchStatus` / `splitQuickSearchHighlight` into pure UI-agnostic Dart under `lib/features/search/` (zero Flutter widget imports), injecting `SearchTimerFactory` so tests never depend on real time.
  2. Preserve exact legacy search rules: `120 ms` debounce, monotonic query token discarding stale results, `Artists (4)` -> `Albums (4)` -> `Tracks (8)` grouping with `TextNormalizer.normalize` deduplication for translated artist matches, clamped Up/Down navigation, and activation forwarding to `PlaybackController` / `ShellController` (or injected callbacks).
  3. Build `V2SearchOverlay` (`lib/ui_v2/search/v2_search_overlay.dart`) driven by `ShellController.searchOpen`, using `V2SystemUi.searchScrim`, centered `680 px` single-glass (`<= 1 BackdropFilter`) panel, IME composition guard for Arabic/CJK input, focus trapping with restoration to the previous focus owner on close, and `app_shortcuts.dart` helpers only (zero `LogicalKeyboardKey` references).
  4. Keep legacy `lib/ui/quick_search/quick_search_overlay.dart` untouched until the P13 cutover.
- **Consequences:**
  - All search state, debounce, stale-query protection, and activation logic are unit-tested without widgets or real wall-clock timers.
  - Legacy `QuickSearchOverlay` and its tests remain 100% green until cutover.
