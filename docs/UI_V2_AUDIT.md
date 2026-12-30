# Aestheticy — `ui_v2` Read-Only Pre-Build Audit

**Repository**: `aestheticy` (`version: 0.9.0+1`, Dart SDK `^3.13.7`)
**Baseline**: `flutter pub get` succeeded; `flutter analyze` -> **`No issues found! (ran in 74.6s)`**
**Scope**: Read-only codebase audit preparing parallel construction of `lib/ui_v2` alongside `lib/ui`.

---

## S1. STRUCTURE (Weight: 15%)

### S1.1 `lib/` Folder Classification

| Folder | Dart Files | Role | Notes / Key Symbols |
|---|---:|---|---|
| `lib/` (root) | 1 | shared | `lib/main.dart` (`main`, `runAestheticyEntry`) |
| `lib/app` | 10 | shared | Root composition, bootstrap, DI scopes, window lifecycle, fatal error apps (`AestheticyApp`, `AppBootstrap`, `AppServices`, `AppScopes`, `WindowLifecycleCoordinator`, `FeatureFlags`, `AudioInitErrorApp`, `LibraryInitErrorApp`, `StartupFatalErrorApp`) |
| `lib/audio` | 7 | logic | Audio engine & playback core (`AudioEngine`, `MpvAudioEngine`, `FakeAudioEngine`, `PlaybackController`, `PlaybackQueue`, `AudioQualityClassifier`, `audio_models.dart`) |
| `lib/audio/playback` | 5 | logic | Playback collaborators (`PlaybackQueueOperations`, `PlaybackFadeHandler`, `PlaybackGaplessPreloader`, `PlaybackResumeState`, `PlaybackPlaySourceTracker`) |
| `lib/core` | 1 | shared | `Result<T, E>` / `AppFailure` (`lib/core/result.dart`) |
| `lib/diagnostics` | 2 | shared | `AppLogger`, `buildDiagnosticReport` |
| `lib/features/audio_lab` | 1 | UI | Developer audio test bench (`AudioLabScreen`) |
| `lib/features/audio_lab/widgets` | 3 | UI | `AudioLabQueueSection`, `AudioLabTransportSection`, `AudioLabOutputSection`, `AudioLabEqualizerSection`, `AudioLabReplayGainSection`, `AudioLabStreamInfoSection`, `AudioLabEventLogSection` |
| `lib/features/collections` | 2 | logic | `UserCollections` (ChangeNotifier) and `M3u` / `M3uService` (note: `m3u.dart` also contains a `showDialog` helper and `SnackBar` calls) |
| `lib/features/history` | 1 | logic | `PlayRecorder` |
| `lib/features/integration` | 8 | logic | OS/lifecycle integration (`TrayWindowController`, `MediaSessionController`, `AppShutdownCoordinator`, `FileDropHandler`, `BatteryEffectsController`, `OpenFilesHandler`, `SleepController`, `StartupSettingsController`) |
| `lib/features/library` | 2 | UI | Modal bottom sheets (`FolderManagementSheet`, `ArtistRulesSheet`) |
| `lib/features/library_view` | 2 | logic | Pure domain view models (`ArtistPageModel`, `ReleaseKind`) |
| `lib/features/lyrics` | 7 | logic | `LyricsController`, `LyricsRepository`, `LrcParser`, `LyricsCache`, `LyricsOffsetStore`, `LyricsModels`, `LyricsHttp` |
| `lib/features/persistence` | 2 | data | `VersionedJsonStoreHelper`, `AtomicFileWriter` |
| `lib/features/session` | 4 | data | `SessionStore`, `SessionSaver`, `SessionRestorer`, `SavedSession` |
| `lib/features/smart_playlists` | 1 | logic | `SmartPlaylistRules`, evaluator & models (`smart_playlist_models.dart`) |
| `lib/features/update` | 10 | logic | `UpdateService`, `UpdateManifest`, `UpdateVerifier`, `UpdateTransport`, `UpdateConfig`, `AppVersion`, `AppVersionValue`, `UpdateInstallLauncher`, `UpdateSigningCli`, `update_public_key.dart` |
| `lib/features/wrapped` | 3 | logic | `RecapBuilder`, `Recap`, `WrappedImageExporter` |
| `lib/library` | 21 | data | `LibraryRepository` interface, `SqliteLibraryRepository`, `LibraryScanner`, `ScanService`, `FolderWatcherService`, `FolderAvailabilityService`, `LibraryHealthService`, `CoverCache`, `TagReader`, `ArtistSplitter`, `AlbumIdentity`, `SortKey`, `TextNormalizer`, `StartupIdentityReconciler`, `models.dart`, `migrations.dart`, `history_models.dart`, `track_identity_models.dart`, `user_data_access_mode.dart`, `file_path_utils.dart`, `track_audio_source_mapper.dart` |
| `lib/library/sqlite` | 14 | data | SQLite stores, DB initializer, row mappers, backup & legacy migrators (`SqliteTracksStore`, `SqliteAlbumsStore`, `SqliteArtistsStore`, `SqliteCollectionsStore`, `SqliteSmartPlaylistsStore`, `SqliteHistoryStore`, `SqliteHistoryAnalytics`, `SqliteIdentityStore`, `DatabaseProtection`, `UserDataBackupService`, `UserDataMigrator`, `LegacyUserDataMigrator`, `SqliteDbInitializer`, `SqliteRowMappers`) |
| `lib/library/text` | 2 | data | `TagEncodingRepair`, `cp1256_table.dart` |
| `lib/platform` | 14 | shared | Abstract platform contracts + fakes/no-ops (`PlatformServices`, `WindowService`, `TrayService`, `MediaSessionService`, `SingleInstanceService`, `LocalSingleInstanceService`, `FileDropService`, `StartupService`, `PowerStatusService`, `SleepInhibitor`, `UrlOpener`, `FileAssociationService`, `FakePlatformServices`, `NoopPlatformServices`) |
| `lib/platform/windows` | 11 | shared | Windows Win32/plugin implementations (`WindowsWindowService`, `WindowsTrayService`, `SmtcMediaSession`, `WindowsStartupService`, `Win32SleepInhibitor`, `Win32PowerStatusService`, `WindowsFileDropService`, `WindowsUrlOpener`, `FolderOpener`, `WindowsUpdateInstallLauncher`, `WindowsFileAssociationService`) |
| `lib/ui/artist_names` | 2 | shared | `ArtistNameStore` (data/logic) + `ArtistNameScope` (`InheritedNotifier`) |
| `lib/ui/audio_panels` | 5 | shared | Mixed: `EqController`, `EqStore`, `EqScope`, `signal_path_model.dart` (logic/data) + `AudioPanelsView` (UI) |
| `lib/ui/audio_panels/widgets` | 2 | UI | `EqualizerPanelCard`, `SignalPathPanelCard` |
| `lib/ui/common` | 3 | shared | `BidiText` / `detectTextDirection`, `ErrorPresenter`, `PersistenceErrorPresenter` |
| `lib/ui/gallery` | 2 | UI | `DesignGalleryScreen`, `PerformanceMetrics` |
| `lib/ui/glass` | 5 | UI | `GlassSurface`, `GlassIconButton`, `GlassPillButton`, `GlassScope`, `GlassController`, `GlassQuality`, `GlassBlurBudget` |
| `lib/ui/home` | 4 | shared | Mixed: `HomeController`, `home_models.dart`, `home_greeting.dart` (logic) + `HomeView` (UI) |
| `lib/ui/home/widgets` | 2 | UI | `HomeHeroCard`, `HomeMediaRow` |
| `lib/ui/intro` | 8 | UI | `IntroOverlay`, `IntroTimeline`, `IntroLayoutMath`, `HersheyTextLayout`, `HersheyScriptFont`, `IntroPenPath`, `IntroPenPainter`, `intro_texts.dart` |
| `lib/ui/l10n` | 3 | shared | `AppStrings`, `LocaleController`, `number_format.dart` |
| `lib/ui/library` | 22 | UI | Mostly UI views (`AlbumsView`, `ArtistsView`, `TracksView`, `PlaylistsView`, `AlbumDetailView`, `ArtistDetailView`, `PlaylistDetailView`, `SmartPlaylistDetailView`, `SmartPlaylistEditorSheet`, `FavoritesView`, `RecentlyPlayedView`, `WelcomeView`, `TrackTable`, `TrackActionsMenu`, `LibraryHeader`, `LibraryViewControls`, `LibraryPlaceholders`, `AlbumsArtistChips`, `SortDirectionButton`) + shared logic (`LibraryDataCache`, `FolderAvailabilityScope`, `album_year_grouping.dart`) |
| `lib/ui/library/widgets` | 5 | UI | `AlbumTiles`, `ArtistAlbumSection`, `ArtistDetailHeader`, `ArtistTracksHeader`, `SmartPlaylistsSection` |
| `lib/ui/lyrics` | 2 | UI | `LyricsView`, `lyrics_view_helpers.dart` |
| `lib/ui/lyrics/widgets` | 7 | UI | `LyricsHeader`, `LyricsSyncControl`, `LyricsStateViews`, `PlainLyricsView`, `SyncedLineItem`, `WordHighlightedLineText`, `LyricsUserScrollbar` |
| `lib/ui/mini_player` | 2 | shared | `MiniPlayerController` (logic) + `MiniPlayerView` (UI) |
| `lib/ui/now_playing` | 5 | shared | `NowPlayingView`, `FullScreenView`, `MetadataLink` (UI) + `CoverPalette`, `seek_bar_helper.dart` (logic) |
| `lib/ui/now_playing/widgets` | 8 | UI | `FullScreenChrome`, `FullScreenSeekBar`, `FullScreenBlobPainters`, `NowPlayingControls`, `NowPlayingMetadataArea`, `NowPlayingSeekBar`, `NowPlayingUpNextList`, `AudioQualityBadge` |
| `lib/ui/queue` | 2 | UI | `QueueView`, `QueueContent` |
| `lib/ui/queue/widgets` | 2 | UI | `QueueRow`, `QueueRowMenu` |
| `lib/ui/quick_search` | 1 | UI | `QuickSearchOverlay` (`toggleQuickSearch`, `closeQuickSearch`) |
| `lib/ui/settings` | 10 | shared | Mostly logic/data (`AppSettings`, `AppSettingsCodec`, `SettingsStore`, `SettingsScope`, `AudioSettingsApplier`, `AppShortcuts`, `ShortcutRegistry`) + UI (`SettingsView`, `ArtistNameTranslationsPanel`, `ShortcutsCheatSheetDialog`) |
| `lib/ui/settings/widgets` | 8 | UI | `SettingsGeneralSections`, `SettingsPlaybackSections`, `SettingsSystemSections`, `SettingsLibraryHealthSection`, `SettingsShortcutsSection`, `SettingsUpdatesSection`, `SettingsComponents`, `OutputDevicePickerDialog` |
| `lib/ui/shell` | 14 | shared | Mixed: `AppNavigator`, `SidePanelController`, `GlobalPlaybackKeysHandler` (logic) + `AppShell`, `Sidebar`, `SidePanel`, `BottomNowPlayingBar`, `AmbientBackground`, `DropOverlay`, `VolumeHud`, `VolumeWheelRegion`, `ScanningPanel`, `SafeReadOnlyBanner`, `UpdateAvailableBanner` (UI) |
| `lib/ui/shell/widgets` | 5 | UI | `AppShellDestinationView`, `ViewStateRestorer`, `BottomBarTrackInfo`, `BottomBarTransport`, `BottomBarEndControls` |
| `lib/ui/stats` | 5 | shared | `StatsController`, `StatsDateRange`, `StatsModels`, `StatsFormatters` (logic) + `StatsView` (UI) |
| `lib/ui/stats/widgets` | 4 | UI | `StatsSummaryGrid`, `StatsBarChart`, `StatsActivityHeatmap`, `StatsRankedLists` |
| `lib/ui/theme` | 7 | UI | `AppTheme`, `AppColors`, `AppTypography`, `AppSpacing`, `FontManager`, `DitherNoise`, `InteractiveCursor` |
| `lib/ui/update` | 1 | shared | `UpdateScope` (`InheritedWidget`) |
| `lib/ui/wrapped` | 4 | shared | `WrappedController` (logic) + `WrappedView`, `WrappedCardPages`, `WrappedPosterRenderer` (UI) |

### S1.2 15 Largest UI Widget/View Files & Logic Dependencies

*(Excludes non-widget data/config files inside `lib/ui/`: `lib/ui/l10n/app_strings.dart` (2135), `lib/ui/settings/shortcut_registry.dart` (987), `lib/ui/settings/app_shortcuts.dart` (887), `lib/ui/settings/app_settings.dart` (666), and app composition root `lib/app/aestheticy_app.dart` (974).)*

| # | File | Lines | Primary Widget Symbol(s) | Logic / Data Classes Depended On |
|---:|---|---:|---|---|
| 1 | `lib/ui/library/artists_view.dart` | 924 | `ArtistsView` | `LibraryRepository`, `LibraryDataCache`, `SettingsStore`, `AppNavigator`, `ArtistNameScope`, `AppLogger`, `UserDataAccessMode` / `UserDataReadOnlyException` |
| 2 | `lib/ui/shell/app_shell.dart` | 888 | `AppShell` | `PlaybackController`, `AudioEngine`, `LibraryRepository`, `ScanService`, `LibraryDataCache`, `UserCollections`, `LyricsController`, `LyricsRepository`, `SidePanelController`, `AppNavigator`, `SettingsStore`, `MiniPlayerController`, `WindowService`, `TrayWindowController`, `StartupSettingsController`, `SessionStore`, `UpdateService`, `FolderAvailabilityService`, `AudioSettingsApplier`, `ArtistNameStore`, `EqController`, `VolumeHudController`, `GlobalPlaybackKeysHandler` |
| 3 | `lib/ui/mini_player/mini_player_view.dart` | 791 | `MiniPlayerView` | `MiniPlayerController`, `PlaybackController`, `LyricsController`, `CoverCache`, `CoverPalette`, `SettingsStore`, `GlobalPlaybackKeysHandler`, `VolumeHudScope`, `ArtistNameScope`, `GlassScope` |
| 4 | `lib/ui/queue/queue_content.dart` | 784 | `QueueContent` | `PlaybackController`, `UserCollections`, `SettingsStore`, `ShortcutRegistry` (`app_shortcuts.dart`), `AppNavigator` |
| 5 | `lib/ui/library/track_table.dart` | 779 | `TrackTable`, `TrackTableRowTile` | `PlaybackController`, `UserCollections`, `CoverCache`, `FolderAvailabilityService`, `ArtistNameScope`, `Track` (`library/models.dart`) |
| 6 | `lib/ui/lyrics/lyrics_view.dart` | 774 | `LyricsView` | `LyricsController`, `PlaybackController`, `SettingsStore`, `AppNavigator`, `LyricsDocument` / `LyricsState` (`lyrics_models.dart`) |
| 7 | `lib/ui/quick_search/quick_search_overlay.dart` | 770 | `QuickSearchOverlay` | `LibraryRepository`, `PlaybackController`, `ArtistNameStore`, `CoverCache`, `SettingsStore`, `AppNavigator`, `TextNormalizer`, `TrackAudioSourceMapper`, `AppLogger` |
| 8 | `lib/ui/wrapped/wrapped_card_pages.dart` | 767 | `WrappedCardBody` | `WrappedController`, `Recap` (`features/wrapped/recap.dart`), `CoverPalette`, `stats_formatters.dart` |
| 9 | `lib/ui/library/playlists_view.dart` | 762 | `PlaylistsView` | `UserCollections`, `LibraryRepository`, `PlaybackController`, `M3u`, `CoverCache`, `LibraryDataCache`, `SettingsStore`, `AppNavigator` |
| 10 | `lib/ui/library/smart_playlist_editor_sheet.dart` | 736 | `SmartPlaylistEditorSheet` | `UserCollections`, `SmartPlaylistRules` / `SmartRule` (`smart_playlist_models.dart`), `UserDataReadOnlyException`, `Result`, `AppLogger`, `ErrorPresenter` |
| 11 | `lib/ui/gallery/design_gallery_screen.dart` | 736 | `DesignGalleryScreen` | `SettingsStore`, `LocaleController`, `GlassScope`, `GlassBlurBudget`, `PerformanceMetrics` |
| 12 | `lib/ui/settings/widgets/settings_system_sections.dart` | 712 | `SettingsWindowsSection`, `SettingsMiniPlayerSection`, `SettingsLibrarySection`, `SettingsHistorySection`, `SettingsDiagnosticsSection`, `SettingsAboutSection` | `SettingsStore`, `AudioEngine`, `EqController`, `TrayWindowController`, `LibraryRepository`, `ScanService`, `FolderAvailabilityService`, `UpdateService` (`UpdateScope`), `AppNavigator`, `AppLogger`, `buildDiagnosticReport`, `AppVersionValue`, `UserDataReadOnlyException`, `ErrorPresenter` |
| 13 | `lib/ui/library/library_placeholders.dart` | 705 | `AlbumsViewPlaceholder`, `ArtistsViewPlaceholder`, `TracksViewPlaceholder`, `RecentlyPlayedViewPlaceholder` | `SettingsStore` (pure presentation skeleton + controls) |
| 14 | `lib/ui/now_playing/now_playing_view.dart` | 702 | `NowPlayingView` | `PlaybackController`, `AudioEngine`, `LyricsController`, `LyricsRepository`, `CoverCache`, `CoverPalette`, `SettingsStore`, `AppNavigator`, `ArtistNameScope`, `GlassScope` |
| 15 | `lib/ui/wrapped/wrapped_poster_renderer.dart` | 701 | `WrappedPosterCard`, `WrappedPosterRenderer` | `WrappedController`, `Recap`, `WrappedImageExporter`, `CoverCache`, `CoverPalette`, `SettingsStore`, `AppLogger`, `ErrorPresenter`, `FilePicker` |

