import 'dart:async';

import 'package:flutter/material.dart';

import '../../audio/audio_models.dart';
import '../../audio/fake_audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../../audio/playback_queue.dart';
import '../../features/library/tracks/tracks_models.dart';
import '../../features/lyrics/lyrics_controller.dart';
import '../../features/player_bar/player_bar_controller.dart';
import '../../features/search/quick_search_controller.dart';
import '../../features/shell/shell_controller.dart';
import '../../features/shell/shell_destination.dart';
import '../../features/side_panel/eq_panel_controller.dart';
import '../../features/side_panel/lyrics_panel_controller.dart';
import '../../features/side_panel/queue_panel_controller.dart';
import '../../features/track_info/track_info_controller.dart';
import '../../features/window_chrome/fake_window_chrome.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/text_normalizer.dart';
import '../../ui/audio_panels/eq_controller.dart';
import '../../ui/glass/glass_quality.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/settings/app_settings.dart';
import '../../ui/settings/settings_scope.dart';
import '../components/v2_button.dart';
import '../components/v2_inputs.dart';
import '../components/v2_surface.dart';
import '../player_bar/v2_player_bar.dart';
import '../search/v2_search_overlay.dart';
import '../shell/title_bar/v2_title_bar.dart';
import '../shell/v2_shell.dart';
import '../side_panel/v2_side_panel.dart';
import '../theme/v2_theme_builder.dart';
import '../theme/v2_theme_extension.dart';
import '../theme/v2_theme_id.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../track_info/v2_track_info_popover.dart';
import 'gallery_fakes.dart';
import 'v2_albums_gallery_preview.dart';
import 'v2_artists_gallery_preview.dart';
import 'v2_gallery_host.dart';
import 'v2_home_gallery_preview.dart';
import 'v2_tracks_gallery_preview.dart';
import 'v2_welcome_gallery_preview.dart';

/// Preview screen hosted inside [V2ShellGallery] when `ShellDestination.home`
/// is selected.
enum V2GalleryHomeMode {
  /// First-run / empty-library [V2WelcomeScreen] preview (P6).
  welcome,

  /// Populated [V2HomeScreen] preview (P7).
  home,
}

/// Gallery page hosting [V2Shell] with [V2TitleBar] driven by
/// [FakeWindowChrome], plus interactive controls for destination switching,
/// compact sidebar toggle, docked side-panel toggle, fullscreen/focus toggles,
/// RTL switching, and theme switching.
///
/// Gated by [V2GalleryHost] (enabled in release builds only from the
/// standalone `lib/main_v2_gallery.dart` entry point, or in debug/test runs)
/// and never referenced from production application entry points.
class V2ShellGallery extends StatefulWidget {
  /// Initial theme displayed in the gallery.
  final V2ThemeId initialTheme;

  /// Initial language (`'en'` or `'ar'`).
  final String initialLanguage;

  /// Optional external [ShellController] for testing.
  final ShellController? controller;

  /// Optional external [FakeWindowChrome] for testing.
  final FakeWindowChrome? chrome;

  /// Initial preview rendered inside `ShellDestination.home`.
  final V2GalleryHomeMode initialHomeMode;

  /// Creates a [V2ShellGallery].
  const V2ShellGallery({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.initialLanguage = 'en',
    this.controller,
    this.chrome,
    this.initialHomeMode = V2GalleryHomeMode.welcome,
  });

  @override
  State<V2ShellGallery> createState() => _V2ShellGalleryState();
}

class _V2ShellGalleryState extends State<V2ShellGallery> {
  late V2ThemeId _themeId;
  late String _language;
  late ShellController _controller;
  late FakeWindowChrome _chrome;
  late _GalleryTrackInfoEngine _engine;
  late PlaybackController _playback;
  late PlayerBarController _playerBarController;
  late GallerySettingsStore _gallerySettings;
  late LyricsController _lyricsController;
  late GalleryEqStore _eqStore;
  late EqController _eqController;
  late QueuePanelController _queuePanelController;
  late LyricsPanelController _lyricsPanelController;
  late EqPanelController _eqPanelController;
  late QuickSearchController _searchController;
  late TrackInfoController _trackInfoController;
  final FocusNode _qualityChipFocusNode = FocusNode(
    debugLabel: 'GalleryQualityChip',
  );
  bool _trackInfoOpen = false;
  bool _galleryTrackMissing = false;
  late V2GalleryHomeMode _homeMode;
  bool _ownsController = false;
  bool _ownsChrome = false;

