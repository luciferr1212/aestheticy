# AUDIT-C — App Shell, UI, Platform Integration, Settings & Localization

**Scope**: `lib/app/**`, `lib/ui/**`, `lib/platform/**`, `lib/features/integration/**`, `lib/features/persistence/**`, `lib/features/library/**`, localization (`lib/ui/l10n/**`), and corresponding unit/widget tests.  
**Static Analysis**: `flutter analyze lib/app lib/platform lib/features/integration lib/features/persistence lib/ui` — **0 issues**.  
**Test Execution**: `flutter test` on AUDIT-C suites (`test/app`, `test/platform`, `test/features/integration`, `test/features/persistence`, `test/architecture`, `test/ui/settings`, `test/ui/shell`, `test/ui/mini_player`, `test/ui/l10n`, `test/ui/rtl_guard_test.dart`, `test/ui/transport_direction_test.dart`, `test/ui/quick_search`, `test/ui/now_playing/metadata_link_test.dart`, `test/ui/library/library_search_test.dart`) — **316/316 passed**.  
**Date-Dependence Check**: Audited all AUDIT-C test files seeding `DateTime(202x)` (`open_files_coalescer_test.dart`, `media_session_controller_test.dart`, `open_files_and_transient_test.dart`, `versioned_json_store_test.dart`, `home_controller_test.dart`, `home_view_test.dart`, `stats_controller_test.dart`, `stats_view_test.dart`, `wrapped_view_test.dart`, `queue_earlier_section_test.dart`, `library_health_ui_test.dart`); every test exercising relative time windows injects a fake `clock` callback, so **0 date-dependent tests** were found in AUDIT-C scope.

**Summary**: **21 findings** — **2 S1**, **14 S2**, **4 S3**, **1 S4**.

---

## S1 Findings

### 1. Unexpected startup failures in `AppBootstrap.initialize()` leave a windowless zombie process holding the single-instance lock
- **Severity**: S1
- **Status**: CONFIRMED
- **Location**: `lib/main.dart:57-59`, `lib/main.dart:77-80`, `lib/app/app_bootstrap.dart:231-234`
```dart
    final result = await AppBootstrap.initialize(
      launchArgs: launchArgs,
      singleInstanceService: singleInstance,
```
```dart
    final eqStore = factories.createEqStore?.call() ?? EqStore();
    await eqStore.init();
    final eqController = EqController(engine: engine, store: eqStore);
```
- **Scenario**: During cold start, any step after `library.init` throws unexpectedly (for example `eqController.applyAll()`, `settingsStore.init()`, `restoreSession()`, `closeInterruptedPlayEvents()`, `userCollections.init()`, or `trayWindowController.init()`). In addition, if `library.init` throws at `lib/app/app_bootstrap.dart:179-187`, the already-initialized `MpvAudioEngine` and `PlaybackController` are never disposed.
- **Expected vs Actual**: Expected startup to catch any fatal bootstrap exception, dispose partially initialized resources and the single-instance lock, and either display an error UI or terminate cleanly. Actual: only `audio.init` and `library.init` are wrapped in `try/catch`; any other exception escapes into `runZonedGuarded` (`lib/main.dart:77-84`), which logs and returns without calling `runApp()`, `singleInstance.dispose()`, or `exit()`, leaving a silent windowless zombie process that permanently holds `instance.lock` and blocks subsequent launches.
- **Suggested Fix**: Wrap the entire `AppBootstrap.initialize()` body in a top-level `try/catch` that disposes all already-created resources and the single-instance service on error, and renders a fatal startup error app or exits cleanly.

### 2. Application shutdown never closes SQLite databases (`library.db` / `userdata.db`) or disposes `AudioEngine` / `PlaybackController`
- **Severity**: S1
- **Status**: CONFIRMED
- **Location**: `lib/features/integration/app_shutdown.dart:112-122`, `lib/features/integration/tray_window_controller.dart:288-290`, `lib/app/aestheticy_app.dart:742-747`
```dart
      _runStep('Step 10 (file drop & battery cleanup)', () async {
        batteryEffectsController?.dispose();
        if (fileDropService != null) {
```
```dart
      await shutdownCoordinator.shutdown();
      await windowService.destroy();
      onExit?.call();
```
- **Scenario**: User quits the app from the tray menu or closes the window with `closeBehavior == 'exit'`.
- **Expected vs Actual**: Expected shutdown to cleanly close `LibraryRepository` (checkpointing and closing `library.db` and attached `userdata.db`) and dispose `PlaybackController` / `MpvAudioEngine` before destroying the Win32 window. Actual: `AppShutdownCoordinator` has no steps for closing SQLite or disposing the audio engine/controller, and `AestheticyApp.dispose()` neither closes `_repository` nor disposes externally-injected `_engine`/`_playbackController`, leaving SQLite WAL files uncheckpointed and native mpv handles open when `windowService.destroy()` terminates the process.
- **Suggested Fix**: Add repository close and playback/audio engine disposal steps to `AppShutdownCoordinator.shutdown()` after session snapshot and play-recorder flush complete.