---

## S2. SCREEN -> LOGIC MAP (Weight: 25%)

### 1. Shell / Title Bar / Sidebar
- **View files**:
  - Title bar: **NOT FOUND** (uses native OS window chrome; custom caption buttons do not exist in main window).
  - Shell: `lib/ui/shell/app_shell.dart` (`AppShell`), `lib/ui/shell/widgets/app_shell_destination_view.dart` (`AppShellDestinationView`), `lib/ui/shell/widgets/view_state_restorer.dart` (`ViewStateRestorer`), `lib/ui/shell/side_panel.dart` (`SidePanel`), `lib/ui/shell/bottom_now_playing_bar.dart` (`BottomNowPlayingBar`), `lib/ui/shell/widgets/bottom_bar_track_info.dart` (`BottomBarTrackInfo`), `lib/ui/shell/widgets/bottom_bar_transport.dart` (`BottomBarTransportArea`, `BottomBarSeekBarLeaf`), `lib/ui/shell/widgets/bottom_bar_end_controls.dart` (`BottomBarEndControls`, `PlayerFavoriteButton`), `lib/ui/shell/scanning_panel.dart` (`ScanningPanel`), `lib/ui/shell/update_available_banner.dart` (`UpdateAvailableBanner`), `lib/ui/shell/safe_read_only_banner.dart` (`SafeReadOnlyBanner`), `lib/ui/shell/global_playback_keys.dart` (`GlobalPlaybackKeysHandler`).
  - Sidebar: `lib/ui/shell/sidebar.dart` (`Sidebar`, `_SidebarHeader`, `_SectionHeader`, `_SidebarTile`).
- **Logic read/called**:
  - `AppNavigator` (`ChangeNotifier`): `current`, `currentEntry`, `canGoBack`, `canGoForward`, `onCaptureViewState`, `navigateTo`, `goBack`, `goForward`, `toggleFullScreen`, `openPlaylists`, `openFavorites`, `openRecentlyPlayed`, `openLyrics`, `openQueue`, `openNowPlaying`, `openFullScreen`, `openAudioPanels`.
  - `SettingsStore` (`ChangeNotifier`): `settings` (`reduceMotion`, `sidebarCompact`, `ignoreLeadingArticles`, `sortScriptOrder`, `language`, `volume`, `seekStepSeconds`), `shortcutRegistry`, `update`.
  - `PlaybackController`: `deviceLossStream`, `currentStream`, `stateStream`, `queueChangeStream`, `stopAfterStream`, `seekStream`, `queue`, `currentState`, `currentPosition`, `currentDuration`, `stopAfterEntryId`, `isStopAfterCurrentArmed`, `togglePlayPause`, `skipNext`, `skipPrevious`, `setShuffle`, `cycleRepeatMode`, `seek`, `toggleStopAfterCurrent`.
  - `AudioEngine`: `durationStream`, `positionStream`, `volumeStream`, `currentDuration`, `currentPosition`, `currentVolume`, `setVolume`.
  - `LibraryRepository` (`listFolders`, `syncSortPreferences`, `userDataAccessMode`), `ScanService` (`isScanning`, `libraryVersion`, `currentProgress`, `addFolderResult`, `rescanAll`, `cancel`), `LibraryDataCache` (`refresh`), `UserCollections` (`init`, `refresh`, `onReadOnlyBlocked`, `isFavorite`, `toggleFavorite`), `SidePanelController` (`isOpen`, `activeTab`, `toggleTab`, `setTab`, `close`), `WindowService` (`getGeometry`, `setFullScreen`, `maximize`), `MiniPlayerController` (`enter`), `UpdateService` (`shouldShowUpdateNotice`, `state`, `dismiss`), `VolumeHudController` (`setVolumeDirect`, `adjustVolumeByStep`, `toggleVolumeMute`).
- **Business logic inside widgets to extract**:
  - `_AppShellState` (`lib/ui/shell/app_shell.dart`): lazily constructs fallback services (`LibraryDataCache`, `LyricsController`, `SidePanelController`, `UserCollections`, `AudioSettingsApplier`, `ArtistNameStore`); diffs `SettingsStore` to call `repository.syncSortPreferences` + `_dataCache.refresh()`; runs `FilePicker.getDirectoryPath()` + `scanService.addFolderResult` in `_onAddFolder`; runs async re-entrant fullscreen/maximize state machine in `_drainFullScreenTransitions`; triggers `scanService.rescanAll()` in `_handleStartupReport`; wires `_dataCache` -> `_userCollections.refresh()`.
  - `BottomBarSeekBarLeaf` (`lib/ui/shell/widgets/bottom_bar_transport.dart`): drag-abandonment state machine tracking `_dragEntryId` against `currentStream`.

### 2. Home
- **View files**: `lib/ui/home/home_view.dart` (`HomeView`), `lib/ui/home/widgets/home_hero_card.dart` (`HomeHeroCard`), `lib/ui/home/widgets/home_media_row.dart` (`HomeMediaRow`), `lib/ui/home/home_greeting.dart` (`formatHomeGreeting`).
- **Logic read/called**: `HomeController` (`ChangeNotifier`: `nowPlaying`, `resumeSession`, `continueListening`, `rotatingRow`, `hasLoaded`, `isHistoryEmpty`, `clock`, `refresh`), `PlaybackController` (`togglePlayPause`, `play`, `playQueue`), `SettingsStore` (`reduceMotion`, `userName`, `language`), `SessionStore` + `restoreSession`, `AppNavigator` (`openNowPlaying`, `navigateTo`, `openAlbumDetail`), `ArtistNameScope`.
- **Business logic inside widgets to extract**: `_HomeViewState` creates fallback `HomeController`, orchestrates `restoreSession(...)` + `controller.play()` in `_resumeSavedSession()`, and maps `Track.toAudioSource()` directly in widget callbacks (move both into `HomeController`).

### 3. Albums
- **View files**: `lib/ui/library/albums_view.dart` (`AlbumsView`), `lib/ui/library/albums_artist_chips.dart` (`AlbumsArtistChips`), `lib/ui/library/widgets/album_tiles.dart` (`SquareAlbumTile`, `WideAlbumTile`, `ListAlbumTile`, `AlbumYearSectionHeader`, `AlbumCoverImage`), `lib/ui/library/album_year_grouping.dart` (`groupAlbumsByYear`).
- **Logic read/called**: `LibraryRepository` (`listAlbums`, `listArtists`, `listAlbumsByArtistKeys`, `searchAlbums`), `LibraryDataCache` (`albums`, `artists`), `SettingsStore` (`albumSort`, `albumsSortReversed`, `libraryViewMode`, `albumsArtistChipsOrder`, `reduceMotion`, `artistNameMode`, `ignoreLeadingArticles`, `effectiveSortScriptOrder`, `update`), `ArtistNameStore` (`expandedSearchQueries`, `displayArtist`, `getEntry`), `AppNavigator` (`openAlbumDetail`).
- **Business logic inside widgets to extract**: **Heavy — no controller exists.** `_AlbumsViewState` directly executes DB queries with request-ID race guards (`_artistFilterRequestId`, `_searchRequestId`), fans out multi-query translated-artist searches, deduplicates via `AlbumIdentity.forSummary`, aggregates and orders artist chips, and runs multi-key locale-aware sorting and year grouping inside `build()`. Extract to `AlbumsController`.

### 4. Album Detail
- **View files**: `lib/ui/library/album_detail_view.dart` (`AlbumDetailView`).
- **Logic read/called**: `LibraryRepository` (`tracksOfAlbum`), `LibraryDataCache` (`albums`), `PlaybackController` (`currentStream`, `stateStream`, `queue.current`, `currentState`, `playQueue`, `playShuffled`), `SettingsStore` (`reduceMotion`), `AppNavigator` (`goBack`), `CoverCache`, `ArtistNameScope`, `UserCollections` (via `TrackActionsMenuAnchor`).
- **Business logic inside widgets to extract**: **No controller.** `_AlbumDetailViewState` runs `tracksOfAlbum` with `_loadRequestId`, hydrates missing summary metadata (`_hydrateSummaryFromTracks`, including `'various'` artist detection), refreshes from `dataCache.albums`, computes total duration, maps `Track -> AudioSource`, and matches active track URI inside `build()`. Extract to `AlbumDetailController`.

### 5. Artists
- **View files**: `lib/ui/library/artists_view.dart` (`ArtistsView`), `lib/features/library/artist_rules_sheet.dart` (`ArtistRulesSheet`).
- **Logic read/called**: `LibraryRepository` (`listArtists`, `listAliases`, `searchArtists`, `mergeArtists`), `LibraryDataCache` (`artists`, `mergedCanonicalKeys`), `SettingsStore` (`artistsSort`, `artistsSortReversed`, `artistsViewMode`, `reduceMotion`, `update`), `AppNavigator` (`openArtistDetail`), `ArtistNameScope`.
- **Business logic inside widgets to extract**: **No controller.** `_ArtistsViewState` queries `listArtists`/`listAliases`/`searchArtists` with race tokens, derives `_mergedCanonicalKeys`, runs `_sortArtists`, and orchestrates the 2-step merge dialog + `repository.mergeArtists(...)` + `UserDataReadOnlyException` handling. Extract to `ArtistsController`.

### 6. Artist Detail
- **View files**: `lib/ui/library/artist_detail_view.dart` (`ArtistDetailView`), `lib/ui/library/widgets/artist_detail_header.dart` (`ArtistDetailHeader`, `ArtistHeaderAvatar`), `lib/ui/library/widgets/artist_tracks_header.dart` (`ArtistTracksSectionHeader`, `ArtistTrackActionMenu`), `lib/ui/library/widgets/artist_album_section.dart` (`ArtistAlbumSectionView`).
- **Logic read/called**: `LibraryRepository` (`tracksOfArtist`, `listAlbumsByArtistKey`, `listAliases`, `addNoSplit`), `TrackPlayCountSource` (`getPlayCounts`), `ArtistPageModel` (`lib/features/library_view/artist_page_model.dart`), `LibraryDataCache`, `PlaybackController` (`currentStream`, `stateStream`, `playQueue`, `playShuffled`), `SettingsStore` (`reduceMotion`, `artistDetailTrackSort`, `artistDetailTrackSortReversed`, `update`), `AppNavigator` (`goBack`, `openAlbumDetail`).
- **Business logic inside widgets to extract**: `_ArtistDetailViewState` orchestrates 4 parallel repo queries + `ArtistPageModel.fromData` + `_sortArtistTracks` + `model.filterTracks` in `build()`; `ArtistTrackActionMenu` calls `repository.addNoSplit` directly; `ArtistHeaderAvatar` calls synchronous `File(path).existsSync()` in `build()`. Extract to `ArtistDetailController`.

### 7. Tracks
- **View files**: `lib/ui/library/tracks_view.dart` (`TracksView`), `lib/ui/library/track_table.dart` (`TrackTable`, `TrackTableRowTile`), `lib/ui/library/track_actions_menu.dart` (`TrackActionsMenu`, `TrackActionsMenuAnchor`).
- **Logic read/called**: `LibraryRepository` (`listTracks`, `search`), `LibraryDataCache` (`tracks`), `PlaybackController` (`currentStream`, `stateStream`, `playQueue`, `playNext`, `addToQueue`), `SettingsStore` (`trackSort`, `tracksSortReversed`, `reduceMotion`, `update`), `FolderAvailabilityScope` (`entryFor`), `UserCollections` (`playlists`, `isFavorite`, `ratingOf`, `toggleFavorite`, `setRating`, `addToPlaylist`, `createPlaylist`), `CoverCache`.
- **Business logic inside widgets to extract**: **No controller.** `_TracksViewState` queries DB with request tokens, resolves/applies locale-aware sorting, and maps full `AudioSource` lists. `_PlaylistNameDialogState` in `track_actions_menu.dart` validates playlist names (<=60 chars, case-insensitive duplicates) and mutates `UserCollections` directly.

### 8. Playlists
- **View files**: `lib/ui/library/playlists_view.dart` (`PlaylistsView`), `lib/ui/library/widgets/smart_playlists_section.dart` (`SmartPlaylistsSection`).
- **Logic read/called**: `UserCollections` (`playlists`, `smartPlaylists`, `isReadOnly`, `refresh`, `createPlaylist`, `renamePlaylist`, `deletePlaylist`), `M3u` (`importPlaylist`, `exportPlaylist`), `LibraryDataCache` (`revision`), `SettingsStore` (`playlistsSort`, `playlistsSortReversed`, `playlistsViewMode`, `reduceMotion`, `update`), `AppNavigator` (`openPlaylistDetail`, `openSmartPlaylistDetail`), `CoverCache`.
- **Business logic inside widgets to extract**: `_PlaylistsViewState` sorts playlists in-memory, syncs `dataCache.revision` -> `collections.refresh()`, and invokes `M3u` file-picker/I/O directly.

### 9. Playlist Detail
- **View files**: `lib/ui/library/playlist_detail_view.dart` (`PlaylistDetailView`), `TrackTable`.
- **Logic read/called**: `LibraryRepository` (`playlistEntries`), `UserCollections` (`playlists`, `removeFromPlaylist`, `moveEntry`), `LibraryDataCache` (`revision`), `PlaybackController` (`currentStream`, `stateStream`, `playQueue`, `playShuffled`), `SettingsStore` (`reduceMotion`), `AppNavigator` (`goBack`), `M3u.exportPlaylist`, `CoverCache`.
- **Business logic inside widgets to extract**: **No controller.** `_PlaylistDetailViewState` loads `playlistEntries` with `_loadRequestId`, remaps `startIndex` around missing entries in `_playPlaylist`, synthesizes placeholder `Track` objects via filename regex, and folds total duration in `build()`.

### 10. Smart Playlists + Editor
- **View files**: `lib/ui/library/widgets/smart_playlists_section.dart` (`SmartPlaylistsSection`), `lib/ui/library/smart_playlist_detail_view.dart` (`SmartPlaylistDetailView`), `lib/ui/library/smart_playlist_editor_sheet.dart` (`SmartPlaylistEditorSheet`, `_DraftRuleRow`).
- **Logic read/called**: `UserCollections` (`smartPlaylists`, `playlists`, `isReadOnly`, `smartPlaylistById`, `evaluateSmartPlaylist`, `countSmartPlaylistRules`, `createSmartPlaylist`, `updateSmartPlaylist`, `deleteSmartPlaylist`, `setSmartPlaylistHidden`), `PlaybackController` (`playQueue`, `playShuffled`, `addToQueue`), `LibraryDataCache`, `SettingsStore`, `AppNavigator`.
- **Business logic inside widgets to extract**: `_SmartPlaylistDetailViewState` runs async evaluation with `_evalSeq`. `_SmartPlaylistEditorSheetState` + `_DraftRuleRow` perform rule parsing/validation/clamping (`kSmartPlaylistMaxResults`), 120 ms debounced live count preview (`_previewTimer` + `_previewRequestToken`), and create/update save orchestration. Extract to `SmartPlaylistEditorController`.

### 11. Favourites
- **View files**: `lib/ui/library/favorites_view.dart` (`FavoritesView`), `TrackTable`.
- **Logic read/called**: `UserCollections` (`favoriteTracks`, `refresh`), `LibraryDataCache` (`revision`), `PlaybackController` (`playQueue`, `playShuffled`), `SettingsStore` (`favoritesSort`, `favoritesSortReversed`, `reduceMotion`, `update`).
- **Business logic inside widgets to extract**: `_FavoritesViewState` sorts favorites in-memory, syncs `dataCache.revision` -> `collections.refresh()`, and computes total duration in `build()`.

### 12. Recently Played
- **View files**: `lib/ui/library/recently_played_view.dart` (`RecentlyPlayedView`), `TrackTable`.
- **Logic read/called**: `LibraryRepository` (`recentlyPlayedTracks(limit: 200)`), `LibraryDataCache` (`recentTracks`), `PlaybackController` (`playQueue`), `SettingsStore` (`recentlyPlayedSort`, `recentlyPlayedSortReversed`, `reduceMotion`, `update`), `UserCollections`.
- **Business logic inside widgets to extract**: **No controller.** Direct DB query + client-side sorting (`_sortRecent`). **Existing bug**: `_playTracks()` plays unsorted `_tracks` instead of `sortedTracks`.