  static const List<ShellDestination> _quickDestinations = [
    ShellDestination.home,
    ShellDestination.albums,
    ShellDestination.artists,
    ShellDestination.tracks,
    ShellDestination.playlists,
    ShellDestination.favorites,
    ShellDestination.stats,
    ShellDestination.settings,
  ];

  @override
  void initState() {
    super.initState();
    _themeId = widget.initialTheme;
    _language = widget.initialLanguage;
    _homeMode = widget.initialHomeMode;
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = ShellController();
      _ownsController = true;
    }
    if (widget.chrome != null) {
      _chrome = widget.chrome!;
    } else {
      _chrome = FakeWindowChrome();
      _ownsChrome = true;
    }
    _engine = _GalleryTrackInfoEngine();
    _playback = PlaybackController(engine: _engine, queue: PlaybackQueue());
    _playerBarController = PlayerBarController(
      playbackController: _playback,
      isTrackUnavailable: (_) => _galleryTrackMissing,
      onEnterMiniPlayer: () {},
      onOpenFullScreen: _chrome.toggleFullScreen,
    );
    _gallerySettings = GallerySettingsStore(
      initialSettings: AppSettings(
        language: _language,
        arabicNumerals: _language == 'ar',
      ),
    );
    _lyricsController = LyricsController(
      playbackController: _playback,
      repository: GalleryLyricsRepository(),
      settingsStore: _gallerySettings,
      offsetStore: GalleryLyricsOffsetStore(),
    );
    _eqStore = GalleryEqStore();
    _eqController = EqController(engine: _engine, store: _eqStore);
    _queuePanelController = QueuePanelController(playbackController: _playback);
    _lyricsPanelController = LyricsPanelController(
      lyricsController: _lyricsController,
      playbackController: _playback,
      settingsStore: _gallerySettings,
    );
    _eqPanelController = EqPanelController(
      eqController: _eqController,
      settingsStore: _gallerySettings,
    );
    _searchController = QuickSearchController(
      repository: _GallerySearchRepository(),
      playbackController: _playback,
      shellController: _controller,
    );
    _trackInfoController = TrackInfoController(
      playbackController: _playback,
      eqController: _eqController,
      trackLookup: _GallerySearchRepository.findByUri,
      isTrackUnavailable: (_) => _galleryTrackMissing,
    );
    unawaited(_initDemoPlayback());
  }

  @override
  void didUpdateWidget(covariant V2ShellGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTheme != widget.initialTheme) {
      _themeId = widget.initialTheme;
    }
    if (oldWidget.initialLanguage != widget.initialLanguage) {
      _language = widget.initialLanguage;
      _gallerySettings.update(
        (s) => s.copyWith(
          language: _language,
          arabicNumerals: _language == 'ar',
        ),
      );
    }
  }

  void _setLanguage(String next) {
    if (_language == next) return;
    setState(() => _language = next);
    _gallerySettings.update(
      (s) => s.copyWith(
        language: next,
        arabicNumerals: next == 'ar',
      ),
    );
  }

  Future<void> _initDemoPlayback() async {
    await _engine.init();
    await _playback.init();
    _engine.fakeDuration = const Duration(minutes: 4, seconds: 12);
    _engine.simulateDevices(const [
      AudioDevice.auto,
      AudioDevice(id: 'gallery-speakers', name: 'Speakers (Realtek)'),
    ]);
    await _engine.selectDevice('gallery-speakers');
    await _engine.setExclusiveMode(true);
    await _eqController.applyPreset('vocal');
    await _eqController.setEnabled(true);
    await _playback.playQueue(const [
      AudioSource(
        'gallery://slow_tide.flac',
        extras: {
          'title': 'Slow Tide',
          'artist': 'Lena Marwan',
          'album': 'Salt & Cedar',
          'year': '2023',
        },
      ),
    ]);
    _engine.emitStreamInfo(
      const AudioStreamInfo(
        codec: 'flac',
        container: 'flac',
        sampleRate: 96000,
        bitDepth: 24,
        channels: 2,
        bitrateKbps: 2304,
        isLossless: true,
      ),
    );
    _trackInfoController.refresh();
  }

  @override
  void dispose() {
    _qualityChipFocusNode.dispose();
    _trackInfoController.dispose();
    _searchController.dispose();
    _queuePanelController.dispose();
    _lyricsPanelController.dispose();
    _eqPanelController.dispose();
    _eqController.dispose();
    _eqStore.dispose();
    _lyricsController.dispose();
    _gallerySettings.dispose();
    _playerBarController.dispose();
    unawaited(_playback.dispose());
    unawaited(_engine.dispose());
    if (_ownsController) {
      _controller.dispose();
    }
    if (_ownsChrome) {
      _chrome.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) {
      return const SizedBox.shrink();
    }

    final isArabic = _language == 'ar';
    final theme = buildV2Theme(
      themeId: _themeId,
      language: _language,
      hue: _themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
    );

    return Theme(
      data: theme,
      child: SettingsScope(
        store: _gallerySettings,
        child: Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: GlassScope(
            controller: GlassController(quality: GlassQuality.light),
            child: Builder(
              builder: (context) {
                return ListenableBuilder(
                  listenable: Listenable.merge([
                    _controller,
                    _chrome.isFullScreen,
                    _chrome.isFocused,
                    _chrome.isMaximized,
                  ]),
                  builder: (context, _) {
                    return Stack(
                      children: [
                        V2Shell(
                          controller: _controller,
                          isFullScreen: _chrome.isFullScreen,
                          titleBar: V2TitleBar(
                            chrome: _chrome,
                            canGoBack: _controller.canGoBack,
                            canGoForward: _controller.canGoForward,
                            onBack: _controller.goBack,
                            onForward: _controller.goForward,
                            onSearchTap: _controller.toggleSearch,
                          ),
                          playerBar: V2PlayerBar(
                            controller: _playerBarController,
                            shellController: _controller,
                            qualityChipFocusNode: _qualityChipFocusNode,
                            onQualityTap: () => setState(
                              () => _trackInfoOpen = !_trackInfoOpen,
                            ),
                          ),
                          sidePanel: V2SidePanel(
                            shellController: _controller,
                            queueController: _queuePanelController,
                            lyricsController: _lyricsPanelController,
                            eqController: _eqPanelController,
                          ),
                          destinationBuilders: {
                            for (final dest in ShellDestination.values)
                              dest: (ctx) =>
                                  _buildDestinationPreview(ctx, dest),
                          },
                        ),
                        V2TrackInfoOverlay(
                          isOpen: _trackInfoOpen,
                          controller: _trackInfoController,
                          sidebarCompact: _controller.sidebarCompact,
                          anchorFocusNode: _qualityChipFocusNode,
                          onClose: () =>
                              setState(() => _trackInfoOpen = false),
                        ),
                        V2SearchOverlay(
                          shellController: _controller,
                          controller: _searchController,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDebugControls(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final langEn = context.t('shell.langEn');
    final langAr = context.t('shell.langAr');

    return V2Surface(
      kind: V2SurfaceKind.matte,
      elevation: V2SurfaceElevation.e1,
      borderRadius: V2Radius.md,
      backgroundColor: tokens.surface1,
      borderColor: tokens.borderSubtle,
      borderWidth: 1.0,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Wrap(
        spacing: V2Space.s2,
        runSpacing: V2Space.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          V2Dropdown<ShellDestination>(
            key: const Key('v2_shell_gallery_destination'),
            width: 150.0,
            value: _quickDestinations.contains(_controller.current)
                ? _controller.current
                : ShellDestination.home,
            semanticLabel: context.t('nav.library'),
            items: [
              for (final dest in _quickDestinations)
                V2DropdownItem(
                  value: dest,
                  label: V2Shell.labelForDestination(context, dest),
                ),
            ],
            onChanged: _controller.navigateTo,
          ),
          V2Button(
            key: const Key('v2_shell_gallery_compact_toggle'),
            label: context.t('sidebar.toggleTooltip'),
            variant: _controller.sidebarCompact
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: _controller.toggleSidebarCompact,
          ),
          V2Button(
            key: const Key('v2_shell_gallery_panel_toggle'),
            label: context.t('sidePanel.panelLabel'),
            variant: _controller.sidePanelOpen
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: () => _controller.toggleSidePanelTab(
              _controller.sidePanelTab,
            ),
          ),
          V2Button(
            key: const Key('v2_shell_gallery_fullscreen_toggle'),
            label: context.t('titleBar.fullScreenToggle'),
            variant: _chrome.isFullScreen.value
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: _chrome.toggleFullScreen,
          ),
          V2Button(
            key: const Key('v2_shell_gallery_focus_toggle'),
            label: context.t('titleBar.focusToggle'),
            variant: _chrome.isFocused.value
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: () => _chrome.setFocused(!_chrome.isFocused.value),
          ),
          V2Button(
            key: const Key('v2_shell_gallery_track_info_toggle'),
            label: context.t('trackInfo.title'),
            variant: _trackInfoOpen
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: () => setState(() => _trackInfoOpen = !_trackInfoOpen),
          ),
          V2Button(
            key: const Key('v2_shell_gallery_track_info_missing_toggle'),
            label: context.t('playerBar.missingFile'),
            variant: _galleryTrackMissing
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: () {
              setState(() => _galleryTrackMissing = !_galleryTrackMissing);
              _trackInfoController.refresh();
            },
          ),
          V2SegmentedControl<V2GalleryHomeMode>(
            key: const Key('v2_shell_gallery_home_mode_toggle'),
            value: _homeMode,
            semanticLabel: context.t('nav.home'),
            options: [
              V2SegmentedOption(
                value: V2GalleryHomeMode.welcome,
                label: context.t('home.galleryModeWelcome'),
              ),
              V2SegmentedOption(
                value: V2GalleryHomeMode.home,
                label: context.t('home.galleryModeHome'),
              ),
            ],
            onChanged: (next) {
              setState(() => _homeMode = next);
              _controller.navigateTo(ShellDestination.home);
            },
          ),
          V2SegmentedControl<String>(
            key: const Key('v2_shell_gallery_rtl_toggle'),
            value: _language,
            semanticLabel: context.t('settings.interfaceLanguage'),
            options: [
              V2SegmentedOption(value: 'en', label: langEn),
              V2SegmentedOption(value: 'ar', label: langAr),
            ],
            onChanged: _setLanguage,
          ),
          V2SegmentedControl<V2ThemeId>(
            key: const Key('v2_shell_gallery_theme_switcher'),
            value: _themeId,
            semanticLabel: context.t('settings.appearance.theme'),
            options: [
              for (final id in V2ThemeId.values)
                V2SegmentedOption(
                  value: id,
                  label: context.t(id.nameKey),
                ),
            ],
            onChanged: (next) => setState(() => _themeId = next),
          ),
        ],
      ),
    );
  }

  Widget _buildDestinationPreview(
    BuildContext context,
    ShellDestination destination,
  ) {
    final tokens = V2ThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDebugControls(context),
        const SizedBox(height: V2Space.s4),
        Expanded(
          child: destination == ShellDestination.home
              ? (_homeMode == V2GalleryHomeMode.home
                  ? V2HomeGalleryPreview(
                      language: _language,
                      onNavigate: _controller.navigateTo,
                    )
                  : const V2WelcomeGalleryPreview())
              : destination == ShellDestination.tracks
                  ? V2TracksGalleryPreview(
                      key: const Key('v2_shell_tracks_preview'),
                      mode: TracksScreenMode.libraryTracks,
                      language: _language,
                      playbackController: _playback,
                    )
                  : destination == ShellDestination.favorites
                      ? V2TracksGalleryPreview(
                          key: const Key('v2_shell_favourites_preview'),
                          mode: TracksScreenMode.favourites,
                          language: _language,
                          playbackController: _playback,
                        )
                      : destination == ShellDestination.albums
                          ? V2AlbumsGalleryPreview(
                              key: const Key('v2_shell_albums_preview'),
                              language: _language,
                              shellController: _controller,
                              embeddedInShell: true,
                            )
                          : destination == ShellDestination.albumDetail
                              ? V2AlbumDetailGalleryPreview(
                                  key: const Key(
                                    'v2_shell_album_detail_preview',
                                  ),
                                  language: _language,
                                  initialAlbum: _controller.selectedAlbum,
                                  shellController: _controller,
                                  embeddedInShell: true,
                                )
                              : destination == ShellDestination.artists
                                  ? V2ArtistsGalleryPreview(
                                      key: const Key('v2_shell_artists_preview'),
                                      language: _language,
                                      shellController: _controller,
                                      embeddedInShell: true,
                                    )
                                  : destination == ShellDestination.artistDetail
                                      ? V2ArtistDetailGalleryPreview(
                                          key: const Key(
                                            'v2_shell_artist_detail_preview',
                                          ),
                                          language: _language,
                                          initialArtist:
                                              _controller.selectedArtist,
                                          shellController: _controller,
                                          embeddedInShell: true,
                                        )
                                      : V2Surface(
                  kind: V2SurfaceKind.matte,
                  elevation: V2SurfaceElevation.e1,
                  borderRadius: V2Radius.md,
                  backgroundColor: tokens.surface1,
                  borderColor: tokens.borderSubtle,
                  borderWidth: 1.0,
                  padding: const EdgeInsetsDirectional.all(V2Space.s6),
                  child: Center(
                    child: Text(
                      V2Shell.labelForDestination(context, destination),
                      style: tokens.typography.headline.copyWith(
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _GalleryTrackInfoEngine extends FakeAudioEngine {
  final _galleryStreamCtrl = StreamController<AudioStreamInfo?>.broadcast();
  AudioStreamInfo? _overrideInfo;

  @override
  Stream<AudioStreamInfo?> get streamInfoStream => _galleryStreamCtrl.stream;

  @override
  AudioStreamInfo? get currentStreamInfo =>
      _overrideInfo ?? super.currentStreamInfo;

  void emitStreamInfo(AudioStreamInfo? info) {
    _overrideInfo = info;
    _galleryStreamCtrl.add(info);
  }

  @override
  Future<void> dispose() async {
    await _galleryStreamCtrl.close();
    await super.dispose();
  }
}

class _GallerySearchRepository implements LibraryRepository {
  static final List<Track> _tracks = [
    Track(
      path: 'gallery://slow_tide.flac',
      folderId: 1,
      sizeBytes: 40055603,
      mtimeMs: 1000,
      year: 2023,
      addedAt: DateTime.utc(2026, 1, 1),
      title: 'Slow Tide',
      artist: 'Lena Marwan',
      album: 'Salt & Cedar',
      albumArtist: 'Lena Marwan',
      durationMs: 252000,
    ),
    Track(
      path: 'gallery://cairo_nights.flac',
      folderId: 1,
      sizeBytes: 28416000,
      mtimeMs: 1000,
      year: 1964,
      addedAt: DateTime.utc(2026, 1, 2),
      title: 'ليالي القاهرة',
      artist: 'أم كلثوم',
      album: 'كلاسيكيات',
      albumArtist: 'أم كلثوم',
      durationMs: 310000,
    ),
  ];

  static Track? findByUri(String uri) {
    for (final track in _tracks) {
      if (track.path == uri) return track;
    }
    return null;
  }

  @override
  Future<List<ArtistSummary>> searchArtists(
    String query, {
    int? limit,
  }) async {
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final artists = [
      const ArtistSummary(name: 'Lena Marwan', albumCount: 2, trackCount: 8),
      const ArtistSummary(name: 'أم كلثوم', albumCount: 3, trackCount: 12),
    ];
    final matches = artists.where(
      (a) => TextNormalizer.normalizeForSearch(a.name).contains(q),
    );
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(
    String query, {
    int? limit,
  }) async {
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final albums = [
      const AlbumSummary(
        album: 'Salt & Cedar',
        albumArtist: 'Lena Marwan',
        trackCount: 8,
      ),
      const AlbumSummary(
        album: 'كلاسيكيات',
        albumArtist: 'أم كلثوم',
        trackCount: 12,
      ),
    ];
    final matches = albums.where(
      (al) =>
          TextNormalizer.normalizeForSearch(al.album).contains(q) ||
          TextNormalizer.normalizeForSearch(al.albumArtist).contains(q),
    );
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  @override
  Future<List<Track>> search(String query) async {
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    return _tracks
        .where(
          (t) =>
              TextNormalizer.normalizeForSearch(t.title ?? '').contains(q) ||
              TextNormalizer.normalizeForSearch(t.artist ?? '').contains(q) ||
              TextNormalizer.normalizeForSearch(t.album ?? '').contains(q),
        )
        .toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
