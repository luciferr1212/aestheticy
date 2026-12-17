# AUDIT-A: Audio Core, History Recording, Session Save/Restore, and Platform Integration

- **Scope**: `lib/audio/**`, `lib/features/history/play_recorder.dart`, `lib/features/integration/media_session_controller.dart`, `lib/features/integration/sleep_controller.dart`, `lib/features/session/**`, plus direct integration boundaries (`lib/platform/windows/smtc_media_session.dart`, `lib/platform/windows/win32_sleep_inhibitor.dart`, `lib/ui/settings/audio_settings_applier.dart`, `lib/ui/shell/volume_hud.dart`, `lib/features/integration/app_shutdown.dart`, `lib/app/app_bootstrap.dart`) and in-scope tests.
- **Static & Test Checks**:
  - `flutter analyze lib/audio lib/features/history/play_recorder.dart lib/features/integration/media_session_controller.dart lib/features/integration/sleep_controller.dart lib/features/session` — 0 issues.
  - `flutter test` on in-scope suites (`test/audio`, `test/audio_core_test.dart`, `test/features/history/play_recorder_test.dart`, `test/features/integration/media_session_controller_test.dart`, `test/features/integration/sleep_controller_test.dart`, `test/features/session/session_resume_test.dart`, `test/g4_session_restore_test.dart`, `test/g5_volume_persistence_test.dart`, `test/ui/settings/audio_settings_applier_test.dart`, `test/library/play_events_test.dart`, `test/library/play_event_hardening_test.dart`) — 195/195 passed.
- **Severity Summary**: **S1**: 0 | **S2**: 15 | **S3**: 8 | **S4**: 2 (**Total**: 25)

---

## Findings

### 1. Gapless transition leaves `PlaybackController` stuck in `PlaybackState.completed`
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/mpv_audio_engine.dart:302-304` (also `lib/audio/mpv_audio_engine.dart:421-428`, `lib/audio/playback_controller.dart:687`)
```dart
        _preloadedUri = null;
        // Previous track reached EOF and mpv transitioned to the next entry.
        _playbackStateCtrl.add(PlaybackState.completed);
```
- **Scenario**: Play a multi-track queue on Windows with `MpvAudioEngine` and let Track 1 finish naturally into preloaded Track 2. In `mpv_audio_kit`, `MpvEventFileLoaded` clears `buffering` (emitting `MpvPlaybackState.playing`) before updating `playlist` (`index = 1`); `MpvAudioEngine`'s `playlist` listener then emits a synthetic `PlaybackState.completed`, `_autoAdvance()` calls `engine.open(track2, autoPlay: true, continuingGapless: true)`, and `MpvAudioEngine.open()` returns early at line 427 without emitting `PlaybackState.playing`.
- **Expected vs Actual**: Expected `PlaybackController.currentState` to return to `PlaybackState.playing` for Track 2. Actual: `_currentState` remains permanently stuck at `PlaybackState.completed` for the entire duration of Track 2, causing Track 2's own `completed` event to be deduplicated/dropped (`playback_controller.dart:687`), `togglePlayPause()` to call `play()` and restart Track 2 instead of pausing, `PlayRecorder` to stop accumulating time, `SleepController` to stay released, and SMTC to show `stopped`.
- **Suggested fix**: Re-emit `PlaybackState.playing` on `_playbackStateCtrl` when `MpvAudioEngine.open()` confirms a `continuingGapless` transition while `p.state.playing` is true (or immediately after emitting `completed` when mpv is already playing the next playlist entry).

### 2. Non-fatal audio errors permanently terminate `PlayRecorder` tracking for the active track
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/history/play_recorder.dart:218-220`
```dart
  void _onPlaybackError(AudioError _) {
    if (_disposed || _session == null) return;
    _endSession(endedReason: 'error');
```
- **Scenario**: Play a library track while `MpvAudioEngine` emits any non-fatal `AudioError(isFatal: false)`—such as an `mpv.LogError` warning (`mpv_audio_engine.dart:276-282`), a `.lrc`/subtitle warning (`mpv_audio_engine.dart:257-261`), or a failed `preloadNext` (`playback_gapless_preloader.dart:40-44`). `PlaybackController._onError` forwards non-fatal errors on `errorStream` without interrupting playback, and `PlayRecorder._onPlaybackError` unconditionally closes `_session` with `endedReason: 'error'`.
- **Expected vs Actual**: Expected non-fatal warnings to leave the active listening session untouched. Actual: `_session` is ended immediately and set to `null`, timers are cancelled, and the rest of the playing song is never tracked or counted (producing either zero history if `< 5s` or a spurious `ended_reason = 'error'` row).
- **Suggested fix**: Guard `PlayRecorder._onPlaybackError` with an early return when `!error.isFatal`.

