# Aestheticy UI Inventory (Read-Only Audit of `lib/`)

> **Audit Scope:** All 284 Dart files under `lib/` (no code modified; app not executed).
> **Status Legend:**
> - `[BUILT]` — Implemented end-to-end and wired to live behavior.
> - `[PARTIAL]` — Partially implemented (e.g., backend/engine exists without UI, or UI missing a companion control/behavior).
> - `[PLACEHOLDER]` — Explicit stub or "Soon" placeholder with no underlying implementation.
> - `[DISABLED]` — Intentionally disabled in UI (e.g., `onPressed: null`, `enabled: false`, or hidden/unwired flag).
> - `NOT FOUND` — Verified absent from `lib/`.

---

## 1. Screens/routes

Navigation is coordinated by `AppNavigator` (`lib/ui/shell/app_navigator.dart`, 21 `AppDestination` enum values, 50-entry history stack with view-state restoration via `ViewStateRestorer`), rendered inside `AppShell` (`lib/ui/shell/app_shell.dart`) and `AppShellDestinationView` (`lib/ui/shell/widgets/app_shell_destination_view.dart`). Root switching between desktop shell, Mini Player, Drop Overlay, and Intro Overlay happens in `AestheticyApp` (`lib/app/aestheticy_app.dart`).

| Screen / Route | File Path(s) | `AppStrings` Label Key(s) | Entry Point / Notes | Status |
|---|---|---|---|---|
| **Home** (`AppDestination.home`) | `lib/ui/home/home_view.dart`, `home_controller.dart`, `home_greeting.dart`, `widgets/home_hero_card.dart`, `widgets/home_media_row.dart` | `nav.home`, `home.greeting.{morning,afternoon,evening,night}` (+ `Named`), `home.nowPlaying`, `home.resumeLastSession`, `home.resumeTracksCount`, `home.resumeAction`, `home.readyTitle`, `home.readySubtitle`, `home.browseAlbums`, `home.continueListening`, `home.row.{recentlyAdded,forgottenFavorites,onThisDay,mostPlayedThisMonth}` (+ `Why`), `home.emptyHistoryTitle`, `home.emptyHistorySubtitle` | Default landing route when folders exist; greeting + 3-state hero card + Continue Listening + 1 daily rotating row. | `[BUILT]` |
| **Welcome (Onboarding)** | `lib/ui/library/welcome_view.dart` | `welcome.title`, `welcome.description`, `welcome.prompt`, `welcome.namePlaceholder`, `welcome.nameHelper`, `welcome.addFolder` | Rendered by `AppShellDestinationView` for any destination when `hasFolders == false`. | `[BUILT]` |
| **Albums** (`AppDestination.albums`) | `lib/ui/library/albums_view.dart`, `albums_artist_chips.dart`, `album_year_grouping.dart`, `widgets/album_tiles.dart` | `nav.albums`, `albums.allArtists`, `albums.allArtistsButton`, `albums.resetArtistOrder`, `albums.unknownYear`, `albums.count`, `album.tracksCount`, `albums.empty`, `albums.noMatches`, `albums.noAlbumsForArtist`, `albums.noAlbumsForArtists`, `albums.showAll`, `sort.{recentlyAdded,title,artist,year}`, `viewControls.{square,wide,list}` | Sidebar -> Albums; reorderable artist filter chips, year grouping, 3 layout shapes, debounced search. | `[BUILT]` |
| **Album detail** (`AppDestination.albumDetail`) | `lib/ui/library/album_detail_view.dart` | `common.back`, `album.tracksCount`, `album.playAlbum`, `album.shuffleAlbum`, `library.unknownTitle`, `tracks.moreOptions` | Tap any album tile, Quick Search album, Home album, Stats top album, or MetadataLink album. *(Note: mini equalizer icon is static bars; does not use `TrackTable` so folder-unavailable dimming/badge is absent.)* | `[BUILT]` |
| **Artists** (`AppDestination.artists`) | `lib/ui/library/artists_view.dart` | `nav.artists`, `artists.optionsTooltip`, `artist.mergeInto`, `artist.rules`, `artist.choosePicture`, `artist.refreshPicture`, `common.soon`, `artist.mergedBadge`, `artists.albumsAndTracks`, `artists.emptySearch`, `artists.emptyLibrary`, `sort.{name,mostSongs,mostAlbums,recentlyAdded}`, `viewControls.{circle,square,list}` | Sidebar -> Artists; 3 layout shapes, merge & rules support. Contains 2 `[DISABLED]` "Soon" picture items in artist context menu. | `[BUILT]` |
| **Artist detail** (`AppDestination.artistDetail`) | `lib/ui/library/artist_detail_view.dart`, `widgets/artist_detail_header.dart`, `widgets/artist_album_section.dart`, `widgets/artist_tracks_header.dart` | `common.back`, `artist.headerStats`, `common.play`, `common.shuffle`, `artist.rules`, `artist.section.{albums,singlesAndEps,compilations,appearsOn,tracks}`, `artist.showAll`, `artist.showLess`, `artist.albumCardMeta`, `artist.albumCardTracksOnly`, `artist.tracksSearchHint`, `artist.tracksNoMatches`, `artist.tracksEmpty`, `artist.treatAsOne`, `sort.{title,album,mostPlayed,recentlyAdded,duration}` | Tap artist card, Quick Search artist, Stats top artist, or MetadataLink artist. Groups releases into Albums, Singles & EPs, Compilations, Appears On + searchable/sortable track table. | `[BUILT]` |
| **Tracks** (`AppDestination.tracks`) | `lib/ui/library/tracks_view.dart`, `track_table.dart` | `nav.tracks`, `tracks.headerNumber`, `tracks.headerTitle`, `tracks.headerArtist`, `tracks.headerAlbum`, `tracks.headerDuration`, `tracks.emptySearch`, `tracks.emptyLibrary`, `tracks.notInLibrary`, `tracks.unavailable`, `sort.{title,artist,album,duration,recentlyAdded}` | Sidebar -> Tracks; sortable tabular view with `TrackActionsMenuAnchor` and folder availability dimming. | `[BUILT]` |
| **Playlists** (`AppDestination.playlists`) | `lib/ui/library/playlists_view.dart`, `widgets/smart_playlists_section.dart` | `nav.playlists`, `playlists.new`, `playlist.importM3u`, `playlist.rename`, `playlist.exportM3u`, `common.delete`, `playlists.empty`, `playlists.emptyDescription`, `smartPlaylists.sectionTitle`, `smartPlaylists.new`, `smartPlaylists.edit`, `smartPlaylists.duplicate`, `smartPlaylists.hide`, `smartPlaylists.delete`, `smartPlaylists.cantLoadRules`, `sort.{name,trackCount,recentlyAdded}`, `viewControls.{square,wide,list}` | Sidebar -> Playlists; hosts Smart Playlists section above manual playlists, M3U import/export, 3 layout shapes. *(Missing UI button to unhide hidden built-in smart playlists; see Section 8.)* | `[BUILT]` |
| **Playlist detail** (`AppDestination.playlistDetail`) | `lib/ui/library/playlist_detail_view.dart` | `common.back`, `album.playAlbum`, `album.shuffleAlbum`, `playlist.exportM3u`, `playlists.empty`, `playlist.emptyTracklist`, `tracks.notInLibrary` | Tap any manual playlist card or "View playlist" snackbar action after saving queue. Supports reorder/remove via track menu. | `[BUILT]` |
| **Smart playlist detail** (`AppDestination.smartPlaylistDetail`) | `lib/ui/library/smart_playlist_detail_view.dart` | `common.back`, `album.playAlbum`, `album.shuffleAlbum`, `smartPlaylists.addToQueue`, `smartPlaylists.edit`, `smartPlaylists.cantLoadRules`, `smartPlaylists.emptyMatches` | Tap any smart playlist card in Playlists view. | `[BUILT]` |
| **Smart playlist editor** (Modal Bottom Sheet) | `lib/ui/library/smart_playlist_editor_sheet.dart` | `smartPlaylists.editorTitleNew`, `smartPlaylists.editorTitleEdit`, `smartPlaylists.livePreview`, `smartPlaylists.nameLabel`, `smartPlaylists.matchLabel`, `smartPlaylists.matchAll`, `smartPlaylists.matchAny`, `smartPlaylists.addRule`, `smartPlaylists.removeRule`, `smartPlaylists.sortBy`, `smartPlaylists.limitLabel`, `smartPlaylists.limitHint`, `smartPlaylists.save`, `common.cancel`, `smartPlaylists.field.*`, `smartPlaylists.op.*`, `smartPlaylists.dir.*` | Opened as a modal bottom sheet (`SmartPlaylistEditorSheet.show`), not a full route, from `SmartPlaylistsSection` or `SmartPlaylistDetailView`. | `[BUILT]` |
| **Favourites** (`AppDestination.favorites`) | `lib/ui/library/favorites_view.dart` | `nav.favorites`, `album.playAlbum`, `album.shuffleAlbum`, `favorites.empty`, `favorites.emptyDescription`, `sort.{recentlyAdded,title,artist,album,duration}` | Sidebar -> Favorites. | `[BUILT]` |
| **Recently Played** (`AppDestination.recentlyPlayed`) | `lib/ui/library/recently_played_view.dart` | `nav.recent`, `album.playAlbum`, `recent.empty`, `recent.emptyDescription`, `sort.{playedAt,title,artist,duration}` | Sidebar -> Recently Played. | `[BUILT]` |
| **Stats** (`AppDestination.stats`) | `lib/ui/stats/stats_view.dart`, `stats_controller.dart`, `widgets/stats_{summary_grid,bar_chart,activity_heatmap,ranked_lists}.dart` | `nav.stats`, `stats.title`, `stats.range.{week,month,year,allTime}`, `stats.wrappedButton`, `stats.weeklyRecapButton`, `stats.summary.*`, `stats.chart.*`, `stats.heatmap.*`, `stats.ranked.*`, `stats.empty.{title,subtitle}`, `stats.error.loadFailed` | Sidebar -> Stats; 4 date ranges, 4 KPI tiles, bar chart, 7×24 activity heatmap, Top 10 tracks/artists/albums. | `[BUILT]` |
| **Wrapped** (`AppDestination.wrapped`) | `lib/ui/wrapped/wrapped_view.dart`, `wrapped_controller.dart`, `wrapped_card_pages.dart`, `wrapped_poster_renderer.dart` | `wrapped.title`, `wrapped.weeklyTitle`, `wrapped.mode.{monthly,weekly}`, `wrapped.monthLabel`, `wrapped.month.full.<1..12>`, `wrapped.shareImage`, `wrapped.exporting`, `wrapped.card.*`, `wrapped.personality.*`, `wrapped.pageIndicator`, `wrapped.notEnough.*`, `wrapped.error.loadFailed`, `wrapped.export.*` | Opened from Stats ("Monthly Wrapped" / "Weekly Recap"). 8 paged story cards + 1080×1350 PNG poster export. | `[BUILT]` |
| **Settings** (`AppDestination.settings`) | `lib/ui/settings/settings_view.dart`, `widgets/settings_*.dart`, `artist_name_translations_panel.dart` | `nav.settings`, `settings.title`, `common.back`, `settings.section*` (16 sections) | Sidebar -> Settings, or Update Available banner -> View. Single scrollable `ListView` (no tabs). | `[BUILT]` |
| **Audio Lab** (`AppDestination.audioLab`) | `lib/features/audio_lab/audio_lab_screen.dart`, `widgets/audio_lab_{playback,dsp,diagnostics}_sections.dart` | Sidebar label: `nav.audioLab`; internal labels are **hardcoded English** (no `AppStrings` keys) | Sidebar -> Tools -> Audio Lab (accessible in all builds; not debug-gated). Engine inspection & diagnostics bench. | `[BUILT]` |
| **Audio Panels (Equalizer & Signal Path)** (`AppDestination.audioPanels`) | `lib/ui/audio_panels/audio_panels_view.dart`, `widgets/equalizer_panel_card.dart`, `widgets/signal_path_panel_card.dart` | `audioPanels.title`, `audioPanels.equalizer`, `audioPanels.preamp`, `audioPanels.reset`, `audioPanels.savePreset`, `audioPanels.eqDisabled`, `eq.preset.{flat,warm,bassBoost,vocal,bright}`, `signalPath.*` | Opened from Bottom Bar EQ button, Now Playing EQ / Signal Path / stream pill, or Settings -> Audio -> Equalizer & Signal Path. | `[BUILT]` |
| **Now Playing** (`AppDestination.nowPlaying`) | `lib/ui/now_playing/now_playing_view.dart`, `widgets/now_playing_*.dart`, `widgets/audio_quality_badge.dart` | `nav.library`, `player.noTrack`, `player.stopAfterBadge`, `player.stopAfterTrack`, `player.stopAfterOverflow`, `common.lyrics`, `common.fullScreen`, `nowPlaying.{upNext,lyrics,openQueue,clearUpcoming,nothingQueued,standardAudio,equalizer,signalPath}`, `track.{favorite,unfavorite,notInLibrary,repairedBadge,rateStars,clearRating}` | Full-window replacement route in `AppShell` (hides sidebar & bottom bar). Opened by clicking Bottom Bar track info or Home Now Playing hero card. | `[BUILT]` |
| **Full screen** (`AppDestination.fullScreen`) | `lib/ui/now_playing/full_screen_view.dart`, `widgets/full_screen_{chrome,seek_bar,blob_painters}.dart` | `app.credit`, `fullScreen.glassShapesTooltip`, `fullScreen.exitTooltip`, `fullScreen.seekBarLabel`, `miniPlayer.enterTooltip`, `player.noTrack`, `track.{favorite,unfavorite,notInLibrary}` | Full-window immersive route + native window fullscreen sync. Opened via `F11`, Bottom Bar button, or Now Playing button. | `[BUILT]` |
| **Mini player** (`MiniPlayerView`) | `lib/ui/mini_player/mini_player_view.dart`, `mini_player_controller.dart` | `miniPlayer.title`, `miniPlayer.noTrack`, `miniPlayer.lyricsTooltip`, `miniPlayer.noSyncedLyrics`, `miniPlayer.pin`, `miniPlayer.unpin`, `miniPlayer.exit`, `miniPlayer.close`, `common.{previous,play,pause,next}`, `player.stopAfterTooltip` | Root widget swap in `AestheticyApp` (replaces `AppShell` and resizes frameless window). Opened via `Ctrl+M`, Bottom Bar button, or Full Screen button. | `[BUILT]` |
| **Queue** (`AppDestination.queue`) | `lib/ui/queue/queue_view.dart`, `queue_content.dart`, `widgets/queue_row.dart`, `widgets/queue_row_menu.dart` | `queue.title`, `queue.upcomingCount`, `queue.noUpcoming`, `queue.upcomingDuration`, `queue.clearUpcoming`, `queue.clearAll`, `queue.saveAsPlaylist`, `queue.earlierInQueue`, `queue.nextInQueue`, `queue.nextFromContext`, `queue.upNext`, `queue.emptyTitle`, `queue.emptyHint` | Opened from Now Playing ("Open Queue") or Side Panel Expand button. Also embedded compactly in `SidePanel`. | `[BUILT]` |
| **Lyrics (Full Page)** (`AppDestination.lyrics`) | `lib/ui/lyrics/lyrics_view.dart`, `widgets/lyrics_*.dart`, `widgets/plain_lyrics_view.dart`, `widgets/synced_line_item.dart` | `common.back`, `lyrics.source.{local,embedded,lrclib}`, `lyrics.timing.{word,line}`, `lyrics.sync.*`, `lyrics.state.{loading,off,notFound,error,instrumental}`, `lyrics.retry`, `lyrics.notSynced` | Full-window replacement route in `AppShell`. Opened from Now Playing Lyrics button or Side Panel Expand button. Also embedded in Side Panel, Now Playing, Full Screen, and Mini Player. | `[BUILT]` |
| **Docked Side Panel** (Queue / Lyrics) | `lib/ui/shell/side_panel.dart`, `side_panel_controller.dart` | `sidePanel.panelLabel`, `sidePanel.expandQueue`, `sidePanel.expandLyrics`, `sidePanel.close`, `common.queue`, `common.lyrics` | Docked end-side panel inside `AppShell` (auto-hides `< 1000 px`). Toggled via Bottom Bar buttons or `Ctrl+Shift+Q` / `Ctrl+Shift+L`. | `[BUILT]` |
| **Search / Command Palette** (`QuickSearchOverlay`) | `lib/ui/quick_search/quick_search_overlay.dart` | `quickSearch.placeholder`, `quickSearch.hint`, `quickSearch.noResults`, `quickSearch.sectionArtists`, `quickSearch.sectionAlbums`, `quickSearch.sectionTracks`, `artists.albumsAndTracks` | `OverlayEntry` toggled by `Ctrl+K`. Searches **library entities only** (Artists + translated names, Albums, Tracks). **No command palette actions or settings search** (`NOT FOUND`). | `[BUILT]` *(search only; command actions `NOT FOUND`)* |
| **Folders** (`AppDestination.folders`) | `lib/ui/shell/widgets/app_shell_destination_view.dart`, `lib/features/library/folder_management_sheet.dart` | `nav.folders`, `folders.*` | Not a persistent screen: navigating to `AppDestination.folders` redirects back to `AppDestination.albums` and opens `FolderManagementSheet` modal. | `[BUILT]` |
| **Last.fm** (Sidebar Item) | `lib/ui/shell/sidebar.dart` | Hardcoded `'Last.fm'` (`nav.lastFm` exists in `AppStrings` but is unused) + `common.soon` | Sidebar -> Tools -> Last.fm (`sidebar_last_fm`, `isSoon: true`, `onTap: null`). No route or screen exists. | `[PLACEHOLDER]` / `[DISABLED]` |
| **Intro Overlay** | `lib/ui/intro/intro_overlay.dart`, `intro_texts.dart`, `intro_timeline.dart` | `intro.welcomeTo`, `app.credit` (plus literal `'Aestheticy'`) | Mounted once on startup in root `Stack` when `settings.showIntro && !startMinimized && !isMini`. Click/Enter/Esc skips. | `[BUILT]` |
| **Design Gallery** (Dev Screen) | `lib/ui/gallery/design_gallery_screen.dart`, `performance_metrics.dart` | `gallery.title`, `gallery.closeTooltip`, `gallery.modeLabel`, `gallery.tierLabel`, `gallery.animateTest`, `gallery.reset`, `gallery.copyResults`, `gallery.reportCopied`, `gallery.{avgBuild,p95Build,avgRaster,p95Raster,slowFrames}` (+ hardcoded English labels) | Pushed via `MaterialPageRoute` on `Ctrl+Shift+G` (`view.designGallery`) in **all** build modes (not debug-gated). | `[BUILT]` |
| **Startup Init Error Screens** (3) | `lib/app/init_error_apps.dart` (`AudioInitErrorApp`, `LibraryInitErrorApp`, `StartupFatalErrorApp`) | `startup.audioTitle`, `startup.audioBody`, `startup.libraryTitle`, `startup.libraryBody`, `startup.copyErrorLog`, `startup.errorCopied`, `startup.fatalTitle`, `startup.fatalBody`, `startup.copyDetails`, `startup.detailsCopied`, `startup.closeApp` | Standalone dark `MaterialApp` fallbacks launched from `lib/main.dart` if audio, library, or bootstrap init fails. | `[BUILT]` |

