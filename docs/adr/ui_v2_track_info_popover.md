# ADR: `ui_v2` Track Info Popover Over Existing Stream, Track, and Engine State

- **Status:** Accepted
- **Date:** 2027-01-01

## Context

In UI v2 (`TrackInfo.dc.html`, `stage6-06-fullscreen-search-states-spec.md` §7), Signal Path and audio quality inspection move into an anchored glass Track info popover opened from the player bar's quality chip. This popover does not exist in the legacy UI; its content must come strictly from data already present in `Track`, `AudioEngine`, `PlaybackController`, and `EqController` without adding audio file access, tag re-reading, or inventing engine telemetry that `AudioEngine` does not expose.

## Decision

1. **Read-only view-model (`lib/features/track_info/`):**
   - `TrackInfoController` (`ChangeNotifier`, zero Flutter widget or `dart:io` imports) composes `PlaybackController`, `AudioEngine`, optional `EqController`, and an optional in-memory `TrackInfoLookup` into an immutable `TrackInfoState`.
   - Quality tier classification delegates directly to `AudioQualityClassifier.classifyStreamInfo(...)` so Lossless / Hi-Res / DSD / lossy / unknown classification matches legacy `AudioQualityBadge` identically.
   - File size is read exclusively from the in-memory `Track.sizeBytes` model (never from disk); absent fields remain `null` and render via the localized `signalPath.unknown` placeholder.
   - Signal Path renders only verified engine/controller data (`Source file`, `Decoder` = `libmpv`, `Equalizer`, `ReplayGain` when active, `Output` = mode + device name) and reuses the truthful `signalPath.verdictClean` / `signalPath.verdictProcessing` + `signalPath.engineNote` strings instead of claiming bit-perfection or inventing unexposed output driver/sample-rate telemetry.
   - Clipboard path copy is exposed via an injectable `TrackInfoClipboardWriter` (matching both `TrackInfo.dc.html` and legacy `SignalPathPanelCard` copy support); `"Show in folder"` is omitted because no read-only reveal-track-in-Explorer action exists in code.
2. **Anchored glass popover & additive player bar chip (`lib/ui_v2/track_info/`, `lib/ui_v2/player_bar/`):**
   - `V2TrackInfoPopover` / `V2TrackInfoOverlay` renders on a single `V2Surface(kind: V2SurfaceKind.glass, glassTier: V2GlassTier.soft, elevation: V2SurfaceElevation.e4)` (`<= 1 BackdropFilter`), handles `Esc` via `app_shortcuts.dart` (`AppShortcutId.back`), closes on outside click, orders Tab traversal (`Close` -> `Copy path`), restores focus to the quality chip, mirrors in RTL, and localizes numbers via `localizeDigits`.
   - `V2PlayerBar` adds `V2PlayerQualityChip` (mixing in `ShortcutSensitiveControl`) and additive `onQualityTap` / `qualityChipFocusNode` callbacks (default `null`, preserving P4c behaviour), wired in debug-only `V2ShellGallery`.

## Consequences

- Track info and Signal Path stay 100% read-only with zero audio-file I/O and zero duplicated classification logic.
- Unwired from production app entry points until cutover; tested across unit, widget, RTL, 5-theme, viewport (`1000×600`..`1920×1080`), and static guard suites.
