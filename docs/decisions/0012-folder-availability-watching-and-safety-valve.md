# ADR 0012: Folder Availability, Folder Watching, and Bulk-Removal Safety Valve

- **Status:** Accepted
- **Date:** 2026-11-29
- **Task:** QW2a

## Context

Users keep music on removable USB drives, network shares, and live-synced folders. Two failure modes previously risked data loss or stale library state:
1. A temporarily unplugged external drive or transient mount failure could cause a library scan to see zero files or skip a root without surfacing status in UI.
2. Users expecting automatic updates when adding, renaming, or removing files inside active library folders needed live watching without spamming scans while large files are still copying/downloading or deleting bulk library rows if a parent folder is accidentally emptied.

Additionally, we had to verify the execution order inside `LibraryScanner.scan`: adds and updates must commit before removals so `SqliteIdentityStore.reconcileIdentities` sees both the old missing `track_identity` and the newly indexed track during move/rename relinking.

## Decisions

1. **In-memory `FolderAvailabilityService` (no DB schema change):**
   - `FolderAvailabilityService` checks root folders via `defaultFolderProbe` (`Directory.existsSync()` AND `Directory.listSync(followLinks: false)`).
   - Root unavailability is kept strictly in memory (`FolderStatus.unavailable`); tracks belonging to that folder stay untouched in `library.db` and `userdata.db`.
   - `TrackTable` reads `FolderAvailabilityScope.maybeOf(context)` and renders tracks in unavailable folders dimmed (`Opacity(0.5)`), shows a localized `"Unavailable"` badge, disables playback/queue actions, and exposes the folder path in a `Tooltip`.
   - Availability re-checks run on window focus (`AppLifecycleListener.onResume`) and on a `30 s` timer that runs **only** while at least one folder is `unavailable`, triggering `ScanService.rescanFolder` automatically when a folder recovers. No native USB/device-event polling was added.

2. **Bulk-removal safety valve & scanner ordering:**
   - Verified in `LibraryScanner.scan`: `_BatchMessage` commits `upsertTracksFromScan` during scanning before `_ScanCompleteMessage` runs `removeTracksByPath` and `reconcileTrackIdentities`.
   - Before removing missing paths on a clean scan (`!_isCancelled && unreadableDirs == 0`), `shouldTripMissingTracksSafetyValve` checks `existingCount > 0 && missingCount > 20 && missingCount * 2 > existingCount`. When tripped, `removeTracksByPath` is skipped, the folder enters `FolderStatus.needsReview`, and removal requires explicit confirmation from Settings (`ScanService.removeMissingTracksForFolder`).

3. **Debounced recursive folder watching (`LibraryFolderWatcher` & Settings v3):**
   - Added `AppSettings.watchLibraryFolders` (default `true`) with `SettingsStore.currentSchemaVersion = 3` (migration step `2`) and extracted `app_settings_codec.dart` as a `part` file to preserve the 1,000-line file budget.
   - `LibraryFolderWatcher` attaches `Directory.watch(recursive: true)` per available folder root, ignores non-audio extensions and temp/partial filenames (`.tmp`, `.part`, `.crdownload`), waits for new/modified file byte length to remain unchanged across two checks `1 s` apart, coalesces paths with a `3 s` debounce, pauses during active scans to run one coalesced follow-up afterwards, logs once + runs one fallback rescan on watcher error/overflow without respawning in a loop, and disposes cleanly on folder removal or app shutdown.

4. **Settings -> Library health panel:**
   - Added `buildLibraryHealthReport` and `SettingsLibraryHealthControls` inside `SettingsLibrarySection` showing per-folder status (`available` / `unavailable` / `needsReview`), track count, last scan time, missing count, `"Rescan"`, a database-only `"Remove missing tracks from library (database only)"` action behind an explicit confirmation dialog (`"{count} tracks are missing. Remove them from the library?"`), and a read-only missing-files list bounded to 200 rows with `"Show more"`.

## Consequences

- Zero SQLite schema changes were needed for `library.db` or `userdata.db`.
- Disconnected drives and bulk deletions never silently wipe indexed tracks or break move/rename identity relinking.
- Test suites covering non-existent root paths must either use temporary directories on disk or inject a test `LibraryScanner` because unavailable roots skip isolate scans synchronously.
