# ADR 0011: Loopback Socket + File Lock Single Instance & Transient Open-With Handling

- **Status:** Accepted
- **Context:** Aestheticy needed single-instance enforcement with secondary argument forwarding, Explorer/CLI "Open with" support (`replaceQueueAndPlay` / `addToQueue`), transient playback for audio files outside the configured library, and per-user Windows autostart without adding new third-party packages.
- **Decision:**
  - **File Lock + Loopback IPC (`LocalSingleInstanceService`) instead of a package:**
    - Primary ownership is decided exclusively by holding a non-blocking OS lock (`RandomAccessFile.lockSync(FileLock.exclusive)`) on `<appSupport>/Aestheticy/instance.lock` for the lifetime of the process.
    - The primary binds `ServerSocket.bind(InternetAddress.loopbackIPv4, 0)` and atomically writes `<appSupport>/Aestheticy/instance.json` (`{pid, port, token}` with a 128-bit `Random.secure()` token).
    - Secondary launches poll `instance.json` for up to 3 seconds (every 100 ms) so a concurrently starting primary is handled race-safely, send a single bounded JSON line (`<= 64 KB`) over loopback, await `"ok"` (2 s timeout), and `exit(0)`. If the lock becomes free (dead/stale primary), the secondary takes over cleanly; otherwise it exits quietly without error dialogs.
    - The server rejects non-loopback peers, invalid tokens (constant-time comparison), oversized/malformed payloads, and slow clients (2 s timeout), logging every connection failure via `AppLogger` without executing anything from the payload.
    - Why no package: avoids native C++/Win32 WM_COPYDATA/mutex plugin maintenance, adds zero dependencies to `pubspec.yaml`, stays pure `dart:io` so unit tests run deterministically in temp directories, and keeps `flutter test` completely isolated via injectable `SingleInstanceService`.
  - **Transient Track UI & Session Handling:**
    - Audio files matching an existing library track (`LibraryRepository.findTrackByPath` with canonical path normalization) reuse that library `Track`; non-library files become transient `AudioSource`s (`extras['isTransient'] = 'true'`) read via `TagReader` without inserting into `library.db` or writing cover/audio files.
    - `PlayRecorder` skips transient sources (zero `play_events`), and `SessionSaver` / `restoreSession` drop transient entries (recomputing cursor/position for surviving library tracks) because transient tracks are ephemeral Explorer launches and dropping them prevents external files from re-appearing unexpectedly on later launches.
    - Existing player/queue controls (`NowPlayingMetadataArea`, `FullScreenFavoriteButton`, `PlayerFavoriteButton`, `QueueFavoriteButton`, `QueueRowMenu`) disable favorite, rating, and add-to-playlist controls for transient tracks with the localized `"Not in your library"` tooltip, and hide album/artist library navigation links.
  - **Windows Login Autostart (`WindowsStartupService`):**
    - Isolated under `lib/platform/windows/` behind `StartupService` and `StartupSettingsController`, running `reg.exe` via an injectable `ProcessRunner` against `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` (`"Aestheticy"` = `"<exe>" --minimized`) and hard-blocked (`isSupported == false`) in debug mode.
- **Consequences:**
  - Zero new package dependencies; full unit/widget/protocol test coverage using temp directories, loopback sockets, and fake `ProcessRunner`.
  - Cold-start file arguments wait until after the first frame and library cache readiness so startup never blocks, and `--minimized` skips the launch intro while honoring tray vs. taskbar minimize behavior.

## Addendum (FIX1): Pre-Listener Buffering, Coalescing Window & Standalone Fallback

- **Pre-listener buffering (`LocalSingleInstanceService`):**
  - `incomingArgs` stays a broadcast `Stream<List<String>>`, but incoming batches received before the first listener attaches are buffered in FIFO order up to `200` batches / `2000` total paths (`maxBufferedBatches` / `maxBufferedPaths`). Overflow drops the oldest batch(es) with a `warn` log entry, and `onListen` flushes pending batches in order on a microtask before transitioning to live broadcast delivery.
- **App-layer coalescing (`OpenFilesCoalescer` in `lib/app/open_files_coalescer.dart`):**
  - Windows Explorer launches one process per selected file for "Open with". `AestheticyApp` feeds both cold-start `initialOpenFilePaths` and forwarded `incomingArgs` batches into `OpenFilesCoalescer`, which collects paths inside a sliding `700 ms` quiet window bounded by a `3 s` hard maximum from the first item in the window.
  - At flush time, paths are deduplicated by `FilePathUtils.canonicalKey`, sorted in deterministic natural path order (`SortKey.compare(..., ignoreLeadingArticles: false)`), delivered to `OpenFilesHandler.openPaths` once via a serialized async chain (preventing overlapping `openPaths` calls), and `showAndBringToFront` runs at most once per burst when at least one forwarded launch arrived. Existing `openFilesBehavior` (`replaceQueueAndPlay` / `addToQueue`) semantics remain unchanged.
- **Standalone fallback (`SingleInstanceStandalone`):**
  - If anything throws inside `_becomePrimary` after acquiring `instance.lock` (e.g. `ServerSocket.bind` or atomic `instance.json` write), `LocalSingleInstanceService` closes any opened socket, deletes partial `instance.json`, unlocks and closes `instance.lock`, logs the error, and returns `SingleInstanceStandalone` instead of throwing.
  - `main.dart` wraps `acquireOrForward` in `try/catch` and treats `SingleInstanceStandalone` like `SingleInstancePrimary` so startup never aborts into a windowless background process.
