# AUDIT-B: Library, SQLite Storage, Collections, Smart Playlists, Analytics & M3U

- **Scope**: `lib/library/**` (including `lib/library/sqlite/*`, `lib/library/text/*`), `lib/features/collections/**`, `lib/features/smart_playlists/**`, `lib/features/wrapped/**`, `lib/ui/home/**`, `lib/ui/stats/**`, and corresponding tests.
- **Checks run (read-only)**:
  - `flutter analyze lib/library lib/features/collections lib/features/smart_playlists lib/features/wrapped lib/ui/home lib/ui/stats` → **0 issues**.
  - `flutter test` across AUDIT-B suites (238 tests + `smart_playlists_ui_test.dart` 3 tests): **240 passed, 1 failed** (`test/features/collections/user_collections_fast_favorites_test.dart:224` — debug-VM wall-clock benchmark measured `26ms` vs `< 20ms`).
- **Severity counts**: **S1: 3**, **S2: 15**, **S3: 5**, **S4: 2** (**Total: 25**).

---

## Findings

### 1. `SqliteLibraryRepository.openFile()` ignores `libPrep.lockedOrUnreadable`, crashing at startup when `library.db` is locked
- **Severity**: S1
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite_library_repository.dart:211-239`
  ```dart
  final libPrep = DatabaseProtection.prepareLibraryDb(
    filePath,
    clock: clock,
  );
  ```
- **Scenario**: Another process (e.g., an antivirus scanner, backup agent, or stale instance) holds an exclusive lock on `library.db` at startup. `DatabaseProtection.prepareLibraryDb()` detects the lock and returns `(recreated: false, lockedOrUnreadable: true, error: ...)`, but `openFile()` never checks `libPrep.lockedOrUnreadable` and immediately calls `sqlite3.open(filePath)` (line 239) and `enableWalForFileDbs` / `SchemaMigrator.apply`. If that throws `SqliteException`, lines 306–320 call `_openFileSafeReadOnlyFallback`, which calls `sqlite3.open(filePath)` (line 355) a second time and rethrows unconditionally at line 393.
- **Expected vs Actual**: Expected startup to surface a controlled locked-database error or degraded fallback without repeating an unguarded `sqlite3.open` crash; actual crashes app startup with an unhandled `SqliteException`.
- **Suggested fix**: Check `libPrep.lockedOrUnreadable` before opening `library.db` and fail fast with a structured locked-database startup error instead of re-opening the locked file in `_openFileSafeReadOnlyFallback`.

---

### 2. `DatabaseProtection.findNewestValidBackup()` ignores pre-migration backups (`userdata-pre-v*-to-v*.db`), blocking automatic recovery after a failed schema upgrade
- **Severity**: S1
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/database_protection.dart:428-432`
  ```dart
  final name = p.basename(entity.path);
  final match = backupFilePattern.firstMatch(name);
  if (match != null) {
  ```
- **Scenario**: A user upgrades `userdata.db` from v3 to v4 (which creates `backups/userdata/userdata-pre-v3-to-v4-<timestamp>.db` via `backupBeforeSchemaMigrationSync`) on a machine that does not yet have a daily `userdata-<yyyyMMdd>.db` backup. A crash or disk error corrupts `userdata.db`. On next launch, `prepareUserDataDb()` calls `findNewestValidBackup()`, which only matches `^userdata-(\d{8})\.db$`.
- **Expected vs Actual**: Expected `findNewestValidBackup()` to consider verified pre-migration backups alongside daily backups; actual skips the pre-migration backup entirely, sees no valid backup, quarantines `userdata.db`, and resets user data to empty (`resetEmpty: true`), losing the user's playlists, favorites, ratings, and history until manual recovery.
- **Suggested fix**: Include verified `userdata-pre-v*-to-v*-*.db` backup files in `findNewestValidBackup()` and sort all candidates by timestamp newest-first.

---

### 3. `SqliteUserDataBackupService` deletes the existing daily backup before renaming the replacement file, risking permanent backup loss on Windows
- **Severity**: S1
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/userdata_backup_service.dart:232-234`
  ```dart
  final targetFile = File(targetPath);
  _deleteIfExists(targetFile);
  tmpFile.renameSync(targetPath);
  ```
- **Scenario**: A daily backup already exists at `targetPath`, and `_writeVerifiedBackup()` overwrites it (e.g., `force: true` or same-second collision). `_deleteIfExists(targetFile)` permanently unlinks the existing verified backup first, and then `tmpFile.renameSync(targetPath)` fails (e.g., due to a transient Windows Defender lock or sharing violation on `tmpPath`).
- **Expected vs Actual**: Expected the existing good backup to remain intact if replacement fails; actual leaves no backup at `targetPath` because the old file was already deleted before the rename succeeded.
- **Suggested fix**: Rely on atomic replacement via `tmpFile.renameSync(targetPath)` (or move the old backup aside to a `.old` path and delete it only after the rename succeeds).

---

### 4. `ScanService.addFolder()` does not check `_isScanning`, allowing overlapping scans that overwrite active isolate handles and leak workers
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/scan_service.dart:85-90`
  ```dart
  Future<LibraryFolder> addFolder(String path) async {
    final folder = await repository.addFolder(path);
    _isScanning = true;
  ```
