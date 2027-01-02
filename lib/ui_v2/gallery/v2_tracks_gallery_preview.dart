import 'dart:async';

import 'package:flutter/material.dart';

import '../../audio/fake_audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../../audio/playback_queue.dart';
import '../../features/collections/user_collections.dart';
import '../../features/library/tracks/favourites_controller.dart';
import '../../features/library/tracks/tracks_controller.dart';
import '../../features/library/tracks/tracks_models.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/text_normalizer.dart';
import '../../library/user_data_access_mode.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/library/library_data_cache.dart';
import '../../ui/settings/app_settings.dart';
import '../../ui/settings/settings_scope.dart';
import '../components/v2_inputs.dart';
import '../screens/library/v2_favourites_screen.dart';
import '../screens/library/v2_tracks_screen.dart';
import '../theme/v2_theme_builder.dart';
import '../theme/v2_theme_id.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'gallery_fakes.dart';
import 'v2_gallery_host.dart';

/// State presets for previewing [V2TracksScreen] and [V2FavouritesScreen] in
/// the standalone gallery.
enum V2TracksGalleryState {
  /// Standard populated list with mixed EN/AR tracks and one unavailable row.
  loaded,

  /// Stress-test virtualisation with 10,000 fake rows.
  large10k,

  /// Initial loading skeleton state.
  loading,

  /// Empty list state.
  empty,

  /// Load error state (Tracks mode).
  error,
}

/// Standalone / shell gallery preview widget hosting either [V2TracksScreen]
/// or [V2FavouritesScreen] over pure in-memory fakes (zero disk/DB/audio I/O).
class V2TracksGalleryPreview extends StatefulWidget {
  /// Screen mode (`libraryTracks` or `favourites`).
  final TracksScreenMode mode;

  /// Active theme when hosted directly from `gallery_registry.dart`.
  final V2ThemeId? initialTheme;

  /// Active interface language (`'en'` or `'ar'`).
  final String language;

  /// Optional external [PlaybackController] (used inside `V2ShellGallery` so
  /// playing a track updates the shell's floating player bar live).
  final PlaybackController? playbackController;

  /// Optional initial preview state.
  final V2TracksGalleryState initialState;

  /// Creates a [V2TracksGalleryPreview].
  const V2TracksGalleryPreview({
    super.key,
    required this.mode,
    this.initialTheme,
    required this.language,
    this.playbackController,
    this.initialState = V2TracksGalleryState.loaded,
  });

  @override
  State<V2TracksGalleryPreview> createState() => _V2TracksGalleryPreviewState();
}

class _V2TracksGalleryPreviewState extends State<V2TracksGalleryPreview> {
  static final DateTime _baseDate = DateTime.utc(2026, 11, 1);

  late _GalleryTracksRepo _repo;
  FakeAudioEngine? _ownedEngine;
  PlaybackController? _ownedPlayback;
  late LibraryDataCache _cache;
  late GallerySettingsStore _settingsStore;
  late UserCollections _collections;
  TracksController? _tracksController;
  FavouritesController? _favouritesController;
  late V2TracksGalleryState _previewState;

  PlaybackController get _playback =>
      widget.playbackController ?? _ownedPlayback!;

  @override
  void initState() {
    super.initState();
    _previewState = widget.initialState;
    _repo = _GalleryTracksRepo(initialTracks: _sampleTracks());
    if (widget.playbackController == null) {
      _ownedEngine = FakeAudioEngine();
      _ownedPlayback = PlaybackController(
        engine: _ownedEngine!,
        queue: PlaybackQueue(),
      );
    }
    _cache = LibraryDataCache(repository: _repo);
    _settingsStore = GallerySettingsStore(
      initialSettings: AppSettings(
        language: widget.language,
        arabicNumerals: widget.language == 'ar',
      ),
    );
    _collections = UserCollections(repository: _repo);
    _rebuildControllers();
    unawaited(_initDemo());
  }