### 13. Queue (Panel and Page)
- **View files**: `lib/ui/queue/queue_view.dart` (`QueueView`), `lib/ui/shell/side_panel.dart` (`SidePanel`), `lib/ui/queue/queue_content.dart` (`QueueContent`), `lib/ui/queue/widgets/queue_row.dart` (`QueueRow`, `QueuePlayingIndicator`), `lib/ui/queue/widgets/queue_row_menu.dart` (`QueueRowMenu`).
- **Logic read/called**: `PlaybackController` (`queueChangeStream`, `currentStream`, `stateStream`, `stopAfterStream`, `queue`, `currentState`, `stopAfterEntryId`, `isStopAfterArmedFor`, `clearUpcoming`, `clearQueue`, `playTrack`, `moveInQueue`, `removeEntryFromQueue`, `removeEntriesFromQueue`, `playNextFromQueue`, `addToQueue`, `toggleStopAfterCurrent`), `UserCollections` (`playlists`, `isFavorite`, `toggleFavorite`, `createPlaylist`, `addToPlaylist`), `SettingsStore` (`reduceMotion`, `shortcutRegistry`), `AppNavigator`, `GlassScope`, `CoverCache`.
- **Business logic inside widgets to extract**: `_QueueViewState` calculates upcoming duration from `extras['durationMs']` and implements save-queue-as-playlist validation/transient+HTTP filtering/creation. `_QueueContentState` uses a `static final Expando<bool> _sessionEarlierExpanded` hack to sync expand state between panel and page, owns a multi-selection & keyboard state machine (`Ctrl+A`, `Shift+Click`, `Delete` next-selection), and computes user-queued/context section boundaries in `build()`. Extract to `QueueViewController`.

### 14. Lyrics (Panel and Page)
- **View files**: `lib/ui/lyrics/lyrics_view.dart` (`LyricsView`), `lib/ui/lyrics/lyrics_view_helpers.dart` (`LyricsViewDensity`, `mapWordsToLineRanges`), `lib/ui/lyrics/widgets/lyrics_header.dart` (`LyricsHeader`, `LyricsSidePanelToolbar`, `LyricsBadge`), `lib/ui/lyrics/widgets/lyrics_sync_control.dart` (`LyricsSyncControl`, `HoldRepeatStepButton`), `lib/ui/lyrics/widgets/lyrics_state_views.dart`, `lib/ui/lyrics/widgets/plain_lyrics_view.dart`, `lib/ui/lyrics/widgets/synced_line_item.dart`, `lib/ui/lyrics/widgets/word_highlighted_line_text.dart`, `lib/ui/lyrics/widgets/lyrics_user_scrollbar.dart`.
- **Logic read/called**: `LyricsController` (`ChangeNotifier`: `state`, `document`, `currentLineIndex`, `activeLineListenable`, `currentWordIndex`, `wordProgress`, `offsetMs`, `hasRecordedPosition`, `lastPlaybackPosition`, `updatePosition`, `retry`, `setOffset`, `resetOffset`), `PlaybackController` (`stateStream`, `currentStream`, `seekStream`, `queue.current`, `currentState`, `currentPosition`, `seek`), `SettingsStore` (`lyricsHighlight`, `reduceMotion`, `language`), `AppNavigator`, `ArtistNameScope`.
- **Business logic inside widgets to extract**: `_LyricsViewState` owns the frame `Ticker` calling `controller.updatePosition(...)` and mirroring into widget-local `ValueNotifier`s (`_activeWordNotifier`, `_wordProgressNotifier`), detects >1500 ms seek jumps, manages the 4 s auto-follow pause timer, and recomputes `mapWordsToLineRanges` in `itemBuilder`. Move word `ValueListenable`s and precomputed ranges onto `LyricsController`/`LyricsLine`.

### 15. Equaliser / Audio Lab
- **View files**:
  - Production EQ + Signal Path: `lib/ui/audio_panels/audio_panels_view.dart` (`AudioPanelsView`), `lib/ui/audio_panels/widgets/equalizer_panel_card.dart` (`EqualizerPanelCard`), `lib/ui/audio_panels/widgets/signal_path_panel_card.dart` (`SignalPathPanelCard`).
  - Dev Audio Lab: `lib/features/audio_lab/audio_lab_screen.dart` (`AudioLabScreen`), `lib/features/audio_lab/widgets/audio_lab_playback_sections.dart`, `audio_lab_dsp_sections.dart`, `audio_lab_diagnostics_sections.dart`.
- **Logic read/called**:
  - EQ/Signal Path: `EqController` (`enabled`, `preampDb`, `gains`, `presetId`, `customPresets`, `setEnabled`, `setPreamp`, `setBand`, `applyPreset`, `saveCustomPreset`, `deleteCustomPreset`, `reset`), `AudioEngine` (`capabilities`, `eqFrequencies`, `streamInfoStream`, `devicesStream`, `currentDevice`, `isExclusiveMode`, `replayGainMode`, `replayGainPreamp`), `AudioSettingsApplier`, `buildSignalPathModel`, `AppNavigator`.
  - Audio Lab: `AudioEngine`, `PlaybackController`, `FilePicker.pickFiles`.
- **Business logic inside widgets to extract**:
  - `SignalPathPanelCard` instantiates fallback `AudioSettingsApplier` in `build()` and runs a 3-step DSP reset (`disableAllProcessing`) inline.
  - `_AudioLabScreenState` holds all state & engine orchestration (8 stream subscriptions, device-loss auto-fallback, direct `controller.queue.add(...)` mutation, `FilePicker`, event log buffer) inside the widget.

### 16. Stats
- **View files**: `lib/ui/stats/stats_view.dart` (`StatsView`), `lib/ui/stats/widgets/stats_summary_grid.dart`, `stats_bar_chart.dart`, `stats_activity_heatmap.dart`, `stats_ranked_lists.dart`.
- **Logic read/called**: `StatsController` (`ChangeNotifier`: `range`, `snapshot`, `error`, `isInitialLoading`, `isRefreshing`, `hasLoaded`, `setRange`, `refresh`), `SettingsStore`, `LibraryDataCache`, `PlaybackController` (`playQueue`), `AppNavigator` (`openWrapped`, `openArtistDetail`, `openAlbumDetail`), `ErrorPresenter`.
- **Business logic inside widgets to extract**: `StatsRankedLists.build` rebuilds lookup maps (`trackByKey`, `albumCoverByKey`, `albumByKey`, `artistByKey`) and constructs fallback `AudioSource`/`ArtistSummary`/`AlbumSummary` on every build. Move into `StatsController`.

### 17. Wrapped
- **View files**: `lib/ui/wrapped/wrapped_view.dart` (`WrappedView`), `lib/ui/wrapped/wrapped_card_pages.dart` (`WrappedCardBody`), `lib/ui/wrapped/wrapped_poster_renderer.dart` (`WrappedPosterRenderer`).
- **Logic read/called**: `WrappedController` (`ChangeNotifier`: `kind`, `selectedYear`, `selectedMonth`, `availableMonths`, `recap`, `coverPalette`, `currentPage`, `isInitialLoading`, `isLoading`, `hasLoaded`, `error`, `setKind`, `selectMonth`, `setPage`, `nextPage`, `previousPage`, `refresh`, cover-key resolvers), `SettingsStore`, `LibraryDataCache`, `AppNavigator`, `WrappedImageExporter`, `FilePicker`, `ErrorPresenter`.
- **Business logic inside widgets to extract**: `WrappedPosterRenderer.exportRecapPng` mixes file picker, path validation, overwrite `AlertDialog`, atomic PNG write, and `SnackBar`/`ErrorPresenter` with `BuildContext`.

### 18. Settings (Every Section)
- **Host**: `lib/ui/settings/settings_view.dart` (`SettingsView`) — reads `SettingsStore`, `TrayWindowController.trayUnavailableListenable`, `StartupSettingsController.refresh()`, `AppNavigator.goBack()`, `FontManager.loadAvailableFonts()`, `LibraryRepository` (5 count queries), `AudioSettingsApplier`.
  - *Widget business logic*: `_loadLibraryStats()` queries 5 repo counts directly; `_onNameSubmitted` trims/clamps `userName` to 40 chars.
- **Sections**:
  1. **Language & Profile** (`SettingsLanguageSection`, `settings_general_sections.dart`): `SettingsStore.update` (`language`, `arabicNumerals`, `userName`). *Logic*: none (clamping in host).
  2. **Appearance** (`SettingsAppearanceSection`, `settings_general_sections.dart`): `SettingsStore.update` (`glassQuality`, `reduceEffectsOnBattery`, `reduceMotion`, `fullScreenGlassShapes`, `textScale`); `GlassScope.isBatteryEffectsReduced`. *Logic*: none.
  3. **Fonts** (`SettingsFontsSection`, `settings_general_sections.dart`): `SettingsStore.update` (`uiFont`); `FontManager.previewSample`. *Logic*: none.
  4. **General / Startup** (`SettingsGeneralSection`, `settings_general_sections.dart`): `StartupSettingsController` (`isSupported`, `isBlockedInDebugMode`, `isEnabled`, `setEnabled`), `SettingsStore.update` (`startMinimized`). *Logic*: none.
  5. **Artist Names** (`SettingsArtistNamesSection` + `ArtistNameTranslationsPanel`, `artist_name_translations_panel.dart`): `SettingsStore.update` (`artistNameMode`), `ArtistNameStore` (`entries`, `getEntry`, `setEntry`, `removeEntry`). *Logic*: duplicate detection (`TextNormalizer.normalize`), empty-field validation, rename-via-remove+set, and undo snackbar live in widgets.
  6. **Audio** (`SettingsAudioSection`, `settings_playback_sections.dart`): `AudioEngine` (`capabilities`, `devicesStream`, `devices`, `refreshDevices`), `AudioSettingsApplier` (`setDevice`, `setExclusive`, `setReplayGainMode`, `setReplayGainPreamp`), `SettingsStore.update` (`pauseOnDeviceLoss`), `AppNavigator.openAudioPanels`. *Logic*: string-to-`ReplayGainMode` mapping and device fallback check in `build()`.
  7. **Playback** (`SettingsPlaybackSection`, `settings_playback_sections.dart`): `SettingsStore.update` (`resumeSession`, `showIntro`, `transitionSmoothness`, `seekStepSeconds`, `openFilesBehavior`). *Logic*: none.
  8. **Lyrics** (`SettingsLyricsSection`, `settings_playback_sections.dart`): `SettingsStore.update` (`lyricsSource`, `lyricsHighlight`, `showLyricsInFullScreen`). *Logic*: none.
  9. **Windows Integration** (`SettingsWindowsSection`, `settings_system_sections.dart`): `SettingsStore.update` (`mediaControls`, `preventSleepWhilePlaying`, `closeBehavior`), `TrayWindowController.isTrayUnavailable`. *Logic*: none.
  10. **Mini Player** (`SettingsMiniPlayerSection`, `settings_system_sections.dart`): `SettingsStore.update` (`miniPlayerShape`, `miniPlayerPosition`, `miniPlayerAlwaysOnTop`). *Logic*: none.
  11. **Library + Library Health** (`SettingsLibrarySection` + `SettingsLibraryHealthControls`, `settings_library_health_section.dart`): `SettingsStore.update` (`ignoreLeadingArticles`, `sortScriptOrder`, `repairLegacyTagEncoding`, `watchLibraryFolders`), `ScanService`, `FolderAvailabilityService`, `LibraryRepository`, `buildLibraryHealthReport`. *Logic*: report token cancellation, 200-row pagination, rescan busy state, and 3-step repo cleanup fallback live in `SettingsLibraryHealthControls` (extract to `LibraryHealthController`).
  12. **Listening History** (`SettingsHistorySection`, `settings_system_sections.dart`): `LibraryRepository.clearPlayEvents()`, `ErrorPresenter`. *Logic*: catches `UserDataReadOnlyException` and handles confirmation/snackbar inline.
  13. **Shortcuts** (`SettingsShortcutsSection`, `settings_shortcuts_section.dart`): `SettingsStore` (`shortcutRegistry`, `update` `shortcutOverrides`), `ShortcutRegistry`, `showShortcutsCheatSheetDialog`. *Logic*: key-recording state machine and conflict-dialog orchestration live in `_SettingsShortcutsSectionState` (extract to `ShortcutEditorController`).
  14. **Updates** (`SettingsUpdatesSection`, `settings_updates_section.dart`): `UpdateService` (`state`, `currentVersion`, `isConfigured`, `isInstalledBuild`, `checkNow`, `downloadAndVerify`, `cancelDownload`, `openDownloadPage`, `installAndRestart`, `skipVersion`), `SettingsStore.update` (`updateAutoCheckEnabled`). *Logic*: none.
  15. **Diagnostics** (`SettingsDiagnosticsSection`, `settings_system_sections.dart`): `AudioEngine`, `EqController`, `GlassScope`, `UpdateScope`, `AppLogger.instance`, `buildDiagnosticReport`, `Clipboard`, `ErrorPresenter`. *Logic*: entire report assembly and clipboard export live in `onPressed` closure (extract to `DiagnosticsService`).
  16. **About** (`SettingsAboutSection`, `settings_system_sections.dart`): static strings only. *Logic*: none.

### 19. Search (`Ctrl+K` / Quick Search)
- **View files**: `lib/ui/quick_search/quick_search_overlay.dart` (`toggleQuickSearch`, `closeQuickSearch`, `QuickSearchOverlay`).
- **Logic read/called**: `LibraryRepository` (`searchArtists`, `searchAlbums`, `search`), `ArtistNameStore` (`findOriginalNamesMatching`), `PlaybackController` (`playQueue(..., source: 'search')`), `AppNavigator` (`openArtistDetail`, `openAlbumDetail`), `SettingsStore` (`language`, `shortcutRegistry`), `CoverCache`.
- **Business logic inside widgets to extract**: **All search logic** lives in `_QuickSearchOverlayState` (120 ms debounce, query-token race guard, parallel repo queries, translated-artist merge/dedup capped at 4 artists / 8 tracks, flat list builder, keyboard index state) plus a file-level global `OverlayEntry? _activeQuickSearchEntry`. Extract to `QuickSearchController`.

### 20. Full Screen
- **View files**: `lib/ui/now_playing/full_screen_view.dart` (`FullScreenView`), `lib/ui/now_playing/widgets/full_screen_chrome.dart` (`FullScreenTopBar`, `FullScreenArtworkColumn`, `FullScreenFavoriteButton`), `lib/ui/now_playing/widgets/full_screen_seek_bar.dart` (`FullScreenSeekBar`), `lib/ui/now_playing/widgets/full_screen_blob_painters.dart`.
- **Logic read/called**: `PlaybackController`, `AudioEngine`, `SettingsStore` (`reduceMotion`, `fullScreenGlassShapes`, `glassQuality`, `showLyricsInFullScreen`, `update`), `LyricsController`, `MiniPlayerController` (`enter`), `AppNavigator` (`goBack`), `MetadataNavHelper`, `UserCollectionsScope`, `GlassScope`, `paletteForCover`.
- **Business logic inside widgets to extract**: Fallback `LyricsController` + `LyricsRepository` instantiation in `initState`; duplicated async `paletteForCover` + `_paletteRequestToken` race guard (shared with `MiniPlayerView` — extract to `CoverPaletteController`).

### 21. Mini Player
- **View files**: `lib/ui/mini_player/mini_player_view.dart` (`MiniPlayerView`).
- **Logic read/called**: `MiniPlayerController` (`mode`, `isMini`, `settingsStore`, `windowService.startDragging`, `enter`, `exit`, `restoreFrameForClose`, `toggleAlwaysOnTop`, `toggleShowLyrics`, `setShape`, `toggleShape`), `PlaybackController`, `LyricsController`, `SettingsStore`, `UserCollectionsScope`, `GlobalPlaybackKeysHandler`, `VolumeHudScope`, `GlassScope`, `paletteForCover`, `CoverCache`.
- **Business logic inside widgets to extract**: Duplicated async `paletteForCover` + `_paletteRequestToken` logic (`MiniPlayerController` itself is clean).

### 22. Welcome / Splash (including Intro Overlay)
- **Splash screen**: **NOT FOUND** (launches directly into `AestheticyApp` with optional `IntroOverlay`).
- **Welcome**: `lib/ui/library/welcome_view.dart` (`WelcomeView`) — reads/updates `SettingsStore.settings.userName`, calls `onAddFolder`. *Logic*: 40-char name clamp duplicated from `SettingsView`.
- **Intro overlay**: `lib/ui/intro/intro_overlay.dart` (`IntroOverlay`) — pure presentation over `IntroTimeline`, `IntroLayoutMath`, `HersheyTextLayout`, `IntroPenPath`, `IntroPenTextPainter`, `HardwareKeyboard.instance` (Enter/Esc skip). *Logic*: none.