- **Scenario**: A startup or manual `rescanAll()` is actively scanning a large folder when the user adds a second folder via `addFolder()`. Unlike `rescanAll()` (line 117) and `rescanFolder()` (line 133), `addFolder()` does not check `if (_isScanning)`. Both calls run `LibraryScanner.scanFolder()` concurrently on the same `_scanner` instance, overwriting `_activeIsolate`, `_activeReceivePort`, `_workerControlPort`, and `_isCancelled`.
- **Expected vs Actual**: Expected the new folder scan to be queued after the active scan finishes (or rejected cleanly); actual leaks the first scan isolate, breaks `cancelScan()` for the first scan, and resets `_isScanning = false` in `_finishScanSession()` as soon as the shorter scan finishes while the other is still mutating the database.
- **Suggested fix**: Guard `addFolder()` against concurrent scans by queueing the added folder onto the active scan session when `_isScanning` is true.

---

### 5. `ScanService.removeFolder()` deletes a folder without cancelling an active scan, causing in-flight batches to fail foreign-key constraints
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/scan_service.dart:102-105`
  ```dart
  Future<void> removeFolder(int folderId) async {
    await repository.removeFolder(folderId);
    availabilityService?.removeFolderState(folderId);
  ```
- **Scenario**: While `rescanAll()` or `rescanFolder(folderId)` is streaming batches from the background isolate for folder `F`, the user removes folder `F` in Settings. `repository.removeFolder(folderId)` immediately deletes `main.folders(id = F)` and cascades `main.tracks`. The next `_BatchMessage` from the still-running isolate calls `repository.upsertTracksFromScan(batch)` with `folderId = F`.
- **Expected vs Actual**: Expected removing a folder being scanned to cancel or skip that folder cleanly before deleting it; actual triggers a SQLite `FOREIGN KEY constraint failed` error on `main.tracks.folder_id`, aborting the scan with error logs and leaving watcher/scan state inconsistent.
- **Suggested fix**: Stop watching and cancel (or wait to abort) any active scan targeting `folderId` before deleting the folder from the repository.

---

### 6. `SqliteCollectionsStore` uses raw `path = ?` / `t.path = f.path` instead of canonical `path_key`, breaking unfavorite/unrate, duplicating rows, and losing playlist durations/covers
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_collections_store.dart:48-50` (also `:44, :59, :86, :91, :225, :232`)
  ```dart
  _db.execute(
    'DELETE FROM $u.favorites WHERE path = ?;',
    [path],
  );
  ```
- **Scenario**: A favorite, rating, or M3U-imported playlist entry is stored with a path differing in drive-letter case, slash direction, or `file://` URI form from `main.tracks.path` (e.g., `C:/Music/song.mp3` imported from an M3U with `file:///C:/Music/song.mp3` vs `C:\Music\song.mp3` scanned on Windows). Calling `setFavorite(path, false)` or `setRating(path, 0)` executes `DELETE ... WHERE path = ?`; `setFavorite(path, true)` and `setRating` upsert by primary key `path` (creating duplicate rows with the same `path_key`); `favoriteTracks()` joins `t.path = f.path`; and `listPlaylists()` joins `pi.path = t.path` and `pi2.path = t2.path` (even though `playlistEntries()` at line 266 uses `normalize_file_path`).
- **Expected vs Actual**: Expected all collection reads, writes, and deletes to match tracks by canonical `path_key`; actual silently fails to remove favorites/ratings, allows duplicate rows for the same file, hides favorites from `favoriteTracks()`, and reports `totalDurationMs = 0` and `coverKey = null` in `listPlaylists()`.
- **Suggested fix**: Match, deduplicate, and join `favorites`, `ratings`, and `playlist_items` using `path_key` / `normalize_file_path` consistently across every method in `SqliteCollectionsStore`.

---

### 7. `UserCollections` looks up favorites and ratings in memory by raw `path` string instead of canonical path keys
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/collections/user_collections.dart:48-54` (also `:136, :140, :151, :153, :175`)
  ```dart
  bool isFavorite(String path) => _favorites.contains(path);
  ...
  int ratingOf(String path) => _ratings[path] ?? 0;
  ```
- **Scenario**: A track is favorited or rated via a queue item or playlist entry whose `path` differs in case or slash style from the scanned `Track.path` (e.g., `c:\music\a.mp3` vs `C:\Music\a.mp3`). `UserCollections.isFavorite()`, `ratingOf()`, and `toggleFavorite()` compare raw strings via `Set.contains`, `Map[]`, and `t.path == path`.
- **Expected vs Actual**: Expected the heart icon and star rating in Now Playing, Track List, and Playlist Detail to reflect the same state regardless of path casing/slashes; actual shows the track as unfavorited/unrated and fails to remove the matching entry from `_favoriteTracks`.
- **Suggested fix**: Key `_favorites`, `_ratings`, and `_favoriteTracks` lookups in `UserCollections` by `FilePathUtils.canonicalKey(path)`.

---

### 8. `SqliteTracksStore.addFolder()` compares raw folder paths and `upsertTracks()` overwrites `folder_id` on conflict, causing duplicate folders and track churn across overlapping roots
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_tracks_store.dart:23-26` (and `:124-125`)
  ```dart
  final existing = _db.select(
    'SELECT id, path, last_scan_at FROM main.folders WHERE path = ? LIMIT 1;',
    [path],
  );
  ```
- **Scenario**: The user adds `C:\Music` and later adds `C:\Music\` or `c:\music` (or adds a nested subfolder `C:\Music\Rock` alongside `C:\Music`). `addFolder()` compares raw `path = ?`, registering two distinct `main.folders` rows. When scanning folder B, `ON CONFLICT(path) DO UPDATE SET folder_id = excluded.folder_id` reassigns every shared track's `folder_id` from A to B; scanning folder A then sees `existingFiles(A)` empty for those tracks, re-reads all tags, and reassigns `folder_id` back to A (and removing folder B deletes tracks that still belong to folder A).
- **Expected vs Actual**: Expected duplicate folder paths differing only by case/trailing slash to be deduplicated and overlapping folders not to steal ownership or cause rescan churn; actual creates duplicate folder rows and causes continuous `folder_id` ping-pong and accidental deletion on folder removal.
- **Suggested fix**: Canonicalize folder paths before uniqueness checks in `addFolder()` and reject or handle overlapping parent/child roots without reassigning `folder_id` across folders.

---

### 9. `FilePathUtils.canonicalKey()` corrupts Windows extended-length paths (`\\?\C:\...`, `\\?\UNC\...`) and omits Unicode normalization
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/file_path_utils.dart:92-103`
  ```dart
  final isUnc = plain.startsWith(r'\\') || plain.startsWith('//');
  var unified = plain.replaceAll(r'\', '/');
  ...
  if (isUnc) {
    final withoutPrefix = unified.replaceFirst(RegExp(r'^/+'), '');
    final normalized = p.posix.normalize(withoutPrefix);
    return '//$normalized'.toLowerCase();
  }
  ```
- **Scenario**: A track path arrives with the Windows extended-length prefix `\\?\C:\Music\Song.mp3` or `\\?\UNC\server\share\Song.mp3` (common with long paths or Windows shell APIs), or two references to the same file differ in Unicode composition (NFC `é` vs NFD `e\u0301`). Because `\\?\` starts with `\\`, `isUnc` is set to `true` and `canonicalKey` returns `//?/c:/music/song.mp3` and `//?/unc/server/share/song.mp3` instead of `c:/music/song.mp3` and `//server/share/song.mp3`; NFC and NFD strings also produce distinct keys.
- **Expected vs Actual**: Expected `\\?\C:\...` to canonicalize identically to `C:\...`, `\\?\UNC\srv\share\...` to `//srv/share/...`, and canonically equivalent Unicode filenames to match; actual breaks identity matching, relink, favorites, ratings, and history joins for those paths.
- **Suggested fix**: Strip `\\?\UNC\` (converting to `//`) and `\\?\` prefixes before UNC detection and apply Unicode NFC normalization inside `FilePathUtils.canonicalKey()`.

---

### 10. Built-in "Added this year" smart playlist persists a static January 1 timestamp on first launch and never updates across year boundaries
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/smart_playlists/smart_playlist_models.dart:694` (and `lib/library/sqlite/sqlite_smart_playlists_store.dart:119`)
  ```dart
  final startOfYearMs = DateTime(now.year, 1, 1).millisecondsSinceEpoch;
  ```
- **Scenario**: A user installs and opens the app in 2026. `ensureBuiltIns()` inserts the `added_this_year` built-in via `INSERT OR IGNORE` with `rules_json` containing `{"field":"date_added","op":"after","value":1767218400000}` (Jan 1, 2026). When January 1, 2027 arrives, `ensureBuiltIns()` skips updating the row because `builtin_key = 'added_this_year'` already exists.
- **Expected vs Actual**: Expected "Added this year" to show only tracks added in the current calendar year (2027); actual permanently includes all tracks added since January 1, 2026 forever.
- **Suggested fix**: Either add a dynamic `thisYear` date operator evaluated against the current clock at query time or refresh the stored `added_this_year` rule whenever the current year changes during `ensureBuiltIns()`.

---

### 11. `M3u.importPlaylistWithSummaryResult()` forces strict UTF-8 decoding, failing on legacy CP1256 (Arabic) and Windows-1252 `.m3u` files
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/collections/m3u.dart:605-607`
  ```dart
  final file = File(filePath);
  content = await file.readAsString(encoding: utf8);
  ```
- **Scenario**: A user imports an existing `.m3u` playlist exported by Winamp, Windows Media Player, or VLC on Windows containing Arabic (Windows-1256) or accented Latin (Windows-1252) filenames/titles. `file.readAsString(encoding: utf8)` throws a `FileSystemException` (`Failed to decode data using encoding 'utf-8'`).
- **Expected vs Actual**: Expected `.m3u` import to decode UTF-8 (with or without BOM) first and gracefully fall back to Windows-1256 / Windows-1252 (using the app's existing `cp1256_table.dart` / Latin-1 decoder) for legacy `.m3u` files; actual aborts the entire import with `m3u.importFailed`.
- **Suggested fix**: Read raw bytes with `file.readAsBytes()`, decode strictly as UTF-8 when valid, and fall back to CP1256/CP1252 decoding for non-UTF-8 `.m3u` playlists.

---

### 12. `TagEncodingRepair.tryRepair()` rejects 2-byte UTF-8 mojibake before the UTF-8 check, leaving single-accented Western tags unrepaired
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/text/tag_encoding_repair.dart:118-124`
  ```dart
  if (highByteCount < 3) {
    return RepairResult(text: raw, kind: RepairKind.none);
  }
  ```
- **Scenario**: A track has a legacy ID3 tag with UTF-8 mojibake containing one accented character, such as `"CafÃ©"`, `"BeyoncÃ©"`, `"BjÃ¶rk"`, `"Sigur RÃ³s"`, or `"MotÃ¶rhead"`. Each contains exactly 2 high bytes (e.g., `0xC3 0xA9`), so line 118 exits with `RepairKind.none` before line 123 (`_isValidStrictUtf8(bytes)`) is ever reached—directly contradicting the comment at line 122 claiming it handles `"Ã©"` and `"Ã¨"`.
- **Expected vs Actual**: Expected strict RFC-3629 UTF-8 mojibake sequences like `"CafÃ©"` and `"BeyoncÃ©"` to be repaired to `"Café"` and `"Beyoncé"`; actual leaves them permanently garbled.
- **Suggested fix**: Run the strict UTF-8 mojibake check for `highByteCount >= 2` and keep the `highByteCount < 3` threshold exclusively on the CP1256 heuristic path.

---

### 13. `TagEncodingRepair.tryRepair()` CP1256 heuristic falsely corrupts valid Nordic, Finnish, and German tags into Arabic characters
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/text/tag_encoding_repair.dart:138-162`
  ```dart
  if (asciiLetterCount > 0 && maxHighRun < 3 && highByteCount < asciiLetterCount) {
    return RepairResult(text: raw, kind: RepairKind.none);
  }
  ```
- **Scenario**: A track has valid ISO-8859-1/UTF-8 metadata such as `"ÆØÅ"` (Kollektivet), `"ÅÄÖ"`, `"ÄÖÜ"`, `"Täällä"`, `"Päällä"`, `"Säästö"`, or `"Hääyö"`. Every byte in `0xC0..0xCF`, `0xD0..0xDF` (except `0xD7`), and lowercase `ä/ö/å/ø/æ` maps to Arabic `U+0600..U+06FF` in `kCp1256HighBytes`. Because `maxHighRun >= 2` and `highByteCount >= asciiLetterCount` (and `arabicChars / nonAsciiNonSpace == 1.0 >= 0.70`), `tryRepair()` rewrites `"ÆØÅ"` to `"ئطإ"`, `"ÅÄÖ"` to `"إؤض"`, and `"Täällä"` to `"Tممllم"` (with `repairLegacyTagEncoding` enabled by default).
- **Expected vs Actual**: Expected valid Western/Nordic Latin-1 tags to remain untouched; actual silently displays Arabic gibberish in titles, artists, and albums and alters search/artist grouping.
- **Suggested fix**: Tighten the CP1256 heuristic to reject strings whose high bytes consist of plausible Latin-1 letter runs/case patterns (e.g., valid Latin word structure or repeated vowel umlauts) and require stronger Arabic bigram/character-class evidence before converting.

---

### 14. `SqliteHistoryAnalytics.listeningMinutesPerDay()` buckets play events by UTC day instead of local calendar day
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_history_analytics.dart:273-275`
  ```dart
  SELECT
    strftime('%Y-%m-%d', started_at_ms / 1000.0, 'unixepoch') AS date_key,
    COALESCE(SUM(listened_ms), 0) AS total_listened_ms
  ```
- **Scenario**: A user in UTC+2 listens at 00:30 local time on May 2 (22:30 UTC on May 1), or a user in UTC-5 listens at 21:00 local time on May 1 (02:00 UTC on May 2). Unlike `listeningByWeekdayAndHour()` at line 305 (which passes `'unixepoch', 'localtime'`), `listeningMinutesPerDay()` omits `'localtime'`.
- **Expected vs Actual**: Expected daily listening totals to align with the user's local calendar day like every other Stats/Wrapped view; actual shifts late-night/early-morning listening to the adjacent day.
- **Suggested fix**: Pass `'localtime'` to `strftime('%Y-%m-%d', started_at_ms / 1000.0, 'unixepoch', 'localtime')` in `listeningMinutesPerDay()`.

---

### 15. History analytics, Stats, and Wrapped split a track across `track_uid` and `uri` keys when pre-identity and post-identity events coexist
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_history_analytics.dart:347-349` (also `:137`, `lib/ui/stats/stats_controller.dart:276-280`, `lib/features/wrapped/recap_builder.dart:245-250`)
  ```dart
  final groupExpr = cols.contains('track_uid')
      ? 'COALESCE(track_uid, normalize_file_path(uri))'
      : 'normalize_file_path(uri)';
  ```
- **Scenario**: A track has an older `play_events` row with `track_uid IS NULL` (e.g., recorded before identity backfill, during Safe Read-Only mode, or prior to scan) and a newer `play_events` row with `track_uid = '<uid>'` for the same file path. Because `COALESCE(track_uid, normalize_file_path(uri))` yields two different keys (`'<uid>'` vs `'c:/music/a.mp3'`), `topTracksInRange()` splits the track into two entries, `StatsController`/`RecapBuilder` count it twice in `distinctTracks`, and `distinctTracksFirstPlayedInRange()` counts the second group's first event as a brand-new discovery.
- **Expected vs Actual**: Expected all events belonging to the same track (whether `track_uid` is populated or matched via `track_identity.path_key`) to aggregate under one stable key; actual splits play counts and overcounts distinct and newly discovered tracks.
- **Suggested fix**: Resolve `play_events` through `LEFT JOIN track_identity` on `uri_key` (similar to `_playEventTrackResolution`) so events without `track_uid` coalesce onto the track's current `uid` before grouping.

---

### 16. Stats and Wrapped ignore `artist_aliases`, multi-artist splitting, and text normalization in `topArtistsInRange` and `distinctArtists`
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_history_analytics.dart:197` (and `lib/ui/stats/stats_controller.dart:282-285`, `lib/features/wrapped/recap_builder.dart:252-255`)
  ```dart
  WHERE started_at_ms >= ? AND started_at_ms <= ?$countedClause
    AND artist IS NOT NULL AND TRIM(artist) != ''
  GROUP BY normalize_text(TRIM(artist))
  ```
- **Scenario**: A user merges `"Fairuz"` and `"فيروز"` via `artist_aliases`, or plays tracks tagged `"فيروز"` and `"فَيرُوز"` (with Arabic tashkeel) or `"Artist A feat. Artist B"`. `topArtistsInRange()` groups raw `play_events.artist` without resolving `artist_aliases` or splitting collaborations, and `StatsController` / `RecapBuilder` compute `distinctArtists` with `artist.toLowerCase()`—not even calling `TextNormalizer.normalize()`.
- **Expected vs Actual**: Expected merged artist aliases and diacritic/accent variants to roll up into one artist in Stats and Wrapped consistently with the Artists library view; actual splits merged artists and inflates `distinctArtists`.
- **Suggested fix**: Resolve `play_events.artist` through `TextNormalizer.normalize()` and `artist_aliases` (and optionally `track_artists`) in both `topArtistsInRange()` and `StatsController`/`RecapBuilder` distinct-artist counts.

---

### 17. Several SQLite store queries invoke 1-argument `sort_key(...)`, ignoring user `ignoreLeadingArticles` and `sortScriptOrder` (`arabicFirst`) preferences
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_albums_store.dart:143` (also `:254`, `sqlite_artists_store.dart:164`, `sqlite_collections_store.dart:234`, `sqlite_history_analytics.dart:394, 411, 604`)
  ```dart
  ORDER BY sort_key(album_name) ASC;
  ```
- **Scenario**: The user sets the app language to Arabic (which sets `effectiveSortScriptOrder = SortScriptOrder.arabicFirst`) or disables "Ignore leading articles" in Settings. `listAlbums()` and `listArtists()` pass the 3-argument `sort_key(name, ignoreArticles, scriptOrder)` from `SchemaMigrator.readSortConfig(_db)`, whereas `listAlbumsByArtistKeys()`, `searchAlbums()`, `searchArtists()`, `listPlaylists()`, `recentAlbumsPlayed()`, and `recentlyAddedAlbums()` call 1-argument `sort_key(name)`—which hardcodes `ignoreLeadingArticles: true, scriptOrder: SortScriptOrder.latinFirst`.
- **Expected vs Actual**: Expected every sorted list in the app to honor the user's Arabic-first and leading-article settings; actual reverts to Latin-first with articles stripped in artist album lists, search results, playlists, and Home tie-breakers.
- **Suggested fix**: Read `SchemaMigrator.readSortConfig(_db)` and pass all three arguments to `sort_key(col, ?, ?)` in every store query that sorts by name.

---

### 18. 50k-track UI-isolate performance bottlenecks: N+1 synchronous smart-playlist count queries with per-row Dart UDFs on every collection write, full-library `track_identity` rewrite on every reconcile, and per-row UDFs in album/health queries
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_smart_playlists_store.dart:161-167` (and `sqlite_smart_playlists_store.dart:529`, `sqlite_identity_store.dart:483-495`, `library_health_service.dart:82-84`, `user_collections.dart:160, 220`)
  ```dart
  for (final row in rows) {
    final parsed = _mapRow(row);
    final count = parsed.hasInvalidRules
        ? 0
        : await countRulesMatches(parsed.rules!);
  ```
- **Scenario**: On a 50,000-track library:
  1. Every favorite toggle, star rating, or playlist edit calls `UserCollections.refreshSmartPlaylists()` → `listSmartPlaylists()`, which loops synchronously on the UI isolate running `countRulesMatches()` for all 7+ smart playlists, and each query calls the Dart FFI scalar UDF `normalize_file_path(t.path)` on every row of `main.tracks` across joins and `NOT EXISTS track_identity` (hundreds of thousands of Dart callbacks per click, freezing the UI).
  2. Every folder scan and startup reconcile runs `SqliteIdentityStore.reconcileIdentitiesSync()` on the UI isolate and executes `UPDATE userdata.track_identity ...` for all 50,000 unchanged `matchedTracks` rows inside a single write transaction.
  3. `listAlbums()`, `tracksOfAlbum()`, `albumCount()`, `searchAlbums()`, and Home album queries compute `album_identity_key(...)` via Dart UDF on every row of `main.tracks`, and `buildLibraryHealthReport()` runs 50,000 synchronous `File(path).existsSync()` calls on the UI isolate.
- **Expected vs Actual**: Expected 50k-track interactions (favoriting, rating, incremental watcher rescans, browsing albums, opening health diagnostics) to remain responsive without multi-second UI freezes; actual blocks the Flutter UI isolate heavily on every action.
- **Suggested fix**: Persist canonical `path_key` and `album_key` indexed columns on `main.tracks`, skip unchanged rows in `reconcileIdentitiesSync()`, defer/debounce or offload smart-playlist count computation, and run `buildLibraryHealthReport()` file-existence checks in a background isolate.

---

### 19. `SqliteLibraryRepository.retryLegacyMigrationOnce()` is permanently a no-op and never updates `userDataAccessMode` or `userDataSchema`
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite_library_repository.dart:70, 149-153`
  ```dart
  bool migrationAttempted = true,
  ...
  Future<bool> retryLegacyMigrationOnce() async {
    if (_migrationAttemptedInRun) {
      return false;
    }
  ```
- **Scenario**: A repository enters `UserDataAccessMode.safeReadOnly` after a transient legacy migration failure during `openFile()`, and a caller invokes `retryLegacyMigrationOnce()`. Because the private constructor defaults `migrationAttempted = true` and `openFile()` never passes `migrationAttempted: false`, `_migrationAttemptedInRun` is always `true` and the method unconditionally returns `false`. Even if `migrationAttempted` were `false`, `_userDataAccessMode` and `userDataSchema` are `final` fields and would remain stuck in `safeReadOnly` / `'main'` even after a successful retry.
- **Expected vs Actual**: Expected `retryLegacyMigrationOnce()` to permit one retry when entering `safeReadOnly` and transition the repository to normal mode on success (or be removed if restart-only); actual is dead code that always returns `false` and could never switch modes.
- **Suggested fix**: Either make `_userDataAccessMode` and `userDataSchema` updatable on successful retry (initializing `_migrationAttemptedInRun` accurately) or remove `retryLegacyMigrationOnce()` in favor of reopening the repository cleanly.

---

### 20. `AlbumIdentity.key()` lowercases untagged single paths without canonicalizing slashes or `file://` URIs
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/library/album_identity.dart:56-59`
  ```dart
  final trimmedPath = trackPath?.trim() ?? '';
  if (trimmedPath.isNotEmpty) {
    return 'track::${trimmedPath.toLowerCase()}';
  }
  ```
- **Scenario**: An untagged single (no `album` tag) is referenced via `C:\Music\single.mp3` during scanning and via `C:/Music/single.mp3` or `file:///C:/Music/single.mp3` elsewhere (e.g., cover lookup or album detail navigation). `AlbumIdentity.key()` only calls `trimmedPath.toLowerCase()`, producing two different identity keys (`track::c:\music\single.mp3` vs `track::c:/music/single.mp3`) and two different MD5 `coverKey` hashes.
- **Expected vs Actual**: Expected untagged single identity and cover keys to be invariant to path slash style and `file://` URI encoding; actual misses cached artwork and fails to match the album summary.
- **Suggested fix**: Compute `FilePathUtils.canonicalKey(trimmedPath)` inside `AlbumIdentity.key()` for untagged tracks.

---

### 21. Smart playlist evaluator throws `UnsupportedError` on non-finite numeric date operands and excludes `NULL` years on `year != X`
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/library/sqlite/sqlite_smart_playlists_store.dart:674-675` (and `:646-647`)
  ```dart
  final cutoff =
      nowMs - (rawVal.round() * Duration.millisecondsPerDay);
  ```
- **Scenario**: (a) A programmatic `SmartRule` constructed in memory (bypassing `SmartRule.tryFromJson`) supplies `double.nan` or `double.infinity` for a date rule (`withinLastDays`, `notPlayedInDays`, `before`, `after`) or a negative day count; `rawVal.round()` throws `UnsupportedError` and negative `withinLastDays` creates a future cutoff. (b) A user creates a rule `Year != 2020`: SQL compiles `(t.year != ?)` where tracks with `year IS NULL` evaluate to `UNKNOWN` and are silently excluded instead of matched.
- **Expected vs Actual**: Expected non-finite/negative date operands to be safely rejected without throwing and `year != 2020` to include tracks whose year is unset (or document/handle `NULL` explicitly); actual throws on non-finite values and drops untagged-year tracks on `neq`.
- **Suggested fix**: Validate `rawVal.isFinite` (and `>= 0` for day-window ops) in `_compilePredicate()`, and compile `SmartOp.neq` on nullable numeric fields (`year`) as `($expr IS NULL OR $expr != ?)`.

---

### 22. Toggling `repairLegacyTagEncoding` and rescanning orphans existing `artist_aliases` and `artist_no_split` rules and alters artist groupings
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/library/library_scanner.dart:724-731`
  ```dart
  if (config.repairLegacyTagEncoding) {
    final repaired = TagEncodingRepair.tryRepair(rawTagArtist);
    artist = repaired.text;
    storedRawArtist = repaired.isRepaired ? rawTagArtist : null;
  ```
- **Scenario**: A user scans a library with `repairLegacyTagEncoding = false` (or `true`), creates an `artist_aliases` merge or `artist_no_split` exception keyed by `TextNormalizer.normalize(artist)`, and later toggles `repairLegacyTagEncoding` and force-rescans. While `track_identity` stays anchored to `COALESCE(raw_artist, artist)`, `main.tracks.artist` switches between raw garbled text and repaired text, and `rebuildArtistLinksSync()` regenerates `main.track_artists` from the new `main.tracks.artist`—orphaning existing alias/no-split keys and triggering new Arabic `" و "` splits when repaired.
- **Expected vs Actual**: Expected toggling tag encoding repair not to silently break previously configured artist aliases or no-split entries; actual orphans user alias/no-split rules and splits or reshuffles artist entries on rescan.
- **Suggested fix**: Record or resolve aliases/no-split rules against both repaired and raw artist keys during `rebuildArtistLinksSync()`, or warn/migrate affected aliases when toggling `repairLegacyTagEncoding`.

---

### 23. Date-dependent tests seed fixed `2026-06`/`2026-11` dates while production code under test reads the real clock (`DateTime.now()`)
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `test/ui/stats/stats_view_test.dart:273-282` (also `test/features/smart_playlists/smart_playlist_evaluator_test.dart:622-645`, `lib/library/sqlite_library_repository.dart:107-111`, `test/library/fast_relink_test.dart:201-248`)
  ```dart
  home: AppShell(
    engine: engine,
    ...
    statsClock: () => fakeNow,
  ),
  ```
- **Scenario**: (a) `test/ui/stats/stats_view_test.dart` seeds fixed `DateTime(2026, 11, 20..25)` tracks and play events and passes `statsClock: () => fakeNow` to `AppShell`, but omits `homeClock`, so the initial `HomeController` reads real `DateTime.now()` (causing `mostPlayedThisMonth` and `forgottenFavorites` queries to run against the live system date `2026-12-13` rather than `2026-11-27`). (b) `test/features/smart_playlists/smart_playlist_evaluator_test.dart` passes `clock: () => DateTime.utc(2026, 6, 15, 12, 0)` to `SqliteLibraryRepository.openFile()` and calls `repo.ensureBuiltInSmartPlaylists()`, but `SqliteLibraryRepository._` never forwards `clock` to `SqliteSmartPlaylistsStore` (line 107), so `ensureBuiltInSmartPlaylists()` reads real `DateTime.now()` for `added_this_year` and timestamps. (c) `test/library/fast_relink_test.dart` seeds `DateTime.utc(2026, 11, 20..25)` and calls `repo.reconcileTrackIdentities()` without `now:`.
- **Expected vs Actual**: Expected tests seeding fixed dates to inject a fake clock into every component invoked under test; actual leaks real `DateTime.now()` into `HomeController`, `SqliteSmartPlaylistsStore`, and `SqliteIdentityStore`, creating latent date-rollover fragility (e.g., on Jan 1, 2027).
- **Suggested fix**: Pass `homeClock: () => fakeNow` in `stats_view_test.dart`, forward `clock` from `SqliteLibraryRepository.openFile()` into `SqliteSmartPlaylistsStore`, and pass explicit `now:` in `fast_relink_test.dart`.

---

### 24. `StatsController` (`allTime`) and `RecapBuilder.availableMonths()` load every historical `play_events` row into Dart memory instead of aggregating in SQL
- **Severity**: S4
- **Status**: CONFIRMED
- **Location**: `lib/features/wrapped/recap_builder.dart:92-96` (also `lib/ui/stats/stats_controller.dart:137-141`)
  ```dart
  final events = await repository.playEventsBetween(
    DateTime(1970, 1, 1),
    StatsDateRange.endOfLocalDay(now),
    countedOnly: true,
  );
  ```
- **Scenario**: Over several years of heavy listening (e.g., 100,000+ `play_events` rows), opening Wrapped (`availableMonths()`) or selecting `All time` in Stats fetches every single `PlayEvent` row since 1970 from SQLite, instantiates Dart objects for all of them, and loops over them on the UI isolate just to compute monthly counts, totals, and distinct keys.
- **Expected vs Actual**: Expected summary metrics and month lists to be aggregated via SQL `GROUP BY` queries returning dozens of rows; actual allocates O(total lifetime plays) Dart objects synchronously on the UI isolate.
- **Suggested fix**: Add SQL-aggregated repository queries for monthly recap summaries and period KPIs/bars instead of loading all raw `play_events` into Dart memory.

---

### 25. `LibraryScanner` compares `p.normalize`-d `scannedPaths` against raw DB `existingFiles` keys and lacks `\\?\` support for Windows paths exceeding 260 characters
- **Severity**: S4
- **Status**: CONFIRMED
- **Location**: `lib/library/library_scanner.dart:631-632, 901`
  ```dart
  final filePath = p.normalize(entity.path);
  scannedPaths.add(filePath);
  ```
- **Scenario**: (a) If any legacy row in `main.tracks` was inserted with an unnormalized path (e.g., forward slashes or redundant separators), `computeMissingPaths()` checks `!scannedPaths.contains(path)` using raw string equality, causing the scanner to re-insert a duplicate track under the normalized path and delete the old row instead of recognizing it as unchanged. (b) On Windows systems without OS-level `LongPathsEnabled`, scanning deeply nested album directories (>260 chars) fails `listSync()` / `statSync()` without `\\?\` prefixing (and triggering `unreadableDirsCount > 0` silently suppresses missing-file removal for the entire folder).
- **Expected vs Actual**: Expected scan path comparison to use canonical keys and deeply nested folders to be scanned cleanly or surfaced explicitly; actual relies on raw string equality for `existingFiles`/`scannedPaths` and cannot traverse >260-char paths on standard Windows configs.
- **Suggested fix**: Index `existingFiles` and `scannedPaths` by `FilePathUtils.canonicalKey()` during scan diffing and document/handle Windows extended-length path traversal where supported.

---

## Verified-OK (10 End-to-End Traced Behaviors)

1. **Zero writes, renames, or deletes to user audio files (`dart:io` exhaustive audit)**: Every `writeAsBytes*`, `writeAsString*`, `openWrite`, `openSync`, `rename*`, `delete*`, and `copy*` call across all of `lib/` was audited and classified: all writes target only AppData (`library.db`, `userdata.db`, backups/quarantine, `covers/`, `lyrics/`, logs, JSON settings/session, single-instance lock, tray `.ico`) or explicit user-chosen `.m3u`/`.m3u8` (`M3u.writeM3uAtomically`, which refuses all `knownAudioExtensions` and existing non-playlist files) and `.png` (`WrappedImageExporter.writePngAtomically`, which refuses any non-`.png` extension). Audio files are strictly read-only.
2. **Smart playlist SQL injection safety (`sqlite_smart_playlists_store.dart` + `smart_playlist_models.dart`)**: All fields, operators, match modes, and sort directions are parsed through strict whitelisted enums (`SmartField`, `SmartOp`, `SmartMatchMode`, `SmartSortDir`); unknown JSON keys/versions/fields/ops are rejected (`hasInvalidRules == true` and skipped without SQL execution); every user operand is bound via `?` parameters with `LIKE` wildcards (`\`, `%`, `_`) escaped; result count is hard-capped at `kSmartPlaylistMaxResults` (5,000); missing tables (e.g., un-migrated v3 Safe Read-Only) degrade gracefully to empty results.
3. **All SQL statements in `lib/library/sqlite/*` are schema-qualified (`main.` vs `$u.`/`userdata.`) and never assume cross-file atomic commits**: Every table reference in queries and mutations specifies `main.` or `userdata.`/`$u.`, and cross-database operations (`upsertTracks` on `main` + `reconcileIdentities` on `userdata`, `mergeArtists` on `userdata` + `rebuildArtistLinks` on `main`, legacy migration steps (b)/(c)/(d)) execute in separate single-database transactions with rollback on error.
4. **Safe Read-Only enforcement across all user-data write stores**: Every user-data mutating method in `SqliteCollectionsStore`, `SqliteArtistsStore`, `SqliteHistoryStore`, `SqliteSmartPlaylistsStore`, `SqliteIdentityStore` (via `_canWrite`), and `SqliteUserDataBackupService` checks `UserDataAccessMode.safeReadOnly` and throws `UserDataReadOnlyException` (or cleanly no-ops for background identity/backup tasks) while keeping all read queries functional against `userdata` or legacy `main` tables.
5. **Legacy migration 4-step crash-recoverable state machine (`legacy_userdata_migrator.dart`)**: Enforces verified pre-split backup before any schema mutation (entering `safeReadOnly` on backup failure), copies in FK-safe order with per-table row-count and PK checksum verification inside step (b) before committing `copied_verified`, renames `main` tables to `legacy_*` in step (c), marks `complete` in step (d), and deterministically recovers from crashes between steps (b)-(c) and (c)-(d).
6. **Userdata schema v1→v4 upgrade backup gating (`userdata_migrator.dart` + `sqlite_library_repository.dart`)**: `UserDataMigrator.apply()` invokes `onBeforeUpgrade(currentVersion, kUserDataSchemaVersion)` before executing DDL upgrades on existing databases; if the verified pre-migration backup fails, `UserDataUpgradeBackupException` aborts the upgrade without bumping `PRAGMA userdata.user_version` and transitions cleanly to `safeReadOnly`.
7. **Scanner removal safety guards and adds-before-removals ordering (`library_scanner.dart` + `folder_availability_service.dart`)**: Adds/updates are flushed before `removeTracksByPath` runs; missing-path removal is completely suppressed when a scan is cancelled, when any directory listing fails (`unreadableDirsCount > 0`), when a folder root is unavailable/offline, or when the 50% mass-removal safety valve trips (requiring explicit confirmation). `Directory.listSync(followLinks: false)` prevents symlink/junction infinite recursion.
8. **Folder watcher debounce, stability probe, and self-suppression (`folder_watcher_service.dart`)**: Filesystem events ignore unsupported extensions, coalesce bursts via per-folder debounce timers, probe file size/mtime stability across two consecutive checks (skipping zero-byte or actively written files), and ignore watcher triggers while a scan is already running.
9. **Track identity relink ambiguity guards and raw-tag anchoring (`sqlite_identity_store.dart`)**: Relinking requires a unique 1-to-1 match on exact `(size_bytes, duration_ms)` or `(title_key, artist_key, album_key)` within `±1500ms`, enforces both forward and reverse ambiguity guards (never relinking when >1 candidates or >1 missing identities collide), preserves `missing_since_ms` without deleting user data on transient absence, and anchors identity keys to `COALESCE(raw_title/raw_artist/raw_album, title/artist/album)` so toggling tag encoding repair does not break relink matching.
10. **Track search & sort-key synchronization on settings change and track upsert (`sqlite_tracks_store.dart` + `migrations.dart` + `app_shell.dart`)**: `SqliteTracksStore.upsertTracks()` reads the active `sort_ignore_articles` and `sort_script_order` from `main.meta` and computes `title_sort_key`, `artist_sort_key`, `album_sort_key`, and `search_text` via `TextNormalizer.normalizeForSearch()` (matching the query-time `normalizeForSearch()` in `search()`), and `AppShell._syncSortPreferencesFromSettings()` invokes `repository.syncSortPreferences()` → `SchemaMigrator.rebuildSortKeysSync()` whenever sort preferences or language change.