  @override
  void didUpdateWidget(covariant V2TracksGalleryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.language != widget.language) {
      _settingsStore.update(
        (s) => s.copyWith(
          language: widget.language,
          arabicNumerals: widget.language == 'ar',
        ),
      );
    }
  }

  Future<void> _initDemo() async {
    if (_ownedEngine != null) {
      await _ownedEngine!.init();
      await _ownedPlayback!.init();
    }
    await _collections.init();
    await _applyPreviewState(_previewState);
  }

  void _rebuildControllers({bool autoLoad = false}) {
    _tracksController?.dispose();
    _favouritesController?.dispose();
    _tracksController = null;
    _favouritesController = null;

    if (widget.mode == TracksScreenMode.favourites) {
      _favouritesController = FavouritesController(
        repository: _repo,
        collections: _collections,
        playbackController: _playback,
        settingsStore: _settingsStore,
        dataCache: _cache,
        isTrackUnavailable: (t) => t.folderId == 99,
      );
    } else {
      _tracksController = TracksController(
        repository: _repo,
        playbackController: _playback,
        settingsStore: _settingsStore,
        collections: _collections,
        dataCache: _cache,
        isTrackUnavailable: (t) => t.folderId == 99,
        autoLoad: autoLoad,
      );
    }
  }

  Future<void> _applyPreviewState(V2TracksGalleryState next) async {
    setState(() => _previewState = next);

    if (widget.mode == TracksScreenMode.favourites) {
      _repo.failLoads = false;
      switch (next) {
        case V2TracksGalleryState.loaded:
          _repo.setFavorites(_sampleTracks().take(6).toList());
          await _collections.refresh();
        case V2TracksGalleryState.large10k:
          _repo.setFavorites(_generate10kTracks());
          await _collections.refresh();
        case V2TracksGalleryState.empty:
        case V2TracksGalleryState.loading:
        case V2TracksGalleryState.error:
          _repo.setFavorites(const []);
          await _collections.refresh();
      }
      return;
    }

    switch (next) {
      case V2TracksGalleryState.loaded:
        _repo.failLoads = false;
        _repo.tracks = _sampleTracks();
        _cache.seed(tracks: _repo.tracks);
        await _tracksController?.load();
      case V2TracksGalleryState.large10k:
        _repo.failLoads = false;
        _repo.tracks = _generate10kTracks();
        _cache.seed(tracks: _repo.tracks);
        await _tracksController?.load();
      case V2TracksGalleryState.empty:
        _repo.failLoads = false;
        _repo.tracks = const [];
        _cache.seed(tracks: const []);
        await _tracksController?.load();
      case V2TracksGalleryState.loading:
        _repo.failLoads = false;
        _repo.tracks = const [];
        _rebuildControllers(autoLoad: false);
        // Re-create a fresh controller with a pending completer so it stays loading.
        _tracksController?.dispose();
        final pendingRepo = _PendingGalleryTracksRepo();
        _tracksController = TracksController(
          repository: pendingRepo,
          playbackController: _playback,
          settingsStore: _settingsStore,
          collections: _collections,
          autoLoad: true,
        );
        setState(() {});
      case V2TracksGalleryState.error:
        _repo.failLoads = true;
        _repo.tracks = const [];
        _tracksController?.dispose();
        _tracksController = TracksController(
          repository: _repo,
          playbackController: _playback,
          settingsStore: _settingsStore,
          collections: _collections,
          autoLoad: false,
        );
        setState(() {});
        await _tracksController?.load();
    }
  }

  static List<Track> _sampleTracks() {
    return [
      Track(
        id: 1,
        folderId: 1,
        path: 'gallery://slow_tide.flac',
        title: 'Slow Tide',
        artist: 'Lena Marwan',
        album: 'Slow Tide',
        durationMs: 222000,
        mtimeMs: 1000,
        sizeBytes: 31000000,
        addedAt: _baseDate.subtract(const Duration(days: 2)),
      ),
      Track(
        id: 2,
        folderId: 1,
        path: 'gallery://salt_on_the_glass.flac',
        title: 'Salt on the Glass',
        artist: 'Lena Marwan',
        album: 'Salt & Cedar',
        durationMs: 245000,
        mtimeMs: 1000,
        sizeBytes: 34000000,
        addedAt: _baseDate.subtract(const Duration(days: 2)),
      ),
      Track(
        id: 3,
        folderId: 1,
        path: 'gallery://paper_sun.flac',
        title: 'Paper Sun',
        artist: 'Sami Rahal',
        album: 'Paper Sun',
        durationMs: 245000,
        mtimeMs: 1000,
        sizeBytes: 29000000,
        addedAt: _baseDate.subtract(const Duration(days: 7)),
      ),
      Track(
        id: 4,
        folderId: 1,
        path: 'gallery://cairo_nights.flac',
        title: 'ليالي القاهرة',
        artist: 'أم كلثوم',
        album: 'كلاسيكيات',
        durationMs: 310000,
        mtimeMs: 1000,
        sizeBytes: 42000000,
        addedAt: _baseDate.subtract(const Duration(days: 10)),
      ),
      Track(
        id: 5,
        folderId: 1,
        path: 'gallery://quiet_gardens.flac',
        title: 'Quiet Gardens',
        artist: 'Elias & Noor',
        album: 'Quiet Gardens',
        durationMs: 311000,
        mtimeMs: 1000,
        sizeBytes: 36000000,
        addedAt: _baseDate.subtract(const Duration(days: 12)),
      ),
      Track(
        id: 6,
        folderId: 1,
        path: 'gallery://night_ferries.flac',
        title: 'Night Ferries',
        artist: 'Okoro Quartet',
        album: 'Night Ferries',
        durationMs: 238000,
        mtimeMs: 1000,
        sizeBytes: 28000000,
        addedAt: _baseDate.subtract(const Duration(days: 14)),
      ),
      Track(
        id: 7,
        folderId: 99,
        path: 'gallery://offline_drive_track.flac',
        title: 'Amber Hours (Offline Drive)',
        artist: 'Dahab',
        album: 'Amber Hours',
        durationMs: 260000,
        mtimeMs: 1000,
        sizeBytes: 32000000,
        addedAt: _baseDate.subtract(const Duration(days: 21)),
      ),
    ];
  }

  static List<Track> _generate10kTracks() {
    return List<Track>.generate(
      10000,
      (i) => Track(
        id: i + 1,
        folderId: 1,
        path: 'gallery://bulk_$i.flac',
        title: 'Track ${(i + 1).toString().padLeft(5, '0')}',
        artist: 'Artist ${(i % 120) + 1}',
        album: 'Album ${(i % 300) + 1}',
        durationMs: 180000 + (i % 90) * 1000,
        mtimeMs: 1000,
        sizeBytes: 24000000,
        addedAt: _baseDate.subtract(Duration(minutes: i)),
      ),
      growable: false,
    );
  }

  @override
  void dispose() {
    _tracksController?.dispose();
    _favouritesController?.dispose();
    _collections.dispose();
    _cache.dispose();
    _settingsStore.dispose();
    if (_ownedPlayback != null) {
      unawaited(_ownedPlayback!.dispose());
    }
    if (_ownedEngine != null) {
      unawaited(_ownedEngine!.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) {
      return const SizedBox.shrink();
    }

    final states = widget.mode == TracksScreenMode.favourites
        ? const [
            V2TracksGalleryState.loaded,
            V2TracksGalleryState.large10k,
            V2TracksGalleryState.empty,
          ]
        : V2TracksGalleryState.values;

    String labelForState(BuildContext ctx, V2TracksGalleryState s) {
      return switch (s) {
        V2TracksGalleryState.loaded => ctx.t('tracks.galleryStateLoaded'),
        V2TracksGalleryState.large10k => ctx.t('tracks.galleryStateLarge'),
        V2TracksGalleryState.loading => ctx.t('tracks.galleryStateLoading'),
        V2TracksGalleryState.empty => ctx.t('tracks.galleryStateEmpty'),
        V2TracksGalleryState.error => ctx.t('tracks.galleryStateError'),
      };
    }

    Widget content = Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: V2SegmentedControl<V2TracksGalleryState>(
              key: Key(
                widget.mode == TracksScreenMode.favourites
                    ? 'v2_favourites_gallery_state_switcher'
                    : 'v2_tracks_gallery_state_switcher',
              ),
              value: _previewState,
              semanticLabel: context.t(
                widget.mode == TracksScreenMode.favourites
                    ? 'nav.favorites'
                    : 'nav.tracks',
              ),
              options: [
                for (final s in states)
                  V2SegmentedOption(
                    value: s,
                    label: labelForState(context, s),
                  ),
              ],
              onChanged: (next) => unawaited(_applyPreviewState(next)),
            ),
          ),
          Expanded(
            child: widget.mode == TracksScreenMode.favourites
                ? V2FavouritesScreen(controller: _favouritesController!)
                : V2TracksScreen(controller: _tracksController!),
          ),
        ],
      ),
    );

    if (widget.initialTheme != null) {
      final theme = buildV2Theme(
        themeId: widget.initialTheme!,
        language: widget.language,
        hue: widget.initialTheme!.isDynamic
            ? V2DynamicThemeTokens.songSampleTealHue
            : null,
      );
      content = Theme(
        data: theme,
        child: SettingsScope(
          store: _settingsStore,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: V2Space.s6,
            ),
            child: content,
          ),
        ),
      );
    }

    return content;
  }
}