### 23. Library Folders / Health
- **View files**: `lib/features/library/folder_management_sheet.dart` (`FolderManagementSheet`), `lib/ui/settings/widgets/settings_library_health_section.dart` (`SettingsLibraryHealthControls`), `lib/ui/shell/scanning_panel.dart` (`ScanningPanel`).
- **Logic read/called**: `LibraryRepository`, `ScanService`, `FolderAvailabilityService`, `buildLibraryHealthReport`, `FilePicker.getDirectoryPath`, `ErrorPresenter`.
- **Business logic inside widgets to extract**: `FolderManagementSheet` calls `FilePicker`, reloads `listFolders()` on every `ScanService` change, and routes validation retry; `SettingsLibraryHealthControls` owns report/pagination/cleanup orchestration (extract to `LibraryHealthController`).

### 24. Updates
- **View files**: `lib/ui/settings/widgets/settings_updates_section.dart` (`SettingsUpdatesSection`), `lib/ui/shell/update_available_banner.dart` (`UpdateAvailableBanner`), `lib/ui/update/update_scope.dart` (`UpdateScope`).
- **Logic read/called**: `UpdateService` (`ChangeNotifier`, sealed `UpdateState`), `SettingsStore` (`updateAutoCheckEnabled`).
- **Business logic inside widgets to extract**: None (cleanly encapsulated in `UpdateService`).

### 25. Startup Error Screens
- **View files**: `lib/app/init_error_apps.dart` (`AudioInitErrorApp`, `LibraryInitErrorApp`, `StartupFatalErrorApp`), invoked from `lib/main.dart` (`runAestheticyEntry`).
- **Logic read/called**: Standalone `MaterialApp` trees (no app services); `AppStrings.t`, `Clipboard.setData`, `AppLifecycleListener`, `exit(1)`.
- **Business logic inside widgets to extract**: Minor duplicated locale resolution helper; intentionally self-contained.

### 26. Track Info / Signal Path
- **Standalone Track Info / Properties screen**: **NOT FOUND** (metadata shown inline via `BottomBarTrackInfo`, `NowPlayingMetadataArea`, `AudioQualityBadge`).
- **Signal Path**: `lib/ui/audio_panels/audio_panels_view.dart` (`AudioPanelsView`), `lib/ui/audio_panels/widgets/signal_path_panel_card.dart` (`SignalPathPanelCard`), `lib/ui/audio_panels/signal_path_model.dart` (`buildSignalPathModel`). Reads `AudioEngine`, `EqController`, `AudioSettingsApplier`, `Clipboard`. *Logic*: fallback `AudioSettingsApplier` creation + 3-step `disableAllProcessing` sequence in `SignalPathPanelCard`.

### 27. Dialogs & Sheets (One Line Each)
- `lib/features/library/folder_management_sheet.dart` (`FolderManagementSheet.show`): Modal bottom sheet to add/remove/rescan library folders and cancel active scans.
- `lib/features/library/artist_rules_sheet.dart` (`ArtistRulesSheet.show`): Modal bottom sheet to inspect/remove artist merge aliases and never-split rules.
- `lib/ui/library/smart_playlist_editor_sheet.dart` (`SmartPlaylistEditorSheet.show`): Modal bottom sheet to create/edit smart playlists with live match-count preview.
- `lib/ui/shell/side_panel.dart` (`SidePanel`): Docked animated end-side panel hosting Queue or Lyrics.
- `lib/ui/quick_search/quick_search_overlay.dart` (`toggleQuickSearch`): Floating `OverlayEntry` for `Ctrl+K` quick search across artists, albums, and tracks.
- `lib/ui/shell/drop_overlay.dart` (`DropOverlay` / `DropOverlay.confirmAddFolder`): Drag-and-drop hover overlay plus `AlertDialog` confirming adding a dropped folder.
- `lib/ui/intro/intro_overlay.dart` (`IntroOverlay`): Once-per-launch animated calligraphy welcome overlay.
- `lib/features/collections/m3u.dart` (`M3u._defaultConfirmOverwrite`): `AlertDialog` confirming overwrite of an existing `.m3u`/`.m3u8` export file.
- `lib/features/library/folder_management_sheet.dart` (`_removeFolder`): `AlertDialog` confirming removal of a library folder and its indexed tracks.
- `lib/ui/library/albums_artist_chips.dart` (`_AllArtistsDialog`): `Dialog` listing all artists for filtering the Albums view.
- `lib/ui/library/artists_view.dart` (`_openMergeDialog` x2): Two `AlertDialog`s to pick a target artist and confirm merging two artists.
- `lib/ui/library/track_actions_menu.dart` (`showCreatePlaylistDialog`, `showRenamePlaylistDialog`, `showDeletePlaylistDialog`): Three `AlertDialog`s to create, rename, or confirm deleting a user playlist.
- `lib/ui/library/widgets/smart_playlists_section.dart` (`_confirmDelete`): `AlertDialog` confirming deletion of a smart playlist.
- `lib/ui/queue/queue_view.dart` (`_showClearAllDialog`, `_showSavePlaylistDialog`): Two `AlertDialog`s to confirm clearing the queue or saving it as a playlist.
- `lib/ui/settings/artist_name_translations_panel.dart` (`_EditArtistTranslationDialog`): `Dialog` editing original/Arabic/English display-name translations.
- `lib/ui/settings/shortcuts_cheat_sheet_dialog.dart` (`ShortcutsCheatSheetDialog`): `Dialog` listing all active keyboard shortcuts grouped by scope.
- `lib/ui/settings/widgets/output_device_picker_dialog.dart` (`OutputDevicePickerDialog`): `Dialog` listing live audio output devices with refresh button.
- `lib/ui/settings/widgets/settings_library_health_section.dart` (`_confirmAndRemoveMissing`): `AlertDialog` confirming removal of missing tracks for a folder.
- `lib/ui/settings/widgets/settings_shortcuts_section.dart` (`_showConflictDialog`, `_resetAll`): Two `AlertDialog`s confirming shortcut conflict reassignment and full shortcut reset.
- `lib/ui/settings/widgets/settings_system_sections.dart` (`SettingsLibrarySection`): `AlertDialog` asking whether to force-rescan after toggling legacy tag encoding repair.
- `lib/ui/settings/widgets/settings_updates_section.dart` (`_confirmAndInstall`): `AlertDialog` confirming closing the app to install a verified update and restart.
- `lib/ui/shell/widgets/bottom_bar_end_controls.dart` (`_showVolumePopup`): Transparent-barrier `showDialog` positioning a floating glass volume slider popup.
- `lib/ui/wrapped/wrapped_poster_renderer.dart` (`_defaultConfirmOverwrite`): `AlertDialog` confirming overwrite of an existing Wrapped PNG export file.

---

## S3. STRINGS AND SETTINGS (Weight: 15%)

### S3.1 How `AppStrings` Works
- **Files & Symbols**:
  - `lib/ui/l10n/app_strings.dart`: `abstract final class AppStrings` with `static const Map<String, String> en` and `ar`, `AppStrings.t(key, {language, args})`, `extension AppStringsContextExtension on BuildContext` (`context.t(...)`), `textDirectionFor(String)`, `greetingKey(DateTime)`.
  - `lib/ui/l10n/locale_controller.dart`: `LocaleController extends ChangeNotifier` (`bindSettingsStore`, `language`, `locale`, `textDirection`).
  - `lib/ui/l10n/number_format.dart`: `localizeDigits`, `formatDuration`, `formatCount`, `LocalizedNumberContext` (`usesArabicIndicDigits` = `language == 'ar' && arabicNumerals`).
- **Key Naming**: Dot-separated camelCase namespaces (`<domain>.<key>` / `<domain>.<subdomain>.<key>`, e.g., `nav.home`, `home.greeting.morningNamed`, `lyrics.timing.word`, `shortcuts.stopAfterCurrent`) with `{placeholder}` interpolation.
- **Locale Switching**: `SettingsStore.update(language)` -> `LocaleController` -> `AestheticyApp` `ListenableBuilder` rebuilds `MaterialApp(locale: ..., builder: Directionality(textDirection: ...))`, flipping the full tree and overlays between LTR/RTL.
- **EN/AR Parity & Coverage Tests**:
  - `test/ui/l10n/l10n_test.dart`: `'PARITY TEST: every key in en exists in ar and vice versa without empty values'`, `'KEY COVERAGE TEST: every static AppStrings lookup in lib/ exists in en and ar'`, plus fallback, placeholder, bidi, `LocaleController`, `greetingKey`, and overlay directionality tests.
  - `test/ui/l10n/no_hardcoded_strings_test.dart`: `'No hardcoded user-visible string literals in lib/ui outside AppStrings'`.

### S3.2 All Persisted Setting Keys (Type & Default)

All JSON stores use `VersionedJsonStoreHelper` (`lib/features/persistence/versioned_json_store.dart`) + `AtomicFileWriter` (`lib/features/persistence/atomic_file_writer.dart`).

#### `ui_settings.json` — `AppSettings` / `SettingsStore` (`lib/ui/settings/app_settings.dart`, `app_settings_codec.dart`, `settings_store.dart`, `currentSchemaVersion = 8`)

| Key | Dart Type | Default |
|---|---|---|
| `schemaVersion` | `int` | `8` |
| `language` | `String` | `'en'` |
| `userName` | `String` | `''` |
| `glassQuality` | `GlassQuality` (`String` `.name`) | `GlassQuality.full` (`'full'`) |
| `reduceMotion` | `bool` | `false` |
| `reduceEffectsOnBattery` | `bool` | `true` |
| `sidebarCompact` | `bool` | `false` |
| `libraryViewMode` | `String` | `'square'` |
| `artistsViewMode` | `String` | `'circle'` |
| `playlistsViewMode` | `String` | `'square'` |
| `albumSort` | `String` | `'recentlyAdded'` |
| `albumsSortReversed` | `bool` | `true` |
| `trackSort` | `String` | `'title'` |
| `tracksSortReversed` | `bool` | `false` |
| `artistsSort` | `String` | `'name'` |
| `artistsSortReversed` | `bool` | `false` |
| `playlistsSort` | `String` | `'name'` |
| `playlistsSortReversed` | `bool` | `false` |
| `favoritesSort` | `String` | `'recentlyAdded'` |
| `favoritesSortReversed` | `bool` | `false` |
| `recentlyPlayedSort` | `String` | `'playedAt'` |
| `recentlyPlayedSortReversed` | `bool` | `false` |
| `artistDetailTrackSort` | `String` | `'title'` |
| `artistDetailTrackSortReversed` | `bool` | `false` |
| `albumsArtistChipsOrder` | `List<String>` | `const []` |
| `fullScreenGlassShapes` | `bool` | `true` |
| `showIntro` | `bool` | `true` |
| `arabicNumerals` | `bool` | `false` |
| `textScale` | `String` | `'normal'` (`'small'`/`'normal'`/`'large'`) |
| `uiFont` | `String` | `'system'` |
| `artistNameMode` | `String` | `'followLanguage'` |
| `outputDeviceId` | `String` | `'auto'` |
| `pauseOnDeviceLoss` | `bool` | `true` |
| `exclusiveMode` | `bool` | `false` |
| `replayGainMode` | `String` | `'off'` |
| `replayGainPreampDb` | `double` | `0.0` (`-15.0..15.0`) |
| `resumeSession` | `bool` | `true` |
| `volume` | `double` | `1.0` (`0.0..1.0`) |
| `mediaControls` | `bool` | `true` |
| `preventSleepWhilePlaying` | `bool` | `true` |
| `closeBehavior` | `String` | `'quit'` |
| `lyricsSource` | `String` | `'localThenOnline'` |
| `lyricsHighlight` | `String` | `'word'` |
| `showLyricsInFullScreen` | `bool` | `true` |
| `seekStepSeconds` | `int` | `2` (`1`\|`2`\|`5`) |
| `miniPlayerShape` | `String` | `'wide'` |
| `miniPlayerPosition` | `String` | `'bottomRight'` |
| `miniPlayerAlwaysOnTop` | `bool` | `true` |
| `miniPlayerLastX` | `double?` | `null` |
| `miniPlayerLastY` | `double?` | `null` |
| `miniPlayerShowLyrics` | `bool` | `false` |
| `transitionSmoothness` | `String` | `'smooth'` |
| `smoothTransitions` | `bool` (legacy compat written in `toJson`) | `true` (`transitionSmoothness != 'off'`) |
| `sidePanelOpen` | `bool` | `false` |
| `sidePanelTab` | `String` | `'queue'` |
| `openFilesBehavior` | `String` | `'replaceQueueAndPlay'` |
| `startMinimized` | `bool` | `false` |
| `watchLibraryFolders` | `bool` | `true` |
| `repairLegacyTagEncoding` | `bool` | `true` |
| `ignoreLeadingArticles` | `bool` | `true` |
| `sortScriptOrder` | `String` | `'followLanguage'` |
| `shortcutOverrides` | `Map<String, String>` | `const {}` |
| `updateAutoCheckEnabled` | `bool` | `true` |
| `updateLastCheckMs` | `int` | `0` |
| `updateSkippedVersion` | `String` | `''` |
| `featureFlags` | `Map<String, bool>` (omitted when empty) | `const {}` (`FeatureFlags` in `lib/app/feature_flags.dart`: `canvas`, `jam`, `tagEditor`, `scrobbling`, `videoConcerts`, all `false`) |

#### Other Persisted JSON Stores
- `eq_settings.json` (`EqStore`, `lib/ui/audio_panels/eq_store.dart`, `schemaVersion = 1`): `enabled` (`bool`, `false`), `gains` (`List<double>`, 10x `0.0`), `preampDb` (`double`, `0.0`), `presetId` (`String`, `'flat'`), `customPresets` (`List<CustomPreset>`, `[]`, max 20).
- `artist_display_names.json` (`ArtistNameStore`, `lib/ui/artist_names/artist_name_store.dart`, `schemaVersion = 1`): `entries` (`List<ArtistDisplayNameEntry>`, `[]` with `original`/`ar`/`en`).
- `lyrics_offsets.json` (`LyricsOffsetStore`, `lib/features/lyrics/lyrics_offset_store.dart`, `schemaVersion = 1`): `<md5(trackPath)>` (`int` ms, clamped `[-15000, +15000]`).
- `session.json` (`SessionStore`, `lib/features/session/session_store.dart` & `saved_session.dart`, `schemaVersion = 1`): `queue` (`List<SavedSessionItem>`, `[]`), `currentIndex` (`int`, `0`), `currentEntryId` (`int?`, `null`), `currentUri` (`String?`, `null`), `positionMs` (`int`, `0`), `shuffle` (`bool`, `false`), `repeatMode` (`String`, `'off'`), `savedAt` (`String?`, `null`).
- OS Registry (non-JSON): `WindowsStartupService` (`lib/platform/windows/windows_startup_service.dart`) persists autostart in Windows Registry.

### S3.3 Explicit Confirmation of the 14 Requested Settings
All 14 **EXIST** in `AppSettings` (`lib/ui/settings/app_settings.dart` + `app_settings_codec.dart`):
1. `showLyricsInFullScreen` — FOUND (`bool`, default `true`)
2. `fullScreenGlassShapes` — FOUND (`bool`, default `true`)
3. `updateLastCheckMs` — FOUND (`int`, default `0`)
4. `updateSkippedVersion` — FOUND (`String`, default `''`)
5. glass quality (`glassQuality`) — FOUND (`GlassQuality`, default `GlassQuality.full`)
6. reduce effects (`reduceEffectsOnBattery`) — FOUND (`bool`, default `true`, driven by `BatteryEffectsController`)
7. reduce motion (`reduceMotion`) — FOUND (`bool`, default `false`)
8. text size (`textScale`) — FOUND (`String`, default `'normal'`; `'small'`=0.92, `'normal'`=1.0, `'large'`=1.10)
9. UI font (`uiFont`) — FOUND (`String`, default `'system'`)
10. Arabic numerals (`arabicNumerals`) — FOUND (`bool`, default `false`)
11. artist name mode (`artistNameMode`) — FOUND (`String`, default `'followLanguage'`)
12. mini player shape (`miniPlayerShape`) — FOUND (`String`, default `'wide'`)
13. mini player position (`miniPlayerPosition`) — FOUND (`String`, default `'bottomRight'`; coords in `miniPlayerLastX`/`miniPlayerLastY`)
14. mini player always on top (`miniPlayerAlwaysOnTop`) — FOUND (`bool`, default `true`)

### S3.4 New-Design Features: Missing vs Already Existing

