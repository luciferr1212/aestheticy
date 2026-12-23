# Aestheticy

A native Windows desktop music player built with Flutter.  
Calm, minimal, and beautiful — by mido.

## Status

Phase 1–4 active: audio core, SQLite library, liquid-glass UI foundation ([docs/ui.md](docs/ui.md)), synced lyrics, queue, mini player, localization (English & Arabic RTL), and settings management.

## Highlights

- **Home & Discovery**: Calm 3-element Home screen (`HomeView`, `HomeController`) as the default landing view when folders exist, featuring a live time-of-day greeting (`en`/`ar`), Now Playing / Resume Last Session hero card, a "Continue listening" recent albums shelf, and one daily rotating row (`Recently added`, `Forgotten favorites`, `On this day`, or `Most played this month`).
- **Handwritten Welcome Intro**: Once-per-launch welcome animation (`IntroOverlay`, `lib/ui/intro/`) writing `"Welcome to Aestheticy"` and the user's name (or `"by mido"`) with smoothed Hershey Script Simplex single-stroke paths, RTL mirroring + `ShaderMask` wipe fallback for Arabic/Unicode, `reduceMotion` fade timeline, click/`Esc`/`Enter` skip, and a `showIntro` toggle in Settings.
- **Listening Stats**: Calm Statistics screen (`StatsView`, `StatsController`, `lib/ui/stats/`) with segmented range selection (`This week`, `This month`, `This year`, `All time`), locale-aware week starts (Monday in `en`, Saturday in `ar`), 4 KPI summary tiles with previous-period delta comparisons, `CustomPainter` daily/monthly listening bars and 7×24 weekly activity heat strip with hover/focus readouts, and Top 10 tracks/artists/albums respecting `arabicNumerals` and `safeReadOnly` mode.
- **Wrapped & Weekly Recaps**: Monthly Wrapped (unlocking at 20 counted plays) and Weekly listening recaps (`RecapBuilder`, `WrappedView`, `lib/ui/wrapped/`), reachable from `StatsView`, with an 8-card matte pager, deterministic listener personality badge, RTL/EN keyboard navigation, and offscreen `1080×1350` PNG poster export using bundled fonts, cover-palette matte surfaces, directory-picker `.png`-only atomic writes, overwrite confirmation, and an Open folder action.
- **Audio & Queue**: `libmpv` behind `AudioEngine`, 10-band EQ, fade profiles, explicit output device disconnect protection (`pauseOnDeviceLoss` with non-blocking notice and device picker dialog), entry-scoped `"Stop after this track"` (`Ctrl + Shift + S`, Queue/Now Playing toggles, preload cancellation, paused-ready next entry, bottom bar/mini player/Now Playing indicators), pure-Dart `AudioQualityClassifier` stream badges (`Lossless` / `Hi-Res` / `DSD` in Now Playing and wide bottom bar), unified `PlaybackController.playShuffled` / repeat sync, entry-identity multi-select queue editing & delete, collapsible `"Earlier in the queue (N)"` presentation with upcoming-count headers, session restore preserving shuffled order and duplicate entry identity, and responsive docked Queue/Lyrics side panel (22% of window width clamped to 280–320 px, auto-hidden below 1000 px).
- **Library & Protection**: Folder scanning with continuous multi-folder progress, cancellation protection, pre-scan root availability checks (`FolderAvailabilityService` with focus & unavailable-only 30 s re-checks, dimmed unplayable rows with folder tooltips for disconnected roots), bulk-removal safety valve (`>50%` & `>20` tracks -> `needsReview` confirmation), debounced recursive folder watching (`LibraryFolderWatcher` + `watchLibraryFolders` toggle with 3 s debounce, 1 s two-check size stability, scan pause/follow-up, and logged-once fallback rescan), Settings -> Library health panel (per-folder status, track/missing counts, Rescan, database-only cleanup, and 200-row paginated missing-files view), split `library.db` (rebuildable index) and `userdata.db` (favorites, ratings, playlists, play history, artist rules) via SQLite `ATTACH`, stable `track_identity` UIDs with automatic move/rename relinking and offline-drive preservation, hardened `play_events` with 30s heartbeats / interrupted-session recovery / date-range analytics queries, WAL + `PRAGMA quick_check` corruption recovery, crash-recoverable legacy migration, safe read-only fallback mode, daily verified `userdata.db` backups (5-day rotation), unified `AlbumIdentity` grouping and cover keys, real recently-added album sorting, live stale-while-revalidate refresh on scan/folder changes, stale-guarded search (matching track artists & display translations on Albums), artist merge/never-split rules, `file://` URI-aware history/playlists, and safe atomic `.m3u`/`.m3u8` export & Windows-path M3U import.
- **Localization & Display**: Full English + Arabic RTL interface, read-only legacy ID3/UTF-8 mojibake tag repair (`TagEncodingRepair` repairing Windows-1256 bytes decoded as Latin-1/CP1252 on scan while keeping `track_identity` keys computed from RAW tags and audio files untouched), Arabic-aware multilingual sorting (`SortKey` with natural numbers, Arabic-Indic/Persian digit normalization, optional `"ال"`/`the`/`a`/`an` leading-article ignoring, configurable Latin-first/Arabic-first script priority, and stored indexed sort columns in `library.db` v6), normalized Arabic/Latin search (`"ال"` optional, tashkeel ignored, `ي/ى` & `ة/ه` unified in search), independent per-line `BidiText` (`TextAlign.start`), and display-only artist name translations manager in Settings.
- **Smart Playlists**: Rule-based dynamic collections (`userdata.db` v4 `smart_playlists`) with `"v": 1` JSON rules, single-statement whitelisted parameterized SQL evaluation (`5,000` track hard cap, missing-file exclusion), 7 localized EN/AR built-in presets, reactive refresh on library/collection/playback updates, `SafeReadOnly` protection, a dedicated `"Smart playlists"` section with `SmartPlaylistDetailView`, and a live-count `SmartPlaylistEditorSheet`.
- **Reliability & Persistence**: Rotating privacy-redacted diagnostics logger (`AppLogger`, 5x 1 MB rolling files), typed `Result<T>` / `AppError` model with calm localized `ErrorPresenter` feedback, empty-allowlist no-silent-catch enforcement across `lib/`, and schema-versioned atomic JSON stores (`SettingsStore`, `EqStore`, `ArtistNameStore`, `LyricsOffsetStore`, `SessionStore`) with ordered migrations, forward unknown-key preservation, `.bad-<timestamp>` quarantine, and rolling 3-copy backups under `backups/settings/`.
- **Open-With, Drag-and-Drop, Single Instance & Startup**: Launch argument parsing (`LaunchArgs.parse` sharing `LibraryScanner.supportedExtensions` and `--minimized`), file-lock + token-authenticated loopback single-instance forwarding (`LocalSingleInstanceService` with pre-listener buffering and `SingleInstanceStandalone` fallback), `OpenFilesCoalescer` (700 ms quiet / 3 s max window merging cold-start, forwarded launches, and main-window drops in natural path order), `OpenFilesHandler` (`replaceQueueAndPlay` / `addToQueue`) with ephemeral transient tracks (never written to `library.db` or `play_events`, dropped on session save/restore, and showing disabled `"Not in your library"` tooltips on library actions), main-window drag-and-drop (`FileDropService` / `WindowsFileDropService` via `desktop_drop` with read-only allowlist/500-file/dedup filtering, sequential folder confirmation dialogs, non-blocking empty-drop feedback, and 100 ms exit-debounced non-blurred `DropOverlay`), and Settings -> General (`Start with Windows` via `reg.exe` blocked in debug builds, `Start minimized`).
- **Battery-Aware Visual Effects**: `PowerStatusService` / `Win32PowerStatusService` (`GetSystemPowerStatus` via `win32`) + `BatteryEffectsController` polling every 30 s only while `reduceEffectsOnBattery` (default `true`, `SettingsStore` v6) is enabled and the window is visible, stepping effective runtime `GlassQuality` down to `Light` (preserving `Off` if chosen, never overwriting saved `glassQuality`) and pausing ambient animations on battery, with a live `"Currently on battery: effects reduced"` note in Settings -> Appearance.
- **Mini Player & Shortcuts**: Compact & square modes, lyrics toggle, always-on-top pin, favorite toggle, customizable desktop keyboard shortcuts (`ShortcutRegistry`, `SettingsStore` v7, area-grouped Settings editor with conflict & reserved-key protection, live cheat sheet, non-customizable SMTC media keys), and text-field / Glass-button Space-key guards.
- **Signed Opt-In Updates & Privacy**: Optional in-app update checker verifying Ed25519-signed GitHub Release manifests and SHA-256 installer checksums before opt-in download/restart; checks contact GitHub only with `User-Agent: Aestheticy/<version>` and send no cookies, tokens, or personal data.