### 3. `SessionSaver` copies the outgoing track's playback position onto the newly selected track
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/session/session_saver.dart:118-120`
```dart
        } else if (syncPos > Duration.zero) {
          _lastPosition = syncPos;
        } else {
```
- **Scenario**: Listen to Track A until 2:30 (`engine.currentPosition == 2:30`), then start a different album or track via `playQueue([Track B])` (or remove the current track). `PlaybackQueueOperations` mutates the queue and fires `notifyQueueChanged()` before `engine.open(Track B)` executes (390ms earlier under default `FadeProfile.smooth`); `SessionSaver` handles `queueChangeStream`, sees `Track B != _lastPositionUri`, reads `syncPos == 2:30` from Track A, and saves Track B with `positionMs = 150000` while setting `_lastPositionUri = Track B`—which also causes `_onPosition(Duration.zero)` and `currentStream(Track B)` to refuse resetting `_lastPosition` to zero.
- **Expected vs Actual**: Expected Track B to be saved at position `0` until Track B itself advances. Actual: `session.json` records Track B at Track A's position (2:30), and pausing or quitting before Track B emits a non-zero tick restores Track B at Track A's old timestamp.
- **Suggested fix**: On track URI change in `SessionSaver._buildSessionSnapshot()`, only read `engine.currentPosition` when the engine has actually opened that URI (or reset `_lastPosition` to `Duration.zero` unless an armed resume matches the new URI).

### 4. Seeking while idle (e.g., after cold-start session restore) throws `MpvCommandException` and drops `seekStream`
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback_controller.dart:302-304` (also `lib/audio/mpv_audio_engine.dart:481-485`)
```dart
      armResume(position);
    }
    await engine.seek(position);
```
- **Scenario**: Cold-start the app with a restored session (`PlaybackState.idle`, nothing loaded in libmpv) and drag the seek bar before pressing Play (or press Previous while idle at index 0 at `playback_controller.dart:612`). `PlaybackController.seek()` arms lazy resume, then unconditionally calls `await engine.seek(position)`, which invokes `mpv_audio_kit`'s `Player.seek()` (`_commandChecked(['seek', ...])`) and throws `MpvCommandException` when no file is loaded.
- **Expected vs Actual**: Expected idle seeking to update the armed resume position and emit on `seekStream` without error. Actual: `engine.seek()` throws an unhandled `MpvCommandException` and `_seekCtrl.add(position)` is skipped, so `SessionSaver` never persists the new position and `MediaSessionController` never updates the timeline.
- **Suggested fix**: Skip calling `engine.seek()` when `_currentState == PlaybackState.idle` (or `_openedUri == null`) and still emit on `_seekCtrl` after updating `_currentPosition` and `armResume`.

### 5. `skipPrevious()` at index 0 during a fade cancels the fade timer and leaves fade gain stuck below unity
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback_controller.dart:608-610`
```dart
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    if (prev == null) {
```
- **Scenario**: With default `FadeProfile.smooth` (450ms start fade-in), start Track 0 and press Previous within 450ms (`_currentPosition <= 3s`, `repeatMode != RepeatMode.all`), or press Previous at index 0 during a `pause()` fade-out. `queue.previous()` returns `null`, `beginTransition()` increments generation and cancels `_fadeTimer`, and lines 610–614 seek to `Duration.zero` and return early without restoring fade gain.
- **Expected vs Actual**: Expected Track 0 to restart at full (unity) fade gain. Actual: `_currentFadeGain` (and `MpvAudioEngine._fadeGain`) stays permanently stuck at whatever attenuated value (`0.0..0.9`) it held when cancelled until the next track switch or pause/play transition.
- **Suggested fix**: Check `if (prev == null)` before calling `_fadeHandler.beginTransition()`, or restore unity fade gain (or resume fade-in) before returning in the `prev == null` branch.

### 6. Rapid `skipNext()` followed by `skipPrevious()` fails to go back because `_currentPosition` is never reset on track switches
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback_controller.dart:598-600`
```dart
    if (_currentPosition > const Duration(seconds: 3)) {
      _currentPosition = Duration.zero;
      await engine.seek(Duration.zero);
```
- **Scenario**: Listen past 0:03 of Track 1, press Next (`skipNext()`), and immediately press Previous (`skipPrevious()`) during the 390ms `FadeProfile.smooth` switch fade-out/gap (or before libmpv emits `time-pos = 0`). Neither `skipNext()`, `playTrack()`, `playQueue()`, `_switchTrackInternal()`, `_stopInternal()`, nor `_autoAdvance()` resets `_currentPosition`.
- **Expected vs Actual**: Expected Previous right after Next to return to Track 1 and supersede the in-flight switch to Track 2. Actual: `skipPrevious()` sees stale `_currentPosition > 3s`, calls `engine.seek(Duration.zero)` on the outgoing track without calling `beginTransition()`, and the in-flight `skipNext()` completes and opens Track 2 anyway.
- **Suggested fix**: Reset `_currentPosition = Duration.zero` synchronously whenever changing tracks (`skipNext`, `playTrack`, `playQueue`, `playShuffled`, `stop`, and `_autoAdvance`).

### 7. Removing the current track while paused or idle unexpectedly auto-plays the surviving neighbor
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback/playback_queue_operations.dart:266-268`
```dart
    await fadeHandler.enqueueTransition(() async {
      if (nextSource != null) {
        await switchTrackInternal(nextSource, gen, profile);
```
- **Scenario**: Pause playback on Track 2 (or launch into a restored idle session on Track 2) in `[Track 1, Track 2, Track 3]` and remove Track 2 from the queue (`removeFromQueue` / `removeEntryFromQueue` / Delete key). `wasCurrent` is `true`, and `removeEntriesFromQueue` unconditionally invokes `switchTrackInternal(nextSource, gen, profile)`, which calls `engine.open(nextSource, autoPlay: true)`. If the removed entry was the last track, `PlaybackQueue.removeByIds` (`playback_queue.dart:157-165`) also moves the cursor backward to already-played Track 1 and auto-plays it.
- **Expected vs Actual**: Expected removing the current track while paused or idle to keep playback paused/idle (and removing the last track to stop rather than auto-playing an earlier track). Actual: Audio immediately starts playing the replacement entry.
- **Suggested fix**: Preserve the prior playing/paused/idle state when replacing a removed current entry (opening with `autoPlay: false` or staying idle if playback was not actively playing) and stop instead of auto-playing an earlier entry when removing the final track.

### 8. Switching between consecutive duplicate tracks suppresses `currentStream`, desynchronizing Queue UI, `PlayRecorder`, `SessionSaver`, and SMTC
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback_controller.dart:858-860` (also `lib/features/history/play_recorder.dart:172`)
```dart
  void _emitCurrent(AudioSource? source) {
    if (_lastEmittedUri == source?.uri && source != null) return;
    _lastEmittedUri = source?.uri;
```
- **Scenario**: Add the same song twice consecutively (`[songA (#0), songA (#1)]`) and advance from `#0` to `#1` via `skipNext()`, `playTrack(1)`, or natural completion. `_emitCurrent` deduplicates by URI instead of `QueueEntry.id` and skips emitting on `_currentCtrl`; none of those paths emit `queueChangeStream` either. Additionally, `PlayRecorder._onCurrentTrackChanged` checks `source.uri != _session!.source.uri` (`play_recorder.dart:172`), and `_playOrResumeInternal` checks `_openedUri == source.uri` (`playback_controller.dart:364`).
- **Expected vs Actual**: Expected moving to entry `#1` to notify subscribers so the Queue highlights `#1`, `SessionSaver` updates `currentIndex`/`currentEntryId`, SMTC resets timeline, and `PlayRecorder` starts a fresh play event. Actual: Queue UI stays highlighting `#0`, `SessionSaver` retains the old `currentEntryId`/`currentIndex`, SMTC timeline does not reset, and manual skip merges both entries into one `PlayRecorder` session.
- **Suggested fix**: Track and deduplicate current-track emissions (and `_openedUri` resume matching) by `QueueEntry.id` alongside URI, or emit unconditionally on explicit track transitions.

### 9. `_autoAdvance()` lacks `try/catch` around `engine.open()`, and `_isAdvancing` swallows immediate fatal errors on the next track
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback_controller.dart:848-850` (also `lib/audio/playback_controller.dart:709-710, 824`)
```dart
        await engine.open(next, autoPlay: true, continuingGapless: true);
        if (_fadeHandler.isStale(gen)) return;
        _emitCurrent(next);
```
- **Scenario**: (a) Track 1 completes (or errors) and `_autoAdvance()` calls `await engine.open(next, ...)`; if `engine.open()` throws, `_autoAdvance()` has no `try/catch`, so the unawaited call from `_onPlaybackState` (line 694) or `_onError` (line 727) rejects as an unhandled exception without invoking `_onError` or skipping the broken track. (b) When Track 1 fails with a fatal error and `_autoAdvance()` opens a second missing file via `MpvAudioEngine.open()` (which awaits both `player.open(play: false)` and `player.play()`), an `EndFileError` emitted for Track 2 before those awaits settle enters `_onError` while `_isAdvancing == true` and is silently dropped at line 710.
- **Expected vs Actual**: Expected consecutive broken tracks during auto-advance to be caught, counted toward `_consecutiveFatalErrors`, and skipped until a playable track loads or the 3-error limit stops playback. Actual: Playback stalls on the broken track in `completed`/`error` state.
- **Suggested fix**: Wrap `engine.open()` inside `_autoAdvance()` with the same error handling as `_switchTrackInternal()` and release `_isAdvancing` (or scope it by track/generation) before awaiting the newly opened track's engine calls.

### 10. Concurrent or idle `preloadNext()` calls corrupt `MpvAudioEngine`'s playlist mirror and preload stale/failing entries
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/mpv_audio_engine.dart:552-554` (also `lib/audio/playback/playback_gapless_preloader.dart:31`)
```dart
        await p.add(mpv.Media(next.uri));
      }
      _preloadedUri = next.uri;
```
- **Scenario**: (a) Two rapid `playNext` calls (or `setStopAfterCurrent(true)` racing an in-flight `unawaited(_preloader.preloadNext())`) run concurrently because `preloadNext()` is unserialized: both calls see `_preloadedUri == null` and invoke `p.add(...)`, leaving `[Current, Stale, Wanted]` in mpv so EOF plays the stale track, or an older `preloadNext(X)` finishes after `preloadNext(null)` and re-enables prefetch while Stop-After-Current is armed. (b) Toggling shuffle, cycling repeat, or editing the queue while idle (after session restore, before pressing Play) calls `p.add(next)` on an empty mpv playlist (placing `next` at index 0 while `_lastMpvPlaylistIndex == 0`), causing subsequent `p.replace(1, ...)` or `p.remove(1)` calls to fail with `RangeError`.
- **Expected vs Actual**: Expected preload requests to serialize latest-wins and never mutate mpv's playlist while no current track is loaded. Actual: Concurrent preloads can append duplicate/stale entries or override Stop-After-Current, and idle queue edits corrupt `_preloadedUri` and trigger non-fatal preload errors.
- **Suggested fix**: Serialize `preloadNext()` calls (latest-wins) and return early without calling `p.add`/`p.replace` whenever no track is currently open (`_currentUri == null`).

### 11. `MpvAudioEngine` mutates cached device, exclusive-mode, and DSP fields before native calls succeed
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/mpv_audio_engine.dart:710-712` (also lines `700-705`, `722-723`, `796-804`, `812-822`)
```dart
    _exclusiveMode = enabled;
    // player.setAudioExclusive()  →  mpv property `audio-exclusive`
    await _player!.setAudioExclusive(enabled);
```
- **Scenario**: Enable WASAPI Exclusive Mode in Settings while another app holds the device, or call `selectDevice(id)` for a device mpv fails to open. `MpvAudioEngine` writes `_exclusiveMode = true` (or overwrites `_selectedDeviceId` and `_currentDevice`) before awaiting `_player!`; when the native call throws, `AudioSettingsApplier` catches the exception and leaves `SettingsStore` unchanged, but `MpvAudioEngine`'s cached getters retain the failed values.
- **Expected vs Actual**: Expected failed engine configuration calls to leave `isExclusiveMode`, `currentDevice`, `isEqEnabled`, and ReplayGain getters reflecting actual engine state. Actual: Signal Path and Diagnostics report Exclusive Mode as active after failure, and a failed `selectDevice` permanently breaks `_selectedDeviceId` filtering for `audioDevice` and device-loss detection.
- **Suggested fix**: Only commit `_exclusiveMode`, `_selectedDeviceId`/`_currentDevice`, `_eqEnabled`, and ReplayGain cached fields after the corresponding `_player!` call succeeds.

### 12. `PlayRecorder.dispose()` does not await final DB writes, and `_markCounted` omits `onHistoryRecorded` after heartbeats
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/history/play_recorder.dart:507-509` (also `lib/features/history/play_recorder.dart:413-419, 480, 494`)
```dart
    _thresholdTimer?.cancel();
    _heartbeatTimer?.cancel();
    _endSession(endedReason: 'stopped');
```
- **Scenario**: (a) Quit the app mid-track: `AppShutdownCoordinator.shutdown()` awaits `playRecorder.dispose()` before destroying the window, but `_endSession()` fires `unawaited(updateOp())` and `unawaited(repository.insertPlayEvent(...))`, so `dispose()` returns before the SQLite write runs—risking lost `>= 5s` uncounted rows, rows left with `ended_reason = NULL` (misclassified as `'interrupted'` on next launch), and `onHistoryRecorded` firing after dispose. (b) Listen past 50% of any song longer than 60s: the 30s heartbeat inserts the row first (`sess.playEventId != null`), so `_markCounted` takes the update branch at lines 407–425 which omits `onHistoryRecorded?.call()` (present only in the fresh-insert branch at line 438).
- **Expected vs Actual**: Expected `dispose()` to flush and await the closing DB write before returning, and smart playlists/listeners to be notified as soon as any track crosses the counted threshold. Actual: Shutdown races the unawaited DB write, and songs `> 60s` do not trigger `onHistoryRecorded` when counted until the song ends.
- **Suggested fix**: Return and await the persistence `Future` from `_endSession` inside `dispose()`, guard `onHistoryRecorded` against `_disposed`, and invoke `onHistoryRecorded` in `_markCounted`'s update branch as well.

### 13. `SessionSaver.dispose()` sets `_disposed = true` before calling `saveSnapshot()`, making the final save dead code
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/session/session_saver.dart:208-210` (also line `190`)
```dart
    if (_disposed) return;
    _disposed = true;
    saveSnapshot(debounce: false);
```
- **Scenario**: Call `sessionSaver.dispose()` (for example in `AestheticyApp.dispose()` or any caller relying on `SessionSaver.dispose()`'s contract "writes final snapshot to disk" without separately calling `saveSnapshotSync()`). Line 209 sets `_disposed = true`, and line 210 calls `saveSnapshot(debounce: false)`, which immediately returns on line 190 (`if (_disposed) return;`).
- **Expected vs Actual**: Expected `dispose()` to persist the final session snapshot before cancelling subscriptions. Actual: No snapshot is written during `dispose()`.
- **Suggested fix**: Call `saveSnapshot(debounce: false)` (or `saveSnapshotSync()`) before setting `_disposed = true` in `SessionSaver.dispose()`.

### 14. Rewinding to 0:00 via `skipPrevious()` (> 3s) is ignored by `SessionSaver`
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/session/session_saver.dart:86-88` (also `lib/audio/playback_controller.dart:598-601`)
```dart
    if (pos == Duration.zero &&
        currentTrack != null &&
        _lastPositionUri == currentTrack.uri &&
```
- **Scenario**: Play Track A to 1:30 (`_lastPosition = 1:30`), press Previous (`skipPrevious()`) to restart Track A at 0:00, then pause or quit before advancing further. Because `PlaybackController.skipPrevious()` calls `engine.seek(Duration.zero)` directly without emitting on `_seekCtrl`, `SessionSaver` only sees `positionStream(Duration.zero)`, which `_onPosition` discards on lines 86–92, and `_buildSessionSnapshot` retains `_lastPosition = 1:30`.
- **Expected vs Actual**: Expected restarting the track to 0:00 via Previous to persist `positionMs = 0`. Actual: `session.json` keeps `positionMs = 90000` and resumes at 1:30 on next launch.
- **Suggested fix**: Emit `Duration.zero` on `_seekCtrl` (or call `seek(Duration.zero)`) from `PlaybackController.skipPrevious()` when rewinding the current track.

### 15. `PlaybackQueue.clearUpcoming()` silently disables shuffle, and `move()` reorders are discarded on Shuffle toggle
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback_queue.dart:319-321` (also `lib/audio/playback_queue.dart:212-214, 424, 467`)
```dart
    _entries.addAll(keptEntries);
    _shuffled = false;
    _order = List<int>.generate(_entries.length, (i) => i);
```
- **Scenario**: (a) Enable Shuffle on a 5-track queue at index 1 and click "Clear upcoming": `clearUpcoming()` sets `_shuffled = false` (whereas clicking it on the last track returns early at line 311 and leaves `_shuffled = true`). (b) With Shuffle OFF, reorder upcoming tracks via drag-and-drop or "Play next" (`move()` only mutates `_order`, not `_entries`), then toggle Shuffle ON and back OFF: `_rebuildOrder` regenerates `_order` from `_entries`, discarding all manual reorders. (c) Toggling Shuffle ON after playing tracks 0..2 sets `_orderIndex = 0` and shuffles already-played "Earlier" rows back into the upcoming queue.
- **Expected vs Actual**: Expected `clearUpcoming()` to preserve the shuffle toggle state, manual non-shuffled reorders to survive toggling Shuffle on/off, and already-played earlier rows not to be silently re-queued unless expected. Actual: Shuffle unexpectedly turns off on `clearUpcoming()`, and manual reorders vanish when unshuffling.
- **Suggested fix**: Preserve `_shuffled` in `clearUpcoming()`, mirror non-shuffled `move()` edits into `_entries`, and keep already-played entries before the cursor when enabling shuffle.

### 16. `pauseImmediately()` on device loss races with an in-flight `MpvAudioEngine.open()` and can resume playback
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/audio/mpv_audio_engine.dart:443-445` (also `lib/audio/playback_controller.dart:495-500`)
```dart
      if (_currentUri == source.uri) {
        await player.play();
      }
```
- **Scenario**: While opening Track A from idle/paused, `MpvAudioEngine.open()` awaits `player.open(A, play: false)`. Before it resolves, the selected audio device disconnects and `PlaybackController.pauseImmediately()` runs outside `_fadeHandler.enqueueTransition`, calls `engine.pause()`, and leaves `_currentUri` unchanged. When `player.open()` finishes, `_currentUri == source.uri` is still true and `MpvAudioEngine.open()` calls `player.play()`, unpausing right after device loss.
- **Expected vs Actual**: Expected `pauseImmediately()` to guarantee playback stays paused even if a track open is in flight. Actual: The in-flight `open()` calls `player.play()` after `pauseImmediately()` already paused the engine.
- **Suggested fix**: Track an open/transport generation counter inside `MpvAudioEngine` that `pause()` and `stop()` bump so an in-flight `open()` skips calling `player.play()` once superseded.

### 17. Volume, fade gain, EQ, and ReplayGain clamps do not guard against `NaN`
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/ui/shell/volume_hud.dart:132-134` (also `lib/audio/mpv_audio_engine.dart:492-507, 734, 743, 812`, `lib/ui/settings/app_settings.dart:284-287`)
```dart
  final clamped = (currentVolume + delta).clamp(0.0, 1.0);
  final rounded = (clamped * 100).round() / 100.0;
  engine.setVolume(rounded);
```
- **Scenario**: In Dart, `double.nan.clamp(min, max)` returns `double.nan` and comparisons `NaN < min` / `NaN > max` are both `false`. If `double.nan` reaches `AppSettings(...)` constructor, `adjustVolumeByStep`, `setVolumeDirect`, `VolumeHudController.percent`, `MpvAudioEngine.setVolume`/`setFadeGain`/`setEqGains`/`setPreamp`/`setReplayGainPreamp`, or `AudioSettingsApplier`, `.round()` throws `UnsupportedError` or `NaN` is passed directly into libmpv and stored in cached engine state.
- **Expected vs Actual**: Expected non-finite inputs (`NaN`) to fall back to a safe finite boundary value (`0.0` or `1.0`). Actual: `NaN` bypasses `.clamp()` and crashes `.round()` or poisons engine volume/DSP state.
- **Suggested fix**: Reject or normalize `!value.isFinite` (especially `value.isNaN`) to safe defaults before clamping in `AppSettings`, volume HUD helpers, `AudioSettingsApplier`, `PlaybackFadeHandler`, and `MpvAudioEngine`.

### 18. `restoreSession()` default file-existence checker mishandles Windows UNC paths and `file://` URIs
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/features/session/session_restorer.dart:62-64`
```dart
          if (!path.startsWith('/') &&
              !path.contains(':\\') &&
              !path.contains(':/')) {
```
- **Scenario**: (a) Restore a session containing a missing track on a Windows UNC network share (`\\NAS\Music\missing.flac`): it starts with `\\`, contains neither `:\` nor `:/`, so `checker` assumes it is a non-filesystem URI and returns `true` without checking disk. (b) Restore a session containing a `file:///C:/Music/song.flac` URI: it matches `:/` and is passed verbatim to `File(path).existsSync()`, which returns `false` on Windows without converting via `Uri.parse(path).toFilePath()`.
- **Expected vs Actual**: Expected missing UNC files to be dropped and valid `file://` URIs to be restored. Actual: Missing UNC files are kept in the queue, while valid `file://` URIs are dropped.
- **Suggested fix**: Recognize `\\` UNC paths as filesystem paths, convert `file://` URIs with `Uri.parse(path).toFilePath()`, and use async `File(...).exists()` instead of `existsSync()`.

### 19. `MpvAudioEngine` error filter misclassifies fatal audio errors on paths containing `.lrc` or `subtitles`
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/audio/mpv_audio_engine.dart:250-252`
```dart
      final isLyricsOrSubError = msg.toLowerCase().contains('.lrc') ||
          msg.toLowerCase().contains('external file') ||
          msg.toLowerCase().contains('subtitles') ||
```
- **Scenario**: Attempt to play a missing or corrupt audio file located in a path whose name includes `.lrc`, `subtitles`, or `external file` (e.g. `C:\Music\subtitles\track.flac`). libmpv emits an `mpv.EndFileError`, which hits `isLyricsOrSubError` before the `switch (e)` on line 266 and is downgraded to `isFatal: false` ("Lyrics file failed to load").
- **Expected vs Actual**: Expected `mpv.EndFileError` on an audio file to remain fatal so `PlaybackController` skips to the next track. Actual: Playback stalls on the unplayable file because the error is reported as a non-fatal lyrics warning.
- **Suggested fix**: Only apply the `isLyricsOrSubError` downgrade to `mpv.LogError` (never to `mpv.EndFileError`).

### 20. `SmtcMediaSession` permanently disables itself after any single transient WinRT error
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/platform/windows/smtc_media_session.dart:157-159` (also lines `85, 115-118, 124, 133-136, 145, 148-156`)
```dart
    } catch (error, stackTrace) {
      _available = false;
      AppLogger.instance.warning('SMTC', 'Failed to update timeline: $error', error, stackTrace);
```
- **Scenario**: During playback or a track switch (including when `setTimeline` passes an unclamped `positionMs > endTimeMs` while `duration` is still `0`), a single WinRT call to `updateTimeline`, `updateMetadata`, or `setPlaybackStatus` throws a transient exception. `_available` is set to `false`, and lines 85/124/145 short-circuit all subsequent SMTC calls until Media Controls are toggled off and on in Settings.
- **Expected vs Actual**: Expected transient SMTC update errors to be logged without permanently killing OS media controls, and timeline positions to be clamped within `[0, duration]`. Actual: One transient error permanently freezes Windows SMTC metadata, status, and timeline for the rest of the app run.
- **Suggested fix**: Clamp `positionMs` to `[0, endTimeMs]` in `setTimeline` and do not permanently latch `_available = false` on individual metadata/status/timeline update failures (or retry/recover on subsequent updates).

### 21. `MpvAudioEngine` grows mpv's internal playlist unboundedly during gapless playback and lacks `_disposed` guards
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/audio/mpv_audio_engine.dart:299-301` (also lines `434, 475, 497, 670-672`)
```dart
      if (playlist.index >= 0 && playlist.index > _lastMpvPlaylistIndex) {
        _lastMpvPlaylistIndex = playlist.index;
        // The preloaded entry has been consumed: it is the current one now.
```
- **Scenario**: (a) Leave gapless playback running continuously (e.g. Repeat All or Repeat One for hours): every track transition increments `_lastMpvPlaylistIndex` and appends a new entry via `p.add()`, never removing consumed entries `0.._lastMpvPlaylistIndex - 1`, so mpv's playlist and every `p.stream.playlist` snapshot grow without bound. (b) If `dispose()` executes while `refreshDevices()` is awaiting `getRawPropertyNode`, or if `stop()`/`setVolume()` is invoked post-dispose, `_devicesCtrl.add()`/`_streamInfoCtrl.add()` throws `StateError` on closed controllers or `_player!` throws a null-check error.
- **Expected vs Actual**: Expected consumed mpv playlist entries to be pruned and post-dispose async callbacks/calls to no-op cleanly. Actual: mpv playlist memory grows indefinitely across gapless transitions and post-dispose operations can throw.
- **Suggested fix**: Remove consumed playlist entries behind the active index (adjusting `_lastMpvPlaylistIndex` accordingly) and add a `_disposed` guard before every `_player!` access and `StreamController.add()` call.

### 22. `PlayRecorder` never retries persistence for a track after a single transient DB insert failure
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/features/history/play_recorder.dart:349-351` (also lines `338, 407-412, 457-465`)
```dart
        }).catchError((Object e, StackTrace st) {
          logger?.error('PlayRecorder', 'Failed to insert heartbeat row: $e', e, st);
          return -1;
```
- **Scenario**: During a 4-minute track, the 30-second heartbeat calls `repository.insertPlayEvent(event)` and encounters a transient SQLite lock/failure. `sess.insertFuture` resolves to `-1` and stays non-null; subsequent heartbeats, `_markCounted` (at 50%), and `_endSession` (at completion) all see `sess.insertFuture != null`, await it, get `-1`, fail `if (id != null && id > 0)`, and skip inserting.
- **Expected vs Actual**: Expected a transient heartbeat insert error to allow `_markCounted` or `_endSession` to retry inserting the completed play event. Actual: The entire track's play history is permanently dropped.
- **Suggested fix**: Clear `sess.insertFuture = null` in the insert error handler (when `id <= 0`) so subsequent heartbeats, `_markCounted`, or `_endSession` can retry insertion.

### 23. `PlaybackQueueOperations.playQueue([])` clears the queue without notifying `queueChangeStream` or cancelling preload
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/audio/playback/playback_queue_operations.dart:86-88`
```dart
    if (sources.isEmpty) {
      queue.clear();
      playSourceTracker.reset();
```
- **Scenario**: Call `controller.playQueue(const [])` (or `controller.playShuffled(const [])`, which delegates to `playQueue(const [])`) while a queue is loaded. Unlike `clearQueue()` (lines 146–158), `playQueue([])` clears `queue` and stops playback without calling `notifyQueueChanged()` or `preloader.preloadNext()`.
- **Expected vs Actual**: Expected `playQueue([])` to notify queue UI/session listeners and clear any preloaded next entry, consistent with `clearQueue()`. Actual: `queueChangeStream` does not fire (so `QueueContent` and `SessionSaver` can miss the empty-queue transition if `currentStream` was already `null`) and `preloader.preloadNext()` is not called.
- **Suggested fix**: Call `notifyQueueChanged()` and `preloader.preloadNext()` in `playQueue()`'s empty-sources branch (or delegate directly to `clearQueue()`).

### 24. App shutdown never calls `MediaSessionService.dispose()`, `MpvAudioEngine.dispose()`, or `PlaybackController.dispose()`, and `AppBootstrap` leaks `errorStream` subscription
- **Severity**: S4
- **Status**: CONFIRMED
- **Location**: `lib/features/integration/app_shutdown.dart:89-91` (also `lib/app/app_bootstrap.dart:143-145`, `lib/app/aestheticy_app.dart:742-747`)
```dart
      _runStep('Step 4 (media session disable)', () async {
        if (mediaSessionService != null) {
          await mediaSessionService!.disable();
```
- **Scenario**: On normal app exit (`TrayWindowController._quitApp` -> `AppShutdownCoordinator.shutdown()` -> `windowService.destroy()`), `AppShutdownCoordinator` calls `mediaSessionService.disable()` but never calls `mediaSessionService.dispose()` (so `SmtcMediaSession`'s `_buttonSub` and native SMTC object are never disposed), never disposes `PlaybackController` or `MpvAudioEngine` (and `AestheticyApp.dispose()` skips them when created in `AppBootstrap`), and `AppBootstrap.initialize()` registers `controller.errorStream.listen(...)` without storing or cancelling the subscription.
- **Expected vs Actual**: Expected orderly shutdown to cancel all subscriptions and dispose native SMTC and libmpv handles before process termination. Actual: Native SMTC/libmpv handles and the bootstrap error subscription rely on OS process teardown.
- **Suggested fix**: Dispose `MediaSessionController`/`MediaSessionService`, `PlaybackController`, and `AudioEngine` (and cancel the bootstrap `errorStream` subscription) during `AppShutdownCoordinator.shutdown()`.

### 25. `MediaSessionController._onMediaButton` does not catch async transport rejections, and UI mute helpers never clear `engine.setMuted`
- **Severity**: S4
- **Status**: CONFIRMED
- **Location**: `lib/features/integration/media_session_controller.dart:115-117` (also `lib/ui/shell/volume_hud.dart:131-136`)
```dart
    try {
      switch (button) {
        case MediaButton.play:
```
- **Scenario**: (a) An OS media button triggers `playbackController.play()`/`pause()`/`skipNext()`/`skipPrevious()`/`stop()` inside `_onMediaButton`; because those methods return `Future<void>` and are neither awaited nor `.catchError`-wrapped, any async rejection bypasses the synchronous `try/catch` and escapes as an unhandled zone error. (b) All user volume/mute helpers (`adjustVolumeByStep`, `setVolumeDirect`, `toggleVolumeMute`) operate solely on software volume `0.0..1.0` without calling `engine.setMuted(false)`, so if `engine.setMuted(true)` was set (e.g. via Audio Lab), adjusting volume or unmuting leaves mpv muted.
- **Expected vs Actual**: Expected media-button transport failures to be caught and logged like synchronous errors, and unmuting/raising volume to ensure mpv's mute flag is cleared. Actual: Async rejections escape `_onMediaButton`, and mpv's mute property stays `true`.
- **Suggested fix**: Handle returned futures in `_onMediaButton` with `.catchError(...)` logging, and call `engine.setMuted(false)` when setting a positive volume in `adjustVolumeByStep`, `setVolumeDirect`, and `toggleVolumeMute`.

---

## Verified-OK

1. **Zero writes to user audio files**: Grepped all `lib/` Dart files for write/append/rename/copy/delete APIs and inspected `lib/audio/**` and `lib/library/tag_reader.dart`. Audio files are only read via `audio_metadata_reader`'s `readMetadata` and passed to `mpv.Media`; all write APIs remain inside app-support/app-cache or explicit user-selected exports, enforced by `test/architecture/no_user_file_writes_test.dart`.
2. **Transient tracks never record play history and never persist to `session.json`**: Traced `OpenFilesHandler._buildTransientSource` (`kTransientExtraKey: 'true'`) -> `PlayRecorder._startSession` early return (`play_recorder.dart:234`), `SessionSaver._buildSessionSnapshot` filter (`session_saver.dart:141`), and defense-in-depth filtering in `restoreSession` (`session_restorer.dart:92`).
3. **Session restore never auto-plays and preserves exact shuffled order and entry IDs**: Traced `AppBootstrap.initialize` -> `restoreSession` -> `PlaybackController.restoreQueueSnapshot` -> `PlaybackQueue.restoreSnapshot` (`playback_queue.dart:275-296`) and `armResume`. `engine.open()` is never called during restore, `_order` preserves the exact saved order without re-shuffling, and `_nextEntryId` advances past all restored IDs to prevent collisions.
4. **Fatal error skipping is bounded and resets on real playback**: Traced `PlaybackController._onError` (`playback_controller.dart:712-725`) stopping playback once `_consecutiveFatalErrors > queue.length || _consecutiveFatalErrors >= 3`, and resetting `_consecutiveFatalErrors = 0` on `positionStream` emitting `pos > Duration.zero` (`playback_controller.dart:163`) and on manual transport actions.
5. **Output device loss pauses immediately without fade and reconnect never auto-resumes**: Traced `MpvAudioEngine._updateDevices` (`mpv_audio_engine.dart:613-651`) ignoring `AudioDevice.auto`, emitting on `deviceLossStream` only on present-to-absent transitions for explicitly selected devices, silently re-binding via `setAudioDevice` on reconnect without calling `play()`, and `PlaybackController._onDeviceLost` honoring `pauseOnDeviceLoss`.
6. **Play-count threshold math and pause/seek isolation**: Traced `PlayRecorder._checkThresholdInternal` (`play_recorder.dart:268-282`) and `_PlaybackSession.currentListenedMs` (`play_recorder.dart:32-52`). Tracks `< 30s` are never counted, threshold is `min(dur ~/ 2, 240000)`, paused intervals and seeks do not inflate accumulated listening time, and uncounted listens `< 5s` are discarded.
7. **Crash-interrupted `play_events` close cleanly on next startup**: Traced `AppBootstrap.initialize` (`app_bootstrap.dart:264`) invoking `repository.closeInterruptedPlayEvents()` before creating `PlayRecorder`, and `SqliteHistoryStore.closeInterruptedPlayEvents` (`sqlite_history_store.dart:157-167`) marking `ended_reason IS NULL` rows as `'interrupted'` while preserving the last heartbeat `listened_ms`.
8. **Stop-after-current entry identity scoping and non-persistence**: Traced `PlaybackController.isStopAfterCurrentArmed` (`playback_controller.dart:233-234`), `_clearStopAfterIfNeeded` across skips/queue edits/stops, `RepeatMode.one` override in `_autoAdvance` (`playback_controller.dart:801-808`), and verified `SavedSession.toJson()` never persists stop-after state.
9. **Sleep inhibitor acquire/release pairing and Win32 flags**: Traced `SleepController._evaluateState` (`sleep_controller.dart:32-51`) avoiding double acquire/release, reacting live to `preventSleepWhilePlaying`, releasing on pause/stop/dispose, `Win32SleepInhibitor` (`win32_sleep_inhibitor.dart:42, 69`) using `ES_CONTINUOUS | ES_SYSTEM_REQUIRED` on acquire and `ES_CONTINUOUS` on release, and `AppShutdownCoordinator.shutdown()` unconditionally releasing on exit.
10. **In-scope tests are clock-injected (no date-dependent failures) and pass cleanly**: Audited all `DateTime` usages across in-scope tests (`play_recorder_test.dart`, `media_session_controller_test.dart`, `g4_session_restore_test.dart`, `stop_after_current_test.dart`, `open_files_and_transient_test.dart`, `play_event_hardening_test.dart`, `play_events_test.dart`): every test either injects a fake `clock` or passes explicit query ranges, `flutter analyze` passed with 0 issues, and all 195 in-scope tests passed.
