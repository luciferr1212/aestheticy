# ADR: `ui_v2` Player Bar Is a View Over Existing Playback Services

- **Status:** Accepted
- **Date:** 2027-01-01

## Context

The legacy `BottomNowPlayingBar` (`lib/ui/shell/bottom_now_playing_bar.dart`) subscribed directly to `PlaybackController`, `AudioEngine`, `UserCollectionsScope`, `SettingsScope`, `VolumeHudScope`, `AppNavigator`, and `SidePanelController` across multiple nested `StreamBuilder` widgets. Rebuilding the player bar for `lib/ui_v2` must keep all playback, queue, favourite, lyrics offset, and volume persistence logic in the existing core services while keeping `lib/ui_v2/player_bar/` purely presentational and testable without duplicating playback state machines.

## Decision

1. **Read-only view-model (`lib/features/player_bar/`):**
   - `PlayerBarController` (`ChangeNotifier`, zero Flutter widget imports) composes `PlaybackController`, `UserCollections`, `LyricsController`, `CoverPaletteController`, and `SettingsStore` into an immutable `PlayerBarState` plus an isolated `positionListenable` (`ValueListenable<Duration>`) so high-frequency position ticks rebuild only `V2SeekBar`.
   - Every user action (`togglePlayPause`, `skipNext`, `skipPrevious`, `toggleShuffle`, `cycleRepeatMode`, `seekToFraction`, `toggleFavorite`, `setVolume`, `toggleMute`) forwards directly to the existing services without duplicating playback logic.
2. **Single-glass `V2PlayerBar` & `V2VolumePopup` (`lib/ui_v2/player_bar/`):**
   - `V2PlayerBar` renders inside a single `84 px` `V2Surface(kind: V2SurfaceKind.glass)` container (at most one `BackdropFilter` for the bar, respecting `GlassScope` and `GlassBlurBudget`), mirroring start/end zones in RTL while keeping transport and `V2SeekBar` strictly LTR.
   - Inline volume slider is replaced by `V2VolumePopup` (`232×48` glass popup from `Volume.dc.html`, with mute button, `120 px` `V2Slider`, and percentage) plus restyled `V2VolumeHud` (`200×56`).
   - Docked panel toggles (`Lyrics`, `Queue`, `EQ`) drive `ShellController.toggleSidePanelTab(...)` so tapping the active tab closes the panel.
3. **Unwired until cutover:** `V2PlayerBar` is hosted in the debug-only `V2ShellGallery`; legacy `BottomNowPlayingBar` remains untouched in `AppShell` until cutover.

## Consequences

- `V2PlayerBar` and `PlayerBarController` are unit- and widget-tested against `FakeAudioEngine` and `ShellController` across EN/AR, `1000..1920` widths, glass tiers, and empty/error/missing-file states.
- Zero playback logic is duplicated in `lib/ui_v2/`.
