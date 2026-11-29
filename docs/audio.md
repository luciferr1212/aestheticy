# Aestheticy Audio Architecture & Behaviors

> For the original Phase 1 core engine, fade profiles, and gapless preloader specification, see [docs/audio-core.md](audio-core.md).

## 1. Engine Abstraction (`lib/audio/`)
- All native audio playback runs behind the pure-Dart `AudioEngine` contract (`lib/audio/audio_engine.dart`).
- `MpvAudioEngine` (`lib/audio/mpv_audio_engine.dart`) is the sole production implementation backed by `mpv_audio_kit` (`libmpv`).
- `FakeAudioEngine` (`lib/audio/fake_audio_engine.dart`) provides an in-memory deterministic double for unit and widget tests (`simulateDevices`, `simulateError`, `failOnMissingDevice`, `fadeGainHistory`).
- `PlaybackController` (`lib/audio/playback_controller.dart`) coordinates `PlaybackQueue`, fade transitions (`PlaybackFadeHandler`), gapless preload (`PlaybackGaplessPreloader`), resume state, and error handling without leaking engine details to the UI.

## 2. Output Device Loss Handling (QW1 S1)
- **Setting:** `AppSettings.pauseOnDeviceLoss` (`bool`, default `true`) persisted in versioned `ui_settings.json` and toggled in Settings -> Audio (`settings_pause_on_device_loss_switch`), synced live to `PlaybackController.pauseOnDeviceLoss`.
- **Detection behind `AudioEngine`:** Both `MpvAudioEngine` and `FakeAudioEngine` expose `Stream<AudioDevice> get deviceLossStream`.
  - Only emits when an **explicitly selected** output device (`outputDeviceId != 'auto'`) transitions from present in the device list to absent.
  - Automatic mode (`'auto'`) ignores device-list removals so `libmpv` continues following the OS default device untouched.
  - Disconnecting an unrelated device, or disconnecting while paused or idle/stopped, does not trigger `deviceLossStream`.
- **Behavior when playing & `pauseOnDeviceLoss` is enabled:**
  - `PlaybackController._onDeviceLost` calls `pauseImmediately()`, aborting any running fade and keeping fade gain at `1.0` (immediate pause with no ramp delay).
  - Keeps `AppSettings.outputDeviceId` and `engine.currentDevice` preserved on the missing device so the user's preference is not lost.
  - Emits on `PlaybackController.deviceLossStream`, causing `AppShell` to show a non-blocking floating `SnackBar` (`"Output device disconnected, playback paused"`) with a `"Choose device"` action that opens `OutputDevicePickerDialog`.
  - When the selected device reconnects, `MpvAudioEngine` / `FakeAudioEngine` silently restore binding with zero audible change and **never auto-resume**. The next explicit `Play` uses the device again.
  - If `Play` fails with `AudioErrorCode.deviceUnavailable`, `PlaybackController` pauses immediately and emits the same loss notice instead of advancing/skipping tracks.

## 3. Pure-Dart Audio Quality Classifier (QW1 S2)
- `AudioQualityClassifier` (`lib/audio/audio_quality_classifier.dart`) classifies stream/track metadata (`codec`, `sampleRate`, `bitDepth`, `bitrate`, `isLossless`) into `AudioQualityTier`:
  - `dsd`: `dsd`, `dsd_*`, `dsf`, `dff`, `dst`.
  - `hiRes`: Lossless codec AND (`sampleRate >= 88200` OR (`bitDepth >= 24` AND `sampleRate >= 48000`)).
  - `lossless`: Lossless allowlist (`flac`, `alac`, `wavpack`/`wv`, `ape`/`mac`, `tta`, `tak`, `als`, `mp4als`, `mlp`, `truehd`, `wav`, `pcm`, `lpcm`, `aiff`, `pcm_*` excluding `adpcm`/`alaw`/`mulaw`).
  - `none`: All lossy codecs (`mp3`, `aac`, `mp4a`, `opus`, `vorbis`, `ogg`, `wma`, `ac3`, `eac3`, `dts`, `adpcm*`, `pcm_alaw`, `pcm_mulaw`, etc.), `null`/empty/`unknown` codecs, or `isLossless == false` — never falsely promoted even if decoded to 32-bit PCM or upsampled.