## Local Development

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel).

```powershell
# Install dependencies
flutter pub get

# Run static analysis (should report 0 issues)
flutter analyze

# Run tests
flutter test
```

> **Note:** Building for Windows requires Visual Studio with the C++ workload.  
> We use GitHub Actions for builds instead of building locally.

## Download the Windows Build

- **Tagged releases (Installer & Portable):** Check the [Releases page](../../releases) for `Aestheticy-Setup-<version>.exe` (per-user installer, no admin prompt), `Aestheticy-<version>-portable.zip`, and `SHA256SUMS.txt`. See [docs/RELEASING.md](docs/RELEASING.md) for release, clean-user testing, and uninstall details.
- **Development CI builds:** Go to the [Actions tab](../../actions), open the latest successful **Build Windows** run, download the **aestheticy-windows** artifact, extract the zip, and run `aestheticy.exe`.

## Tech Stack

- **Flutter** (Dart) — Windows desktop target
- **libmpv** — Audio playback behind an `AudioEngine` interface

## Folder Map

- `lib/main.dart` — Slim app entrypoint (`runZonedGuarded`, logger init, `AppBootstrap.initialize`, `runApp`).
- `lib/app/` — Composition root (`app_bootstrap.dart`, `app_services.dart`, `window_lifecycle.dart`, `aestheticy_app.dart`, `open_files_coalescer.dart`, `init_error_apps.dart`, `flutter_error_handler.dart`, `feature_flags.dart`).
- `lib/audio/` — `AudioEngine` contract, `MpvAudioEngine`, `PlaybackQueue`, and `PlaybackController` facade backed by internal collaborators under `lib/audio/playback/` (fade, gapless preload, queue operations, resume state, play-source tracking).
- `lib/core/` — Shared `Result<T>` and sealed `AppError` types.
- `lib/diagnostics/` — Rotating privacy-redacted `AppLogger` and diagnostic report builder.
- `lib/features/` — Feature coordinators (collections/M3U, play history recorder, OS integration & shutdown, lyrics, atomic & versioned JSON persistence, session save/restore, Wrapped/weekly `RecapBuilder` & `.png` exporter).
- `lib/library/` — Pure-Dart models, scanner, cover cache, and split SQLite stores (`library.db` + `userdata.db` under `lib/library/sqlite/`).
- `lib/platform/` — Abstract OS interfaces (`TrayService`, `WindowService`, `MediaSessionService`, `SleepInhibitor`, `FileAssociationService`, `FileDropService`, `PowerStatusService`), `PlatformServices` OS selector, no-op fallbacks, and isolated Windows implementations under `lib/platform/windows/`.
- `lib/ui/` — Glass UI shell, handwritten launch intro (`lib/ui/intro/`), Home screen (`lib/ui/home/`), Listening Stats (`lib/ui/stats/`), Wrapped & Weekly recaps (`lib/ui/wrapped/`), library views, settings, mini player, localization (`AppStrings` EN + AR), and `ErrorPresenter`.
- `installer/` — Inno Setup Windows installer script (`aestheticy.iss`).
- `test/architecture/` — Automated architecture guard tests (file-size budget, UI layer boundaries, no direct UI queue mutation, Windows isolation, no silent catches, no user audio file writes, release packaging guards).

## License

Private project. All rights reserved.