---

## 2. Settings

> **Important Structural Note:** `SettingsView` (`lib/ui/settings/settings_view.dart`) does **not** use tabs. It renders a single scrollable `ListView` of **16 stacked `SettingsCard` sections** (15 off Windows, because `SettingsWindowsSection` is gated on `Platform.isWindows`). Below, all **64 fields** of `AppSettings` (`lib/ui/settings/app_settings.dart` + `app_settings_codec.dart`), plus OS-backed and action-only rows, are grouped by the requested logical tabs while recording each item's exact in-screen section.

### General
*(In-screen sections: `SettingsLanguageSection` [`settings.sectionLanguageProfile`], `SettingsGeneralSection` [`settings.sectionGeneral`], `SettingsArtistNamesSection` [`settings.sectionArtistNames`] — all in `lib/ui/settings/widgets/settings_general_sections.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| `language` | `settings_general_sections.dart` | Language & profile | `settings.interfaceLanguage` | `SettingsSegmentedControl<String>` | `'en'` | `'en'` (`'English'`), `'ar'` (`'العربية'`) | `[BUILT]` |
| `arabicNumerals` | `settings_general_sections.dart` | Language & profile | `settings.arabicNumerals`, `settings.arabicNumeralsHint` | `Switch` (disabled when `language != 'ar'`) | `false` | `true`, `false` | `[BUILT]` |
| `userName` | `settings_general_sections.dart` | Language & profile | `settings.yourName`, `settings.yourNameHint`, `welcome.namePlaceholder` | `TextField` (max 40 chars) | `''` | Any string (trimmed, ≤ 40 chars) | `[BUILT]` |
| *(OS Registry)* Start with Windows | `settings_general_sections.dart`, `lib/features/integration/startup_settings_controller.dart` | General | `settings.startWithWindows`, `settings.startWithWindowsHint`, `settings.startWithWindowsDebugHint` | `Switch` (disabled in debug or non-Windows) | OS registry state (`false`) | `true`, `false` | `[BUILT]` |
| `startMinimized` | `settings_general_sections.dart` | General | `settings.startMinimized`, `settings.startMinimizedHint` | `Switch` | `false` | `true`, `false` | `[BUILT]` |
| `artistNameMode` | `settings_general_sections.dart` | Artist names | `settings.sectionArtistNames`, `settings.artistNamesHint`, `settings.artistMode{AsTagged,FollowLanguage,AlwaysArabic}` | `SettingsSegmentedControl<String>` | `'followLanguage'` | `'asTagged'`, `'followLanguage'`, `'alwaysArabic'` | `[BUILT]` |
| *(Action panel)* Artist name translations | `lib/ui/settings/artist_name_translations_panel.dart` | Artist names | `settings.artistAddTranslation`, `settings.artist{Original,Arabic,English}Name`, `settings.artistAddAction`, `settings.artistNoEntries` | Inline form + list (capped at 200 displayed) + Edit dialog | Empty map | Custom translation entries (`artist_display_names.json`) | `[BUILT]` |

### Playback
*(In-screen sections: `SettingsAudioSection` [`settings.sectionAudio`] & `SettingsPlaybackSection` [`settings.sectionPlayback`] — `lib/ui/settings/widgets/settings_playback_sections.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| `outputDeviceId` | `settings_playback_sections.dart`, `output_device_picker_dialog.dart` | Audio | `settings.outputDevice`, `settings.refreshDevices` | `DropdownButton<String>` + Refresh `GlassIconButton` | `'auto'` | `'auto'` or live `AudioDevice.id` from `engine.devicesStream` | `[BUILT]` |
| `pauseOnDeviceLoss` | `settings_playback_sections.dart` | Audio | `settings.pauseOnDeviceLoss`, `settings.pauseOnDeviceLossHint` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `exclusiveMode` | `settings_playback_sections.dart` | Audio | `settings.exclusiveMode`, `settings.exclusiveUnsupported` | `Switch` (disabled if `!capabilities.exclusiveMode`) | `false` | `true`, `false` | `[BUILT]` |
| `replayGainMode` | `settings_playback_sections.dart` | Audio | `settings.replayGainMode`, `settings.replayGain{Off,Track,Album}` | `SettingsSegmentedControl<String>` | `'off'` | `'off'`, `'track'`, `'album'` | `[BUILT]` |
| `replayGainPreampDb` | `settings_playback_sections.dart` | Audio | `settings.replayGainPreamp` | `Slider` (`divisions: 30`, 1.0 dB step) | `0.0` | `-15.0` to `+15.0` dB | `[BUILT]` |
| *(Placeholder)* Crossfade | `settings_playback_sections.dart` | Audio | `settings.crossfade`, `common.soon` | `GlassPillButton` (`onPressed: null`) | N/A (not in `AppSettings`) | N/A | `[PLACEHOLDER]` / `[DISABLED]` |
| *(Action)* Equalizer & Signal Path | `settings_playback_sections.dart` | Audio | `settings.audio.panelsRow`, `settings.audio.panelsOpen` | `GlassPillButton` -> `navigator.openAudioPanels()` | N/A | Navigates to Audio Panels | `[BUILT]` |
| `resumeSession` | `settings_playback_sections.dart` | Playback | `settings.resumeSession`, `settings.resumeSessionHint` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `showIntro` | `settings_playback_sections.dart` | Playback | `settings.showIntro`, `settings.showIntroHint` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `transitionSmoothness` *(also serializes derived `smoothTransitions`)* | `settings_playback_sections.dart` | Playback | `settings.smoothTransitions`, `settings.smoothTransitionsHint`, `settings.transitionSmoothness.{off,soft,smooth}` | `SettingsSegmentedControl<String>` | `'smooth'` | `'off'`, `'soft'`, `'smooth'` | `[BUILT]` |
| `seekStepSeconds` | `settings_playback_sections.dart` | Playback | `settings.seekStep`, `settings.seekStepHint`, `settings.seekStep.{1s,2s,5s}` | `SettingsSegmentedControl<int>` | `2` | `1`, `2`, `5` | `[BUILT]` |
| `openFilesBehavior` | `settings_playback_sections.dart` | Playback | `settings.openFilesBehavior`, `settings.openFilesBehaviorHint`, `settings.openFilesReplaceAndPlay`, `settings.openFilesAddToQueue` | `SettingsSegmentedControl<String>` | `'replaceQueueAndPlay'` | `'replaceQueueAndPlay'`, `'addToQueue'` | `[BUILT]` |

### Library
*(In-screen sections: `SettingsLibrarySection` [`settings.sectionLibrary`] + `SettingsHistorySection` [`settings.sectionHistory`] — `lib/ui/settings/widgets/settings_system_sections.dart` & `settings_library_health_section.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| *(Action)* Music folders | `settings_system_sections.dart` | Library | `settings.musicFolders`, `settings.libraryStats`, `settings.manage` | `GlassPillButton` -> opens `FolderManagementSheet` | N/A | Modal sheet | `[BUILT]` |
| `ignoreLeadingArticles` | `settings_system_sections.dart` | Library | `settings.ignoreLeadingArticles`, `settings.ignoreLeadingArticlesHint` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `sortScriptOrder` | `settings_system_sections.dart` | Library | `settings.sortScriptOrder`, `settings.sortScriptOrderHint`, `settings.sortScript{FollowLanguage,LatinFirst,ArabicFirst}` | `SettingsSegmentedControl<String>` | `'followLanguage'` | `'followLanguage'`, `'latinFirst'`, `'arabicFirst'` | `[BUILT]` |
| `repairLegacyTagEncoding` | `settings_system_sections.dart` | Library | `settings.repairLegacyTagEncoding`, `settings.repairLegacyTagEncodingHint` | `Switch` (prompts rescan `AlertDialog`) | `true` | `true`, `false` | `[BUILT]` |
| `watchLibraryFolders` | `settings_library_health_section.dart` | Library (Health) | `settings.watchLibraryFolders`, `settings.watchLibraryFoldersSubtitle` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| *(Action panel)* Library Health & Missing Files | `settings_library_health_section.dart` | Library (Health) | `settings.libraryHealthTitle`, `settings.libraryHealthStatus{Available,Unavailable,NeedsReview}`, `settings.libraryHealthRescan`, `settings.libraryHealthRemoveMissing`, `settings.libraryHealthMissingFilesTitle`, `settings.libraryHealthShowMore` | Per-folder status cards, Rescan / Remove Missing buttons, 200-item paginated missing list | N/A | Per-folder actions | `[BUILT]` |
| *(Action)* Clear listening history | `settings_system_sections.dart` | Listening history | `settings.sectionHistory`, `settings.playsRecorded`, `settings.clearHistory`, `settings.clearHistoryConfirm`, `settings.clearHistoryAction` | `GlassPillButton` -> inline confirmation (`common.cancel`, `settings.clearHistoryAction`) | N/A | Clears `play_events` | `[BUILT]` |

### Lyrics
*(In-screen section: `SettingsLyricsSection` [`settings.sectionLyrics`] — `lib/ui/settings/widgets/settings_playback_sections.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| `lyricsSource` | `settings_playback_sections.dart` | Lyrics | `settings.lyricsSource`, `settings.lyricsSourceHint`, `settings.lyricsSource.{localThenOnline,onlineThenLocal,localOnly,onlineOnly,off}` | `DropdownButton<String>` | `'localThenOnline'` | `'localThenOnline'`, `'onlineThenLocal'`, `'localOnly'`, `'onlineOnly'`, `'off'` | `[BUILT]` |
| `lyricsHighlight` | `settings_playback_sections.dart` | Lyrics | `settings.lyricsHighlight`, `settings.lyricsHighlightHint`, `settings.lyricsHighlight.{line,word}` | `SettingsSegmentedControl<String>` | `'word'` | `'line'`, `'word'` | `[BUILT]` |
| `showLyricsInFullScreen` | `settings_playback_sections.dart` | Lyrics | `settings.showLyricsInFullScreen`, `settings.showLyricsInFullScreenHint` | `Switch` | `true` | `true`, `false` | `[BUILT]` |

### Shortcuts
*(In-screen section: `SettingsShortcutsSection` [`settings.sectionShortcuts`] — `lib/ui/settings/widgets/settings_shortcuts_section.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| `shortcutOverrides` | `settings_shortcuts_section.dart`, `lib/ui/settings/shortcut_registry.dart` | Shortcuts | `settings.sectionShortcuts`, `settings.openShortcutsCheatSheet`, `shortcuts.resetAll`, `shortcuts.area*`, `shortcuts.clickToRecordTooltip`, `shortcuts.pressKeys`, `shortcuts.notSet`, `shortcuts.resetRow`, `shortcuts.mediaKeysNote` | Interactive per-action key recorder rows (23 customizable actions across 5 areas) + per-row Reset + Reset All + Cheat Sheet button | `const {}` | `Map<String, String>` (canonical storage string or `''` for unbound; validated by `ShortcutRegistry`) | `[BUILT]` |

### Appearance
*(In-screen sections: `SettingsAppearanceSection` [`settings.sectionAppearance`] & `SettingsFontsSection` [`settings.sectionFonts`] — `lib/ui/settings/widgets/settings_general_sections.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| `glassQuality` | `settings_general_sections.dart` | Appearance | `settings.glassQuality`, `settings.glassQuality{Full,Light,Off}`, `settings.glassQuality{Full,Light,Off}Hint` | `SettingsSegmentedControl<GlassQuality>` | `GlassQuality.full` | `GlassQuality.full`, `light`, `off` | `[BUILT]` |
| `reduceEffectsOnBattery` | `settings_general_sections.dart` | Appearance | `settings.reduceEffectsOnBattery`, `settings.reduceEffectsOnBatteryHint`, `settings.reduceEffectsOnBatteryActive` | `Switch` (+ active battery badge when reduced) | `true` | `true`, `false` | `[BUILT]` |
| `reduceMotion` | `settings_general_sections.dart` | Appearance | `settings.reduceMotion`, `settings.reduceMotionHint` | `Switch` | `false` | `true`, `false` | `[BUILT]` |
| `fullScreenGlassShapes` | `settings_general_sections.dart` | Appearance | `settings.fullScreenGlassShapes`, `settings.fullScreenGlassShapesHint` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `textScale` | `settings_general_sections.dart` | Appearance | `settings.textSize`, `settings.textSize{Small,Normal,Large}` | `SettingsSegmentedControl<String>` | `'normal'` | `'small'` (0.92×), `'normal'` (1.0×), `'large'` (1.10×) | `[BUILT]` |
| `uiFont` | `settings_general_sections.dart`, `lib/ui/theme/font_manager.dart` | Fonts | `settings.sectionFonts`, `settings.font.system` (+ specimen `'Golden Hour · فيروز · 1:24'`) | Selectable radio-style `InkWell` list | `'system'` | `'system'` or bundled families from `FontManifest.json` (`Inter`, `IBMPlexSansArabic`, `NotoSansArabic`, `Cairo`) | `[BUILT]` |

### About
*(In-screen section: `SettingsAboutSection` [`settings.sectionAbout`] — `lib/ui/settings/widgets/settings_system_sections.dart`)*

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| Credit / App Info | `settings_system_sections.dart` | About | `settings.sectionAbout` + literal `'Aestheticy'` and `'by mido'` | Static text row | N/A | N/A | `[BUILT]` |

### Other
*(Windows, Mini Player, Updates, Diagnostics sections in `SettingsView`, plus `AppSettings` fields controlled outside `SettingsView`, stored-only, or JSON-only)*

#### Other — Shown in `SettingsView` (`SettingsWindowsSection`, `SettingsMiniPlayerSection`, `SettingsUpdatesSection`, `SettingsDiagnosticsSection`)

| Field / Control | File Path | In-Screen Section | Label Key(s) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|---|---|
| `mediaControls` | `settings_system_sections.dart` | Windows *(Windows-only)* | `settings.mediaControls`, `settings.mediaControlsSubtitle` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `preventSleepWhilePlaying` | `settings_system_sections.dart` | Windows *(Windows-only)* | `settings.preventSleep`, `settings.preventSleepSubtitle` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `closeBehavior` | `settings_system_sections.dart` | Windows *(Windows-only)* | `settings.closeBehavior`, `settings.closeBehaviorSubtitle`, `settings.closeBehaviorQuit`, `settings.closeBehaviorTray`, `settings.trayUnavailableHint` | `SettingsSegmentedControl<String>` | `'quit'` | `'quit'`, `'tray'` | `[BUILT]` |
| `miniPlayerShape` | `settings_system_sections.dart` | Mini player | `settings.miniPlayerShape`, `miniPlayer.shapeWide`, `miniPlayer.shapeSquare` | `SettingsSegmentedControl<String>` | `'wide'` | `'wide'`, `'square'` | `[BUILT]` |
| `miniPlayerPosition` | `settings_system_sections.dart` | Mini player | `settings.miniPlayerPosition`, `miniPlayer.posBottomRight`, `miniPlayer.posTopCenter`, `miniPlayer.posRemember` | `SettingsSegmentedControl<String>` | `'bottomRight'` | `'bottomRight'`, `'topCenter'`, `'remember'` | `[BUILT]` |
| `miniPlayerAlwaysOnTop` | `settings_system_sections.dart` | Mini player | `settings.miniPlayerAlwaysOnTop` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| `updateAutoCheckEnabled` | `settings_updates_section.dart` | Updates | `updates.autoCheck`, `updates.autoCheckSubtitle` | `Switch` | `true` | `true`, `false` | `[BUILT]` |
| *(Actions)* Updates check / download / install / skip / open page | `settings_updates_section.dart` | Updates | `updates.currentVersion`, `updates.checkNow`, `updates.downloadAction`, `updates.openDownloadPageAction`, `updates.installAndRestartAction`, `updates.skipVersionAction`, `updates.privacyNote` | Status text + `GlassPillButton` actions + `LinearProgressIndicator` + confirm dialog | N/A | State-driven (see Section 13) | `[BUILT]` |
| *(Actions)* Copy diagnostic report / Copy log path | `settings_system_sections.dart` | Diagnostics | `settings.sectionDiagnostics`, `settings.copyDiagnostics`, `settings.copyLogPath` | `GlassPillButton` (copies scrubbed report / log path to clipboard) | N/A | Clipboard actions | `[BUILT]` |

#### Other — `AppSettings` Fields Controlled Outside `SettingsView`, Stored-Only, or Hidden

| Field | File Path (Where Controlled / Stored) | Control Type | Default | Allowed Values | Status |
|---|---|---|---|---|---|
| `sidebarCompact` | `lib/ui/shell/sidebar.dart` (`sidebar.toggleTooltip`) | Sidebar header icon button | `false` | `true`, `false` | `[BUILT]` |
| `libraryViewMode` | `lib/ui/library/albums_view.dart`, `library_view_controls.dart` | Shape segmented control | `'square'` | `'square'`, `'wide'`, `'list'` | `[BUILT]` |
| `artistsViewMode` | `lib/ui/library/artists_view.dart`, `library_view_controls.dart` | Shape segmented control | `'circle'` | `'circle'`, `'square'`, `'list'` | `[BUILT]` |
| `playlistsViewMode` | `lib/ui/library/playlists_view.dart`, `library_view_controls.dart` | Shape segmented control | `'square'` | `'square'`, `'wide'`, `'list'` | `[BUILT]` |
| `albumSort` / `albumsSortReversed` | `lib/ui/library/albums_view.dart` | Sort menu + direction button | `'recentlyAdded'` / `true` | `'recentlyAdded'`, `'title'`, `'artist'`, `'year'` / `bool` | `[BUILT]` |
| `trackSort` / `tracksSortReversed` | `lib/ui/library/tracks_view.dart` | Sort menu + direction button | `'title'` / `false` | `'title'`, `'artist'`, `'album'`, `'duration'`, `'recentlyAdded'` / `bool` | `[BUILT]` |
| `artistsSort` / `artistsSortReversed` | `lib/ui/library/artists_view.dart` | Sort menu + direction button | `'name'` / `false` | `'name'`, `'mostSongs'`, `'mostAlbums'`, `'recentlyAdded'` / `bool` | `[BUILT]` |
| `playlistsSort` / `playlistsSortReversed` | `lib/ui/library/playlists_view.dart` | Sort menu + direction button | `'name'` / `false` | `'name'`, `'trackCount'`, `'recentlyAdded'` / `bool` | `[BUILT]` |
| `favoritesSort` / `favoritesSortReversed` | `lib/ui/library/favorites_view.dart` | Sort menu + direction button | `'recentlyAdded'` / `false` | `'recentlyAdded'`, `'title'`, `'artist'`, `'album'`, `'duration'` / `bool` | `[BUILT]` |
| `recentlyPlayedSort` / `recentlyPlayedSortReversed` | `lib/ui/library/recently_played_view.dart` | Sort menu + direction button | `'playedAt'` / `false` | `'playedAt'`, `'title'`, `'artist'`, `'duration'` / `bool` | `[BUILT]` |
| `artistDetailTrackSort` / `artistDetailTrackSortReversed` | `lib/ui/library/artist_detail_view.dart` | Sort menu + direction button | `'title'` / `false` | `'title'`, `'album'`, `'mostPlayed'`, `'recentlyAdded'`, `'duration'` / `bool` | `[BUILT]` |
| `albumsArtistChipsOrder` | `lib/ui/library/albums_artist_chips.dart` | Drag-to-reorder chips + Reset menu | `const []` | `List<String>` of artist keys | `[BUILT]` |
| `volume` | `bottom_bar_end_controls.dart`, `now_playing_controls.dart`, `volume_hud.dart`, `volume_wheel_region.dart` | Volume slider / wheel / shortcuts | `1.0` | `0.0` to `1.0` | `[BUILT]` |
| `miniPlayerShowLyrics` | `lib/ui/mini_player/mini_player_view.dart` (`miniPlayer.lyricsTooltip`) | Mini player lyrics toggle icon | `false` | `true`, `false` | `[BUILT]` |
| `miniPlayerLastX` / `miniPlayerLastY` | `lib/ui/mini_player/mini_player_controller.dart` | Stored-only (saved on exit when `position == 'remember'`) | `null` / `null` | Nullable `double` logical px | `[BUILT]` |
| `sidePanelOpen` / `sidePanelTab` | `lib/ui/shell/side_panel.dart`, `bottom_bar_end_controls.dart` | Bottom bar buttons / shortcuts / panel tabs | `false` / `'queue'` | `bool` / `'queue'`, `'lyrics'` | `[BUILT]` |
| `updateLastCheckMs` | `lib/features/update/update_service.dart` | Stored-only (UTC epoch ms of last check) | `0` | `int >= 0` | `[BUILT]` |
| `updateSkippedVersion` | `lib/ui/settings/widgets/settings_updates_section.dart` | Written via `updates.skipVersionAction` button | `''` | Full version string | `[BUILT]` |
| `featureFlags` | `lib/app/feature_flags.dart`, `app_settings.dart` | **Hidden / JSON-only (no UI, zero runtime consumers)** | `const {}` | `Map<String, bool>`: `canvas`, `jam`, `tagEditor`, `scrobbling`, `videoConcerts` (all default `false`) | `[DISABLED]` |

---

## 3. Dialogs, bottom sheets and popovers

### A. Modal Dialogs (`showDialog` / `AlertDialog` / `Dialog`)

| # | Dialog | File Path | What Opens It | Buttons / Controls & `AppStrings` Keys | Destructive Confirmation | Status |
|---|---|---|---|---|---|---|
| 1 | M3U Overwrite Confirm | `lib/features/collections/m3u.dart` | M3U export when target file already exists | Title `m3u.overwriteTitle`, body `m3u.overwriteMessage`, Cancel `common.cancel`, Confirm `m3u.overwriteConfirm` | **Yes** (overwrites `.m3u`/`.m3u8`) | `[BUILT]` |
| 2 | Remove Folder Confirm | `lib/features/library/folder_management_sheet.dart` | Trash button on folder row in `FolderManagementSheet` | Title `folders.removeConfirmTitle`, body `folders.removeConfirmBody`, Cancel `common.cancel` (autofocus), Remove `folders.removeConfirmAction` | **Yes** (DB-only; disk untouched) | `[BUILT]` |
| 3 | All Artists Filter | `lib/ui/library/albums_artist_chips.dart` | "All artists" pill in `AlbumsView` chip bar | Title `albums.allArtistsButton`, Search `albums.searchArtists`, checkboxes (`tracks.count`), Clear `common.clear`, Cancel `common.cancel`, Done `common.done` | No | `[BUILT]` |
| 4 | Merge Artist Picker | `lib/ui/library/artists_view.dart` | Artist menu -> `artist.mergeInto` | Title `artists.mergeIntoTitle`, Search `artists.searchTargetHint`, empty `artists.noMatchingArtists`, target list, Cancel `common.cancel` | No (leads to #5) | `[BUILT]` |
| 5 | Confirm Artist Merge | `lib/ui/library/artists_view.dart` | Selecting a target artist in #4 | Title `artists.confirmMergeTitle`, body `artists.confirmMergePrompt`, Cancel `common.cancel`, Confirm `artists.mergeAction` | **Yes** (merges artist alias in DB) | `[BUILT]` |
| 6 | Create Playlist | `lib/ui/library/track_actions_menu.dart` | `PlaylistsView` "New playlist", `TrackActionsMenu` / `QueueRowMenu` -> "New playlist…" | Title `playlist.createTitle`, input `playlist.nameHint`, errors `playlist.name{Empty,TooLong,Duplicate}`, Cancel `common.cancel`, Create `common.create` | No | `[BUILT]` |
| 7 | Rename Playlist | `lib/ui/library/track_actions_menu.dart` | `PlaylistsView` card menu -> `playlist.rename` | Title `playlist.renameTitle`, input `playlist.nameHint`, Cancel `common.cancel`, Rename `playlist.rename` | No | `[BUILT]` |
| 8 | Delete Playlist Confirm | `lib/ui/library/track_actions_menu.dart` | `PlaylistsView` card menu -> `common.delete` | Title `playlist.deleteTitle`, body `playlist.deleteConfirm`, Cancel `common.cancel`, red Delete `common.delete` | **Yes** | `[BUILT]` |
| 9 | Delete Smart Playlist Confirm | `lib/ui/library/widgets/smart_playlists_section.dart` | Smart playlist card menu -> `smartPlaylists.delete` | Title `smartPlaylists.deleteConfirmTitle`, body `smartPlaylists.deleteConfirmBody`, Cancel `common.cancel`, Delete `smartPlaylists.delete` | **Yes** | `[BUILT]` |
| 10 | Clear Entire Queue Confirm | `lib/ui/queue/queue_view.dart` | `QueueView` -> `queue.clearAll` button | Title `queue.clearAllTitle`, body `queue.clearAllConfirm`, Cancel `common.cancel`, red Delete `common.delete` | **Yes** | `[BUILT]` |
| 11 | Save Queue as Playlist | `lib/ui/queue/queue_view.dart` | `QueueView` -> `queue.saveAsPlaylist` button | Title `queue.savePlaylistTitle`, prefilled `queue.defaultPlaylistPrefix` + date, hint `queue.savePlaylistHint`, Cancel `common.cancel`, Save `common.save` | No | `[BUILT]` |
| 12 | Edit Artist Translation | `lib/ui/settings/artist_name_translations_panel.dart` | Edit icon on row in Settings -> Artist names | Title `settings.artistEditTitle`, 3 fields `settings.artist{Original,Arabic,English}Name`, Cancel `common.cancel`, Save `settings.artistSave` | No | `[BUILT]` |
| 13 | Shortcuts Cheat Sheet | `lib/ui/settings/shortcuts_cheat_sheet_dialog.dart` | `?` / `Ctrl+/` global shortcut or Settings -> Shortcuts button | Title `shortcuts.cheatSheetTitle`, hint `shortcuts.cheatSheetHint`, grouped active shortcuts, Close `common.close` / `Esc` | No | `[BUILT]` |
| 14 | Audio Output Device Picker | `lib/ui/settings/widgets/output_device_picker_dialog.dart` | "Choose device" action on `device_loss_snackbar` | Title `audio.devicePickerTitle`, Refresh `settings.refreshDevices`, device list, Close `audio.devicePickerClose` | No | `[BUILT]` |
| 15 | Remove Missing Tracks Confirm | `lib/ui/settings/widgets/settings_library_health_section.dart` | Settings -> Library Health -> `settings.libraryHealthRemoveMissing` | Title `settings.libraryHealthRemoveMissingTitle`, body `settings.libraryHealthRemoveMissingConfirm`, note `settings.libraryHealthRemoveMissingNote`, Cancel `common.cancel`, Remove `settings.libraryHealthRemoveMissing` | **Yes** (DB-only; disk untouched) | `[BUILT]` |
| 16 | Shortcut Conflict Reassign | `lib/ui/settings/widgets/settings_shortcuts_section.dart` | Recording or resetting a shortcut that collides with another action | Title `shortcuts.conflictTitle`, body `shortcuts.conflictBody`, Cancel `common.cancel`, Reassign `shortcuts.reassign` | **Yes** (clears conflicting shortcut) | `[BUILT]` |
| 17 | Reset All Shortcuts Confirm | `lib/ui/settings/widgets/settings_shortcuts_section.dart` | Settings -> Shortcuts -> `shortcuts.resetAll` button | Title `shortcuts.resetAllConfirmTitle`, body `shortcuts.resetAllConfirmBody`, Cancel `common.cancel` (autofocus), Reset all `shortcuts.resetAll` | **Yes** | `[BUILT]` |
| 18 | Rescan to Apply Tag Repair | `lib/ui/settings/widgets/settings_system_sections.dart` | Toggling `settings.repairLegacyTagEncoding` switch | Title `settings.rescanToApplyTitle`, body `settings.rescanToApplyBody`, Cancel `common.cancel`, Rescan `settings.rescanNow` | No | `[BUILT]` |
| 19 | Install Update & Restart Confirm | `lib/ui/settings/widgets/settings_updates_section.dart` | Settings -> Updates -> `updates.installAndRestartAction` | Title `updates.installConfirmTitle`, body `updates.installConfirmBody`, Cancel `common.cancel` (autofocus), Install & restart `updates.installAndRestartAction` | **Yes** (stops playback & restarts app) | `[BUILT]` |
| 20 | Drop Folder Confirm | `lib/ui/shell/drop_overlay.dart` | Dropping a folder onto main window | Title `drop.addFolderTitle`, body `drop.addFolderMessage`, Cancel `common.cancel`, Add `drop.addAction` | No | `[BUILT]` |
| 21 | Wrapped PNG Overwrite Confirm | `lib/ui/wrapped/wrapped_poster_renderer.dart` | Exporting Wrapped PNG when target `.png` already exists | Title `wrapped.overwriteTitle`, body `wrapped.overwriteMessage`, Cancel `common.cancel`, Replace `wrapped.overwriteConfirm` | **Yes** (overwrites existing `.png`) | `[BUILT]` |
| 22 | Bottom Bar Volume Popup | `lib/ui/shell/widgets/bottom_bar_end_controls.dart` | Clicking Volume button (`common.volume`) on Bottom Bar | Transparent-barrier `showDialog` with `GlassSurface` containing `Slider` (0..1) + `VolumeWheelRegion` | No | `[BUILT]` |

### B. Modal Bottom Sheets (`showModalBottomSheet`)

| # | Bottom Sheet | File Path | What Opens It | Buttons / Controls & `AppStrings` Keys | Destructive Confirmation | Status |
|---|---|---|---|---|---|---|
| 1 | Artist Rules Sheet | `lib/features/library/artist_rules_sheet.dart` | `ArtistsView` menu (`artist.rules`) or `ArtistDetailHeader` button (`artist.rules`) | `artistRules.title`, `artistRules.subtitle`, `artistRules.mergedSection`, `artistRules.neverSplitSection`, delete icons (`artistRules.removeMergeTooltip`, `artistRules.removeRuleTooltip`) | **No** (rule deletions apply immediately) | `[BUILT]` |
| 2 | Folder Management Sheet | `lib/features/library/folder_management_sheet.dart` | Sidebar "Folders" or Settings -> Library -> "Manage" | `folders.title`, `folders.addFolder`, `folders.rescan`, `common.cancel` (scan cancel), per-folder remove (`folders.removeFolderTooltip`) | **Yes** (folder remove opens Dialog #2) | `[BUILT]` |
| 3 | Smart Playlist Editor Sheet | `lib/ui/library/smart_playlist_editor_sheet.dart` | `SmartPlaylistsSection` ("New", "Edit", "Duplicate") or `SmartPlaylistDetailView` ("Edit") | Name, Match All/Any, Rule rows, Sort By/Dir, Limit, live count, Cancel (`common.cancel`), Save (`smartPlaylists.save`) | No | `[BUILT]` |

### C. Popovers & Floating Overlays

| Popover / Overlay | File Path | What Opens It | Controls / Entries & `AppStrings` Keys | Status |
|---|---|---|---|---|
| Quick Search Overlay (`OverlayEntry`) | `lib/ui/quick_search/quick_search_overlay.dart` | Global `Ctrl+K` (`search.quick`) | Search input (`quickSearch.placeholder`), keyboard/hover list across Artists/Albums/Tracks, scrim/Esc dismiss | `[BUILT]` |
| Library Sort Popover (`showMenu`) | `lib/ui/library/library_view_controls.dart`, `library_header.dart` | Sort dropdown pill (`common.sort`) | Per-view `sort.<option>` entries | `[BUILT]` |
| Multi-Artist Picker (`showMenu`) | `lib/ui/now_playing/metadata_link.dart` | Clicking a multi-artist `MetadataLink` | Split artist display names | `[BUILT]` |
| Albums Artist Chips Overflow (`PopupMenuButton`) | `lib/ui/library/albums_artist_chips.dart` | `more_horiz` at end of chip bar | Reset order (`albums.resetArtistOrder`) | `[BUILT]` |
| Now Playing Overflow (`MenuAnchor`) | `lib/ui/now_playing/now_playing_view.dart` | `more_horiz` (`player.stopAfterOverflow`) | Stop after this track (`player.stopAfterTrack`) | `[BUILT]` |

---

## 4. Context menus

### Track (`lib/ui/library/track_actions_menu.dart` — `TrackActionsMenuAnchor` / `TrackActionsMenu`) `[BUILT]`
Triggered by right-click (`onSecondaryTapUp`) or trailing `...` (`tracks.moreOptions`) on rows in `TrackTable` (`TracksView`, `FavoritesView`, `RecentlyPlayedView`, `PlaylistDetailView`, `SmartPlaylistDetailView`, `ArtistDetailView`) and `AlbumDetailView`:
1. Play — `menu.play` *(disabled if missing or folder unavailable)* `[BUILT]`
2. Play next — `menu.playNext` *(disabled if missing or folder unavailable)* `[BUILT]`
3. Add to queue — `menu.addToQueue` *(disabled if missing or folder unavailable)* `[BUILT]`
4. Add to playlist *(submenu; hidden if missing/unavailable or no `UserCollections`)* — `menu.addToPlaylist` `[BUILT]`
   - Each user playlist (playlist name)
   - New playlist… — `playlist.newPlaylist` (opens Create Playlist dialog)
5. Add to / Remove from Favorites — `menu.addToFavorites` / `menu.removeFromFavorites` `[BUILT]`
6. Rate *(submenu; hidden if missing/unavailable)* — `menu.rate` -> 1..5 stars (`rating.stars`) + Clear rating (`rating.clear`, when rated > 0) `[BUILT]`
7. *(Playlist detail only)* Remove from playlist — `menu.removeFromPlaylist` *(no confirmation)* `[BUILT]`
8. *(Playlist detail only, `position > 0`)* Move up — `menu.moveUp` `[BUILT]`
9. *(Playlist detail only, `position < total - 1`)* Move down — `menu.moveDown` `[BUILT]`
- **Special override in `ArtistDetailView`** (`lib/ui/library/widgets/artist_tracks_header.dart`, `ArtistTrackActionMenu`): replaces the trailing `...` button with a single-item `PopupMenuButton`: `Treat "{artist}" as one artist` (`artist.treatAsOne`) `[BUILT]`. Right-clicking the row still opens the full `TrackActionsMenuAnchor`.
- *Not present in Track menu:* Track properties/details, Go to Album/Artist, Reveal in Explorer (`NOT FOUND`).

### Album
- **`NOT FOUND`** — Album tiles (`lib/ui/library/widgets/album_tiles.dart`, `albums_view.dart`, `artist_album_section.dart`) have no context menu or overflow menu (primary click opens `AlbumDetailView` only).

### Artist (`lib/ui/library/artists_view.dart` — `_ArtistContextMenuButton`) `[PARTIAL]`
Triggered via trailing `...` (`artists.optionsTooltip`) on artist cards/rows in `ArtistsView`:
1. Merge into… — `artist.mergeInto` (opens Merge Picker + Confirm dialogs) `[BUILT]`
2. Artist rules... — `artist.rules` (opens `ArtistRulesSheet`) `[BUILT]`
3. Choose picture... (Soon) — `artist.choosePicture` + `common.soon` (`enabled: false`) `[PLACEHOLDER]` / `[DISABLED]`
4. Refresh picture (Soon) — `artist.refreshPicture` + `common.soon` (`enabled: false`) `[PLACEHOLDER]` / `[DISABLED]`

### Playlist
1. **Manual Playlist Card Menu** (`lib/ui/library/playlists_view.dart` — `_PlaylistCardMenuButton`, `MenuAnchor`) `[BUILT]`:
   - Rename — `playlist.rename` (opens Rename dialog)
   - Export as M3U — `playlist.exportM3u`
   - Delete — `common.delete` (opens destructive confirmation dialog)
2. **Smart Playlist Card Menu** (`lib/ui/library/widgets/smart_playlists_section.dart`, `PopupMenuButton`; hidden in safe read-only mode) `[BUILT]`:
   - Edit rules *(custom & valid only)* — `smartPlaylists.edit`
   - Duplicate *(valid only)* — `smartPlaylists.duplicate`
   - Hide *(built-in only)* — `smartPlaylists.hide` *(no UI exists to unhide later)*
   - Delete *(custom only)* — `smartPlaylists.delete` (opens destructive confirmation dialog)

### Queue row (`lib/ui/queue/widgets/queue_row_menu.dart` — `QueueRowMenu`, `MenuAnchor`) `[BUILT]`
Triggered by right-click or trailing `...` (`tracks.moreOptions`) on rows in `QueueView` and `SidePanel` queue:
1. *(Current track only)* Stop after this track — `player.stopAfterTrack` (check icon when armed)
2. Play next — `queue.playNext`
3. Add to queue — `queue.addToQueue`
4. Move to top of Up next — `queue.moveToTop` *(disabled if already next)*
5. Move to bottom — `queue.moveToBottom` *(disabled if already last)*
6. Remove — `queue.remove` *(no confirmation)*
7. Add to playlist — `menu.addToPlaylist` *(disabled with tooltip `track.notInLibrary` if transient; otherwise submenu with all playlists + `playlist.newPlaylist`)*
8. Move up — `queue.moveUp` *(disabled if first)*
9. Move down — `queue.moveDown` *(disabled if last)*
10. *(Non-transient with album)* Go to album — `queue.goToAlbum`
11. *(Non-transient with artist)* Go to artist — `queue.goToArtist`

---

## 5. Keyboard shortcuts

Canonical source of truth: `ShortcutRegistry.actions` (`lib/ui/settings/shortcut_registry.dart`, **29 actions**: 23 rebindable, 6 fixed) backed by `AppShortcutId` & `kAppShortcuts` (`lib/ui/settings/app_shortcuts.dart`; note `kAppShortcuts` lists 26 legacy items and omits `volumeMute`, `navBack`, `navForward` which are handled via `ShortcutRegistry`). Dispatch is handled by `GlobalPlaybackKeysHandler` (`lib/ui/shell/global_playback_keys.dart`) and root `AestheticyApp._handleRootKeyEvent`.

| Action ID | `AppStrings` Label Key | Area | Scope | Default Keys | Rebindable | Repeat | Status |
|---|---|---|---|---|---|---|---|
| `playback.togglePause` | `shortcuts.playPause` | Playback | Global | `Space` | Yes | No | `[BUILT]` |
| `playback.next` | `shortcuts.nextTrack` | Playback | Global | `Ctrl + Right` | Yes | No | `[BUILT]` |
| `playback.prev` | `shortcuts.previousTrack` | Playback | Global | `Ctrl + Left` | Yes | No | `[BUILT]` |
| `playback.seekBackward` | `shortcuts.seekBackward` | Playback | Global | `←` (step: `seekStepSeconds`) | Yes | Yes (120 ms) | `[BUILT]` |
| `playback.seekForward` | `shortcuts.seekForward` | Playback | Global | `→` (step: `seekStepSeconds`) | Yes | Yes (120 ms) | `[BUILT]` |
| `playback.stopAfterCurrent` | `shortcuts.stopAfterCurrent` | Playback | Global | `Ctrl + Shift + S` | Yes | No | `[BUILT]` |
| `playback.chordNext` | `shortcuts.chordNext` | Playback | Global | `Space + →` *(active only while togglePause is bare `Space`)* | **No** | No | `[BUILT]` |
| `playback.chordPrev` | `shortcuts.chordPrevious` | Playback | Global | `Space + ←` *(active only while togglePause is bare `Space`)* | **No** | No | `[BUILT]` |
| `media.playPause` | `shortcuts.mediaPlayPause` | Playback | Global | `Media Play/Pause` (SMTC) | **No** | No | `[BUILT]` |
| `media.next` | `shortcuts.mediaNext` | Playback | Global | `Media Next` (SMTC) | **No** | No | `[BUILT]` |
| `media.prev` | `shortcuts.mediaPrevious` | Playback | Global | `Media Previous` (SMTC) | **No** | No | `[BUILT]` |
| `volume.up` | `shortcuts.volumeUp` | Volume | Global | `Ctrl + Up` (+5%) | Yes | Yes (60 ms) | `[BUILT]` |
| `volume.down` | `shortcuts.volumeDown` | Volume | Global | `Ctrl + Down` (-5%) | Yes | Yes (60 ms) | `[BUILT]` |
| `volume.mute` | `shortcuts.volumeMute` | Volume | Global | **Unbound (`null`)** | Yes | No | `[BUILT]` |
| `volume.overlayUp` | `shortcuts.volumeUp` | Volume | Full Screen & Mini | `↑` (+5%) | Yes | Yes (60 ms) | `[BUILT]` |
| `volume.overlayDown` | `shortcuts.volumeDown` | Volume | Full Screen & Mini | `↓` (-5%) | Yes | Yes (60 ms) | `[BUILT]` |
| `view.fullScreen` | `shortcuts.toggleFullScreen` | Views & Panels | Global | `F11` | Yes | No | `[BUILT]` |
| `view.miniPlayer` | `shortcuts.miniPlayer` | Views & Panels | Global | `Ctrl + M` | Yes | No | `[BUILT]` |
| `panel.queue` | `shortcuts.toggleQueuePanel` | Views & Panels | Global | `Ctrl + Shift + Q` | Yes | No | `[BUILT]` |
| `panel.lyrics` | `shortcuts.toggleLyricsPanel` | Views & Panels | Global | `Ctrl + Shift + L` | Yes | No | `[BUILT]` |
| `view.designGallery` | `shortcuts.gallery` | Views & Panels | Global | `Ctrl + Shift + G` | Yes | No | `[BUILT]` |
| `search.quick` | `shortcuts.quickSearch` | Navigation & Search | Global | `Ctrl + K` | Yes | No | `[BUILT]` |
| `navigation.back` | `shortcuts.navBack` | Navigation & Search | Global | `Alt + Left` | Yes | Yes | `[BUILT]` |
| `navigation.forward` | `shortcuts.navForward` | Navigation & Search | Global | `Alt + Right` | Yes | Yes | `[BUILT]` |
| `help.shortcuts` | `shortcuts.help` | Navigation & Search | Global | `?` (`Shift + /`, `?`) | Yes | No | `[BUILT]` |
| `help.shortcutsAlt` | `shortcuts.help` | Navigation & Search | Global | `Ctrl + /` | Yes | No | `[BUILT]` |
| `navigation.dismiss` | `shortcuts.back` | Navigation & Search | Now Playing / Overlays | `Esc` | **No** | No | `[BUILT]` |
| `queue.moveUp` | `shortcuts.queueMoveUp` | Queue | Queue | `Alt + Up` | Yes | Yes | `[BUILT]` |
| `queue.moveDown` | `shortcuts.queueMoveDown` | Queue | Queue | `Alt + Down` | Yes | Yes | `[BUILT]` |

- **Reserved/Blocked Keys during Rebinding (`ShortcutRegistry.validateBinding`)**: `Alt+F4`, any `Win/Meta` combo, `Ctrl+Alt+Delete`, `Tab`/`Shift+Tab`, `Alt+Tab`, bare/lock modifiers, bare `Esc` (cancels recording), bare `Backspace` (clears binding), hardware media keys.
- **Additional Non-Registry Local Keyboard Controls**: Queue multi-select (`Up`/`Down` + `Shift`, `Ctrl+A`, `Delete`), Quick Search (`Up`/`Down`/`Enter`/`Esc`), Wrapped (`Left`/`Right` RTL-aware card paging), Equalizer sliders (`Up`/`Down` ±0.5 dB, `Shift` ±2.0 dB, double-tap resets 0 dB), Intro skip (`Enter`/`Esc`), Mouse Back/Forward buttons (`AppShell`).

---

## 6. Empty, loading, error and unavailable states per screen

| Screen | Loading State | Empty State | Error State | Unavailable / Missing State | Status |
|---|---|---|---|---|---|
| **AppShell (bootstrap)** (`app_shell.dart`) | Centered `CircularProgressIndicator` while `_isLoadingFolders` | Renders `WelcomeView` when `_folders.isEmpty` | Startup DB recovery SnackBars (`userdata.libraryCorruptNotice`, `restoredFromBackupNotice`, `resetEmptyNotice`) | `SafeReadOnlyBanner` when `userDataAccessMode == safeReadOnly` | `[BUILT]` |
| **Home** (`home_view.dart`) | None (renders greeting + hero immediately; rows populate after SWR load) | Hero shows `home.readyTitle` / `home.readySubtitle` (`home.browseAlbums`); empty history card `home.emptyHistoryTitle` / `home.emptyHistorySubtitle` | Per-query exceptions caught/logged in `HomeController._safeQuery`; failing row silently omitted | N/A | `[BUILT]` |
| **Albums** (`albums_view.dart`) | `AlbumsViewPlaceholder` (static skeleton) | Library: `albums.empty`; Search: `albums.noMatches`; Artist filter: `albums.noAlbumsForArtist` / `noAlbumsForArtists` + `albums.showAll` | None inline (cache logs warning) | N/A | `[BUILT]` |
| **Album Detail** (`album_detail_view.dart`) | Centered `CircularProgressIndicator` | Disables Play/Shuffle buttons; no explicit empty-list message | None inline | Does **not** render `TrackTable` folder-unavailable badge/dimming | `[PARTIAL]` |
| **Artists** (`artists_view.dart`) | `ArtistsViewPlaceholder` (static skeleton) | Library: `artists.emptyLibrary`; Search: `artists.emptySearch` | Merge failures via SnackBar (`artists.mergeFailed`, `artists.mergeNoOther`, `userdata.safeReadOnlyBlocked`) | N/A | `[BUILT]` |
| **Artist Detail** (`artist_detail_view.dart`) | Centered `CircularProgressIndicator` | Empty artist: `artist.tracksEmpty`; Track search: `artist.tracksNoMatches` | Read-only error SnackBar on `artist.treatAsOne` | Track rows use `TrackTable` (shows `tracks.unavailable` + 50% dim + path tooltip for offline folders) | `[BUILT]` |
| **Tracks** (`tracks_view.dart`, `track_table.dart`) | `TracksViewPlaceholder` (static skeleton) | Library: `tracks.emptyLibrary`; Search: `tracks.emptySearch` | Read-only / user-data SnackBars via `ErrorPresenter` | `tracks.unavailable` (offline folder) and `tracks.notInLibrary` (missing file) badges + 50% dim + disabled play/playlist/rate | `[BUILT]` |
| **Playlists** (`playlists_view.dart`, `smart_playlists_section.dart`) | None (synchronous from `UserCollections`) | Manual: `playlists.empty`, `playlists.emptyDescription` + Create / Import M3U buttons; Smart section hidden if read-only & empty | M3U & playlist errors via `ErrorPresenter` / inline dialog validation | Corrupted smart playlist card shows `smartPlaylists.cantLoadRules`; smart menus/New button hidden in read-only | `[BUILT]` |
| **Playlist Detail** (`playlist_detail_view.dart`) | Centered `CircularProgressIndicator` | Missing playlist: `playlists.empty`; Empty tracks: `playlist.emptyTracklist` | M3U export errors via `ErrorPresenter` | Missing track entries show `tracks.notInLibrary` badge + 50% dim; offline folders show `tracks.unavailable` | `[BUILT]` |
| **Smart Playlist Detail** (`smart_playlist_detail_view.dart`) | Centered `CircularProgressIndicator` | `smartPlaylists.emptyMatches` | Evaluation error caught/logged -> falls back to empty state | Invalid rules shows warning icon + `smartPlaylists.cantLoadRules`; Edit button hidden in read-only | `[BUILT]` |
| **Favorites** (`favorites_view.dart`) | None (synchronous from `UserCollections`) | `favorites.empty`, `favorites.emptyDescription` | Read-only / user-data SnackBars | `TrackTable` shows `tracks.unavailable` / `tracks.notInLibrary` | `[BUILT]` |
| **Recently Played** (`recently_played_view.dart`) | `RecentlyPlayedViewPlaceholder` (static skeleton) | `recent.empty`, `recent.emptyDescription` | None inline | `TrackTable` shows `tracks.unavailable` / `tracks.notInLibrary` | `[BUILT]` |
| **Stats** (`stats_view.dart`) | `_StatsSkeleton` (`stats_skeleton`) | `stats.empty.title` / `stats.empty.subtitle`; per-card `stats.ranked.emptySection` | Inline `stats_error_state` card + Retry (`error.actionRetry`) + `ErrorPresenter.show` (`stats.error.loadFailed`) | N/A | `[BUILT]` |
| **Wrapped** (`wrapped_view.dart`) | `wrapped_skeleton` | Not eligible (<20 plays monthly / <1 weekly): `wrapped.notEnough.title` + `weeklyBody`/`noMonths`/`monthlyBody` (+ `wrapped.mode.weekly` button) | Inline `wrapped_error_state` + Retry + `ErrorPresenter.show` (`wrapped.error.loadFailed`); export error `wrapped.exportFailed` | N/A | `[BUILT]` |
| **Settings** (`settings_view.dart`, `widgets/*`) | Library/History stats count loads asynchronously (`_isLoadingStats`); Folder Health loads async | Health empty: `settings.libraryHealthEmpty`; Translations empty: `settings.artistNoEntries` | Audio error inline banner (`settings.audio.errorUnsupported`/`errorFailed`); Updates error status & fatal restart danger banner (`updates.error*`); Shortcut reserved/unsupported warning banner | Exclusive mode disabled (`settings.exclusiveUnsupported`); Tray unavailable hint (`settings.trayUnavailableHint`); Start with Windows disabled in debug (`settings.startWithWindowsDebugHint`); Arabic numerals disabled when `language != 'ar'`; Updates `updates.statusNotConfigured` | `[BUILT]` |
| **Audio Lab** (`audio_lab_screen.dart`) | None | Queue empty: hardcoded `'No audio files in queue...'`; Log empty: `'No events logged yet.'` | File picker error via `ErrorPresenter.show` | Stream info fields fall back to `'Unknown'` | `[BUILT]` |
| **Audio Panels** (`audio_panels_view.dart`) | None | Signal Path idle: `signalPath.nothingPlaying` | Custom EQ preset validation inline errors (`audioPanels.presetName{Empty,TooLong,Exists}`, `presetLimitReached`) | EQ disabled when `!capabilities.equalizer`: `audioPanels.eqDisabled` | `[BUILT]` |
| **Now Playing** (`now_playing_view.dart`) | None | No track: `player.noTrack`; Up Next empty: `nowPlaying.nothingQueued`; Stream info fallback: `nowPlaying.standardAudio` | None inline | Transient tracks disable Favorite & Rating (`track.notInLibrary`) and Artist/Album links | `[BUILT]` |
| **Full Screen** (`full_screen_view.dart`) | None | No track: `player.noTrack`; Lyrics column reflects `LyricsView` states | None inline | Transient tracks disable Favorite (`track.notInLibrary`) and Artist/Album links | `[BUILT]` |
| **Mini Player** (`mini_player_view.dart`) | None | No track: `miniPlayer.noTrack` + disabled transport | None inline | Lyrics unavailable/off/error/notFound renders `LyricsMiniUnavailable` (`miniPlayer.noSyncedLyrics`); transient disables Favorite | `[BUILT]` |
| **Queue** (`queue_view.dart`, `queue_content.dart`) | None | `queue.emptyTitle` / `queue.emptyHint`; Header `queue.noUpcoming` | Save playlist dialog inline validation (`playlist.name*`) | Transient rows disable Favorite & Add to playlist (`track.notInLibrary`) and hide Go to album/artist | `[BUILT]` |
| **Lyrics** (`lyrics_view.dart`, `lyrics_state_views.dart`) | Skeleton bars + `lyrics.state.loading` | Off: `lyrics.state.off`; Not found: `lyrics.state.notFound`; Instrumental: `lyrics.state.instrumental` | `lyrics.state.error` + Retry button (`lyrics.retry`) | Mini Player collapses off/notFound/error into `miniPlayer.noSyncedLyrics` | `[BUILT]` |
| **Quick Search** (`quick_search_overlay.dart`) | Inline `CircularProgressIndicator` | Empty query: `quickSearch.hint`; No hits: `quickSearch.noResults` | None inline | N/A | `[BUILT]` |
| **Folder Management Sheet** (`folder_management_sheet.dart`) | Active scan progress card (`folders.discovering` / `folders.scanningProgress`) | `folders.empty` | Add folder errors via `ErrorPresenter.show` (`error.folderAlreadyAdded`, `folderInsideExisting`, `folderContainsExisting`, `folderAddFailed`) | Buttons disabled while scanning | `[BUILT]` |
| **Artist Rules Sheet** (`artist_rules_sheet.dart`) | Centered `CircularProgressIndicator` | `artistRules.noMerged`, `artistRules.noNeverSplit` | Read-only error via `ErrorPresenter.show` | N/A | `[BUILT]` |

---

## 7. Toasts/snackbars/notices

### A. Central Error Presenters `[BUILT]`
- **`ErrorPresenter`** (`lib/ui/common/error_presenter.dart`): Displays a 2-line `SnackBar` (default 4s) translating `error.messageKey` with optional `SnackBarAction` (`error.actionRetry` or `error.actionOpenLog`).
- **`PersistenceErrorPresenter`** (`lib/ui/common/persistence_error_presenter.dart`): Root `MaterialApp.scaffoldMessengerKey` presenter with 5s per-key rate limiting and Safe Read-Only deduplication; wired to `SettingsStore`, `EqStore`, `ArtistNameStore`, `SessionStore`, `UserCollections`, and `LyricsOffsetStore` (`error.settingsSaveFailed`, `error.ioFailure`, `error.databaseFailure`, `error.userDataActionFailed`, etc.).

### B. SnackBars (`showSnackBar` / `ErrorPresenter.show`) `[BUILT]`

| File Path | `AppStrings` Key(s) / Text | Action Button | Trigger |
|---|---|---|---|
| `lib/ui/shell/app_shell.dart` | `audio.deviceLostNotice` (8s floating) | `audio.chooseDeviceAction` (opens Output Device Picker) | Selected audio output device disconnects (`deviceLossStream`) |
| `lib/ui/shell/app_shell.dart` | `userdata.safeReadOnlyBlocked` | None | Any blocked `UserCollections` write in Safe Read-Only mode |
| `lib/ui/shell/app_shell.dart` | `userdata.libraryCorruptNotice` | None | Startup report: `library.db` recreated after corruption (auto-rescans) |
| `lib/ui/shell/app_shell.dart` | `userdata.restoredFromBackupNotice` | None | Startup report: `userdata.db` restored from newest valid backup |
| `lib/ui/shell/app_shell.dart` | `userdata.resetEmptyNotice` | None | Startup report: `userdata.db` corrupt with no valid backup |
| `lib/ui/shell/app_shell.dart` | `error.folderAddFailed` / `error.folder*` | `error.actionRetry` | Adding first folder from `WelcomeView` fails |
| `lib/app/aestheticy_app.dart` | `drop.nothingUsable` (4s floating) | None | Dropping files/folders with no supported audio or usable folders |
| `lib/app/aestheticy_app.dart` | `error.messageKey` | None | Dropped folder add fails |
| `lib/app/init_error_apps.dart` | `startup.errorCopied` / `startup.detailsCopied` | None | Copying error details on startup fatal/audio/library error screen |
| `lib/features/collections/m3u.dart` | `m3u.exportRefusedAudio` / `m3u.exportRefusedOtherFile` (4s) | None | M3U export target path validation fails |
| `lib/features/collections/m3u.dart` | `m3u.exportSuccess` (3s) | None | M3U export succeeds |
| `lib/features/collections/m3u.dart` | `m3u.importResult` (4s) | None | M3U import completes (`{added}`, `{missing}`, `{skipped}`) |
| `lib/features/collections/m3u.dart` | `m3u.exportFailed` / `m3u.importFailed` / `userdata.safeReadOnlyBlocked` | None | M3U export/import failure or read-only block |
| `lib/features/library/folder_management_sheet.dart` | `error.folderAlreadyAdded`, `error.folderInsideExisting`, `error.folderContainsExisting`, `error.folderAddFailed` | `error.actionRetry` (non-validation) | Adding folder fails in `FolderManagementSheet` |
| `lib/features/library/artist_rules_sheet.dart` | `userdata.safeReadOnlyBlocked` | None | Removing merge or never-split rule blocked by read-only mode |
| `lib/ui/library/artists_view.dart` | `artists.mergeNoOther`, `artists.mergeSuccess`, `artists.mergeFailed`, `userdata.safeReadOnlyBlocked` | None | Artist merge flow outcomes |
| `lib/ui/library/widgets/artist_tracks_header.dart` | `artist.treatingAsOne`, `userdata.safeReadOnlyBlocked` | None | Adding never-split rule from Artist Detail track menu |
| `lib/ui/library/track_actions_menu.dart` | `userdata.safeReadOnlyBlocked`, `error.userDataActionFailed` | None | Playlist delete / track collection action failure |
| `lib/ui/library/smart_playlist_editor_sheet.dart` | `userdata.safeReadOnlyBlocked`, `error.userDataActionFailed` | None | Saving smart playlist failure |
| `lib/ui/queue/queue_view.dart` | `queue.playlistSaved` / `queue.playlistSavedWithSkipped` | `queue.viewPlaylist` (opens playlist detail) | Saving current queue as playlist succeeds |
| `lib/ui/settings/artist_name_translations_panel.dart` | `settings.artistRemovedMessage` | `settings.artistUndo` (restores entry) | Removing a custom artist translation |
| `lib/ui/settings/widgets/settings_library_health_section.dart` | `settings.libraryHealthRemoveMissingSuccess` | None | Removing missing tracks from DB succeeds |
| `lib/ui/settings/widgets/settings_system_sections.dart` | `settings.historyCleared`, `userdata.safeReadOnlyBlocked`, `error.userDataActionFailed` | None | Clearing listening history outcomes |
| `lib/ui/settings/widgets/settings_system_sections.dart` | `settings.diagnosticsCopied`, `settings.logPathCopied` (+ `ErrorPresenter` on failure) | None | Copying diagnostic report or log folder path |
| `lib/ui/stats/stats_view.dart` | `stats.error.loadFailed` | `error.actionRetry` | Stats load fails |
| `lib/ui/wrapped/wrapped_view.dart` | `wrapped.error.loadFailed` | `error.actionRetry` | Wrapped recap load fails |
| `lib/ui/wrapped/wrapped_poster_renderer.dart` | `wrapped.exportRefusedExtension` (4s), `wrapped.exportSuccess` (5s), `wrapped.exportFailed` | `wrapped.openFolder` (on success) | Wrapped PNG export validation / success / failure |
| `lib/ui/gallery/design_gallery_screen.dart` | `gallery.reportCopied` | None | Copying performance results in Design Gallery |
| `lib/features/audio_lab/audio_lab_screen.dart` | Hardcoded `'Log copied to clipboard'` (2s) + `ErrorPresenter` on picker fail | None | Copying event log / file picker error in Audio Lab |
| `lib/ui/shell/widgets/bottom_bar_track_info.dart` | `common.soon` (2s) `[PARTIAL]` | None | Fallback only if tapped when `navigator == null` (never hit inside `AppShell`) |

### C. Banners, Inline Notices, HUDs & Transient Pills `[BUILT]`
- **Safe Read-Only Banner** (`lib/ui/shell/safe_read_only_banner.dart`): Persistent top banner in `AppShell` when `userDataAccessMode == safeReadOnly`; keys `userdata.safeReadOnlyBannerTitle`, `userdata.safeReadOnlyBannerBody`, `userdata.openLogsFolder`, `userdata.openBackupsFolder`.
- **Update Available Banner** (`lib/ui/shell/update_available_banner.dart`): Dismissible top banner in `AppShell` (hidden on Settings & Mini Player) when `updateService.shouldShowUpdateNotice`; keys `updates.bannerAvailable`, `updates.bannerViewAction`, `common.close`.
- **Scanning Progress Panel** (`lib/ui/shell/scanning_panel.dart`): Top bar in `AppShell` while `scanService.isScanning`; keys `scan.title`, `scan.tracksFound`, `scan.skipped`, `common.cancel`.
- **Volume HUD Overlay** (`lib/ui/shell/volume_hud.dart`): Top-center floating pill (1s auto-hide, holds on hover, interactive slider/wheel/mute); keys `volume.hudLabel`, `volume.mute`, `volume.unmute`.
- **Drag-and-Drop Overlay** (`lib/ui/shell/drop_overlay.dart`): Full-window target overlay during OS drag; key `drop.overlayLabel`.
- **Unsynced Lyrics Hover Notice** (`lib/ui/lyrics/widgets/plain_lyrics_view.dart`): Appears on hover over plain lyrics (`page` / `sidePanel`); key `lyrics.notSynced`.
- **Audio Panels Transient Feedback Pill** (`lib/ui/audio_panels/audio_panels_view.dart`): 3s inline pill in header; keys `signalPath.copied`, `signalPath.processingDisabled`.
- **Settings Inline Banners**: Audio error (`settings.audio.errorUnsupported`/`errorFailed`), Shortcuts recording (`shortcuts.recordingFor`/`recordHint`), Shortcuts reserved/unsupported warning (`shortcuts.reservedError`/`unsupportedError`), Shortcuts media-keys note (`shortcuts.mediaKeysNote`), Tray unavailable hint (`settings.trayUnavailableHint`), Battery effects active note (`settings.reduceEffectsOnBatteryActive`), Updates fatal restart danger banner (`updates.errorInstallLaunch`).

---

## 8. Smart-playlist engine

Source files: `lib/features/smart_playlists/smart_playlist_models.dart`, `lib/library/sqlite/sqlite_smart_playlists_store.dart`, `lib/ui/library/smart_playlist_editor_sheet.dart`. Status: **`[BUILT]`** (minor UI gaps noted below).

- **Schema & Cap**: Schema version `v = 1` (`kSmartPlaylistRulesVersion = 1`). Hard evaluation cap `kSmartPlaylistMaxResults = 5000`.
- **Match Modes (`SmartMatchMode`)**: `all` (`AND`, `smartPlaylists.matchAll`), `any` (`OR`, `smartPlaylists.matchAny`).
- **Sort Directions (`SmartSortDir`)**: `asc` (`smartPlaylists.dir.asc`), `desc` (`smartPlaylists.dir.desc`).
- **Limit Options**: Optional positive integer (`null` defaults to 5000 cap; values `> 5000` clamped to 5000).
- **7 Built-in Presets (`SmartPlaylistBuiltIns`)**:
  1. `recently_added` (`smartPlaylists.builtin.recentlyAdded`): `date_added within_last_days 30`, sort `date_added desc`
  2. `most_played` (`smartPlaylists.builtin.mostPlayed`): `play_count gte 1`, sort `play_count desc`, limit `100`
  3. `never_played` (`smartPlaylists.builtin.neverPlayed`): `last_played never_played`, sort `title asc`
  4. `favorites` (`smartPlaylists.builtin.favorites`): `is_favorite is_true`, sort `date_added desc`
  5. `top_rated` (`smartPlaylists.builtin.topRated`): `rating between [4, 5]`, sort `rating desc`
  6. `not_played_90d` (`smartPlaylists.builtin.notPlayed90d`): `last_played not_played_in_days 90`, sort `last_played asc`
  7. `added_this_year` (`smartPlaylists.builtin.addedThisYear`): `date_added this_year`, sort `date_added desc`

### Evaluator Whitelist — All 14 Fields, Allowed Operators & Sortability

| Field (`wireName`) | Type | `AppStrings` Key | Whitelisted Operators (`SmartOp.allowedFor`) | Sortable (`isSortable`) |
|---|---|---|---|---|
| `title` | text | `smartPlaylists.field.title` | `contains`, `not_contains`, `equals`, `starts_with` | Yes (`title_sort_key`) |
| `artist` | text | `smartPlaylists.field.artist` | `contains`, `not_contains`, `equals`, `starts_with` | Yes (`artist_sort_key`, title) |
| `album` | text | `smartPlaylists.field.album` | `contains`, `not_contains`, `equals`, `starts_with` | Yes (`album_sort_key`, disc, track) |
| `genre` | text | `smartPlaylists.field.genre` | `contains`, `not_contains`, `equals`, `starts_with` | Yes (`normalize_text(t.genre)`) |
| `format` | text | `smartPlaylists.field.format` | `contains`, `not_contains`, `equals`, `starts_with` | Yes (`file_format(t.path)`) |
| `year` | number | `smartPlaylists.field.year` | `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `between` | Yes (`COALESCE(t.year, 0)`) |
| `duration_sec` | number | `smartPlaylists.field.duration_sec` | `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `between` | Yes (`t.duration_ms`) |
| `rating` | number | `smartPlaylists.field.rating` | `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `between` | Yes (`COALESCE(rat.stars, 0)`, `added_at DESC`) |
| `play_count` | number | `smartPlaylists.field.play_count` | `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `between` | Yes (`COALESCE(pe.play_count, 0)`) |
| `skip_count` | number | `smartPlaylists.field.skip_count` | `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `between` | Yes (`COALESCE(pe.skip_count, 0)`) |
| `date_added` | date | `smartPlaylists.field.date_added` | `within_last_days`, `before`, `after`, `this_year` | Yes (`t.added_at`) |
| `last_played` | date | `smartPlaylists.field.last_played` | `within_last_days`, `before`, `after`, `this_year`, `never_played`, `not_played_in_days` | Yes (`COALESCE(pe.last_played_ms, 0)`) |
| `is_favorite` | boolean | `smartPlaylists.field.is_favorite` | `is_true`, `is_false` | Yes in dropdown *(note: SQL `_compileOrderBy` falls back to `t.added_at`)* |
| `in_playlist` | playlist | `smartPlaylists.field.in_playlist` | `equals`, `neq` | **No** (`isSortable == false`) |

- **Unary operators (no value input)**: `is_true`, `is_false`, `this_year`, `never_played`. All operator labels use `smartPlaylists.op.<wireName>`.
- **UI Coverage & Gaps (`[PARTIAL]` items)**:
  - All 14 fields, all allowed operators, match modes, 13 sortable fields + asc/desc, limit, and debounced (120 ms) live match preview (`smartPlaylists.livePreview`) are exposed in `SmartPlaylistEditorSheet`.
  - `includeMissingFiles` (`include_missing_files` bool in model) is **not exposed in UI** (always `false`) `[PARTIAL]`.
  - **Unhide built-in smart playlists**: Backend (`setSmartPlaylistHidden(id, false)`) and string (`smartPlaylists.unhideAll`) exist, but **no UI button** exists to unhide hidden built-ins `[PARTIAL]`.
  - Date `before`/`after` uses a plain text input (`YYYY-MM-DD` or epoch ms), with no calendar date picker.

---

## 9. Playback options

| Feature | File Path(s) | `AppStrings` Key(s) | Details | Status |
|---|---|---|---|---|
| **Fade profiles (`Off` / `Soft` / `Smooth`)** | `lib/audio/audio_models.dart`, `lib/audio/playback/playback_fade_handler.dart`, `lib/ui/settings/widgets/settings_playback_sections.dart` | `settings.smoothTransitions`, `settings.smoothTransitionsHint`, `settings.transitionSmoothness.{off,soft,smooth}` | Raised-cosine smoothstep (`0.5*(1-cos(πt))`) at ~60 Hz via transient `engine.setFadeGain(0..1)`. `off`: 0 ms; `soft`: start 250 / resume 120 / switchOut 120 / gap 60 / switchIn 250 / pause 100 / stop 100 ms; `smooth` (default): 450 / 280 / 300 / 90 / 450 / 260 / 260 ms. | `[BUILT]` |
| **Gapless playback** | `lib/audio/playback/playback_gapless_preloader.dart`, `lib/audio/mpv_audio_engine.dart`, `lib/audio/playback_controller.dart` | *(No UI toggle)* | Always active when `engine.capabilities.gapless == true`. Preloads next track into mpv playlist with `prefetch-playlist=yes`; cancelled when Stop-after-current is armed. | `[BUILT]` |
| **Crossfade** | `lib/ui/settings/widgets/settings_playback_sections.dart` | `settings.crossfade`, `common.soon` | Disabled "Soon" pill in Settings -> Audio; zero audio engine implementation. | `[PLACEHOLDER]` / `[DISABLED]` |
| **ReplayGain** | `lib/audio/audio_models.dart`, `lib/audio/mpv_audio_engine.dart`, `lib/ui/settings/audio_settings_applier.dart`, `settings_playback_sections.dart` | `settings.replayGainMode`, `settings.replayGain{Off,Track,Album}`, `settings.replayGainPreamp`, `signalPath.replayGain` | Modes: `off` (default), `track`, `album`. Preamp slider: `-15.0..+15.0 dB` (1 dB steps, default `0.0`). Fallback gain & ReplayGain clipping-prevention toggles: `NOT FOUND`. | `[BUILT]` |
| **Output device & WASAPI Exclusive** | `lib/audio/mpv_audio_engine.dart`, `lib/ui/settings/audio_settings_applier.dart`, `settings_playback_sections.dart`, `output_device_picker_dialog.dart`, `app_shell.dart` | `settings.outputDevice`, `settings.refreshDevices`, `settings.pauseOnDeviceLoss`, `settings.exclusiveMode`, `settings.exclusiveUnsupported`, `audio.deviceLostNotice`, `audio.chooseDeviceAction`, `audio.devicePickerTitle` | Transactional device switching (`auto` default), device disconnect detection -> immediate pause (no fade) + snackbar -> picker dialog + silent reconnect re-bind; mpv `audio-exclusive` toggle gated on `capabilities.exclusiveMode`. | `[BUILT]` |
| **Sleep timer** (stop playback after X min / end of track) | — | — | **`NOT FOUND`** anywhere in `lib/`. *(Distinct from `SleepController` in `lib/features/integration/sleep_controller.dart`, which is `[BUILT]` and prevents Windows idle sleep via `SetThreadExecutionState` while playing; `settings.preventSleep`.)* | `NOT FOUND` |
| **Stop-after-current** | `lib/audio/playback_controller.dart`, `now_playing_view.dart`, `queue_row.dart`, `queue_row_menu.dart`, `bottom_bar_track_info.dart`, `mini_player_view.dart`, `global_playback_keys.dart` | `player.stopAfterTrack`, `player.stopAfterBadge`, `player.stopAfterTooltip`, `player.stopAfterOverflow`, `shortcuts.stopAfterCurrent` | Armed per current queue entry; cancels gapless preload; on track end opens next track paused (or stops at queue end). Toggle via Now Playing menu, Queue row menu, or `Ctrl+Shift+S`. | `[BUILT]` |
| **Shuffle & Repeat** | `lib/audio/playback_queue.dart`, `lib/audio/playback/playback_queue_operations.dart`, `bottom_bar_transport.dart`, `now_playing_controls.dart` | `player.shuffle`, `player.repeatOff`, `player.repeatAll`, `player.repeatOne` | Shuffle pins current track at index 0, preserves upcoming user-queued tracks (`kKeepUserQueueOnNewContext = true`), Fisher-Yates shuffles context. Repeat cycles `off -> all -> one -> off`. Previous restarts current track if `> 3s` elapsed. | `[BUILT]` |
| **10-Band Equalizer & Signal Path** | `lib/ui/audio_panels/**`, `lib/audio/mpv_audio_engine.dart` | `audioPanels.*`, `eq.preset.*`, `signalPath.*` | 10 bands (`31..16k Hz`, ±12 dB) + preamp (±12 dB) with automatic digital clipping protection, 5 built-in + up to 20 custom presets, 4-stage live Signal Path inspector with one-click "Turn off processing". | `[BUILT]` |
| **Playback speed** | `lib/audio/audio_engine.dart`, `mpv_audio_engine.dart`, `fake_audio_engine.dart` | *(None)* | `AudioEngine.setSpeed(double)` exists in engine layer, but is never called from any controller, setting, or UI. | `[PARTIAL]` |
| **Pitch / Tempo / Loudness Normalization** | — | — | **`NOT FOUND`** (other than ReplayGain). | `NOT FOUND` |
| **Session Resume, Seek Step, Open-Files & SMTC** | `lib/features/session/**`, `lib/features/integration/open_files_handler.dart`, `media_session_controller.dart` | `settings.resumeSession`, `settings.seekStep`, `settings.openFilesBehavior`, `settings.mediaControls` | Restores queue/position/modes on startup; configurable arrow seek step (`1/2/5s`); OS file-open replaces queue or adds to queue; Windows SMTC metadata/timeline/media buttons. | `[BUILT]` |

---

## 10. Library/folder features

| Feature | File Path(s) | `AppStrings` Key(s) | Details | Status |
|---|---|---|---|---|
| **Folders management** | `lib/features/library/folder_management_sheet.dart`, `lib/library/scan_service.dart` | `folders.title`, `folders.addFolder`, `folders.rescan`, `folders.scanningProgress`, `folders.discovering`, `folders.scanSummary`, `folders.empty`, `folders.lastScan`, `folders.neverScanned`, `folders.removeFolderTooltip`, `folders.removeConfirm{Title,Body,Action}`, `error.folder{AlreadyAdded,InsideExisting,ContainsExisting,AddFailed}` | Add folder (with overlap/duplicate path rejection), Remove folder (DB-only with confirmation, cancels active scan of that folder), Rescan All, cooperative scan Cancel. | `[BUILT]` |
| **Folder watching** | `lib/library/folder_watcher_service.dart`, `lib/ui/settings/widgets/settings_library_health_section.dart` | `settings.watchLibraryFolders`, `settings.watchLibraryFoldersSubtitle` | Recursive `Directory.watch` for supported audio extensions (ignores hidden & `.tmp`/`.part`/`.crdownload`), 1s size-stability check, 3s debounce, coalesced follow-up rescan if scan is active. | `[BUILT]` |
| **Folder availability & Library health** | `lib/library/folder_availability_service.dart`, `lib/library/library_health_service.dart`, `lib/library/library_scanner.dart`, `settings_library_health_section.dart` | `settings.libraryHealthTitle`, `settings.libraryHealthEmpty`, `settings.libraryHealthStatus{Available,Unavailable,NeedsReview}`, `settings.libraryHealth{TrackCount,LastScan,NeverScanned,MissingCount,Rescan,RemoveMissing,RemoveMissingTitle,RemoveMissingConfirm,RemoveMissingNote,RemoveMissingSuccess,MissingFilesTitle,ShowMore}` | Tracks `available`/`unavailable`/`needsReview` (30s re-check while offline; auto-rescan when reconnected). Bulk-removal safety valve holds deletion if clean scan finds `> 20` AND `> 50%` missing. Per-folder Rescan, DB-only Remove Missing (with confirmation), 200-item paginated read-only missing files list. | `[BUILT]` |
| **Rescan** | `lib/library/scan_service.dart`, `folder_management_sheet.dart`, `settings_library_health_section.dart`, `settings_system_sections.dart` | `folders.rescan`, `settings.libraryHealthRescan`, `settings.rescanNow`, `scan.*` | Full rescan (`rescanAll`, with optional `forceReindex: true` for tag repair) and per-folder rescan (`rescanFolder`), with top `ScanningPanel` progress & Cancel. | `[BUILT]` |
| **Duplicate tracks detection/resolution** | — | — | **`NOT FOUND`** for audio tracks (no duplicate-track scanner, UI, or keys). Only folder-path overlap rejection (`error.folderAlreadyAdded`), playlist/artist-translation name uniqueness, and smart playlist cloning (`smartPlaylists.duplicate`) exist. | `NOT FOUND` |
| **Artist-name translations UI** | `lib/ui/settings/artist_name_translations_panel.dart`, `lib/ui/artist_names/artist_name_store.dart`, `settings_general_sections.dart` | `settings.sectionArtistNames`, `settings.artistNamesHint`, `settings.artistMode{AsTagged,FollowLanguage,AlwaysArabic}`, `settings.artistAddTranslation`, `settings.artist{Original,Arabic,English}Name`, `settings.artistAddAction`, `settings.artistEditTitle`, `settings.artistSave`, `settings.artistRemovedMessage`, `settings.artistUndo`, `settings.artistValidation*` | Display-only JSON store (`artist_display_names.json`), 3 display modes, add/edit/remove with Undo snackbar, capped at 200 displayed rows; also expands Quick Search queries. | `[BUILT]` |
| **Artist splitting, merge & never-split rules** | `lib/features/library/artist_rules_sheet.dart`, `lib/library/artist_splitter.dart`, `artists_view.dart`, `artist_tracks_header.dart` | `artist.mergeInto`, `artist.rules`, `artist.mergedBadge`, `artist.treatAsOne`, `artist.treatingAsOne`, `artists.mergeIntoTitle`, `artists.confirmMerge{Title,Prompt}`, `artists.mergeAction`, `artistRules.*` | Automatic multi-artist splitting (with standalone-artist disambiguation), Merge Artist picker + confirm dialog, "Treat as one artist" track menu action, and `ArtistRulesSheet` manager. | `[BUILT]` |
| **Backup / Restore & Safe Read-Only** | `lib/library/sqlite/userdata_backup_service.dart`, `database_protection.dart`, `lib/ui/shell/safe_read_only_banner.dart`, `app_shell.dart` | `userdata.safeReadOnlyBanner{Title,Body}`, `userdata.openLogsFolder`, `userdata.openBackupsFolder`, `userdata.safeReadOnlyBlocked`, `userdata.{libraryCorrupt,restoredFromBackup,resetEmpty}Notice` | Automatic daily verified backup (max 5 kept) + pre-migration backup + automatic corruption quarantine/restore on startup + Safe Read-Only fallback banner. **Manual "Export/Import Backup" or "Restore Backup" UI: `NOT FOUND`.** | `[PARTIAL]` *(auto `[BUILT]`; manual UI `NOT FOUND`)* |
| **Tag-encoding repair** | `lib/library/text/tag_encoding_repair.dart`, `settings_system_sections.dart`, `now_playing_metadata_area.dart` | `settings.repairLegacyTagEncoding`, `settings.repairLegacyTagEncodingHint`, `settings.rescanToApply{Title,Body}`, `settings.rescanNow`, `track.repairedBadge`, `track.repairedTooltip` | Non-destructive UTF-8 mojibake & CP1256 (Arabic) heuristic repair on scan (never modifies audio files); toggle prompts force-reindex rescan; Now Playing shows "Repaired" badge with raw tag tooltip. | `[BUILT]` |
| **Listening-history clear** | `lib/ui/settings/widgets/settings_system_sections.dart` | `settings.sectionHistory`, `settings.playsRecorded`, `settings.clearHistory`, `settings.clearHistoryConfirm`, `settings.clearHistoryAction`, `settings.historyCleared` | Inline confirmation clears `play_events` table (blocked cleanly in Safe Read-Only mode). | `[BUILT]` |
| **Sorting rules** | `lib/ui/settings/widgets/settings_system_sections.dart`, `lib/library/sort_key.dart` | `settings.ignoreLeadingArticles`, `settings.sortScriptOrder`, `settings.sortScript{FollowLanguage,LatinFirst,ArabicFirst}` | Leading article stripping (`the`, `a`, `an`, `ال`) and Latin/Arabic script ordering synced live to SQLite sort keys. | `[BUILT]` |
| **Cover cache clear** | `lib/library/cover_cache.dart` | — | **`NOT FOUND`** — No user-facing button, method, or `AppStrings` key to clear cover art cache. | `NOT FOUND` |

---

## 11. Lyrics features

Source files: `lib/features/lyrics/**` (`lyrics_repository.dart`, `lyrics_controller.dart`, `lrc_parser.dart`, `lyrics_http.dart`, `lyrics_cache.dart`, `lyrics_offset_store.dart`, `lyrics_models.dart`) and `lib/ui/lyrics/**` (`lyrics_view.dart`, `lyrics_view_helpers.dart`, `widgets/*`). Status: **`[BUILT]`**.

- **Sources & Resolution Strategy** (`settings.lyricsSource`: `localThenOnline` [default], `onlineThenLocal`, `localOnly`, `onlineOnly`, `off`):
  - **Local**: Sidecar `.lrc` (preferred) -> sidecar `.txt` (1 MB cap) -> embedded audio tag lyrics via `TagReader` (`lyrics.source.local`, `lyrics.source.embedded`). Decoding: strict UTF-8 with Windows-1256 (Arabic) fallback.
  - **Online**: Strictly `https://lrclib.net` only (no redirects, 8s timeout; `/api/get` then `/api/search` fallback within ≤ 3s duration delta; badge `lyrics.source.lrclib`).
  - **Disk Cache**: Atomic per-track JSON under `<AppSupport>/Aestheticy/lyrics/<md5>.json`; TTL 30 days (found) / 3 days (not found); network errors not cached.
- **Word Sync / Karaoke Highlighting** (`settings.lyricsHighlight`: `'word'` [default] or `'line'`):
  - Parses Enhanced LRC `<mm:ss.xx>` word timestamps (`LyricsDocument.hasWordTiming`).
  - 120 ms lead applied only to line activation (`kLyricsLineLeadMs`); 60fps `Ticker` drives feathered `LinearGradient` sweep across active word (RTL/LTR-aware), falling back cleanly to 200 ms fade or instant highlight when `reduceMotion` is on.
  - Tap any synced line to seek to `line.startMs`; manual scroll pauses auto-follow for 4 seconds.
  - Full-page header shows timing badge (`lyrics.timing.word` / `lyrics.timing.line`).
- **Per-Track Sync Offset** (`LyricsSyncControl` in `lib/ui/lyrics/widgets/lyrics_sync_control.dart` & `lyrics_offset_store.dart`):
  - Range `-15.0s` to `+15.0s` (`±15000 ms`), step `100 ms`, hold-to-repeat (350 ms delay, 80 ms interval), Reset button (`lyrics.sync.label`, `earlierTooltip`, `laterTooltip`, `secondsFormat`, `reset`).
  - Persisted per track (MD5 of file path) in `<AppSupport>/Aestheticy/lyrics_offsets.json` (never expires; zero removes entry).
  - Rendered in **Full Lyrics page header** and **Side Panel lyrics toolbar** (synced lyrics only). Not shown in Full Screen, Now Playing embedded tab, or Mini Player.
- **Display Settings & Surfaces**:
  - Settings -> Lyrics (`SettingsLyricsSection`): Source dropdown, Highlight segmented control, Show lyrics in full screen switch (`settings.showLyricsInFullScreen`, default `true`).
  - Mini Player toggle (`miniPlayerShowLyrics`, default `false`) inside `MiniPlayerView`.
  - States: Loading skeleton (`lyrics.state.loading`), Off (`lyrics.state.off`), Not found (`lyrics.state.notFound`), Instrumental (`lyrics.state.instrumental`), Error (`lyrics.state.error` + `lyrics.retry`), Plain unsynced (hover notice `lyrics.notSynced`).
  - **Manual lyrics search / lyrics editor / force-refetch (when already found or not found)**: **`NOT FOUND`**.

---

## 12. Tray/window/mini-player settings and behaviours

Source files: `lib/ui/mini_player/**`, `lib/features/integration/tray_window_controller.dart`, `startup_settings_controller.dart`, `app_shutdown.dart`, `lib/app/window_lifecycle.dart`, `lib/platform/windows/windows_{tray,window,startup}_service.dart`, `lib/ui/settings/widgets/settings_system_sections.dart`. Status: **`[BUILT]`**.

- **Mini Player Settings & Behaviours**:
  - Settings (`SettingsMiniPlayerSection`): Shape (`wide` [default] / `square`), Position (`bottomRight` [default] / `topCenter` / `remember`), Always on top (`true` [default]).
  - Window dimensions (logical px): `wide` `480×170` (`480×320` with lyrics), `square` `340×440` (`340×620` with lyrics).
  - Enters frameless (`TitleBarStyle.hidden`), non-resizable, always-on-top (per setting), whole-surface drag (`mini_player_drag_surface`). Remembers & restores main window bounds/maximized state on exit; hides window before restoring normal frame on close to prevent flashing.
  - Controls: Title/Artist, Favorite, Stop-after-current badge, Lyrics toggle (`miniPlayer.lyricsTooltip`), Pin toggle (`miniPlayer.pin`/`unpin`), Expand (`miniPlayer.exit`), Close (`miniPlayer.close`), Seek bar, Prev/Play-Pause/Next. Shortcuts: `Esc`/`Ctrl+M` exit mini mode, `Up`/`Down` volume, `?`/`Ctrl+/` cheat sheet.
- **System Tray Behaviours** (`TrayWindowController` & `WindowsTrayService`):
  - Active only when `settings.closeBehavior == 'tray'`; destroyed when set to `'quit'`. Validates ICO header of `assets/tray/app_icon.ico`. Sets `trayUnavailableListenable` on failure (displays `settings.trayUnavailableHint` in Settings).
  - Left-click toggles show/hide window; right-click opens native context menu with 5 items:
    1. Show (`tray.show`)
    2. Play / Pause (`tray.play` / `tray.pause`, live-updated)
    3. Next (`tray.next`)
    4. Previous (`tray.previous`)
    5. Quit (`tray.quit` — pauses playback, hides window, runs `AppShutdownCoordinator`, destroys window, exits)
- **Window Close, Startup & Fullscreen Lifecycle**:
  - `WindowsWindowService.setPreventClose(true)` + `AppLifecycleListener.onExitRequested` in `WindowLifecycleCoordinator`:
    - `closeBehavior == 'tray'` (and tray visible): saves session snapshot, hides window without stopping playback, cancels exit.
    - `closeBehavior == 'quit'` (or tray unavailable): pauses playback, hides window, flushes stores/SQLite via `AppShutdownCoordinator`, destroys window, exits.
  - **Start with Windows** (`settings.startWithWindows`, disabled in debug): writes/removes Windows Run registry key via `WindowsStartupService`.
  - **Start minimized** (`settings.startMinimized`): hides to tray if `closeBehavior == 'tray'` & tray visible, else minimizes window.
  - **Full screen sync** (`AppShell._drainFullScreenTransitions`): saves/restores maximized state around `windowService.setFullScreen(bool)`.
  - **Single-instance forwarding** (`lib/platform/local_single_instance_service.dart`): forwards CLI/Explorer file opens to the running instance and brings window to front.

---

## 13. Update-related UI

**REL2a exists in the repository and is active/configured** (`lib/features/update/update_config.dart`: `kUpdateReleasesOwner = 'luciferr1212'`, `kUpdateReleasesRepo = 'aestheticy-releases'`; `update_public_key.dart`: real 32-byte Ed25519 public key -> `kUpdateConfigured == true`). Status: **`[BUILT]`**.

### A. Settings Fields (`lib/ui/settings/app_settings.dart`)
- `updateAutoCheckEnabled` (`bool`, default `true`) — Switch in Settings -> Updates (`updates.autoCheck`, `updates.autoCheckSubtitle`). Checks at most once every 24h after a 20s post-startup delay.
- `updateLastCheckMs` (`int`, default `0`) — Stored-only UTC epoch ms of last completed check.
- `updateSkippedVersion` (`String`, default `''`) — Set via "Skip this version" (`updates.skipVersionAction`) to suppress auto-check notices for that version.

### B. UI Surfaces, Notices & Dialogs
1. **Shell Banner (`lib/ui/shell/update_available_banner.dart`)** `[BUILT]`:
   - Shown at top of `AppShell` (hidden on Settings screen and Mini Player) when `updateService.shouldShowUpdateNotice` (`UpdateStateAvailable && fromAutoCheck && !noticeDismissed`).
   - Keys: `updates.bannerAvailable`, View button `updates.bannerViewAction` (dismisses + navigates to Settings), Dismiss `common.close`.
2. **Settings -> Updates Card (`lib/ui/settings/widgets/settings_updates_section.dart`)** `[BUILT]`:
   - Header `settings.sectionUpdates`, Current Version (`updates.currentVersion`, LTR), Auto-check switch, live status line + Check now button (`updates.checkNow`), scrollable signed release notes (`updates.releaseNotesTitle`), Privacy note (`updates.privacyNote`).
   - **Installed vs. Portable Build Branching** (`UpdateService.isInstalledBuild` checks for `unins000.exe` beside executable):
     - Installed build: Download (`updates.downloadAction`) -> determinate/indeterminate progress bar (`updates.downloadProgress`) + Cancel (`common.cancel`) -> SHA-256 & exact-size verification -> Install and restart (`updates.installAndRestartAction`) -> Confirmation `AlertDialog` (`updates.installConfirmTitle`, `updates.installConfirmBody`, `common.cancel`, `updates.installAndRestartAction`) -> clean shutdown + detached silent installer launch + exit.
     - Portable / dev build: Open download page (`updates.openDownloadPageAction`, allowlisted GitHub releases URL).
   - Both modes show Skip this version (`updates.skipVersionAction`).
   - Fatal launch-after-shutdown error shows calm danger banner (`settings_updates_fatal_restart_notice`, `updates.errorInstallLaunch`).

### C. Update States & Error Codes (`lib/features/update/update_service.dart`)
- **9 `UpdateState` variants**:
  1. `UpdateStateNotConfigured` -> `updates.statusNotConfigured`
  2. `UpdateStateIdle` -> `updates.statusIdle`
  3. `UpdateStateChecking` -> `updates.statusChecking`
  4. `UpdateStateUpToDate` -> `updates.statusUpToDate`
  5. `UpdateStateAvailable` -> `updates.statusAvailable`
  6. `UpdateStateDownloading` -> `updates.statusDownloading` + `updates.downloadProgress`
  7. `UpdateStateReadyToInstall` -> `updates.statusReadyToInstall`
  8. `UpdateStateInstalling` -> `updates.statusInstalling` + indeterminate progress bar
  9. `UpdateStateError` -> mapped by `UpdateErrorCode`:
     - `networkError` -> `updates.errorNetwork`
     - `verificationFailed` -> `updates.errorVerification`
     - `downloadFailed` -> `updates.errorDownload`
     - `hashMismatch` -> `updates.errorHashMismatch`
     - `notInstalledBuild` -> `updates.errorPortable`
     - `installLaunchFailed` -> `updates.errorInstallLaunch` *(plus fatal danger banner if `fatalRestartRequired == true`)*
     - `openPageFailed` -> `updates.errorOpenPage`

---

## 14. Anything user-visible not covered above

| Item | File Path(s) | `AppStrings` Key(s) | Details | Status |
|---|---|---|---|---|
| **Liquid-Glass Engine, Blur Budget & Battery Reduction** | `lib/ui/glass/**`, `lib/ui/shell/ambient_background.dart`, `lib/ui/theme/dither_noise.dart`, `lib/features/integration/battery_effects_controller.dart` | `settings.glassQuality*`, `settings.reduceEffectsOnBattery*` | Max 3 blurred surfaces budget (`GlassBlurBudget`: sidebar, bottom bar, side panel); `DitherOverlay` anti-banding; `BatteryEffectsController` polls Windows power status every 30s (only while window visible) and steps `GlassQuality.full` -> `light` on battery without mutating saved setting. | `[BUILT]` |
| **Bilingual Localization (EN/AR), RTL & BiDi** | `lib/ui/l10n/app_strings.dart` (944 keys), `locale_controller.dart`, `number_format.dart`, `lib/ui/common/bidi_text.dart`, `lib/ui/theme/font_manager.dart` | All 944 EN/AR keys | Live LTR/RTL switching, optional Arabic-Indic digits (`arabicNumerals`), strict LTR enforcement on transport/seekbars/paths/EQ sliders/version strings, bundled fonts (`Inter`, `IBMPlexSansArabic`, `NotoSansArabic`, `Cairo`), `textScale` (`0.92×`/`1.0×`/`1.10×`). | `[BUILT]` |
| **Audio Quality Badges** | `lib/audio/audio_quality_classifier.dart`, `lib/ui/now_playing/widgets/audio_quality_badge.dart` | `audio.quality.{lossless,hiRes,dsd}`, `audio.quality.desc{Lossless,HiRes,Dsd}`, `audio.quality.tooltip{Full,CodecOnly}` | Shown in Bottom Bar (when width `>= 820 * textScale`) and Now Playing stream pill (`LOSSLESS`, `HI-RES`, `DSD`). | `[BUILT]` |
| **Clickable Artist/Album Metadata Links** | `lib/ui/now_playing/metadata_link.dart` | `common.goToArtist`, `common.goToAlbum` | Hover-underlined links in Bottom Bar, Now Playing, Full Screen, and Queue menu; opens multi-artist picker menu on collaborations. | `[BUILT]` |
| **Drag-and-Drop & OS File Open** | `lib/features/integration/file_drop_handler.dart`, `open_files_handler.dart`, `lib/app/open_files_coalescer.dart`, `lib/ui/shell/drop_overlay.dart` | `drop.overlayLabel`, `drop.addFolder{Title,Message}`, `drop.addAction`, `drop.nothingUsable` | Dropping audio files plays/queues per `openFilesBehavior` (external files open as transient sources without modifying `library.db`); dropping folders prompts confirmation sequentially. | `[BUILT]` |
| **Windows File Associations** | `lib/platform/windows/windows_file_association_service.dart` | *(None)* | Explicit Phase 5 stub returning `isSupported => false`, `isRegistered => false`, `registerExtensions => false`. No Settings UI. | `[PLACEHOLDER]` |
| **Scroll-Wheel Volume & Floating Volume HUD** | `lib/ui/shell/volume_wheel_region.dart`, `lib/ui/shell/volume_hud.dart` | `volume.hudLabel`, `volume.mute`, `volume.unmute` | Trackpad/wheel scrolling over Bottom Bar volume button, volume popup, Now Playing volume slider, or Volume HUD steps volume ±5% with 40 px accumulator. | `[BUILT]` |
| **Navigation History & Scroll-State Restoration** | `lib/ui/shell/app_navigator.dart`, `lib/ui/shell/app_shell.dart`, `lib/ui/shell/widgets/view_state_restorer.dart` | `shortcuts.navBack`, `shortcuts.navForward` | Hardware mouse Back/Forward buttons and `Alt+Left`/`Alt+Right` traverse 50-entry history stack while restoring per-entry scroll offset. | `[BUILT]` |
| **Diagnostics Clipboard Report** | `lib/diagnostics/diagnostic_report.dart`, `settings_system_sections.dart` | `settings.copyDiagnostics`, `settings.diagnosticsCopied`, `settings.copyLogPath`, `settings.logPathCopied` | Copies scrubbed report (redacts `userName` -> `[REDACTED_USER]`, strips directory paths to basenames, includes last 100 log lines). No file-save export dialog. | `[BUILT]` |
| **Hidden FeatureFlags** | `lib/app/feature_flags.dart` | *(None)* | `canvas`, `jam`, `tagEditor`, `scrobbling`, `videoConcerts` (all default `false`, JSON-only, zero UI or runtime consumers). | `[DISABLED]` |
| **Orphan / Unused `AppStrings` Keys** | `lib/ui/l10n/app_strings.dart` | `nav.lastFm` (sidebar hardcodes `'Last.fm'`), `fullScreen.lyricsPlaceholder` (superseded by live `LyricsView`), `smartPlaylists.unhideAll` (no UI button to unhide hidden built-in smart playlists) | Verified unused in UI widgets across `lib/`. | `[PARTIAL]` / `[PLACEHOLDER]` |
| **Unlocalized / Hardcoded English UI Surfaces** | `lib/features/audio_lab/**`, `lib/ui/gallery/design_gallery_screen.dart`, `lib/ui/shell/sidebar.dart` (`'Last.fm'`, `'Aestheticy'`, `'by mido'`), `settings_system_sections.dart` (`SettingsAboutSection`) | *(Missing `AppStrings` usage)* | Audio Lab is 100% hardcoded English; Design Gallery mixes `AppStrings` with hardcoded English section headers/labels. | `[PARTIAL]` |