| Feature | Status | Codebase Evidence |
|---|---|---|
| **5 themes selector** | **DOES NOT EXIST YET (`NOT FOUND`)** | Only one dark palette (`AppColors`, `buildAppTheme`); no theme key in `AppSettings`. |
| **Settings search** | **DOES NOT EXIST YET (`NOT FOUND`)** | `SettingsView` renders a static `ListView` with no search/filter input. |
| **Home section toggles** | **DOES NOT EXIST YET (`NOT FOUND`)** | `HomeView` has fixed greeting/hero + Continue Listening + 1 daily rotating row; no toggles in `AppSettings`. |
| **Windows file association** | **DOES NOT EXIST YET (STUB ONLY)** | `FileAssociationService` interface exists (`lib/platform/file_association_service.dart`), but `WindowsFileAssociationService` (`lib/platform/windows/windows_file_association_service.dart`) is a no-op stub (`isSupported => false`) with no Settings UI. |
| **Toast system** | **DOES NOT EXIST YET (`NOT FOUND`)** | Uses standard `ScaffoldMessenger.showSnackBar` via `ErrorPresenter` / `PersistenceErrorPresenter`. |
| **Volume HUD** | **EXISTS** | `lib/ui/shell/volume_hud.dart` (`VolumeHudController`, `VolumeHudScope`, `VolumeHudOverlay`), mounted in `AppScopes`. |
| **Sidebar compact mode** | **EXISTS** | `AppSettings.sidebarCompact` + `Sidebar` (`lib/ui/shell/sidebar.dart`, `64.0` vs `208.0` dp). |
| **Lyrics timing badge** | **EXISTS** | `LyricsHeader` (`lib/ui/lyrics/widgets/lyrics_header.dart`) renders `LyricsBadge` (`lyrics.timing.word` / `lyrics.timing.line`). |
| **Stop-after badge in player bar** | **EXISTS** | `BottomBarTrackInfo` (`lib/ui/shell/widgets/bottom_bar_track_info.dart`, `Key('bottom_bar_stop_after_indicator')`) + `now_playing_view.dart` + `mini_player_view.dart`. |

---

## S4. THEME, STYLE AND MOTION (Weight: 15%)

### S4.1 Colours, Text Styles, Radii & Spacing
- **Colours**: `lib/ui/theme/app_colors.dart` (`AppColors`: `base #0F1115`, `surface #1D1C25`, `text #E9E7F0`, `textSecondary #A9A7B3`, `textMuted #8E8C99`, `accent #D3C9EA`, `accentSoft #C9BEE4`, `accentFill 0x42D3C9EA`, `border 0x1FFFFFFF`, `borderSubtle 0x14FFFFFF`, `fillGlass 0x0CFFFFFF`, `fillControl 0x12FFFFFF`, `danger #D9908F`, `success #A9C4AE`).
- **Typography**: `lib/ui/theme/app_typography.dart` (`AppTypography`: `fontFamilies = ['Segoe UI Variable', 'Segoe UI']`, `fontFamilyFallback = ['Segoe UI', 'Tahoma', 'Arial']`; tokens `display` 32/w600, `title` 20/w600, `body` 14/w400, `bodyStrong` 14/w600, `caption` 12.5/w400, `micro` 11/w500).
- **Spacing & Radii**: `lib/ui/theme/app_spacing.dart` (`AppSpacing`: `s4/s8/s12/s16/s24/s32`, radii `r10/r12/r16/r22/r26/pill`, `br10..brPill`).
- **Theme Builder & Helpers**: `lib/ui/theme/app_theme.dart` (`buildAppTheme`), `lib/ui/theme/font_manager.dart` (`FontManager`, `FontOption`), `lib/ui/theme/interactive_cursor.dart` (`InteractiveCursor`, `DragHandleCursor`), `lib/ui/theme/dither_noise.dart` (`DitherNoise`, `DitherPainter`, `DitherOverlay`).

### S4.2 Hardcoded `Color(...)` and `TextStyle(...)` Literal Counts in `lib/` per Folder

*(Exact regex scan for `\bColor\s*\(` and `\bTextStyle\s*\(` across all `.dart` files in `lib/`.)*

| Folder | Files | `Color(...)` | `TextStyle(...)` |
|---|---:|---:|---:|
| `lib/app` | 10 | 6 | 9 |
| `lib/features/audio_lab` | 1 | 0 | 2 |
| `lib/features/audio_lab/widgets` | 3 | 6 | 16 |
| `lib/features/collections` | 2 | 1 | 0 |
| `lib/features/library` | 2 | 10 | 14 |
| `lib/ui/audio_panels/widgets` | 2 | 2 | 0 |
| `lib/ui/gallery` | 2 | 8 | 0 |
| `lib/ui/glass` | 5 | 17 | 0 |
| `lib/ui/home/widgets` | 2 | 6 | 0 |
| `lib/ui/intro` | 8 | 4 | 0 |
| `lib/ui/library` | 22 | 37 | 5 |
| `lib/ui/library/widgets` | 5 | 17 | 0 |
| `lib/ui/lyrics/widgets` | 7 | 0 | 10 |
| `lib/ui/now_playing` | 5 | 6 | 0 |
| `lib/ui/now_playing/widgets` | 8 | 2 | 1 |
| `lib/ui/queue` | 2 | 2 | 0 |
| `lib/ui/queue/widgets` | 2 | 2 | 1 |
| `lib/ui/settings/widgets` | 8 | 2 | 1 |
| `lib/ui/shell` | 14 | 10 | 1 |
| `lib/ui/shell/widgets` | 5 | 1 | 1 |
| `lib/ui/stats/widgets` | 4 | 1 | 0 |
| `lib/ui/theme` | 7 | 17 | 6 |
| All other `lib/` folders (29 folders) | 137 | 0 | 0 |
| **TOTAL** | **258** | **157** | **67** |

### S4.3 `GlassSurface` & Glass Quality
- **Tiers** (`lib/ui/glass/glass_quality.dart`, `enum GlassQuality`): `full` (real `BackdropFilter` + 1.5x saturation matrix + highlight gradient + `DitherOverlay` + shadow), `light` (zero `BackdropFilter`, translucent gradient + `DitherOverlay` + shadow), `off` (opaque `AppColors.surface` + `AppColors.borderSubtle`, zero blur/dither/shadow).
- **Scope & Battery Step-Down** (`lib/ui/glass/glass_scope.dart`, `GlassController`, `GlassScope`): steps `full` -> `light` when `reduceEffectsForBattery` is true (driven by `BatteryEffectsController` polling `PowerStatusService` every 30 s); exposes `pauseAmbientAnimations = reduceMotion || reduceEffectsForBattery`.
- **Blur Budget** (`lib/ui/glass/glass_blur_budget.dart`, `GlassBlurBudget.instance`, `kMaxBlurredSurfaces = 6`): caps concurrent `BackdropFilter` surfaces at 6 app-wide; when exhausted, `GlassSurface` (`lib/ui/glass/glass_surface.dart`) automatically falls back from `full` to `light`. Supports `GlassDensity.regular` (sigma 30) and `GlassDensity.clear` (sigma 22), all wrapped in `RepaintBoundary`.
- **Glass Buttons** (`lib/ui/glass/glass_button.dart`): `GlassIconButton`, `GlassPillButton` (`normal`/`primary`/`selected`; `small`/`medium`/`large`).

### S4.4 Bundled Fonts in `pubspec.yaml`
- Only **1 font family** is declared in `pubspec.yaml`: **`Roboto`** (`assets/fonts/Roboto-Regular.ttf` 400, `Roboto-Medium.ttf` 500, `Roboto-Bold.ttf` 700).
- Note: `FontManager.loadAvailableFonts()` (`lib/ui/theme/font_manager.dart`) inspects `FontManifest.json` and has friendly-name mappings for `Inter`, `IBMPlexSansArabic`, `NotoSansArabic`, and `Cairo`, none of which are currently bundled in `pubspec.yaml`.

### S4.5 Existing Animation Helpers & Controllers
No centralized `AppMotion` token file exists (`NOT FOUND`). Motion is implemented per feature:
- `IntroTimeline` (`lib/ui/intro/intro_timeline.dart`) + `IntroOverlay` (`AnimationController`, 3.8 s / 1.6 s reduceMotion) + `IntroPenPainter`.
- `FullScreenViewState` (`lib/ui/now_playing/full_screen_view.dart`): 30 fps throttled `Ticker` updating `_phaseNotifier`, paused on `reduceMotion`, battery saver, backgrounding, or `TickerMode` off.
- `SidePanel`, `LyricsView`, `WordHighlightedLineText`, `QueueContent`, `QueueRow`, `TrackTable`, `DesignGalleryScreen`: local `SingleTickerProviderStateMixin` + `AnimationController`.
- `Sidebar`, `DropOverlay`, `VolumeHudOverlay`, `GlassIconButton`, `GlassPillButton`, `SyncedLineItem`, `PlainLyricsView`, `HomeHeroCard`, `HomeMediaRow`, `ArtistAlbumSection`, `FullScreenChrome`: implicit `AnimatedContainer`/`AnimatedOpacity`/`AnimatedScale`.

### S4.6 Ambient Background, Cover Palette & Full-Screen Painter
- **Ambient Background** (`lib/ui/shell/ambient_background.dart`, `AmbientBackground`, `_AmbientBackgroundPainter`): `GlassQuality.off` renders solid `AppColors.base`; `full`/`light` paint `AppColors.base` + two static `RadialGradient`s (purple `0x736B5B7B` top-left, teal `0x4D3F6C7A` bottom-right) inside `RepaintBoundary` + `DitherOverlay`.
- **Cover Palette** (`lib/ui/now_playing/cover_palette.dart`, `CoverPalette`, `paletteForCover`, `extractPalette`): decodes cover at 32x32 RGBA, buckets saturated non-extreme pixels into 12 hue bins (30°), picks 3 colors (`>=45°` apart, clamped `S<=0.54`, `L in [0.25, 0.60]`), LRU-cached (32 entries).
- **Full-Screen Painter** (`lib/ui/now_playing/full_screen_view.dart` + `widgets/full_screen_blob_painters.dart`): `full` uses `_BlobPainter` (3 drifting `RadialGradient` blobs via `phaseListenable` + `DitherOverlay`); `light` uses `_StaticBlobPainter` (2 static blobs + `DitherOverlay`); `off` skips blobs/dither. Topped by 70% contrast scrim (`0xB30F1115`) and 2 optional `GlassSurface(density: clear)` decorative shapes when `settings.fullScreenGlassShapes` is true.

---

## S5. PLATFORM AND INFRA (Weight: 10%)

### S5.1 Navigation / Router & Back-Stack Handling
- **Declarative router / `GoRouter`**: **NOT FOUND**. `MaterialApp` in `lib/app/aestheticy_app.dart` (`_AestheticyAppState.build`) uses `navigatorKey: _navigatorKey` and `navigatorObservers: [_modalRouteObserver]` (`AppModalRouteObserver` in `lib/app/app_scopes.dart`) only for modal `PopupRoute`s and `DesignGalleryScreen`.
- **Primary navigator**: `AppNavigator extends ChangeNotifier` (`lib/ui/shell/app_navigator.dart`) with `enum AppDestination` (21 values: `home`, `albums`, `artists`, `tracks`, `stats`, `wrapped`, `albumDetail`, `artistDetail`, `audioLab`, `folders`, `nowPlaying`, `fullScreen`, `settings`, `audioPanels`, `playlists`, `playlistDetail`, `smartPlaylistDetail`, `favorites`, `recentlyPlayed`, `lyrics`, `queue`) and `class NavEntry` (holding `id`, `destination`, nullable detail args, and mutable `Map<String, Object?> viewState`). Sealed route types: **NOT FOUND**.
- **Back-stack semantics**: `_history` (`kMaxHistory = 50`) + `_historyIndex`. `_pushEntry` ignores duplicates of `currentEntry`, toggles back if matching `_history[_historyIndex - 1]`, otherwise captures view state via `onCaptureViewState`, truncates forward history, appends, and caps at 50.
- **Scroll restoration & hardware nav**: `ViewStateRestorer` (`lib/ui/shell/widgets/view_state_restorer.dart`) persists/restores `entry.viewState['scrollOffset']`. `AppShell` wires `kBackMouseButton`/`kForwardMouseButton`; `GlobalPlaybackKeysHandler` wires `Alt+Left`/`Alt+Right`.

### S5.2 Window & Title Bar Setup
- **`window_manager` wrapper**: `WindowService` (`lib/platform/window_service.dart`) implemented by `WindowsWindowService` (`lib/platform/windows/windows_window_service.dart`) wrapping `window_manager` (`setPreventClose`, `getBounds`/`setBounds`, `maximize`/`unmaximize`/`minimize`/`restore`, `setAlwaysOnTop`, `setResizable`, `setFullScreen`, `setTitleBarStyle`, `startDragging`, `destroy`).
- **Title bar & caption buttons**: Main window uses native Windows title bar and OS caption buttons (`windows/runner/flutter_window.cpp`). Custom desktop title bar / `WindowCaption` widget: **NOT FOUND**. Frameless mode (`setTitleBarStyle(TitleBarStyle.hidden, windowButtonVisibility: false)`) is only used by `MiniPlayerController` (`lib/ui/mini_player/mini_player_controller.dart`), with custom drag/pin/expand/close buttons in `MiniPlayerView` (`lib/ui/mini_player/mini_player_view.dart`).
- **Close-to-tray**: `WindowLifecycleCoordinator` (`lib/app/window_lifecycle.dart`) owns `AppLifecycleListener.onExitRequested` -> `TrayWindowController.handleCloseRequested()` (`lib/features/integration/tray_window_controller.dart`). When `closeBehavior == 'tray'` and tray is visible, saves session snapshot and hides window (`AppExitResponse.cancel`); otherwise pauses playback, runs `AppShutdownCoordinator.shutdown()`, and calls `windowService.destroy()`.
- **Fullscreen**: `AppShell._drainFullScreenTransitions()` coordinates `windowService.getGeometry()` / `setFullScreen(true/false)` / `maximize()` restore; `AppShell.dispose` and `AppShutdownCoordinator.shutdown` also exit fullscreen.
- **Mini player mode**: `MiniPlayerController` serializes `enter()`/`exit()`/`restoreFrameForClose()` transitions; `AestheticyApp.build` swaps `MaterialApp.home` between `AppShell` and `MiniPlayerView` and disables file drop in mini mode.

### S5.3 Shortcut Registry & Text-Field Guards
- **Registry**: `lib/ui/settings/app_shortcuts.dart` (`AppShortcutScope`, `AppShortcutId` [28], `kAppShortcuts` [26], `ShortcutBinding`) + `lib/ui/settings/shortcut_registry.dart` (`ShortcutRegistry` [28 actions], `validateBinding`, `interpretRecordKeyEvent`, `sanitizeRawOverrides`, `findConflict`, `withBinding`, `withReset`), cached on `SettingsStore.shortcutRegistry`.
- **Dispatch**: Custom `Focus.onKeyEvent` via `GlobalPlaybackKeysHandler.handleKeyEvent` (`lib/ui/shell/global_playback_keys.dart`) in `AppShell`/`MiniPlayerView`, `_AestheticyAppState._handleRootKeyEvent` (`view.designGallery`, `search.quick`), and local view handlers. Flutter `CallbackShortcuts` is used only for hardware media keys and local `Esc` handlers.
- **Single-key text-field guards**:
  - `ShortcutBinding.isSingleKeyOrShiftOnly` (`lib/ui/settings/app_shortcuts.dart:519`) = `!control && !alt && !meta && !isFunctionKey`.
  - `GlobalPlaybackKeysHandler._canTriggerAction` (`lib/ui/shell/global_playback_keys.dart:168`) inspects `FocusManager.instance.primaryFocus?.context` for `EditableText` (`_isEditableTextFocused()`). When an `EditableText` is focused: (1) any `isSingleKeyOrShiftOnly` binding is blocked (Space, arrows, `?`, or any user-rebound bare/Shift key); (2) `_blockedInEditableTextEvenWithModifiers` blocks `panel.queue`, `panel.lyrics`, `playback.stopAfterCurrent`, `help.shortcuts`, `help.shortcutsAlt`, `navigation.back`, `navigation.forward`, `volume.overlayUp`, `volume.overlayDown`; (3) Ctrl combos (`Ctrl+K`, `Ctrl+M`, `Ctrl+Arrows`) and `F11` still work.
  - Non-text guards: bare `Space`/`Enter` blocked when a `ButtonStyleButton`, `IconButton`, `GlassIconButton`, or `GlassPillButton` is focused; bare arrows blocked on `Slider`; non-popup actions blocked when `_isPopupOrDialogFocused()` is true. `_AestheticyAppState._handleRootKeyEvent` applies the same `!(isTextFocused && binding.isSingleKeyOrShiftOnly)` guard.

