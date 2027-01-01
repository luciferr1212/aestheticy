# UI v2 Test Parity Ledger

> **Rule:** An old test may be removed only when its row has a new test and status `DONE`.

Source: `docs/UI_V2_AUDIT.md` section S6.1 (81 widget test files coupled to old `lib/ui/` views).

| # | Old test file | What it asserts (one line) | New ui_v2 test file | Status |
|---:|---|---|---|---|
| 1 | `test/widget_test.dart` | Asserts `AestheticyApp` shell branding and `AudioInitErrorApp`/`LibraryInitErrorApp` error screens. | TBD | TODO |
| 2 | `test/app/fix5_lifecycle_tray_mini_test.dart` | Asserts startup fatal error screen, close-to-tray lifecycle, and `MiniPlayerView` close flow *(keep pure lifecycle unit tests)*. | TBD | TODO |
| 3 | `test/artist_merge_widget_test.dart` | Asserts artist merge dialog, `ArtistRulesSheet` unmerge, and `ArtistDetailView` no-split menu. | TBD | TODO |
| 4 | `test/audio_lab_test.dart` | Asserts `AudioLabScreen` queue rendering, tap-to-play, and EQ reset. | TBD | TODO |
| 5 | `test/features/collections/user_collections_fast_favorites_test.dart` | Asserts optimistic favorite toggle/revert in `FavoritesView`. | TBD | TODO |
| 6 | `test/features/integration/battery_effects_test.dart` | Asserts battery saver glass/blur/blob degradation in `FullScreenView`, `AmbientBackground`, `SettingsView` *(keep pure controller unit tests)*. | TBD | TODO |
| 7 | `test/features/integration/file_drop_test.dart` | Asserts file drop classification, folder confirm dialog, and `DropOverlay` inside `AestheticyApp` *(keep pure handler unit tests)*. | TBD | TODO |
| 8 | `test/features/integration/open_files_and_transient_test.dart` | Asserts transient track disabled actions/tooltips in player/queue/settings widgets *(keep pure handler unit tests)*. | TBD | TODO |
| 9 | `test/g1_duration_reproduction_test.dart` | Asserts `BottomNowPlayingBar`, `NowPlayingView`, and `FullScreenView` display updated duration. | TBD | TODO |
| 10 | `test/g2_album_display_artist_test.dart` | Asserts `AlbumsView` renders localized `displayArtist` labels. | TBD | TODO |
| 11 | `test/g3_volume_popup_test.dart` | Asserts volume popup closes on outside click and `Esc`. | `test/ui_v2/player_bar/v2_player_bar_test.dart` *(V2VolumePopup covered; old test kept until cutover)* | PARTIAL |
| 12 | `test/g5_volume_persistence_test.dart` | Asserts volume popup reads/persists volume and startup restores it. | `test/features/player_bar/player_bar_controller_test.dart`, `test/ui_v2/player_bar/v2_player_bar_test.dart` *(persistence covered; startup restore at P13)* | PARTIAL |
| 13 | `test/g6_cover_cache_startup_test.dart` | Asserts first-frame album cover rendering in `AlbumsView`. | TBD | TODO |
| 14 | `test/library_screen_test.dart` | Asserts empty-library prompt, Albums/Artists/Tracks switching, and search filtering in `AppShell`. | `test/features/welcome/welcome_controller_test.dart`, `test/ui_v2/screens/welcome/v2_welcome_screen_test.dart` *(empty-library Welcome prompt & Add-folder flow covered; Albums/Artists/Tracks views & search filtering pending; legacy test kept until cutover)* | PARTIAL |
| 15 | `test/library/album_identity_test.dart` | Asserts `AlbumIdentity` logic plus duplicate-title album rendering in `AlbumsView` *(keep pure unit tests)*. | TBD | TODO |
| 16 | `test/library/folder_availability_and_safety_test.dart` | Asserts folder availability safety valve plus unavailable-track dimming in `TrackTable` *(keep pure unit tests)*. | TBD | TODO |
| 17 | `test/library/folder_overlap_and_path_key_test.dart` | Asserts path overlap rejection plus `FolderManagementSheet` error UI *(keep pure unit tests)*. | TBD | TODO |
| 18 | `test/library/safe_read_only_mode_test.dart` | Asserts Safe Read-Only contract plus `AppShell` banner and disabled mutation UI *(keep pure repo tests)*. | TBD | TODO |
| 19 | `test/ui/audio_panels/audio_panels_view_test.dart` | Asserts `AudioPanelsView` responsive layout, RTL low-to-high EQ sliders, and keyboard band stepping. | `test/features/side_panel/side_panel_controllers_test.dart`, `test/ui_v2/side_panel/v2_side_panel_test.dart` *(compact EQ tab covered; full Audio Lab page & old test kept until cutover)* | PARTIAL |
| 20 | `test/ui/fix6_nav_and_ui_safety_test.dart` | Asserts album hydration, persistence error rate limiting, and UI safety across sheets/views. | TBD | TODO |
| 21 | `test/ui/fix6_seek_and_queue_indicator_test.dart` | Asserts drag-without-cascade seek in `BottomBarSeekBarLeaf` and `QueueRow` playing indicator. | TBD | TODO |
| 22 | `test/ui/gallery/design_gallery_test.dart` | Asserts `Ctrl+Shift+G` opens `DesignGalleryScreen` and quality selector updates `GlassScope`. | TBD | TODO |
| 23 | `test/ui/glass/glass_button_test.dart` | Asserts `GlassIconButton`/`GlassPillButton` semantics, disabled opacity, and hover/press states. | TBD | TODO |
| 24 | `test/ui/glass/glass_quality_everywhere_test.dart` | Asserts `BackdropFilter` caps and glass quality (`full`/`light`/`off`) across views. | TBD | TODO |
| 25 | `test/ui/glass/glass_test.dart` | Asserts `GlassBlurBudget` 6-slot cap and `GlassSurface` rendering. | TBD | TODO |
| 26 | `test/ui/home/home_view_test.dart` | Asserts `HomeView` greeting, hero, rotating row, and empty state in EN/AR. | `test/features/home/home_presentation_controller_test.dart`, `test/ui_v2/screens/home/v2_home_screen_test.dart` *(greeting, Continue listening / resume / stale / idle hero, rows, visibility toggles, skeletons/empty/error, RTL & keyboard covered; shell cutover pending; legacy test kept until cutover)* | PARTIAL |
| 27 | `test/ui/intro/intro_integration_test.dart` | Asserts `IntroOverlay` sits above `AppShell` and respects `showIntro`. | TBD | TODO |
| 28 | `test/ui/intro/intro_overlay_test.dart` | Asserts `IntroOverlay` lifecycle, zero blur, and click-to-skip fade. | TBD | TODO |
| 29 | `test/ui/intro/show_intro_setting_test.dart` | Asserts `showIntro` persistence and toggle in `SettingsView`. | TBD | TODO |
| 30 | `test/ui/library/albums_artist_chips_test.dart` | Asserts `AlbumsArtistChips` ordering, selection variant, and reset menu. | TBD | TODO |
| 31 | `test/ui/library/albums_view_test.dart` | Asserts `groupAlbumsByYear` and `AlbumsView` year-grouped rendering. | TBD | TODO |
| 32 | `test/ui/library/artist_detail_categories_test.dart` | Asserts `ArtistDetailView` release category sections and artist-switch reset. | TBD | TODO |
| 33 | `test/ui/library/artist_detail_view_test.dart` | Asserts `ArtistDetailView` section order, counts, and Show All expansion. | TBD | TODO |
| 34 | `test/ui/library/favorites_view_test.dart` | Asserts `FavoritesView` display, playback, live unfavorite removal, and LTR/RTL layout. | TBD | TODO |
| 35 | `test/ui/library/library_data_cache_test.dart` | Asserts cache loading/refresh plus first-frame cached paint in library views *(keep pure cache unit tests)*. | TBD | TODO |
| 36 | `test/ui/library/library_search_test.dart` | Asserts stale out-of-order search discarding in `AlbumsView`, `ArtistsView`, `TracksView`. | TBD | TODO |
| 37 | `test/ui/library/library_view_controls_test.dart` | Asserts `LibraryViewControls` allowed shapes per view and `libraryViewMode` migration. | TBD | TODO |
| 38 | `test/ui/library/playlist_detail_view_test.dart` | Asserts `PlaylistDetailView` header, playback with missing files, and LTR/RTL layout. | TBD | TODO |
| 39 | `test/ui/library/playlists_empty_import_test.dart` | Asserts empty-state Import M3U button in `PlaylistsView`. | TBD | TODO |
| 40 | `test/ui/library/playlists_view_test.dart` | Asserts `PlaylistsView` empty state, playlist creation, and LTR/RTL layout. | TBD | TODO |
| 41 | `test/ui/library/recently_played_view_test.dart` | Asserts `RecentlyPlayedView` list, playback, and LTR/RTL layout. | TBD | TODO |
| 42 | `test/ui/library/smart_playlists_ui_test.dart` | Asserts smart playlists section, editor sheet live preview, detail playback, and delete confirm. | TBD | TODO |
| 43 | `test/ui/library/sort_direction_test.dart` | Asserts `SortDirection`/`compareLocaleAware` plus `SortDirectionButton` toggling *(keep pure sort unit tests)*. | TBD | TODO |
| 44 | `test/ui/library/track_actions_menu_test.dart` | Asserts `TrackActionsMenuAnchor` open, Play/Play Next/Add to Queue, and Favorite toggle. | TBD | TODO |
| 45 | `test/ui/library_auto_refresh_test.dart` | Asserts scan-complete auto-refresh without placeholder flicker across library views and `AppShell`. | TBD | TODO |
| 46 | `test/ui/lyrics/lyrics_idle_highlight_test.dart` | Asserts seeking/clicking lines while paused updates highlight in `LyricsView` with zero active tickers. | `test/features/side_panel/side_panel_controllers_test.dart`, `test/ui_v2/side_panel/v2_side_panel_test.dart` *(panel ticker-off-while-paused & seek covered; old `LyricsView` stays until cutover)* | PARTIAL |
| 47 | `test/ui/lyrics/lyrics_unsynced_and_sweep_test.dart` | Asserts hover unsynced notice and soft word-fade sweep in `LyricsView`. | TBD | TODO |
| 48 | `test/ui/lyrics/lyrics_view_test.dart` | Asserts all lyrics states, line click seek, and reduce-motion ticker disable. | `test/features/side_panel/side_panel_controllers_test.dart`, `test/ui_v2/side_panel/v2_side_panel_test.dart` *(panel lyrics states/seek/auto-follow covered; duplicated scroll-pause in legacy `LyricsView` removed at cleanup)* | PARTIAL |
| 49 | `test/ui/mini_player/mini_player_view_test.dart` | Asserts wide (480x170) and square (340x440) layouts, RTL, and cover art caching. | TBD | TODO |
| 50 | `test/ui/now_playing/full_screen_double_click_test.dart` | Asserts double-click background play/pause without flash overlay in `FullScreenView`. | TBD | TODO |
| 51 | `test/ui/now_playing/full_screen_test.dart` | Asserts floating glass shapes toggle, reduce-motion ticker disable, and lifecycle pause/resume. | TBD | TODO |
| 52 | `test/ui/now_playing/metadata_link_test.dart` | Asserts `MetadataLink` hover/keyboard cursor and `MetadataNavHelper.openAlbum` navigation. | TBD | TODO |
| 53 | `test/ui/now_playing/now_playing_test.dart` | Asserts `NowPlayingView` upcoming track tap, clear upcoming, and repeat cycling. | TBD | TODO |
| 54 | `test/ui/now_playing/quality_badge_test.dart` | Asserts `AudioQualityBadge` tiers/tooltips and `BottomNowPlayingBar` responsive visibility. | `test/features/track_info/track_info_controller_test.dart`, `test/ui_v2/track_info/v2_track_info_popover_test.dart` *(player bar quality chip, tiers/tooltips & Track info popover covered; Now Playing pill & legacy test kept until cutover)* | PARTIAL |
| 55 | `test/ui/queue/queue_earlier_section_test.dart` | Asserts collapsed Earlier section and user-queued grouping in `QueueView`/`QueueContent`. | `test/features/side_panel/side_panel_controllers_test.dart`, `test/ui_v2/side_panel/v2_side_panel_test.dart` *(compact panel Earlier toggle covered; duplicated state in legacy `QueueContent` removed at cleanup)* | PARTIAL |
| 56 | `test/ui/queue/queue_view_s2_test.dart` | Asserts user-queued/context sections, duplicate rows, and `Alt+Up`/`Alt+Down` reorder. | TBD | TODO |
| 57 | `test/ui/queue/queue_view_test.dart` | Asserts queue groups, tap/double-click jump, and drag reorder. | `test/features/side_panel/side_panel_controllers_test.dart`, `test/ui_v2/side_panel/v2_side_panel_test.dart` *(panel queue reorder/remove/clear/jump covered; full Queue page & old `QueueContent` kept until cutover)* | PARTIAL |
| 58 | `test/ui/quick_search/quick_search_test.dart` | Asserts `Ctrl+K` overlay toggle, 120 ms debounce, and result section caps. | `test/features/search/quick_search_controller_test.dart`, `test/ui_v2/search/v2_search_overlay_test.dart` *(controller/debounce/grouping/overlay covered; old `QuickSearchOverlay` & shortcut wiring kept until cutover)* | PARTIAL |
| 59 | `test/ui/rtl_guard_test.dart` | Scans `lib/ui/` for physical padding/unmirrored icons and pumps all library/queue views in RTL at 1280x800. | TBD | TODO |
| 60 | `test/ui/settings/library_health_ui_test.dart` | Asserts library health statuses, rescan, remove-missing dialog, watch toggle, and pagination. | TBD | TODO |
| 61 | `test/ui/settings/settings_view_test.dart` | Asserts Settings sections, overflow at large `textScale`, live Arabic RTL switch, and numerals toggle. | TBD | TODO |
| 62 | `test/ui/settings/shortcuts_settings_ui_test.dart` | Asserts Settings -> Shortcuts recording, Esc cancel, Backspace clear, conflict dialog, and RTL key chips. | TBD | TODO |
| 63 | `test/ui/settings/updates_settings_ui_test.dart` | Asserts all `UpdateService` states in `SettingsUpdatesSection` and `UpdateAvailableBanner`. | TBD | TODO |
| 64 | `test/ui/shell/app_shell_test.dart` | Asserts LTR/RTL shell layout, compact sidebar persistence, and destination switching. | `test/ui_v2/shell/v2_shell_test.dart`, `test/features/shell/shell_controller_test.dart` *(shell/sidebar covered; library views pending)* | PARTIAL |
| 65 | `test/ui/shell/bottom_bar_equalizer_test.dart` | Asserts bottom bar EQ button navigation, tooltip, and semantics. | `test/ui_v2/player_bar/v2_player_bar_test.dart` *(EQ panel toggle covered; old test kept until cutover)* | PARTIAL |
| 66 | `test/ui/shell/bottom_bar_shuffle_repeat_test.dart` | Asserts symmetric transport order in LTR/RTL and shuffle/repeat sync across bottom bar and Now Playing. | `test/ui_v2/player_bar/v2_player_bar_test.dart`, `test/features/player_bar/player_bar_controller_test.dart` *(bar covered; Now Playing sync pending)* | PARTIAL |
| 67 | `test/ui/shell/custom_shortcuts_runtime_test.dart` | Asserts rebound single-key text-field guards, Glass button Space guard, and runtime dispatch across views. | TBD | TODO |
| 68 | `test/ui/shell/device_loss_notice_test.dart` | Asserts device-loss SnackBar, output device picker dialog, and `pauseOnDeviceLoss` setting toggle. | TBD | TODO |
| 69 | `test/ui/shell/full_screen_window_test.dart` | Asserts `AppShell` coordinates `setFullScreen(true/false)` and maximized restore on `F11`/`Esc`. | TBD | TODO |
| 70 | `test/ui/shell/global_shortcuts_test.dart` | Asserts global Space/arrow shortcuts across tabs and `EditableText` guard. | TBD | TODO |
| 71 | `test/ui/shell/seek_bar_resume_test.dart` | Asserts idle armed resume position display in `BottomNowPlayingBar` and `NowPlayingView`. | TBD | TODO |
| 72 | `test/ui/shell/side_panel_s1_test.dart` | Asserts `SidePanelController` persistence/width math plus `AppShell` side panel integration *(keep pure controller tests)*. | `test/features/shell/shell_controller_test.dart`, `test/ui_v2/shell/v2_shell_test.dart`, `test/ui_v2/side_panel/v2_side_panel_test.dart` *(controller/slot/panel contents covered; old test kept until cutover)* | PARTIAL |
| 73 | `test/ui/shell/side_panel_s2_test.dart` | Asserts side panel toggle buttons, `Ctrl+Shift+Q`/`L` shortcuts, header actions, and RTL. | `test/ui_v2/side_panel/v2_side_panel_test.dart` *(tabs, Expand, Close, RTL covered; shortcuts wired at cutover)* | PARTIAL |
| 74 | `test/ui/shell/volume_wheel_region_test.dart` | Asserts discrete wheel notches and trackpad scroll accumulation in `VolumeWheelRegion`. | TBD | TODO |
| 75 | `test/ui/stats/stats_view_test.dart` | Asserts stats painters and `StatsView` shell widget behavior. | TBD | TODO |
| 76 | `test/ui/stop_after_current_ui_test.dart` | Asserts stop-after-current indicators/menus/shortcut across player views and legacy tag repair toggle. | TBD | TODO |
| 77 | `test/ui/theme/dither_noise_test.dart` | Asserts dither tile math plus `DitherOverlay` visibility across glass quality modes *(keep pure math unit tests)*. | TBD | TODO |
| 78 | `test/ui/theme/interactive_cursor_test.dart` | Asserts hover mouse cursors on buttons, sidebar tiles, track rows, and metadata links. | TBD | TODO |
| 79 | `test/ui/transport_direction_test.dart` | Asserts direction-neutral (`prev < play < next`) transport controls and seek bar under RTL. | `test/ui_v2/player_bar/v2_player_bar_test.dart` *(player bar covered; mini/fullscreen pending)* | PARTIAL |
| 80 | `test/ui/wrapped/wrapped_export_test.dart` | Asserts 1080x1350 PNG export rendering, atomic write, overwrite confirm, and `ErrorPresenter` errors. | TBD | TODO |
| 81 | `test/ui/wrapped/wrapped_view_test.dart` | Asserts `WrappedView` 8-card paging, EN/AR RTL layout, and below-20-plays empty state. | TBD | TODO |