class _PendingGalleryTracksRepo implements LibraryRepository {
  final Completer<List<Track>> _never = Completer<List<Track>>();

  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;

  @override
  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
  }) => _never.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _GalleryTracksRepo implements LibraryRepository {
  List<Track> tracks;
  bool failLoads = false;
  final List<Track> _favorites = [];
  final Map<String, int> _ratings = {};
  final List<PlaylistSummary> _playlists = [
    PlaylistSummary(
      id: 1,
      name: 'Late Night',
      trackCount: 2,
      totalDurationMs: 467000,
      createdAt: DateTime.utc(2026, 10, 1),
      updatedAt: DateTime.utc(2026, 10, 1),
    ),
  ];
  int _nextPlaylistId = 2;

  _GalleryTracksRepo({required List<Track> initialTracks})
      : tracks = List<Track>.from(initialTracks) {
    _favorites.addAll(initialTracks.take(4));
  }

  void setFavorites(List<Track> next) {
    _favorites
      ..clear()
      ..addAll(next);
  }

  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;

  @override
  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
  }) async {
    if (failLoads) throw StateError('Simulated gallery tracks load error');
    return List<Track>.from(tracks);
  }

  @override
  Future<List<Track>> search(String query) async {
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    return tracks
        .where(
          (t) =>
              TextNormalizer.normalizeForSearch(t.title ?? '').contains(q) ||
              TextNormalizer.normalizeForSearch(t.artist ?? '').contains(q) ||
              TextNormalizer.normalizeForSearch(t.album ?? '').contains(q),
        )
        .toList();
  }

  @override
  Future<void> ensureBuiltInSmartPlaylists() async {}

  @override
  Future<List<Track>> favoriteTracks() async => List<Track>.from(_favorites);

  @override
  Future<Set<String>> favoritePaths() async =>
      _favorites.map((t) => t.path).toSet();

  @override
  Future<void> setFavorite(String path, bool isFavorite) async {
    _favorites.removeWhere((t) => t.path == path);
    if (isFavorite) {
      final match = tracks.where((t) => t.path == path).firstOrNull;
      if (match != null) _favorites.insert(0, match);
    }
  }

  @override
  Future<Map<String, int>> allRatings() async => Map<String, int>.from(_ratings);

  @override
  Future<void> setRating(String path, int stars) async {
    if (stars <= 0) {
      _ratings.remove(path);
    } else {
      _ratings[path] = stars;
    }
  }

  @override
  Future<List<PlaylistSummary>> listPlaylists() async =>
      List<PlaylistSummary>.from(_playlists);

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({
    bool includeHidden = false,
  }) async => const [];

  @override
  Future<PlaylistSummary> createPlaylist(String name) async {
    final created = PlaylistSummary(
      id: _nextPlaylistId++,
      name: name.trim(),
      trackCount: 0,
      totalDurationMs: 0,
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    );
    _playlists.add(created);
    return created;
  }

  @override
  Future<int> addToPlaylist(int playlistId, List<String> trackPaths) async =>
      trackPaths.length;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