### S5.4 Every Use of `SnackBar` & `ErrorPresenter`
- **Total `.showSnackBar(...)` callsites**: **33** (2 inside central presenters `ErrorPresenter.show` [`lib/ui/common/error_presenter.dart:46`] and `PersistenceErrorPresenter.report` [`lib/ui/common/persistence_error_presenter.dart:87`]; 31 direct callsites):
  - `lib/app/aestheticy_app.dart` (1: `_showNothingUsableDropped`)
  - `lib/app/init_error_apps.dart` (3: `AudioInitErrorApp`, `LibraryInitErrorApp`, `_StartupFatalErrorAppState`)
  - `lib/features/audio_lab/audio_lab_screen.dart` (1: `_copyLog`)
  - `lib/features/collections/m3u.dart` (3: `exportPlaylistResult` x2, `importPlaylistWithSummaryResult`)
  - `lib/ui/common/error_presenter.dart` (1: `ErrorPresenter.show`)
  - `lib/ui/common/persistence_error_presenter.dart` (1: `PersistenceErrorPresenter.report`)
  - `lib/ui/gallery/design_gallery_screen.dart` (1: `_copyResults`)
  - `lib/ui/library/artists_view.dart` (4: `_openMergeDialog` x4)
  - `lib/ui/library/track_actions_menu.dart` (1: `showDeletePlaylistDialog`)
  - `lib/ui/library/widgets/artist_tracks_header.dart` (2: `ArtistTrackActionMenu.build` x2)
  - `lib/ui/queue/queue_view.dart` (1: `_showSavePlaylistDialog`)
  - `lib/ui/settings/artist_name_translations_panel.dart` (1: `_removeWithUndo`)
  - `lib/ui/settings/widgets/settings_library_health_section.dart` (1: `_confirmAndRemoveMissing`)
  - `lib/ui/settings/widgets/settings_system_sections.dart` (4: `SettingsHistorySection` x2, `SettingsDiagnosticsSection` x2)
  - `lib/ui/shell/app_shell.dart` (5: `_onDeviceLost`, `_showReadOnlyBlockedNotice`, `_handleStartupReport` x3)
  - `lib/ui/shell/widgets/bottom_bar_track_info.dart` (1: transient track notice)
  - `lib/ui/wrapped/wrapped_poster_renderer.dart` (2: `exportRecapPng` x2)
- **Total `ErrorPresenter` callsites**: **26** (24 `ErrorPresenter.show` + 2 `ErrorPresenter.messageFor`):
  - `lib/app/aestheticy_app.dart` (1), `lib/features/audio_lab/audio_lab_screen.dart` (1), `lib/features/collections/m3u.dart` (4), `lib/features/library/artist_rules_sheet.dart` (2), `lib/features/library/folder_management_sheet.dart` (2), `lib/ui/common/persistence_error_presenter.dart` (1), `lib/ui/library/smart_playlist_editor_sheet.dart` (2), `lib/ui/library/track_actions_menu.dart` (2), `lib/ui/settings/widgets/settings_system_sections.dart` (4), `lib/ui/shell/app_shell.dart` (2), `lib/ui/stats/stats_view.dart` (2: 1 `show` + 1 `messageFor`), `lib/ui/wrapped/wrapped_poster_renderer.dart` (1), `lib/ui/wrapped/wrapped_view.dart` (2: 1 `show` + 1 `messageFor`).

### S5.5 Where Dialogs, Sheets, Menus & Overlays Are Created
- **`showGeneralDialog`**: **NOT FOUND** (0 callsites).
- **`showDialog`** (22 callsites): `m3u.dart:532`, `folder_management_sheet.dart:133`, `albums_artist_chips.dart:155`, `artists_view.dart:214,271`, `track_actions_menu.dart:26,53,241`, `smart_playlists_section.dart:115`, `queue_view.dart:106,161`, `artist_name_translations_panel.dart:78`, `shortcuts_cheat_sheet_dialog.dart:19`, `output_device_picker_dialog.dart:20`, `settings_library_health_section.dart:158`, `settings_shortcuts_section.dart:139,224`, `settings_system_sections.dart:356`, `settings_updates_section.dart:440`, `drop_overlay.dart:31`, `bottom_bar_end_controls.dart:42`, `wrapped_poster_renderer.dart:677`.
- **`showModalBottomSheet`** (3 callsites): `artist_rules_sheet.dart:27`, `folder_management_sheet.dart:44`, `smart_playlist_editor_sheet.dart:168`.
- **`showMenu`** (3 callsites): `library_header.dart:134`, `library_view_controls.dart:73`, `metadata_link.dart:395` (plus 4 `PopupMenuButton`s in `albums_artist_chips.dart`, `artists_view.dart`, `artist_tracks_header.dart`, `smart_playlists_section.dart`).
- **`OverlayEntry`** (1 helper): `lib/ui/quick_search/quick_search_overlay.dart:48` (`toggleQuickSearch` / `closeQuickSearch`).

---

## S6. TESTS COUPLED TO THE OLD UI (Weight: 10%)

Total `.dart` files in `test/`: **188** (186 test files + 2 helpers). Golden (`matchesGoldenFile`) tests: **NOT FOUND**.

### S6.1 Widget Tests Coupled to Old UI Views — **81 files**
*(Every file below must be marked: **replace with equivalent ui_v2 test later**; where noted, keep the pure unit-test half untouched.)*

1. `test/widget_test.dart` — Asserts `AestheticyApp` shell branding and `AudioInitErrorApp`/`LibraryInitErrorApp` error screens. — **replace with equivalent ui_v2 test later**
2. `test/app/fix5_lifecycle_tray_mini_test.dart` — Asserts startup fatal error screen, close-to-tray lifecycle, and `MiniPlayerView` close flow. — **replace with equivalent ui_v2 test later** *(keep pure lifecycle unit tests)*
3. `test/artist_merge_widget_test.dart` — Asserts artist merge dialog, `ArtistRulesSheet` unmerge, and `ArtistDetailView` no-split menu. — **replace with equivalent ui_v2 test later**
4. `test/audio_lab_test.dart` — Asserts `AudioLabScreen` queue rendering, tap-to-play, and EQ reset. — **replace with equivalent ui_v2 test later**
5. `test/features/collections/user_collections_fast_favorites_test.dart` — Asserts optimistic favorite toggle/revert in `FavoritesView`. — **replace with equivalent ui_v2 test later**
6. `test/features/integration/battery_effects_test.dart` — Asserts battery saver glass/blur/blob degradation in `FullScreenView`, `AmbientBackground`, `SettingsView`. — **replace with equivalent ui_v2 test later** *(keep pure controller unit tests)*
7. `test/features/integration/file_drop_test.dart` — Asserts file drop classification, folder confirm dialog, and `DropOverlay` inside `AestheticyApp`. — **replace with equivalent ui_v2 test later** *(keep pure handler unit tests)*
8. `test/features/integration/open_files_and_transient_test.dart` — Asserts transient track disabled actions/tooltips in player/queue/settings widgets. — **replace with equivalent ui_v2 test later** *(keep pure handler unit tests)*
9. `test/g1_duration_reproduction_test.dart` — Asserts `BottomNowPlayingBar`, `NowPlayingView`, and `FullScreenView` display updated duration. — **replace with equivalent ui_v2 test later**
10. `test/g2_album_display_artist_test.dart` — Asserts `AlbumsView` renders localized `displayArtist` labels. — **replace with equivalent ui_v2 test later**
11. `test/g3_volume_popup_test.dart` — Asserts volume popup closes on outside click and `Esc`. — **replace with equivalent ui_v2 test later**
12. `test/g5_volume_persistence_test.dart` — Asserts volume popup reads/persists volume and startup restores it. — **replace with equivalent ui_v2 test later**
13. `test/g6_cover_cache_startup_test.dart` — Asserts first-frame album cover rendering in `AlbumsView`. — **replace with equivalent ui_v2 test later**
14. `test/library_screen_test.dart` — Asserts empty-library prompt, Albums/Artists/Tracks switching, and search filtering in `AppShell`. — **replace with equivalent ui_v2 test later**
15. `test/library/album_identity_test.dart` — Asserts `AlbumIdentity` logic plus duplicate-title album rendering in `AlbumsView`. — **replace with equivalent ui_v2 test later** *(keep pure unit tests)*
16. `test/library/folder_availability_and_safety_test.dart` — Asserts folder availability safety valve plus unavailable-track dimming in `TrackTable`. — **replace with equivalent ui_v2 test later** *(keep pure unit tests)*
17. `test/library/folder_overlap_and_path_key_test.dart` — Asserts path overlap rejection plus `FolderManagementSheet` error UI. — **replace with equivalent ui_v2 test later** *(keep pure unit tests)*
18. `test/library/safe_read_only_mode_test.dart` — Asserts Safe Read-Only contract plus `AppShell` banner and disabled mutation UI. — **replace with equivalent ui_v2 test later** *(keep pure repo tests)*
19. `test/ui/audio_panels/audio_panels_view_test.dart` — Asserts `AudioPanelsView` responsive layout, RTL low-to-high EQ sliders, and keyboard band stepping. — **replace with equivalent ui_v2 test later**
20. `test/ui/fix6_nav_and_ui_safety_test.dart` — Asserts album hydration, persistence error rate limiting, and UI safety across sheets/views. — **replace with equivalent ui_v2 test later**
21. `test/ui/fix6_seek_and_queue_indicator_test.dart` — Asserts drag-without-cascade seek in `BottomBarSeekBarLeaf` and `QueueRow` playing indicator. — **replace with equivalent ui_v2 test later**
22. `test/ui/gallery/design_gallery_test.dart` — Asserts `Ctrl+Shift+G` opens `DesignGalleryScreen` and quality selector updates `GlassScope`. — **replace with equivalent ui_v2 test later**
23. `test/ui/glass/glass_button_test.dart` — Asserts `GlassIconButton`/`GlassPillButton` semantics, disabled opacity, and hover/press states. — **replace with equivalent ui_v2 test later**
24. `test/ui/glass/glass_quality_everywhere_test.dart` — Asserts `BackdropFilter` caps and glass quality (`full`/`light`/`off`) across views. — **replace with equivalent ui_v2 test later**
25. `test/ui/glass/glass_test.dart` — Asserts `GlassBlurBudget` 6-slot cap and `GlassSurface` rendering. — **replace with equivalent ui_v2 test later**
26. `test/ui/home/home_view_test.dart` — Asserts `HomeView` greeting, hero, rotating row, and empty state in EN/AR. — **replace with equivalent ui_v2 test later**
27. `test/ui/intro/intro_integration_test.dart` — Asserts `IntroOverlay` sits above `AppShell` and respects `showIntro`. — **replace with equivalent ui_v2 test later**
28. `test/ui/intro/intro_overlay_test.dart` — Asserts `IntroOverlay` lifecycle, zero blur, and click-to-skip fade. — **replace with equivalent ui_v2 test later**
29. `test/ui/intro/show_intro_setting_test.dart` — Asserts `showIntro` persistence and toggle in `SettingsView`. — **replace with equivalent ui_v2 test later**
30. `test/ui/library/albums_artist_chips_test.dart` — Asserts `AlbumsArtistChips` ordering, selection variant, and reset menu. — **replace with equivalent ui_v2 test later**
31. `test/ui/library/albums_view_test.dart` — Asserts `groupAlbumsByYear` and `AlbumsView` year-grouped rendering. — **replace with equivalent ui_v2 test later**
32. `test/ui/library/artist_detail_categories_test.dart` — Asserts `ArtistDetailView` release category sections and artist-switch reset. — **replace with equivalent ui_v2 test later**
33. `test/ui/library/artist_detail_view_test.dart` — Asserts `ArtistDetailView` section order, counts, and Show All expansion. — **replace with equivalent ui_v2 test later**
34. `test/ui/library/favorites_view_test.dart` — Asserts `FavoritesView` display, playback, live unfavorite removal, and LTR/RTL layout. — **replace with equivalent ui_v2 test later**
35. `test/ui/library/library_data_cache_test.dart` — Asserts cache loading/refresh plus first-frame cached paint in library views. — **replace with equivalent ui_v2 test later** *(keep pure cache unit tests)*
36. `test/ui/library/library_search_test.dart` — Asserts stale out-of-order search discarding in `AlbumsView`, `ArtistsView`, `TracksView`. — **replace with equivalent ui_v2 test later**
37. `test/ui/library/library_view_controls_test.dart` — Asserts `LibraryViewControls` allowed shapes per view and `libraryViewMode` migration. — **replace with equivalent ui_v2 test later**
38. `test/ui/library/playlist_detail_view_test.dart` — Asserts `PlaylistDetailView` header, playback with missing files, and LTR/RTL layout. — **replace with equivalent ui_v2 test later**
39. `test/ui/library/playlists_empty_import_test.dart` — Asserts empty-state Import M3U button in `PlaylistsView`. — **replace with equivalent ui_v2 test later**
40. `test/ui/library/playlists_view_test.dart` — Asserts `PlaylistsView` empty state, playlist creation, and LTR/RTL layout. — **replace with equivalent ui_v2 test later**
41. `test/ui/library/recently_played_view_test.dart` — Asserts `RecentlyPlayedView` list, playback, and LTR/RTL layout. — **replace with equivalent ui_v2 test later**
42. `test/ui/library/smart_playlists_ui_test.dart` — Asserts smart playlists section, editor sheet live preview, detail playback, and delete confirm. — **replace with equivalent ui_v2 test later**
43. `test/ui/library/sort_direction_test.dart` — Asserts `SortDirection`/`compareLocaleAware` plus `SortDirectionButton` toggling. — **replace with equivalent ui_v2 test later** *(keep pure sort unit tests)*
44. `test/ui/library/track_actions_menu_test.dart` — Asserts `TrackActionsMenuAnchor` open, Play/Play Next/Add to Queue, and Favorite toggle. — **replace with equivalent ui_v2 test later**
45. `test/ui/library_auto_refresh_test.dart` — Asserts scan-complete auto-refresh without placeholder flicker across library views and `AppShell`. — **replace with equivalent ui_v2 test later**
46. `test/ui/lyrics/lyrics_idle_highlight_test.dart` — Asserts seeking/clicking lines while paused updates highlight in `LyricsView` with zero active tickers. — **replace with equivalent ui_v2 test later**
47. `test/ui/lyrics/lyrics_unsynced_and_sweep_test.dart` — Asserts hover unsynced notice and soft word-fade sweep in `LyricsView`. — **replace with equivalent ui_v2 test later**
48. `test/ui/lyrics/lyrics_view_test.dart` — Asserts all lyrics states, line click seek, and reduce-motion ticker disable. — **replace with equivalent ui_v2 test later**
49. `test/ui/mini_player/mini_player_view_test.dart` — Asserts wide (480x170) and square (340x440) layouts, RTL, and cover art caching. — **replace with equivalent ui_v2 test later**
50. `test/ui/now_playing/full_screen_double_click_test.dart` — Asserts double-click background play/pause without flash overlay in `FullScreenView`. — **replace with equivalent ui_v2 test later**
51. `test/ui/now_playing/full_screen_test.dart` — Asserts floating glass shapes toggle, reduce-motion ticker disable, and lifecycle pause/resume. — **replace with equivalent ui_v2 test later**
52. `test/ui/now_playing/metadata_link_test.dart` — Asserts `MetadataLink` hover/keyboard cursor and `MetadataNavHelper.openAlbum` navigation. — **replace with equivalent ui_v2 test later**
53. `test/ui/now_playing/now_playing_test.dart` — Asserts `NowPlayingView` upcoming track tap, clear upcoming, and repeat cycling. — **replace with equivalent ui_v2 test later**
54. `test/ui/now_playing/quality_badge_test.dart` — Asserts `AudioQualityBadge` tiers/tooltips and `BottomNowPlayingBar` responsive visibility. — **replace with equivalent ui_v2 test later**
55. `test/ui/queue/queue_earlier_section_test.dart` — Asserts collapsed Earlier section and user-queued grouping in `QueueView`/`QueueContent`. — **replace with equivalent ui_v2 test later**
56. `test/ui/queue/queue_view_s2_test.dart` — Asserts user-queued/context sections, duplicate rows, and `Alt+Up`/`Alt+Down` reorder. — **replace with equivalent ui_v2 test later**
57. `test/ui/queue/queue_view_test.dart` — Asserts queue groups, tap/double-click jump, and drag reorder. — **replace with equivalent ui_v2 test later**
58. `test/ui/quick_search/quick_search_test.dart` — Asserts `Ctrl+K` overlay toggle, 120 ms debounce, and result section caps. — **replace with equivalent ui_v2 test later**
59. `test/ui/rtl_guard_test.dart` — Scans `lib/ui/` for physical padding/unmirrored icons and pumps all library/queue views in RTL at 1280x800. — **replace with equivalent ui_v2 test later**
60. `test/ui/settings/library_health_ui_test.dart` — Asserts library health statuses, rescan, remove-missing dialog, watch toggle, and pagination. — **replace with equivalent ui_v2 test later**
61. `test/ui/settings/settings_view_test.dart` — Asserts Settings sections, overflow at large `textScale`, live Arabic RTL switch, and numerals toggle. — **replace with equivalent ui_v2 test later**
62. `test/ui/settings/shortcuts_settings_ui_test.dart` — Asserts Settings -> Shortcuts recording, Esc cancel, Backspace clear, conflict dialog, and RTL key chips. — **replace with equivalent ui_v2 test later**
63. `test/ui/settings/updates_settings_ui_test.dart` — Asserts all `UpdateService` states in `SettingsUpdatesSection` and `UpdateAvailableBanner`. — **replace with equivalent ui_v2 test later**
64. `test/ui/shell/app_shell_test.dart` — Asserts LTR/RTL shell layout, compact sidebar persistence, and destination switching. — **replace with equivalent ui_v2 test later**
65. `test/ui/shell/bottom_bar_equalizer_test.dart` — Asserts bottom bar EQ button navigation, tooltip, and semantics. — **replace with equivalent ui_v2 test later**
66. `test/ui/shell/bottom_bar_shuffle_repeat_test.dart` — Asserts symmetric transport order in LTR/RTL and shuffle/repeat sync across bottom bar and Now Playing. — **replace with equivalent ui_v2 test later**
67. `test/ui/shell/custom_shortcuts_runtime_test.dart` — Asserts rebound single-key text-field guards, Glass button Space guard, and runtime dispatch across views. — **replace with equivalent ui_v2 test later**
68. `test/ui/shell/device_loss_notice_test.dart` — Asserts device-loss SnackBar, output device picker dialog, and `pauseOnDeviceLoss` setting toggle. — **replace with equivalent ui_v2 test later**
69. `test/ui/shell/full_screen_window_test.dart` — Asserts `AppShell` coordinates `setFullScreen(true/false)` and maximized restore on `F11`/`Esc`. — **replace with equivalent ui_v2 test later**
70. `test/ui/shell/global_shortcuts_test.dart` — Asserts global Space/arrow shortcuts across tabs and `EditableText` guard. — **replace with equivalent ui_v2 test later**
71. `test/ui/shell/seek_bar_resume_test.dart` — Asserts idle armed resume position display in `BottomNowPlayingBar` and `NowPlayingView`. — **replace with equivalent ui_v2 test later**
72. `test/ui/shell/side_panel_s1_test.dart` — Asserts `SidePanelController` persistence/width math plus `AppShell` side panel integration. — **replace with equivalent ui_v2 test later** *(keep pure controller tests)*
73. `test/ui/shell/side_panel_s2_test.dart` — Asserts side panel toggle buttons, `Ctrl+Shift+Q`/`L` shortcuts, header actions, and RTL. — **replace with equivalent ui_v2 test later**
74. `test/ui/shell/volume_wheel_region_test.dart` — Asserts discrete wheel notches and trackpad scroll accumulation in `VolumeWheelRegion`. — **replace with equivalent ui_v2 test later**
75. `test/ui/stats/stats_view_test.dart` — Asserts stats painters and `StatsView` shell widget behavior. — **replace with equivalent ui_v2 test later**
76. `test/ui/stop_after_current_ui_test.dart` — Asserts stop-after-current indicators/menus/shortcut across player views and legacy tag repair toggle. — **replace with equivalent ui_v2 test later**
77. `test/ui/theme/dither_noise_test.dart` — Asserts dither tile math plus `DitherOverlay` visibility across glass quality modes. — **replace with equivalent ui_v2 test later** *(keep pure math unit tests)*
78. `test/ui/theme/interactive_cursor_test.dart` — Asserts hover mouse cursors on buttons, sidebar tiles, track rows, and metadata links. — **replace with equivalent ui_v2 test later**
79. `test/ui/transport_direction_test.dart` — Asserts direction-neutral (`prev < play < next`) transport controls and seek bar under RTL. — **replace with equivalent ui_v2 test later**
80. `test/ui/wrapped/wrapped_export_test.dart` — Asserts 1080x1350 PNG export rendering, atomic write, overwrite confirm, and `ErrorPresenter` errors. — **replace with equivalent ui_v2 test later**
81. `test/ui/wrapped/wrapped_view_test.dart` — Asserts `WrappedView` 8-card paging, EN/AR RTL layout, and below-20-plays empty state. — **replace with equivalent ui_v2 test later**