---

## S2 Findings

### 3. Mini player close flashes the full desktop window frame before hiding or exiting
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/app/window_lifecycle.dart:96-110`, `lib/app/window_lifecycle.dart:52-57`, `lib/ui/mini_player/mini_player_controller.dart:243-246`
```dart
    try {
      await miniPlayerController.restoreFrameForClose();
    } catch (e, st) {
```
```dart
    await windowService.setFrameless(false);

    _mode = MiniPlayerMode.normal;
    notifyListeners();
```
- **Scenario**: User switches to Mini Player and clicks its close button (`handleMiniCloseRequested`) or triggers an OS window close (`onExitRequested` / `closeRequested`).
- **Expected vs Actual**: Expected the window to hide immediately while still in mini geometry and then silently restore normal frame state off-screen before finishing hide/quit. Actual: `restoreFrameForClose()` runs before `windowService.hide()` (and `closeRequested` also fires an unawaited concurrent `restoreFrameForClose()`), visibly un-pinning, resizing to full desktop dimensions, maximizing, restoring the title bar, and calling `notifyListeners()` to mount `AppShell` on screen for several frames before the window hides or destroys.
- **Suggested Fix**: Hide the window first when closing from mini mode, then restore normal window geometry/chrome off-screen without racing an unawaited `closeRequested` listener.

### 4. Clicking the tray icon hides an already-minimized window instead of restoring it
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/integration/tray_window_controller.dart:315-322`
```dart
  Future<void> _toggleWindowVisibility() async {
    if (_isWindowVisible) {
      await windowService.hide();
```
- **Scenario**: User minimizes the window via the Windows title-bar minimize button (leaving `_isWindowVisible == true` because OS minimize events never update `_isWindowVisible`), then left-clicks the system tray icon to bring the app back.
- **Expected vs Actual**: Expected clicking the tray icon while minimized to call `restore()`, `show()`, and `focus()`. Actual: `_toggleWindowVisibility()` sees `_isWindowVisible == true` without checking `await windowService.isMinimized()`, so it calls `windowService.hide()` and hides the window completely to the tray instead of restoring it.
- **Suggested Fix**: Check `await windowService.isMinimized()` inside `_toggleWindowVisibility()` and route minimized windows to `showAndBringToFront()` instead of hiding them.

### 5. `MetadataNavHelper.openAlbum()` navigates without an `AlbumSummary`, causing missing cover/artist/year/count and merging same-named albums across artists
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/now_playing/metadata_link.dart:151-155`, `lib/ui/shell/widgets/app_shell_destination_view.dart:212-217`, `lib/ui/library/album_detail_view.dart:140-145`
```dart
    if (leaveFullScreenFirst) {
      navigator.goBack();
    }
    navigator.openAlbumDetail(trimmed);
```
```dart
        final album = navigator.selectedAlbum ??
            AlbumSummary(
              album: navigator.selectedAlbumId ?? '',
```
- **Scenario**: User clicks an album name `MetadataLink` in Now Playing, Bottom Bar, Full Screen, or Queue for an album such as `"Greatest Hits"` (or any album with cover/year/artist metadata).
- **Expected vs Actual**: Expected `AlbumDetailView` to display that specific album's cover, artist, year, track count, and tracks only. Actual: `openAlbum()` passes `album: null`, so `AppShellDestinationView` fabricates a blank `AlbumSummary(album: id, trackCount: 0)` with null `albumArtist`, `identityKey`, `coverKey`, and `year`; `tracksOfAlbum()` falls back to `WHERE album = ?` (merging tracks from different artists sharing the album title), and `AlbumDetailView` never backfills `_album` metadata from loaded tracks or `LibraryDataCache` (whose `_onCacheChanged` lookup also misses because `AlbumIdentity.forSummary` has an empty artist).
- **Suggested Fix**: Pass the track's album artist and cover/identity context into `MetadataNavHelper.openAlbum()` (resolving the matching `AlbumSummary` from `LibraryDataCache` or repository) and hydrate `_album` metadata in `AlbumDetailView` when opened by title alone.

### 6. Entering and exiting Mini Player unmounts `AppShell`, stranding a dead `onReadOnlyBlocked` callback, re-running startup recovery scans, and losing shell state
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/app/aestheticy_app.dart:899-907`, `lib/ui/shell/app_shell.dart:228-239`, `lib/ui/shell/app_shell.dart:278-283`
```dart
                home: _miniPlayerController.isMini
                    ? MiniPlayerView(
                        controller: _miniPlayerController,
```
```dart
    _userCollections.onReadOnlyBlocked ??= _showReadOnlyBlockedNotice;
    if (!_userCollections.isLoaded) {
      _userCollections.init();
```
- **Scenario**: User enters Mini Player and later returns to the main window (for instance while in Safe Read-Only mode or after a startup library-corruption recovery report).
- **Expected vs Actual**: Expected Safe Read-Only snackbars to keep working, startup notices/rescans to run only once per app launch, and view/scroll/side-panel state to survive a mini-player round trip. Actual: swapping `MaterialApp.home` disposes `AppShell` without clearing `_userCollections.onReadOnlyBlocked`; on remount, `??=` retains the dead closure (whose `if (!mounted) return;` silently drops every future Safe Read-Only notification), `initState` re-runs `_handleStartupReport()` (re-showing notices and re-triggering `rescanAll()`), and transient view state is destroyed.
- **Suggested Fix**: Clear `_userCollections.onReadOnlyBlocked` in `AppShell.dispose()` (or bind it in `AestheticyApp` using the root scaffold messenger), guard `_handleStartupReport()` so it executes at most once per app launch, and keep `AppShell` mounted or preserve its state across mini-player transitions.

### 7. Persistence and collection write failures are silently dropped because `onError` is never wired on any store, and UI save handlers drop non-read-only exceptions
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/app/app_bootstrap.dart:204-206`, `lib/ui/library/smart_playlist_editor_sheet.dart:308-316`, `lib/ui/library/track_actions_menu.dart:407-409`
```dart
    final settingsStore =
        factories.createSettingsStore?.call() ?? SettingsStore();
    await settingsStore.init();
```
```dart
    } catch (e, st) {
      AppLogger.instance.warn(
        'SmartPlaylistEditor',
```
```dart
                onPressed: () {
                  collections.addToPlaylist(pl.id, [track.path]);
                },
```
- **Scenario**: Disk becomes full, permissions fail, or a SQLite write error occurs while saving settings, EQ, artist names, session, lyrics offset, smart playlists, favorites, ratings, or playlist membership.
- **Expected vs Actual**: Expected the user to see a localized error notice via `ErrorPresenter` or snackbar when a persistence write fails. Actual: none of `SettingsStore`, `EqStore`, `ArtistNameStore`, `SessionStore`, `LyricsOffsetStore`, or `UserCollections` have their `onError` callback wired anywhere in `AppBootstrap`/`AestheticyApp`/`AppShell`; `SmartPlaylistEditorSheet._save()` catches and logs failures without showing any message to the user; and `TrackActionsMenu` invokes `addToPlaylist`, `toggleFavorite`, and `setRating` unawaited with no error handling.
- **Suggested Fix**: Wire `onError` on all persistence stores and `UserCollections` to a centralized user-facing error presenter, display localized error feedback in `SmartPlaylistEditorSheet._save()`, and handle write failures from `TrackActionsMenu` actions.

### 8. Root `ListenableBuilder` in `AestheticyApp` rebuilds the entire `MaterialApp` and calls `buildAppTheme()` on every volume, EQ, or settings mutation
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/app/aestheticy_app.dart:831-839`, `lib/app/aestheticy_app.dart:861-866`
```dart
    return ListenableBuilder(
      listenable: Listenable.merge([
        _settingsStore,
```
```dart
              child: MaterialApp(
                navigatorKey: _navigatorKey,
                title: 'Aestheticy',
```
- **Scenario**: User drags the volume slider, adjusts an equalizer band, toggles the side panel, or changes any minor setting.
- **Expected vs Actual**: Expected only widgets depending on the changed slice (e.g., volume slider, EQ curve, theme font, or text scale) to rebuild. Actual: merging `_settingsStore`, `_eqController`, `_artistNameStore`, `_glassController`, `_localeController`, and `_miniPlayerController` at the root causes `MaterialApp` and `buildAppTheme(uiFont: ...)` to rebuild the entire application subtree on every slider drag tick and store notification.
- **Suggested Fix**: Narrow the root listener to only theme/locale/textScale/mini-mode changes (caching the `ThemeData` by `uiFont`) and let descendant scopes listen to `_eqController`, `_artistNameStore`, and granular settings slices independently.

### 9. `SettingsLibraryHealthControls` re-runs a full-library `File.existsSync()` scan on every `ScanService` progress tick while Settings is open
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/settings/widgets/settings_library_health_section.dart:59`, `lib/ui/settings/widgets/settings_library_health_section.dart:102-114`, `lib/features/library/folder_management_sheet.dart:77-81`
```dart
  void _onServiceChanged() {
    if (!mounted) return;
    unawaited(_loadReport());
```
```dart
      final report = await buildLibraryHealthReport(
        repository: widget.repository,
        availabilityService: availability,
```
- **Scenario**: User triggers a library rescan (or folder watcher scans a library with thousands of tracks) while the Settings view or Folder Management sheet is open.
- **Expected vs Actual**: Expected the Library Health report and folder list to refresh only when a scan finishes (or throttled/debounced), not on every individual file progress notification. Actual: `SettingsLibraryHealthControls._onServiceChanged()` calls `buildLibraryHealthReport()`—which queries every track from SQLite and executes synchronous `File(path).existsSync()` on every track—on every `ScanService` progress notification, severely stalling the UI isolate; similarly `FolderManagementSheet._onScanChanged()` calls `repository.listFolders()` on every progress tick, and `TracksView.initState()` (`lib/ui/library/tracks_view.dart:59-66`) unconditionally runs `listTracks(limit: 100000)` on every tab switch even when `dataCache.tracks` is already populated.
- **Suggested Fix**: Refresh `SettingsLibraryHealthControls` and `FolderManagementSheet` only on scan completion/folder changes (with in-flight coalescing), and skip `TracksView._loadTracks()` when `dataCache.tracks` is already warm.

### 10. Synchronous `CoverCache.hasCover()` (`existsSync()` + `lengthSync()`) runs inside `build()` on every visible library, queue, playlist, and mini-player row
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/library/track_table.dart:634-636` (also `lib/ui/library/widgets/album_tiles.dart:343`, `lib/ui/queue/widgets/queue_row.dart:324`, `lib/ui/mini_player/mini_player_view.dart:152`, `lib/ui/library/playlists_view.dart:672`)
```dart
  Widget build(BuildContext context) {
    Widget image;
    if (coverKey != null && CoverCache.hasCover(coverKey!)) {
```
- **Scenario**: User scrolls through a large Tracks table, Albums grid, Playlists view, or Queue panel on Windows (especially with real-time antivirus or slower disk I/O).
- **Expected vs Actual**: Expected `build()` methods to perform zero synchronous filesystem syscalls by relying on an in-memory cover-availability index or `Image.file` error fallback. Actual: every visible row/tile executes `CoverCache.hasCover(coverKey)` during `build()`, performing two synchronous OS stat calls (`existsSync()` and `lengthSync()`) on the UI thread per item per rebuild.
- **Suggested Fix**: Maintain an in-memory set of known cover keys in `CoverCache` (populated once asynchronously and updated on writes/deletes) so `hasCover()` is an O(1) memory lookup with no synchronous disk I/O in `build()`.

### 11. `FullScreenView` runs its 30 fps ambient `Ticker` continuously even when `GlassQuality` is `light` or `off`
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/now_playing/full_screen_view.dart:168-174`, `lib/ui/now_playing/full_screen_view.dart:203-208`
```dart
    final glassCtrl = GlassScope.maybeOf(context);
    _pauseAmbientForBattery = glassCtrl?.reduceEffectsForBattery ?? false;
    final reduceMotion = widget.settingsStore.settings.reduceMotion;
```
```dart
    if (!mounted ||
        widget.settingsStore.settings.reduceMotion ||
        _pauseAmbientForBattery) {
```
- **Scenario**: User sets Glass Quality to `Light` or `Off` (with `reduceMotion == false` and plugged into AC power) and opens Full Screen mode.
- **Expected vs Actual**: Expected the ambient blob animation `Ticker` to stay stopped whenever `GlassQuality` is `light` (which renders a static painter) or `off` (which renders a flat color). Actual: `_syncTickerWithSettings()` and `didChangeAppLifecycleState()` only check `reduceMotion` and `_pauseAmbientForBattery`, leaving the 30 fps `Ticker` running and mutating `_phaseNotifier` continuously while nothing animates.
- **Suggested Fix**: Include `GlassQuality.light` and `GlassQuality.off` in `FullScreenView`'s ambient pause condition so the `Ticker` only runs when `GlassQuality.full` is active.

### 12. Mini Player shortcut inconsistencies: `Ctrl+M` does not exit mini mode, `Ctrl+Shift+G` opens Design Gallery inside the 480×170 window, and `Ctrl+M`/`F11` fire while modal dialogs are open
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/mini_player/mini_player_view.dart:80-93`, `lib/app/aestheticy_app.dart:803-809`, `lib/ui/shell/global_playback_keys.dart:153-161`
```dart
    final galleryBinding = registry.bindingFor('view.designGallery');
    if (galleryBinding != null &&
        !(isTextFocused && galleryBinding.isSingleKeyOrShiftOnly) &&
```
```dart
  static const Set<String> _popupTolerantActions = {
    'view.fullScreen',
    'view.miniPlayer',
```
- **Scenario**: (a) While in Mini Player, user presses `Ctrl+M` (the toggle Mini Player shortcut shown in the cheat sheet); (b) while in Mini Player, user presses `Ctrl+Shift+G`; (c) while a modal dialog (e.g., Create Playlist or Shortcuts Cheat Sheet) is open in `AppShell`, user presses `Ctrl+M`.
- **Expected vs Actual**: Expected `Ctrl+M` to toggle Mini Player off, `Ctrl+Shift+G` to be blocked in mini mode just like `Ctrl+K` (`aestheticy_app.dart:811`), and mode-switching shortcuts (`view.miniPlayer`, `view.fullScreen`) to be blocked while a modal dialog is open. Actual: `MiniPlayerView` leaves `onEnterMiniPlayer: null` so `Ctrl+M` does nothing; `Ctrl+Shift+G` pushes the full Design Gallery route inside the 480×170 frameless mini window; and `_popupTolerantActions` allows `Ctrl+M` during an open dialog, shrinking the window around the stranded modal dialog.
- **Suggested Fix**: Wire `onEnterMiniPlayer: widget.controller.exit` in `MiniPlayerView`, guard `view.designGallery` with `if (!_miniPlayerController.isMini)` in `AestheticyApp`, and remove `view.miniPlayer` and `view.fullScreen` from `_popupTolerantActions`.

### 13. Clearing the Quick Search field does not advance `_activeQueryToken`, allowing an in-flight search to repopulate stale results into an empty search box
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/quick_search/quick_search_overlay.dart:178-188`, `lib/ui/quick_search/quick_search_overlay.dart:198-225`
```dart
    if (trimmed.isEmpty) {
      setState(() {
        _query = '';
```
```dart
      if (token != _activeQueryToken || !mounted) return;
```
- **Scenario**: User opens Quick Search (`Ctrl+K`), types a query, waits >120 ms so `_executeSearch` starts awaiting repository queries, and immediately clears the search input before those futures resolve.
- **Expected vs Actual**: Expected clearing the query to invalidate all in-flight searches so the overlay stays in its empty state. Actual: the `trimmed.isEmpty` branch resets `_artists`/`_albums`/`_tracks` without incrementing `_activeQueryToken`, so when the earlier `_executeSearch` resolves, `token == _activeQueryToken` is still `true` and stale results appear beneath an empty search box.
- **Suggested Fix**: Increment `_activeQueryToken` inside `_onQueryChanged()` whenever `trimmed.isEmpty` (and also verify `_query.trim().isNotEmpty` before applying results).

### 14. Destructive actions execute immediately without confirmation: removing a library folder and resetting all custom shortcuts
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/features/library/folder_management_sheet.dart:128-132`, `lib/features/library/folder_management_sheet.dart:308-312`, `lib/ui/settings/widgets/settings_shortcuts_section.dart:222-225`
```dart
  Future<void> _removeFolder(LibraryFolder folder) async {
    if (folder.id == null) return;
    await widget.scanService.removeFolder(folder.id!);
```
```dart
  void _resetAll() {
    widget.settingsStore.update((s) => s.copyWith(shortcutOverrides: const {}));
    _stopRecording();
```
- **Scenario**: User accidentally clicks the trash icon next to a music folder in `FolderManagementSheet`, or clicks "Reset all to defaults" in the Shortcuts settings section after customizing many keybindings.
- **Expected vs Actual**: Expected a confirmation dialog before removing an entire indexed library folder (and all its tracks from the library database) or wiping all customized keyboard shortcuts. Actual: both actions execute destructively on a single click with no confirmation or undo.
- **Suggested Fix**: Show a localized confirmation dialog before removing a library folder in `FolderManagementSheet` and before clearing all shortcut overrides in `SettingsShortcutsSection`.

### 15. Playlist dialogs in `track_actions_menu.dart` leak `TextEditingController`s, use `context`/`setState` unsafely across `await`, expose raw `e.toString()`, and permit double-submission
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/library/track_actions_menu.dart:22-23`, `lib/ui/library/track_actions_menu.dart:74`, `lib/ui/library/track_actions_menu.dart:301-306`
```dart
  final controller = TextEditingController();
  String? errorMessage;
```
```dart
              setState(() => errorMessage = e.toString());
```
```dart
                if (dialogCtx.mounted) {
                  Navigator.of(dialogCtx).pop(false);
                  ScaffoldMessenger.of(context).showSnackBar(
```
- **Scenario**: User opens Create Playlist, Rename Playlist, or Delete Playlist dialogs, submits twice quickly, or dismisses the dialog while an async collection call is pending or fails.
- **Expected vs Actual**: Expected controllers to be disposed after dialog dismissal, async continuations to guard `mounted` on the exact `BuildContext` used, errors to show localized messages, and submit buttons to disable while saving. Actual: `controller` is never disposed in `showCreatePlaylistDialog` or `showRenamePlaylistDialog`; `setState(() => errorMessage = e.toString())` runs without checking `innerCtx.mounted` and exposes raw Dart exception strings; `showDeletePlaylistDialog` calls `ScaffoldMessenger.of(context)` using the outer `context` without checking `context.mounted`; and none of the three dialogs disable their submit button during the `await`, permitting duplicate playlist creation/mutations on double-click.
- **Suggested Fix**: Move the dialogs to `StatefulWidget`s that dispose their `TextEditingController`s, track an `_isSubmitting` guard, check `mounted` on every `BuildContext` after `await`, and map unexpected errors to localized strings.

### 16. RTL directionality and localization defects in volume slider rows and `FolderManagementSheet`
- **Severity**: S2
- **Status**: CONFIRMED
- **Location**: `lib/ui/shell/widgets/bottom_bar_end_controls.dart:67-73`, `lib/ui/now_playing/widgets/now_playing_controls.dart:291-298`, `lib/features/library/folder_management_sheet.dart:293-297`
```dart
                      return Row(
                        children: [
                          const Icon(
```
```dart
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
```
```dart
                      title: Text(
                        folder.path,
                        maxLines: 1,
```
- **Scenario**: User switches app language to Arabic (RTL, with Arabic-Indic numerals enabled) and opens the bottom-bar volume popup, Now Playing volume control, or Folder Management sheet.
- **Expected vs Actual**: Expected volume sliders to remain LTR (low on left, high on right, matching seek bars and `EqualizerPanelCard`), Windows file paths and scan timestamps to render LTR without bidi scrambling, and scan progress counters to use localized numerals. Actual: both `BottomBarEndControls` and `NowPlayingVolumeControl` omit `Directionality(textDirection: TextDirection.ltr)`, reversing the volume icons and slider fill in RTL; `FolderManagementSheet` renders `folder.path` and `_formatDateTime` without LTR directionality (`BidiText`/LTR wrapper) and passes raw ASCII `${progress.processed}` / `${progress.found}` / `${progress.added}` instead of `formatCountLocalized`.
- **Suggested Fix**: Wrap the volume slider `Row`s in `Directionality(textDirection: TextDirection.ltr)`, render folder paths and timestamps with LTR directionality in `FolderManagementSheet`, and localize scan counter digits with `context.localizeDigitsText`.

---

## S3 Findings

### 17. Transient file-read `IOException` / `FileSystemException` causes `VersionedJsonStoreHelper.load()` to quarantine and reset settings/store files to defaults
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/features/persistence/versioned_json_store.dart:140-149`
```dart
    } catch (e, st) {
      (logger ?? AppLogger.instance).warn(
        storeName,
```
- **Scenario**: On Windows, antivirus software or a backup utility temporarily locks `ui_settings.json`, `eq_settings.json`, `artist_names.json`, or `session.json` during app startup, causing `readAsStringSync()` to throw a `FileSystemException`.
- **Expected vs Actual**: Expected only syntax/schema corruption (`FormatException` / `TypeError`) to quarantine the file as `.bad-<ts>`, while transient I/O sharing violations retry briefly or preserve the file without resetting defaults. Actual: the blanket `catch (e, st)` treats any `FileSystemException` identically to corrupt JSON, calls `quarantineCorruptSync`, and returns empty defaults—which the next settings mutation then writes over the user's configuration.
- **Suggested Fix**: Distinguish `FormatException`/schema errors (quarantine) from `FileSystemException` read locks (retry with short backoff and avoid quarantining/overwriting on transient I/O errors).

### 18. `AestheticyApp` resource lifecycle leaks: duplicate `bindGlassController` listener, undisposed `_navigator`, and `_waitForLibraryCacheLoaded()` infinite hang
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/app/aestheticy_app.dart:345-346`, `lib/app/aestheticy_app.dart:380`, `lib/app/aestheticy_app.dart:614-629`
```dart
    _glassController = widget.glassController ?? GlassController();
    _settingsStore.bindGlassController(_glassController);
```
```dart
    _navigator = AppNavigator();
```
```dart
    void onCacheChanged() {
      if ((_disposed || _dataCache.isLoaded) && !completer.isCompleted) {
        completer.complete();
```
- **Scenario**: Normal app startup runs `AppBootstrap.initialize()` (which calls `settingsStore.bindGlassController(glassController)` at `lib/app/app_bootstrap.dart:208`) and then mounts `AestheticyApp` (which calls it a second time); or `AestheticyApp` handles an incoming open-file batch while `_dataCache.refresh()` throws or `dispose()` runs first.
- **Expected vs Actual**: Expected one glass-controller binding per controller, disposal of locally created `_navigator`, and `_waitForLibraryCacheLoaded()` to terminate if `dispose()` occurs or cache loading fails. Actual: `bindGlassController` registers a second permanent anonymous listener on `_settingsStore` that is never removed; `_navigator` is never disposed in `AestheticyApp.dispose()`; and `_waitForLibraryCacheLoaded()` hangs forever if `_dataCache.refresh()` fails (never setting `isLoaded = true`) or if `dispose()` runs while awaiting (since `_dataCache.dispose()` does not notify listeners).
- **Suggested Fix**: Avoid re-binding `_glassController` when injected by `AppBootstrap`, dispose `_navigator` in `AestheticyApp.dispose()`, and complete `_waitForLibraryCacheLoaded()` on disposal or cache-load error/timeout.

### 19. Missing request-token race guards on async loads in `SmartPlaylistEditorSheet`, `FullScreenView`, `MiniPlayerView`, `TracksView`, `ArtistsView`, and `SettingsLibraryHealthControls`
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/ui/library/smart_playlist_editor_sheet.dart:279-282`, `lib/ui/now_playing/full_screen_view.dart:186-191`, `lib/ui/library/tracks_view.dart:145-165`
```dart
    try {
      final count = await widget.collections.countSmartPlaylistRules(rules);
      if (mounted) setState(() => _previewCount = count);
```
```dart
  Future<void> _updatePalette(String? coverKey) async {
    final palette = await paletteForCover(coverKey);
    if (!mounted) return;
```
- **Scenario**: User rapidly edits smart playlist rules, skips quickly through multiple tracks in Full Screen or Mini Player (`lib/ui/mini_player/mini_player_view.dart:142-149`), toggles track sort direction quickly (`TracksView._loadTracks`), or triggers overlapping library health refreshes (`SettingsLibraryHealthControls._loadReport`) / artist reloads (`ArtistsView._loadArtists`).
- **Expected vs Actual**: Expected out-of-order async responses from earlier requests to be discarded once a newer request is issued. Actual: none of these methods track an incrementing request token, so a slower earlier response can overwrite newer preview counts, album color palettes, sorted track/artist lists, or library health reports.
- **Suggested Fix**: Add an incrementing request-token check before `setState` in each of these async loaders so only the latest request's result is applied.

### 20. Hard-coded English strings in startup error screens and `DesignGalleryScreen` bypass `AppStrings` localization
- **Severity**: S3
- **Status**: CONFIRMED
- **Location**: `lib/app/init_error_apps.dart:50-51`, `lib/app/init_error_apps.dart:93-97`, `lib/ui/gallery/design_gallery_screen.dart:146-148`
```dart
                        child: Text(
                          'Audio Engine Initialization Failed',
                          style: TextStyle(
```
```dart
            backgroundColor: AppColors.surface,
            title: const Text('Design Gallery — Aestheticy / by mido'),
            actions: [
```
- **Scenario**: An Arabic-locale user hits an audio or library initialization failure on startup, or opens the Design Gallery via `Ctrl+Shift+G`.
- **Expected vs Actual**: Expected all user-visible UI copy to come from `AppStrings` (and be covered by `test/ui/l10n/no_hardcoded_strings_test.dart`, which currently only scans `lib/ui/` while skipping `lib/ui/gallery/` and `lib/app/`). Actual: `AudioInitErrorApp`, `LibraryInitErrorApp`, and `DesignGalleryScreen` contain hard-coded English titles, descriptions, buttons, and snackbar copy.
- **Suggested Fix**: Move startup error and Design Gallery strings into `AppStrings` (falling back to platform locale in `init_error_apps.dart` when `SettingsStore` is unavailable) and extend the no-hardcoded-strings test scope accordingly.

---

## S4 Findings

### 21. `MetadataNavHelper.openArtist()` splits artist strings without consulting user `no_split_artists` exceptions or merged `artist_aliases`
- **Severity**: S4
- **Status**: CONFIRMED
- **Location**: `lib/ui/now_playing/metadata_link.dart:167-177`
```dart
    final splits = ArtistSplitter.split(trimmed);
    if (splits.isEmpty) {
      final key = TextNormalizer.normalize(trimmed);
```
- **Scenario**: User adds a band like `"Simon & Garfunkel"` to `no_split_artists` (or merges an artist alias in Artist Rules) and then clicks that artist's `MetadataLink` in Now Playing, Bottom Bar, Full Screen, or Queue.
- **Expected vs Actual**: Expected `openArtist()` to respect the user's `no_split_artists` rules (navigating directly to the whole artist rather than popping up a split chooser for `"Simon"` and `"Garfunkel"`) and resolve aliases to their canonical artist key. Actual: `openArtist()` calls `ArtistSplitter.split(trimmed)` with no `noSplitSet` and passes the raw un-aliased key to `navigator.openArtistDetail()`.
- **Suggested Fix**: Pass the repository's `noSplitSet` and alias resolution (or look up the canonical artist in `LibraryDataCache`) inside `MetadataNavHelper.openArtist()` before splitting or navigating.

---

## Catch-Classification Spot Check (10 `ignore-silent` Sites)

Spot-checked 10 distinct `ignore-silent` sites across `lib/` (verified against `test/architecture/no_silent_catch_test.dart`):
1. `lib/diagnostics/app_logger.dart:88` — disables file logging if support dir is unwritable (avoids recursion; OK).
2. `lib/features/integration/app_shutdown.dart:136` — final `logger.flush()` during shutdown (cannot log recursively; OK).
3. `lib/features/integration/media_session_controller.dart:172` — optional SMTC cover cache lookup falls back to `null` and debug-logs (OK).
4. `lib/features/lyrics/lyrics_cache.dart:127` — optional disk lyrics cache miss returns `null` and debug-logs (OK).
5. `lib/features/persistence/atomic_file_writer.dart:148` — best-effort `.tmp` file cleanup on failed write, debug-logs (OK).
6. `lib/features/persistence/versioned_json_store.dart:232` — best-effort `.bak` cleanup after atomic write (OK).
7. `lib/library/cover_cache.dart:110` — optional cover cache stat returns `false` on miss and debug-logs (OK).
8. `lib/platform/local_single_instance_service.dart:325` — best-effort temp `instance.json` staging cleanup (OK).
9. `lib/platform/windows/windows_tray_service.dart:60` — optional cached `.ico` validation probe before extraction fallback, calls `AppLogger.swallow` (OK).
10. `lib/ui/queue/widgets/queue_row.dart:328` — `on StateError` fallback when `CoverCache` is uninitialized in widget tests (OK).

**Result**: All 10 spot-checked `ignore-silent` annotations genuinely guard optional caches, temp-file cleanup, or logger recursion—none hide real user-facing errors. The real silent-failure gaps are the unwired store `onError` callbacks and `SmartPlaylistEditorSheet._save()` documented in Finding #7.

---

## Verified-OK List

1. **EN / AR Localization Parity (`lib/ui/l10n/app_strings.dart`)**: Programmatically verified all **875** keys in `AppStrings.en` match **875** keys in `AppStrings.ar` with zero missing or orphaned keys, and verified `artist_rules_sheet.dart`, `folder_management_sheet.dart`, and `smart_playlist_editor_sheet.dart` use `context.t(...)` keys rather than hard-coded English labels.
2. **All 59 `AppSettings` Fields Wired & Versioned Migrations (`lib/ui/settings/app_settings.dart`, `app_settings_codec.dart`, `settings_store.dart`)**: Verified every one of the 59 fields in `AppSettings` is referenced at runtime and persisted across schema migrations `v0 → v7`, with unknown future keys preserved via `VersionedJsonStoreHelper` and invalid/corrupt field values safely clamped/defaulted.
3. **Single-Instance Locking, Constant-Time Auth Token, Bounded Buffering & Coalescing (`lib/platform/local_single_instance_service.dart`, `lib/app/open_files_coalescer.dart`)**: Verified exclusive OS file lock on `instance.lock`, constant-time token verification over loopback HTTP, 64-entry pre-listener buffer, 100 KB body limit, standalone fallback when loopback binding fails, and 350 ms debounce / 3 s max-window deduplicating coalescer for cold-start and forwarded open-with files.
4. **Battery Effects Polling Without Mutating Persisted Settings (`lib/features/integration/battery_effects_controller.dart`)**: Verified polling only runs every 30 seconds while `reduceEffectsOnBattery` is enabled AND the window is visible, stops immediately when hidden/disabled, and downgrades `GlassController.reduceEffectsForBattery` in memory without overwriting the user's persisted `glassQuality` setting.
5. **`GlassButton` Space Guard & Editable-Text Shortcut Isolation (`lib/ui/glass/glass_button.dart`, `lib/ui/shell/global_playback_keys.dart`)**: Verified `GlassButton` intercepts `LogicalKeyboardKey.space` so focused glass controls never trigger double-activation alongside global play/pause, and `GlobalPlaybackKeysHandler` blocks single-key, Shift-only, and reserved modifier shortcuts whenever an `EditableText` has focus.
6. **Quick Search (`Ctrl+K`) Blocked in Mini Player (`lib/app/aestheticy_app.dart:811-819`)**: Verified `search.quick` is explicitly guarded by `if (!_miniPlayerController.isMini)` at the root key handler so `Ctrl+K` cannot open a full-size search overlay inside the mini player.
7. **Shortcuts Cheat Sheet & Registry Single Source of Truth (`lib/ui/settings/shortcut_registry.dart`, `shortcuts_cheat_sheet_dialog.dart`)**: Verified `ShortcutsCheatSheetDialog` renders directly from `registry.cheatSheetEntries()`, reflecting live user overrides, hiding `Space + Arrow` chord entries when `playback.togglePause` is rebound away from bare `Space`, and resolving conflicts deterministically.
8. **Search Token Race Guards in Library Views (`lib/ui/library/albums_view.dart`, `artists_view.dart`, `tracks_view.dart`)**: Verified all three views increment `_searchRequestId` on both search edits and clear/refresh, discarding stale out-of-order search responses and post-clear results (also confirmed by `test/ui/library/library_search_test.dart`).
9. **Navigation History Stack & Scroll/View State Restoration (`lib/ui/shell/app_navigator.dart`, `lib/ui/shell/widgets/view_state_restorer.dart`)**: Verified `AppNavigator` maintains a capped (100-entry) back/forward stack with deduplication, cleanly enters/exits full-screen via history, and `ViewStateRestorer` saves/restores scroll offsets across tab switches with zero-clamp bounds.
10. **Direction-Neutral Transport Controls & Safe File Deletion Boundary (`lib/ui/shell/widgets/bottom_bar_transport.dart`, `lib/ui/now_playing/widgets/now_playing_controls.dart`, `lib/ui/mini_player/mini_player_view.dart`)**: Verified transport controls (previous / play-pause / next) and seek bars remain strictly LTR under Arabic RTL across Bottom Bar, Now Playing, Full Screen, and Mini Player (`test/ui/transport_direction_test.dart`), and confirmed zero UI/platform/settings paths delete or overwrite user audio files (all file writes/deletes are strictly scoped to app-data files, temp files, or user-chosen export destinations).
