# ADR — Side panel controllers extracted; old panel stays until the switch

- **Status:** Accepted (P4d)
- **Context:** In the legacy UI (`lib/ui/shell/side_panel.dart`, `lib/ui/queue/queue_content.dart`, `lib/ui/lyrics/lyrics_view.dart`, `lib/ui/audio_panels/widgets/equalizer_panel_card.dart`), queue presentation/selection/history/scroll state and lyrics auto-follow pause/resume state lived inside stateful widgets, and the docked panel only hosted two tabs (Queue and Lyrics). UI v2 adds a third EQ tab, requires matte docked vs. glass overlay (`< 1280 px`) material rules, and forbids business logic inside `lib/ui_v2/`.
- **Decision:**
  1. Extract UI-agnostic controllers under `lib/features/side_panel/` (zero Flutter widget imports):
     - `QueuePanelController`: composes `PlaybackController` (never mutating `PlaybackQueue` directly), exposing `currentEntry`, `earlierEntries`, `upcomingEntries`, session `showEarlier`, selection, `scrollToCurrentSignal`, and forwarding `jumpToIndex`, `reorderUpcoming`, `removeEntry`, `removeSelected`, `clearUpcoming`, and `clearAll`.
     - `LyricsPanelController`: wraps existing `LyricsController` (reusing `activeLineListenable`, `activeWordListenable`, `wordProgressListenable` without duplicating sync logic) and adds normalized `LyricsPanelStatus`, injectable-timer 4 s manual-scroll auto-follow pause/resume (`onUserScroll`/`resumeAutoFollow`), `shouldRunWordTicker` (strictly `false` while paused or under `reduceMotion`), `showTimingOffsetBadge`, and `seekToLine`.
     - `EqPanelController`: wraps existing `EqController` and `AudioSettingsApplier.disableAllProcessing`, exposing `isSupported`, `enabled`, `gains`, `preampDb`, `presetId`, `builtInPresets`, `customPresets`, and forwarding mutations with zero new DSP.
  2. Build `V2SidePanel` (`lib/ui_v2/side_panel/`) driven by `ShellController` (`P4a`), hosting `V2QueuePanelTab`, `V2LyricsPanelTab`, and `V2EqPanelTab` (using a new vertical `V2VerticalSlider` component in `lib/ui_v2/components/v2_vertical_slider.dart`). Each tab's Expand button invokes `onExpand(tab)` and is not wired to full pages yet.
  3. Keep legacy `lib/ui/shell/side_panel.dart`, `lib/ui/queue/queue_content.dart`, `lib/ui/lyrics/lyrics_view.dart`, and `lib/ui/audio_panels/` completely untouched until the P13 entry-point switch and subsequent legacy cleanup; record duplicated queue/lyrics panel state in `docs/UI_V2_TEST_PARITY.md`.
- **Consequences:**
  - All existing legacy side-panel, queue, lyrics, and EQ tests remain green with zero regressions.
  - `V2SidePanel` is previewable in the debug-only `V2ShellGallery` and verified across docked (0 blurs) vs. overlay (`<= 1 BackdropFilter`), EN/LTR and AR/RTL, and widths `320..360` × heights `560..1080`.