### S6.2 Logic, Unit, Data, Platform & Infra Tests That Must Stay Untouched — **105 test files + 2 helpers**

- **Shared UI Controllers, Stores, L10n, Theme & Static Guards (29 files)**:
  `test/ui/artist_names/artist_name_store_test.dart`, `test/ui/audio_panels/eq_controller_test.dart`, `test/ui/audio_panels/eq_store_test.dart`, `test/ui/audio_panels/signal_path_test.dart`, `test/ui/common/bidi_text_test.dart`, `test/ui/common/error_presenter_test.dart`, `test/ui/gallery/performance_metrics_test.dart`, `test/ui/home/home_controller_test.dart`, `test/ui/intro/hershey_text_layout_test.dart`, `test/ui/intro/intro_layout_test.dart`, `test/ui/intro/intro_pen_path_test.dart`, `test/ui/intro/intro_timeline_test.dart`, `test/ui/l10n/l10n_test.dart`, `test/ui/l10n/no_hardcoded_strings_test.dart` *(extend to scan `lib/ui_v2/`)*, `test/ui/l10n/number_format_test.dart`, `test/ui/mini_player/mini_player_controller_test.dart`, `test/ui/now_playing/cover_palette_test.dart`, `test/ui/settings/app_shortcuts_source_test.dart`, `test/ui/settings/audio_settings_applier_test.dart`, `test/ui/settings/settings_store_test.dart`, `test/ui/settings/shortcut_characterization_test.dart`, `test/ui/settings/shortcut_registry_test.dart`, `test/ui/shell/app_navigator_history_test.dart`, `test/ui/stats/stats_controller_test.dart`, `test/ui/stats/stats_date_range_test.dart`, `test/ui/theme/app_theme_test.dart`, `test/ui/theme/font_manager_test.dart`, `test/features/collections/m3u_test.dart`, `test/features/integration/media_session_controller_test.dart`.
- **App Bootstrap, Lifecycle & Core (6 files)**:
  `test/app/app_bootstrap_test.dart`, `test/app/feature_flags_test.dart`, `test/app/flutter_error_handler_test.dart`, `test/app/launch_args_test.dart`, `test/app/open_files_coalescer_test.dart`, `test/core/result_test.dart`.
- **Architecture Guards (8 files)**:
  `test/architecture/file_size_budget_test.dart`, `test/architecture/no_direct_queue_mutation_in_ui_test.dart` *(extend to `lib/ui_v2/`)*, `test/architecture/no_real_support_dir_in_tests_test.dart`, `test/architecture/no_silent_catch_test.dart`, `test/architecture/no_user_file_writes_test.dart`, `test/architecture/release_packaging_test.dart`, `test/architecture/ui_layer_boundaries_test.dart` *(extend to `lib/ui_v2/` + update allowlist on cleanup)*, `test/architecture/windows_platform_isolation_test.dart`.
- **Audio Engine & Playback (11 files)**:
  `test/audio_core_test.dart`, `test/audio/audio_quality_classifier_test.dart`, `test/audio/device_loss_test.dart`, `test/audio/fade_profile_test.dart`, `test/audio/mpv_audio_engine_test.dart`, `test/audio/playback_collaborators_test.dart`, `test/audio/playback_core_fixes_test.dart`, `test/audio/queue_user_semantics_test.dart`, `test/audio/stop_after_current_test.dart`, `test/audio/track_switch_flag_and_seek_test.dart`, `test/refactor/f4_characterization_test.dart`.
- **Diagnostics (2 files)**:
  `test/diagnostics/app_logger_test.dart`, `test/diagnostics/diagnostic_report_test.dart`.
- **Features & Session (22 files)**:
  `test/features/collections/user_collections_test.dart`, `test/features/history/play_recorder_test.dart`, `test/features/integration/app_shutdown_speed_test.dart`, `test/features/integration/app_shutdown_test.dart`, `test/features/integration/sleep_controller_test.dart`, `test/features/integration/tray_window_controller_test.dart`, `test/features/library_view/artist_page_model_test.dart`, `test/features/library_view/release_kind_test.dart`, `test/features/lyrics/lrc_parser_test.dart`, `test/features/lyrics/lyrics_controller_test.dart`, `test/features/lyrics/lyrics_repository_test.dart`, `test/features/persistence/atomic_file_writer_test.dart`, `test/features/persistence/versioned_json_store_test.dart`, `test/features/session/session_resume_test.dart`, `test/features/smart_playlists/smart_playlist_evaluator_test.dart`, `test/features/update/app_version_test.dart`, `test/features/update/update_manifest_and_verifier_test.dart`, `test/features/update/update_service_test.dart`, `test/features/update/update_tools_test.dart`, `test/features/update/update_transport_test.dart`, `test/features/wrapped/recap_builder_test.dart`, `test/g4_session_restore_test.dart`.
- **Library, SQLite, Scanning & Parsing (23 files)**:
  `test/artist_splitter_test.dart`, `test/library_repository_test.dart`, `test/library_scanner_test.dart`, `test/library/collections_repository_test.dart`, `test/library/database_protection_test.dart`, `test/library/fast_relink_test.dart`, `test/library/folder_watcher_test.dart`, `test/library/home_queries_test.dart`, `test/library/join_performance_regression_test.dart`, `test/library/legacy_migration_test.dart`, `test/library/play_event_hardening_test.dart`, `test/library/play_events_test.dart`, `test/library/scan_service_test.dart`, `test/library/schema_v4_test.dart`, `test/library/sort_key_and_search_test.dart`, `test/library/sort_key_benchmark_test.dart`, `test/library/startup_identity_reconciler_test.dart`, `test/library/stats_queries_test.dart`, `test/library/tag_encoding_ingestion_test.dart`, `test/library/tag_encoding_repair_test.dart`, `test/library/track_identity_relink_test.dart`, `test/library/userdata_backup_service_test.dart`, `test/library/userdata_split_test.dart`.
- **Platform Services (4 files)**:
  `test/platform/platform_services_test.dart`, `test/platform/single_instance_test.dart`, `test/platform/window_service_test.dart`, `test/platform/windows_startup_service_test.dart`.
- **Shared Test Helpers (2 files)**:
  `test/helpers/wait_for.dart`, `test/library/fake_library_repository.dart`.

---

## S7. PROPOSED `ui_v2` PLAN (Weight: 10%)

### S7.1 Proposed Folder Layout Under `lib/ui_v2/`

```text
lib/ui_v2/
├── tokens/
│   ├── v2_colors.dart          # Semantic ColorScheme tokens for all 5 themes
│   ├── v2_typography.dart      # Type scale, tabular numerals, font fallback rules
│   ├── v2_spacing.dart         # Spacing scale, radii, elevation/border constants
│   └── v2_motion.dart          # Centralized durations, curves, reduceMotion helper
├── theme/
│   ├── v2_theme_id.dart        # Enum for the 5 themes + metadata/preview swatches
│   ├── v2_theme_extension.dart # ThemeExtension<V2ThemeTokens> (surfaces, glass, accents)
│   └── v2_theme_builder.dart   # buildV2Theme(themeId, uiFont, textScale)
├── components/
│   ├── v2_surface.dart         # Glass/elevated surface honoring GlassScope + GlassBlurBudget
│   ├── v2_button.dart          # Icon, pill, tonal, destructive buttons (keyboard/cursor/RTL)
│   ├── v2_toast.dart           # ToastController + ToastOverlay (replaces raw SnackBars)
│   ├── v2_dialog.dart          # Unified modal dialog & bottom/side sheet chrome
│   ├── v2_inputs.dart          # Search input, segmented control, switches, sliders, dropdowns
│   ├── v2_artwork.dart         # Cover art image with CoverCache + placeholder + Hero-safe key
│   └── v2_badges.dart          # AudioQualityBadge, LyricsTimingBadge, StopAfterBadge
├── patterns/
│   ├── v2_page_header.dart     # Consistent library/detail header + sort/view/search controls
│   ├── v2_track_table.dart     # Virtualized track list/table + active equalizer + context menu
│   ├── v2_media_grid.dart      # Responsive album/artist/playlist grid & list cards
│   ├── v2_track_actions.dart   # Track context menu + playlist CRUD dialogs
│   └── v2_empty_error.dart     # Standardized empty, loading skeleton, and error states
├── shell/
│   ├── v2_shell.dart           # Main desktop shell + destination host + ViewStateRestorer
│   ├── v2_title_bar.dart       # Optional custom title bar / caption buttons + search trigger
│   ├── v2_sidebar.dart         # Expandable/compact sidebar + badges
│   ├── v2_player_bar.dart      # Bottom now-playing bar (track, transport, seek, volume, badges)
│   ├── v2_side_panel.dart      # Docked Queue / Lyrics side panel
│   ├── v2_quick_search.dart    # Ctrl+K command palette backed by QuickSearchController
│   └── v2_banners.dart         # Scanning, UpdateAvailable, SafeReadOnly banners + DropOverlay
└── screens/
    ├── home/                   # HomeScreen + configurable section toggles
    ├── library/                # Albums, AlbumDetail, Artists, ArtistDetail, Tracks, Welcome
    ├── collections/            # Playlists, PlaylistDetail, SmartPlaylistDetail, SmartPlaylistEditor, Favorites, RecentlyPlayed
    ├── queue/                  # QueueScreen + shared QueueList
    ├── lyrics/                 # LyricsScreen + synced/word/plain views + sync offset control
    ├── audio_panels/           # Equalizer + SignalPath screen (+ AudioLab dev route)
    ├── stats/                  # StatsScreen + charts/heatmap/ranked lists
    ├── wrapped/                # WrappedScreen + card pages + PNG export trigger
    ├── settings/               # SettingsScreen (with search) + modular section files + Folders/Health/Updates
    ├── mini_player/            # MiniPlayerV2Screen (wide/square + lyrics)
    ├── now_playing/            # NowPlayingV2Screen
    └── full_screen/            # FullScreenV2Screen (built last: blobs, scrim, lyrics, chrome)
```

*(Note: Pure extracted controllers—`AlbumsController`, `AlbumDetailController`, `ArtistsController`, `ArtistDetailController`, `TracksController`, `PlaylistDetailController`, `QuickSearchController`, `QueueViewController`, `SmartPlaylistEditorController`, `LibraryHealthController`, `ShortcutEditorController`, `CoverPaletteController`, `DiagnosticsService`—should live under `lib/features/` so both `lib/ui` and `lib/ui_v2` can share them cleanly without cross-importing UI layers.)*

### S7.2 Ordered Build Prompts

| # | Prompt | Scope | Files Touched | Risk | Model |
|---|---|---|---|---|---|
| **P0** | **Logic Extraction & Guard Prep** | Extract widget-embedded business logic (`Albums`, `AlbumDetail`, `Artists`, `ArtistDetail`, `Tracks`, `PlaylistDetail`, `QuickSearch`, `QueueView`, `SmartPlaylistEditor`, `LibraryHealth`, `ShortcutEditor`, `CoverPalette`, `DiagnosticsService`, `AudioSettingsApplier.disableAllProcessing`, `HomeController.resumeSavedSession`, `LyricsController` word notifiers). Fix `RecentlyPlayedView` unsorted-play bug. Extend architecture/l10n/RTL guard tests to also scan `lib/ui_v2/`. | New controllers in `lib/features/**`; `lib/ui/home/home_controller.dart`; `lib/features/lyrics/lyrics_controller.dart`; `lib/ui/settings/audio_settings_applier.dart`; `test/architecture/ui_layer_boundaries_test.dart`; `test/architecture/no_direct_queue_mutation_in_ui_test.dart`; `test/ui/l10n/no_hardcoded_strings_test.dart`; unit tests for new controllers. | **High** (behavior parity across 12+ features) | **Neon** |
| **P1** | **Settings Schema, Strings & `ui_v2` Tokens/5 Themes** | Add new persisted keys (`themeId`, `homeSections` visibility map) to `AppSettings`/`AppSettingsCodec` (`schemaVersion` bump `8 -> 9`, backwards-compatible defaults). Add EN/AR strings for new UI elements (passing parity test). Build `lib/ui_v2/tokens/**` and `lib/ui_v2/theme/**` (5 themes, `V2ThemeTokens`, `V2Motion`). | `lib/ui/settings/app_settings.dart`, `app_settings_codec.dart`, `settings_store.dart`; `lib/ui/l10n/app_strings.dart`; `lib/ui_v2/tokens/**`; `lib/ui_v2/theme/**`; `test/ui/settings/settings_store_test.dart`; new `test/ui_v2/theme/**`. | **Medium** (schema migration + EN/AR parity) | **Neon** |
| **P2** | **`ui_v2` Core Components & Toast System** | Build `v2_surface.dart` (respecting `GlassScope` + `GlassBlurBudget` 6-slot cap + battery step-down), `v2_button.dart`, `v2_toast.dart` (replaces raw SnackBars; bridge `ErrorPresenter` & `PersistenceErrorPresenter`), `v2_dialog.dart`, `v2_inputs.dart`, `v2_artwork.dart`, `v2_badges.dart`. | `lib/ui_v2/components/**`; `lib/ui/common/error_presenter.dart`, `persistence_error_presenter.dart`; `test/ui_v2/components/**`. | **Medium** (blur budget + keyboard/RTL focus rules) | **Neon** |
| **P3** | **`ui_v2` Reusable Patterns** | Build `v2_page_header.dart`, `v2_track_table.dart` (virtualized, folder-availability dimming, active equalizer), `v2_media_grid.dart`, `v2_track_actions.dart`, `v2_empty_error.dart`. | `lib/ui_v2/patterns/**`; `test/ui_v2/patterns/**`. | **Medium** (performance on large track lists + RTL) | **Hydrogen** |
| **P4** | **`ui_v2` Shell, Title Bar, Sidebar, Player Bar & Quick Search** | Build `v2_shell.dart`, `v2_title_bar.dart` (if frameless main window chosen, coordinate with `WindowsWindowService`), `v2_sidebar.dart` (compact mode), `v2_player_bar.dart` (direction-neutral transport, seek drag guard, stop-after badge, quality badge, volume control + `VolumeHudScope`), `v2_side_panel.dart`, `v2_quick_search.dart`, `v2_banners.dart`. Wire `GlobalPlaybackKeysHandler` cleanly without referencing old `GlassIconButton`/`GlassPillButton` types. | `lib/ui_v2/shell/**`; `lib/ui/shell/global_playback_keys.dart` (generalize focus button check); `test/ui_v2/shell/**`. | **High** (window lifecycle, fullscreen sync, global shortcuts, RTL transport) | **Neon** |
| **P5** | **Welcome & Home Screen** | Build `WelcomeV2Screen` and `HomeV2Screen` with configurable Home section toggles backed by `HomeController` + `AppSettings`. | `lib/ui_v2/screens/home/**`; `lib/ui_v2/screens/library/welcome_v2_screen.dart`; `test/ui_v2/screens/home/**`. | **Low** | **Hydrogen** |
| **P6** | **Library Screens** | Build `AlbumsV2Screen`, `AlbumDetailV2Screen`, `ArtistsV2Screen`, `ArtistDetailV2Screen`, `TracksV2Screen` (+ artist merge & rules dialogs/sheets) consuming P0 controllers. | `lib/ui_v2/screens/library/**`; `test/ui_v2/screens/library/**`. | **Medium** (search race guards, year grouping, artist chips) | **Hydrogen** |
| **P7** | **Collections Screens** | Build `PlaylistsV2Screen`, `PlaylistDetailV2Screen`, `SmartPlaylistDetailV2Screen`, `SmartPlaylistEditorV2Sheet`, `FavoritesV2Screen`, `RecentlyPlayedV2Screen` + M3U import/export dialogs. | `lib/ui_v2/screens/collections/**`; `test/ui_v2/screens/collections/**`. | **Medium** (drag reorder, missing entries, smart rule editor) | **Hydrogen** |
| **P8** | **Queue & Lyrics (Pages & Side Panel)** | Build `QueueV2Screen`/`QueueV2List` (multi-select, keyboard reorder, Earlier section, save-as-playlist) and `LyricsV2Screen` (synced word-sweep, plain, sync offset, timing badge, idle-paused zero-ticker guarantee). | `lib/ui_v2/screens/queue/**`; `lib/ui_v2/screens/lyrics/**`; `test/ui_v2/screens/queue/**`; `test/ui_v2/screens/lyrics/**`. | **High** (zero-ticker paused invariant + keyboard multi-select) | **Neon** |
| **P9** | **Audio Panels, Stats & Wrapped** | Build `AudioPanelsV2Screen` (RTL-safe low-to-high EQ + Signal Path), `StatsV2Screen` (bar chart, heatmap, ranked lists), `WrappedV2Screen` (8-card pager + 1080x1350 PNG poster export). | `lib/ui_v2/screens/audio_panels/**`; `lib/ui_v2/screens/stats/**`; `lib/ui_v2/screens/wrapped/**`; `test/ui_v2/screens/**`. | **Medium** (CustomPainters + PNG export + RTL EQ direction) | **Hydrogen** |
| **P10** | **Settings (with Search), Folders/Health & Updates** | Build `SettingsV2Screen` with live search filter, 5-theme picker, Home section toggles, all 16 existing settings sections, `FolderManagementV2Sheet`, `LibraryHealthV2Section`, `UpdatesV2Section`, and (if scoped) `WindowsFileAssociationService` registry implementation. | `lib/ui_v2/screens/settings/**`; optional `lib/platform/windows/windows_file_association_service.dart`; `test/ui_v2/screens/settings/**`. | **Medium** (many settings + shortcut recorder + Windows file association if added) | **Neon** |
| **P11** | **Mini Player & Now Playing** | Build `MiniPlayerV2Screen` (wide 480x170 / square 340x440 + lyrics expansion, frameless drag/pin/expand/close) and `NowPlayingV2Screen` (cover palette, controls, up-next, lyrics toggle). | `lib/ui_v2/screens/mini_player/**`; `lib/ui_v2/screens/now_playing/**`; `test/ui_v2/screens/mini_player/**`; `test/ui_v2/screens/now_playing/**`. | **Medium** (window geometry & frameless drag/close safety) | **Neon** |
| **P12** | **Full Screen (Built Last)** | Build `FullScreenV2Screen`: `CoverPaletteController` blobs (30 fps capped `Ticker`, paused on `reduceMotion`/battery/background), 70% scrim, optional glass shapes (within 6-slot blur budget), double-click play/pause, 3 s idle auto-hide chrome, lyrics pane. | `lib/ui_v2/screens/full_screen/**`; `test/ui_v2/screens/full_screen/**`. | **High** (GPU blur budget, ticker lifecycle, fullscreen/maximize window restore) | **Neon** |
| **P13** | **Entry-Point Switch & Full Verification** | Switch `lib/app/aestheticy_app.dart` (`AestheticyApp`) from `AppShell`/`MiniPlayerView`/`buildAppTheme` to `V2Shell`/`MiniPlayerV2Screen`/`buildV2Theme` (and update `AppScopes` for `ToastController`). Keep `IntroOverlay` and `init_error_apps.dart` wired cleanly. Port/verify all 81 UI-coupled test suites against `ui_v2` and run full `flutter analyze` + `flutter test`. | `lib/app/aestheticy_app.dart`, `lib/app/app_scopes.dart`; replacement widget tests in `test/ui_v2/**` & `test/widget_test.dart`. | **High** (root wiring, close-to-tray, single-instance, file drop, shortcuts) | **Neon** |
| **P14** | **Cleanup of Old UI Files & Legacy Coupled Tests** | Delete old `lib/ui/` view/widget files listed below (keeping shared non-view infra in `lib/ui/l10n`, `lib/ui/settings` stores/shortcuts, `lib/ui/artist_names`, `lib/ui/audio_panels` controllers/stores, `lib/ui/home/home_controller.dart`, `lib/ui/mini_player/mini_player_controller.dart`, `lib/ui/shell/app_navigator.dart`, `side_panel_controller.dart`, `global_playback_keys.dart`, `volume_hud.dart`, `lib/ui/stats/stats_controller.dart`, `lib/ui/wrapped/wrapped_controller.dart`, `lib/ui/update/update_scope.dart`, `lib/ui/common`, `lib/ui/intro`, `lib/ui/glass` scope/budget/quality). Remove old replaced tests and update `kUiLayerImportAllowlist` in `test/architecture/ui_layer_boundaries_test.dart`. | Delete explicit old UI file list below + replaced old widget tests; update `test/architecture/ui_layer_boundaries_test.dart` & `test/ui/rtl_guard_test.dart`. | **Medium** (stale imports / allowlist assertions) | **Hydrogen** |

#### Explicit Named List of Old UI Files to Delete in P14 (After Entry-Point Switch & Test Parity)
- `lib/ui/shell/`: `app_shell.dart`, `sidebar.dart`, `side_panel.dart`, `bottom_now_playing_bar.dart`, `ambient_background.dart`, `drop_overlay.dart`, `scanning_panel.dart`, `safe_read_only_banner.dart`, `update_available_banner.dart`, `volume_wheel_region.dart`, `widgets/app_shell_destination_view.dart`, `widgets/bottom_bar_track_info.dart`, `widgets/bottom_bar_transport.dart`, `widgets/bottom_bar_end_controls.dart`
- `lib/ui/home/`: `home_view.dart`, `widgets/home_hero_card.dart`, `widgets/home_media_row.dart`
- `lib/ui/library/`: `albums_view.dart`, `album_detail_view.dart`, `albums_artist_chips.dart`, `artists_view.dart`, `artist_detail_view.dart`, `tracks_view.dart`, `track_table.dart`, `track_actions_menu.dart`, `playlists_view.dart`, `playlist_detail_view.dart`, `smart_playlist_detail_view.dart`, `smart_playlist_editor_sheet.dart`, `favorites_view.dart`, `recently_played_view.dart`, `welcome_view.dart`, `library_header.dart`, `library_view_controls.dart`, `library_placeholders.dart`, `sort_direction_button.dart`, `widgets/album_tiles.dart`, `widgets/artist_album_section.dart`, `widgets/artist_detail_header.dart`, `widgets/artist_tracks_header.dart`, `widgets/smart_playlists_section.dart`
- `lib/ui/queue/`: `queue_view.dart`, `queue_content.dart`, `widgets/queue_row.dart`, `widgets/queue_row_menu.dart`
- `lib/ui/lyrics/`: `lyrics_view.dart`, `widgets/lyrics_header.dart`, `widgets/lyrics_sync_control.dart`, `widgets/lyrics_state_views.dart`, `widgets/plain_lyrics_view.dart`, `widgets/synced_line_item.dart`, `widgets/word_highlighted_line_text.dart`, `widgets/lyrics_user_scrollbar.dart`
- `lib/ui/now_playing/`: `now_playing_view.dart`, `full_screen_view.dart`, `metadata_link.dart`, `widgets/now_playing_controls.dart`, `widgets/now_playing_metadata_area.dart`, `widgets/now_playing_seek_bar.dart`, `widgets/now_playing_up_next_list.dart`, `widgets/full_screen_chrome.dart`, `widgets/full_screen_seek_bar.dart`, `widgets/full_screen_blob_painters.dart`, `widgets/audio_quality_badge.dart`
- `lib/ui/mini_player/`: `mini_player_view.dart`
- `lib/ui/quick_search/`: `quick_search_overlay.dart`
- `lib/ui/audio_panels/`: `audio_panels_view.dart`, `widgets/equalizer_panel_card.dart`, `widgets/signal_path_panel_card.dart`
- `lib/ui/stats/`: `stats_view.dart`, `widgets/stats_summary_grid.dart`, `widgets/stats_bar_chart.dart`, `widgets/stats_activity_heatmap.dart`, `widgets/stats_ranked_lists.dart`
- `lib/ui/wrapped/`: `wrapped_view.dart`, `wrapped_card_pages.dart`, `wrapped_poster_renderer.dart`
- `lib/ui/settings/`: `settings_view.dart`, `artist_name_translations_panel.dart`, `shortcuts_cheat_sheet_dialog.dart`, `widgets/settings_general_sections.dart`, `widgets/settings_playback_sections.dart`, `widgets/settings_system_sections.dart`, `widgets/settings_library_health_section.dart`, `widgets/settings_shortcuts_section.dart`, `widgets/settings_updates_section.dart`, `widgets/settings_components.dart`, `widgets/output_device_picker_dialog.dart`
- `lib/ui/glass/`: `glass_surface.dart`, `glass_button.dart`
- `lib/ui/theme/`: `app_theme.dart`, `app_colors.dart`, `app_typography.dart`, `app_spacing.dart` *(once no old file or `init_error_apps.dart` imports them)*
- `lib/ui/gallery/`: `design_gallery_screen.dart` *(or rebuild as `v2` gallery)*
- `lib/features/library/`: `folder_management_sheet.dart`, `artist_rules_sheet.dart`

### S7.3 Top 10 Risks Found in the Code

1. **Heavy business logic trapped inside stateful library & overlay widgets**: `AlbumsView`, `AlbumDetailView`, `ArtistsView`, `ArtistDetailView`, `TracksView`, `PlaylistDetailView`, `RecentlyPlayedView`, `QuickSearchOverlay`, `QueueContent`, `SmartPlaylistEditorSheet`, `SettingsLibraryHealthControls`, and `SettingsShortcutsSection` directly run SQLite queries, race-token guards, multi-query search fan-out, debouncers, sorting, and mutation error handling with no dedicated controllers. Building `ui_v2` without extracting these first (P0) would duplicate complex, bug-prone logic.
2. **God-widget coupling in `AppShell` (`lib/ui/shell/app_shell.dart`, 888 lines)**: Lazily instantiates fallback services, owns sort-preference DB sync, file-picker folder addition, startup corruption recovery rescans, and the async re-entrant fullscreen/maximize window state machine. Any replacement shell must preserve all of these side effects identically.
3. **Architecture & l10n guard tests only scan `lib/ui/` (and have strict allowlists)**: `test/architecture/ui_layer_boundaries_test.dart`, `no_direct_queue_mutation_in_ui_test.dart`, `test/ui/l10n/no_hardcoded_strings_test.dart`, and `test/ui/rtl_guard_test.dart` hardcode `Directory('lib/ui')`. Additionally, `ui_layer_boundaries_test.dart` fails if an allowlisted file (`lib/ui/shell/app_shell.dart`) is removed without updating `kUiLayerImportAllowlist`, and `file_size_budget_test.dart` enforces a strict 1,000-line ceiling on every `lib/` file.
4. **Window close / tray / frameless / mini-player lifecycle fragility**: `WindowsLifecycleManager` intercepts `WM_CLOSE` before `window_manager`, so `WindowLifecycleCoordinator` (`lib/app/window_lifecycle.dart`) and `MiniPlayerController.restoreFrameForClose()` must remain the single source of truth; introducing a custom frameless main-window title bar in `ui_v2` risks colliding with `MiniPlayerController.enter()/exit()`'s `setTitleBarStyle` calls.
5. **`GlobalPlaybackKeysHandler` widget-type coupling**: `lib/ui/shell/global_playback_keys.dart` checks `widget is GlassIconButton || widget is GlassPillButton` to guard bare `Space`/`Enter` on focused buttons. If `ui_v2` introduces `V2Button` without updating this check (e.g., via a shared marker interface or `Semantics`), pressing Space while a `ui_v2` button is focused will double-trigger play/pause and button activation.
6. **App-wide 6-surface `BackdropFilter` budget & GPU/battery regression**: `GlassBlurBudget.instance` (`kMaxBlurredSurfaces = 6`) silently degrades extra surfaces to `GlassQuality.light`, and `FullScreenView` alone uses 2 slots for decorative shapes. Unbudgeted `BackdropFilter`s in `ui_v2` will trigger GPU frame drops on Windows or break `glass_quality_everywhere_test.dart` invariants.
7. **33 direct `ScaffoldMessenger.showSnackBar` calls scattered across UI & feature layers (including `lib/features/collections/m3u.dart`)**: Replacing SnackBars with a `ui_v2` Toast system requires auditing all 33 callsites and decoupling `m3u.dart` and `WrappedPosterRenderer.exportRecapPng` from `BuildContext` dialogs/snackbars.
8. **81 widget test files coupled to old view classes & hardcoded `Key`s**: Nearly half of `test/` (81 of 188 files) pumps old `lib/ui/` widgets directly. Deleting old views prematurely before writing `ui_v2` test equivalents will leave major regressions uncovered (especially RTL transport direction, zero-ticker paused lyrics, drag-without-cascade seek, and Safe Read-Only mode).
9. **`LyricsView` frame-ticker & word-sync state lives in the widget**: `_LyricsViewState` (`lib/ui/lyrics/lyrics_view.dart`) drives `LyricsController.updatePosition` via a widget `Ticker`, mirrors word progress into local `ValueNotifier`s, and recomputes `mapWordsToLineRanges` inside `itemBuilder`. Rebuilding Lyrics in `ui_v2` without lifting this into `LyricsController` risks reintroducing idle-paused ticker leaks.
10. **Stubbed Windows file association & unbundled fonts mismatch**: `WindowsFileAssociationService` (`lib/platform/windows/windows_file_association_service.dart`) is a no-op stub (`isSupported => false`) requiring real HKCU registry/ProgID work if surfaced in `ui_v2` Settings; and `pubspec.yaml` only bundles `Roboto` while `FontManager` advertises friendly names for `Inter`/`IBMPlexSansArabic`/`NotoSansArabic`/`Cairo` (not bundled). Also note minor existing bugs: `RecentlyPlayedView._playTracks` plays unsorted `_tracks`, and `ArtistHeaderAvatar` calls synchronous `File.existsSync()` inside `build()`.
