import 'dart:async';

import 'package:flutter/material.dart';

import '../../audio/fake_audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../../audio/playback_queue.dart';
import '../../features/collections/user_collections.dart';
import '../../features/library/artists/artist_detail_controller.dart';
import '../../features/library/artists/artists_controller.dart';
import '../../features/shell/shell_controller.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/text_normalizer.dart';
import '../../library/user_data_access_mode.dart';
import '../../ui/artist_names/artist_name_scope.dart';
import '../../ui/artist_names/artist_name_store.dart';
import '../../ui/glass/glass_quality.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/library/sort_direction_button.dart';
import '../../ui/settings/app_settings.dart';
import '../../ui/settings/settings_scope.dart';
import '../components/v2_inputs.dart';
import '../screens/library/v2_artist_screen.dart';
import '../screens/library/v2_artists_screen.dart';
import '../theme/v2_theme_builder.dart';
import '../theme/v2_theme_id.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'gallery_fakes.dart';
import 'v2_gallery_host.dart';

/// Preview states for [V2ArtistsGalleryPreview].
enum V2ArtistsGalleryState {
  loaded,
  loading,
  empty,
}

/// Preview states for [V2ArtistDetailGalleryPreview].
enum V2ArtistDetailGalleryState {
  loaded,
  noAlbums,
  loading,
  empty,
}

/// Pure in-memory gallery preview for [V2ArtistsScreen] supporting all 5
/// themes, EN/AR RTL, circle/square/list views, `artistNameMode` switching,
/// and loading/empty states without touching SQLite or disk.
class V2ArtistsGalleryPreview extends StatefulWidget {
  final V2ThemeId initialTheme;
  final String language;
  final ShellController? shellController;
  final bool embeddedInShell;

  const V2ArtistsGalleryPreview({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.language = 'en',
    this.shellController,
    this.embeddedInShell = false,
  });

  @override
  State<V2ArtistsGalleryPreview> createState() =>
      _V2ArtistsGalleryPreviewState();
}

class _V2ArtistsGalleryPreviewState extends State<V2ArtistsGalleryPreview> {
  V2ArtistsGalleryState _previewState = V2ArtistsGalleryState.loaded;
  late GallerySettingsStore _settings;
  late ArtistNameStore _nameStore;
  late _GalleryArtistsRepo _repo;
  late ArtistsController _controller;

  @override
  void initState() {
    super.initState();
    _settings = GallerySettingsStore(
      initialSettings: AppSettings(
        language: widget.language,
        arabicNumerals: widget.language == 'ar',
        artistsViewMode: 'circle',
        artistsSort: 'name',
        artistsSortReversed: false,
      ),
    );
    _nameStore = ArtistNameStore(initialEntries: _galleryArtistNameEntries);
    _repo = _GalleryArtistsRepo();
    _controller = _buildControllerFor(_previewState);
  }

  @override
  void didUpdateWidget(covariant V2ArtistsGalleryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.language != widget.language) {
      _settings.update(
        (s) => s.copyWith(
          language: widget.language,
          arabicNumerals: widget.language == 'ar',
        ),
      );
    }
  }

  ArtistsController _buildControllerFor(V2ArtistsGalleryState state) {
    _repo.emptyMode = state == V2ArtistsGalleryState.empty;
    _repo.hangLoad = state == V2ArtistsGalleryState.loading;
    return ArtistsController(
      repository: _repo,
      settingsStore: _settings,
      shellController: widget.shellController,
      artistNameStore: _nameStore,
      autoLoad: true,
    );
  }

  void _setPreviewState(V2ArtistsGalleryState next) {
    if (_previewState == next) return;
    setState(() {
      _previewState = next;
      _controller.dispose();
      _controller = _buildControllerFor(next);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _nameStore.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) return const SizedBox.shrink();

    final isArabic = widget.language == 'ar';
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: V2Space.s3),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: V2SegmentedControl<V2ArtistsGalleryState>(
              key: const Key('v2_artists_gallery_state_switcher'),
              value: _previewState,
              semanticLabel: context.t('nav.artists'),
              options: [
                V2SegmentedOption(
                  value: V2ArtistsGalleryState.loaded,
                  label: context.t('artists.galleryStateLoaded'),
                ),
                V2SegmentedOption(
                  value: V2ArtistsGalleryState.loading,
                  label: context.t('artists.galleryStateLoading'),
                ),
                V2SegmentedOption(
                  value: V2ArtistsGalleryState.empty,
                  label: context.t('artists.galleryStateEmpty'),
                ),
              ],
              onChanged: _setPreviewState,
            ),
          ),
        ),
        Expanded(
          child: V2ArtistsScreen(controller: _controller),
        ),
      ],
    );

    if (widget.embeddedInShell) {
      return ArtistNameScope(
        store: _nameStore,
        child: content,
      );
    }

    final theme = buildV2Theme(
      themeId: widget.initialTheme,
      language: widget.language,
      hue: widget.initialTheme.isDynamic
          ? V2DynamicThemeTokens.songSampleTealHue
          : null,
    );

    return Theme(
      data: theme,
      child: SettingsScope(
        store: _settings,
        child: ArtistNameScope(
          store: _nameStore,
          child: Directionality(
            textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: GlassScope(
              controller: GlassController(quality: GlassQuality.light),
              child: ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: V2Space.s6,
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pure in-memory gallery preview for [V2ArtistScreen].
class V2ArtistDetailGalleryPreview extends StatefulWidget {
  final V2ThemeId initialTheme;
  final String language;
  final ArtistSummary? initialArtist;
  final ShellController? shellController;
  final bool embeddedInShell;

  const V2ArtistDetailGalleryPreview({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.language = 'en',
    this.initialArtist,
    this.shellController,
    this.embeddedInShell = false,
  });

  @override
  State<V2ArtistDetailGalleryPreview> createState() =>
      _V2ArtistDetailGalleryPreviewState();
}

class _V2ArtistDetailGalleryPreviewState
    extends State<V2ArtistDetailGalleryPreview> {
  V2ArtistDetailGalleryState _previewState = V2ArtistDetailGalleryState.loaded;
  late GallerySettingsStore _settings;
  late ArtistNameStore _nameStore;
  late FakeAudioEngine _engine;
  late PlaybackController _playback;
  late _GalleryArtistsRepo _repo;
  late UserCollections _collections;
  late ArtistDetailController _controller;

  ArtistSummary get _activeArtist =>
      widget.initialArtist ?? _GalleryArtistsRepo.sampleArtists.first;

  @override
  void initState() {
    super.initState();
    _settings = GallerySettingsStore(
      initialSettings: AppSettings(
        language: widget.language,
        arabicNumerals: widget.language == 'ar',
      ),
    );
    _nameStore = ArtistNameStore(initialEntries: _galleryArtistNameEntries);
    _engine = FakeAudioEngine();
    _playback = PlaybackController(engine: _engine, queue: PlaybackQueue());
    _repo = _GalleryArtistsRepo();
    _collections = UserCollections(repository: _repo);
    _controller = _buildControllerFor(_previewState);
    unawaited(_initAsync());
  }

  Future<void> _initAsync() async {
    await _engine.init();
    await _playback.init();
    await _collections.init();
  }

  @override
  void didUpdateWidget(covariant V2ArtistDetailGalleryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.language != widget.language) {
      _settings.update(
        (s) => s.copyWith(
          language: widget.language,
          arabicNumerals: widget.language == 'ar',
        ),
      );
    }
    if (oldWidget.initialArtist?.key != widget.initialArtist?.key &&
        widget.initialArtist != null) {
      unawaited(_controller.setArtist(widget.initialArtist!));
    }
  }

  ArtistDetailController _buildControllerFor(V2ArtistDetailGalleryState state) {
    _repo.emptyMode = state == V2ArtistDetailGalleryState.empty;
    _repo.noAlbumsMode = state == V2ArtistDetailGalleryState.noAlbums;
    _repo.hangLoad = state == V2ArtistDetailGalleryState.loading;
    return ArtistDetailController(
      artist: _activeArtist,
      repository: _repo,
      playbackController: _playback,
      settingsStore: _settings,
      collections: _collections,
      shellController: widget.shellController,
      artistNameStore: _nameStore,
      playCountSource: FakePlayCountSource(const {
        'gallery://lena/1.flac': 48,
        'gallery://lena/8.flac': 34,
      }),
      autoLoad: true,
    );
  }

  void _setPreviewState(V2ArtistDetailGalleryState next) {
    if (_previewState == next) return;
    setState(() {
      _previewState = next;
      _controller.dispose();
      _controller = _buildControllerFor(next);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _collections.dispose();
    _nameStore.dispose();
    _settings.dispose();
    unawaited(_playback.dispose());
    unawaited(_engine.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) return const SizedBox.shrink();

    final isArabic = widget.language == 'ar';
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: V2Space.s3),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: V2SegmentedControl<V2ArtistDetailGalleryState>(
              key: const Key('v2_artist_detail_gallery_state_switcher'),
              value: _previewState,
              semanticLabel: context.t('artist.eyebrow'),
              options: [
                V2SegmentedOption(
                  value: V2ArtistDetailGalleryState.loaded,
                  label: context.t('artists.galleryStateLoaded'),
                ),
                V2SegmentedOption(
                  value: V2ArtistDetailGalleryState.noAlbums,
                  label: context.t('artists.galleryStateNoAlbums'),
                ),
                V2SegmentedOption(
                  value: V2ArtistDetailGalleryState.loading,
                  label: context.t('artists.galleryStateLoading'),
                ),
                V2SegmentedOption(
                  value: V2ArtistDetailGalleryState.empty,
                  label: context.t('artists.galleryStateEmpty'),
                ),
              ],
              onChanged: _setPreviewState,
            ),
          ),
        ),
        Expanded(
          child: V2ArtistScreen(controller: _controller),
        ),
      ],
    );

    if (widget.embeddedInShell) {
      return ArtistNameScope(
        store: _nameStore,
        child: content,
      );
    }

    final theme = buildV2Theme(
      themeId: widget.initialTheme,
      language: widget.language,
      hue: widget.initialTheme.isDynamic
          ? V2DynamicThemeTokens.songSampleTealHue
          : null,
    );

    return Theme(
      data: theme,
      child: SettingsScope(
        store: _settings,
        child: ArtistNameScope(
          store: _nameStore,
          child: Directionality(
            textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: GlassScope(
              controller: GlassController(quality: GlassQuality.light),
              child: ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: V2Space.s6,
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final DateTime _galleryEpoch = DateTime.utc(2026, 2, 1, 12, 0);

const Map<String, ArtistDisplayNameEntry> _galleryArtistNameEntries = {
  'lena marwan': ArtistDisplayNameEntry(
    original: 'Lena Marwan',
    ar: 'لينا مروان',
    en: 'Lena Marwan',
  ),
  'sami rahal': ArtistDisplayNameEntry(
    original: 'Sami Rahal',
    ar: 'سامي رحال',
    en: 'Sami Rahal',
  ),
  'umm kulthum': ArtistDisplayNameEntry(
    original: 'Umm Kulthum',
    ar: 'أم كلثوم',
    en: 'Umm Kulthum',
  ),
};

class _GalleryArtistsRepo implements LibraryRepository {
  bool emptyMode = false;
  bool noAlbumsMode = false;
  bool hangLoad = false;

  final Set<String> _favorites = {'gallery://lena/1.flac'};
  final Map<String, int> _ratings = {'gallery://lena/1.flac': 5};
  final List<PlaylistSummary> _playlists = [
    PlaylistSummary(
      id: 1,
      name: 'Late Night',
      trackCount: 14,
      totalDurationMs: 3200000,
      createdAt: _galleryEpoch,
      updatedAt: _galleryEpoch,
    ),
  ];
  int _nextPlaylistId = 2;

  static final List<ArtistSummary> sampleArtists = [
    ArtistSummary(
      key: 'lena marwan',
      name: 'Lena Marwan',
      albumCount: 4,
      trackCount: 10,
      addedAt: _galleryEpoch.add(const Duration(days: 5)),
    ),
    ArtistSummary(
      key: 'sami rahal',
      name: 'Sami Rahal',
      albumCount: 3,
      trackCount: 28,
      addedAt: _galleryEpoch.add(const Duration(days: 4)),
    ),
    ArtistSummary(
      key: 'elias & noor',
      name: 'Elias & Noor',
      albumCount: 2,
      trackCount: 19,
      addedAt: _galleryEpoch.add(const Duration(days: 3)),
    ),
    ArtistSummary(
      key: 'umm kulthum',
      name: 'Umm Kulthum',
      albumCount: 6,
      trackCount: 42,
      addedAt: _galleryEpoch.add(const Duration(days: 2)),
    ),
    ArtistSummary(
      key: 'dahab',
      name: 'Dahab',
      albumCount: 2,
      trackCount: 16,
      addedAt: _galleryEpoch.add(const Duration(days: 1)),
    ),
    ArtistSummary(
      key: 'the rooms',
      name: 'The Rooms',
      albumCount: 1,
      trackCount: 9,
      addedAt: _galleryEpoch,
    ),
  ];

  static const List<AlbumSummary> _lenaAlbums = [
    AlbumSummary(
      album: 'Salt & Cedar',
      albumArtist: 'Lena Marwan',
      year: 2024,
      trackCount: 7,
    ),
    AlbumSummary(
      album: 'Quiet Harbours',
      albumArtist: 'Lena Marwan',
      year: 2022,
      trackCount: 8,
    ),
    AlbumSummary(
      album: 'Night Ferry - Single',
      albumArtist: 'Lena Marwan',
      year: 2024,
      trackCount: 1,
    ),
    AlbumSummary(
      album: 'Late Night Essentials',
      albumArtist: 'Various Artists',
      year: 2023,
      trackCount: 12,
    ),
    AlbumSummary(
      album: 'Harbour Lights',
      albumArtist: 'Sami Rahal',
      year: 2021,
      trackCount: 9,
    ),
  ];

  static final List<Track> _lenaTracks = [
    for (var i = 1; i <= 7; i++)
      Track(
        id: i,
        path: 'gallery://lena/$i.flac',
        folderId: 1,
        title: i == 1 ? 'Slow Tide' : 'Salt & Cedar Track $i',
        artist: 'Lena Marwan',
        album: 'Salt & Cedar',
        albumArtist: 'Lena Marwan',
        trackNo: i,
        year: 2024,
        durationMs: 210000 + i * 11000,
        mtimeMs: 1000,
        sizeBytes: 30000000,
        addedAt: _galleryEpoch.add(Duration(days: i)),
      ),
    Track(
      id: 8,
      path: 'gallery://lena/8.flac',
      folderId: 1,
      title: 'Night Ferry',
      artist: 'Lena Marwan',
      album: 'Night Ferry - Single',
      albumArtist: 'Lena Marwan',
      trackNo: 1,
      year: 2024,
      durationMs: 234000,
      mtimeMs: 1000,
      sizeBytes: 32000000,
      addedAt: _galleryEpoch.add(const Duration(days: 8)),
    ),
    Track(
      id: 9,
      path: 'gallery://lena/9.flac',
      folderId: 1,
      title: 'Amber Street',
      artist: 'Elias & Noor',
      album: 'Late Night Essentials',
      albumArtist: 'Various Artists',
      trackNo: 4,
      year: 2023,
      durationMs: 198000,
      mtimeMs: 1000,
      sizeBytes: 26000000,
      addedAt: _galleryEpoch.add(const Duration(days: 9)),
    ),
    Track(
      id: 10,
      path: 'gallery://lena/10.flac',
      folderId: 1,
      title: 'Distant Pier',
      artist: 'Sami Rahal feat. Lena Marwan',
      album: 'Harbour Lights',
      albumArtist: 'Sami Rahal',
      trackNo: 3,
      year: 2021,
      durationMs: 246000,
      mtimeMs: 1000,
      sizeBytes: 34000000,
      addedAt: _galleryEpoch.add(const Duration(days: 10)),
    ),
  ];

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) {
    if (hangLoad) return Completer<List<ArtistSummary>>().future;
    if (emptyMode) return Future.value(const []);
    final skipped = offset != null ? sampleArtists.skip(offset) : sampleArtists;
    return Future.value(
      (limit != null ? skipped.take(limit) : skipped).toList(),
    );
  }

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) async {
    if (emptyMode) return const [];
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final matches = sampleArtists
        .where((a) => TextNormalizer.normalizeForSearch(a.name).contains(q))
        .toList();
    return limit != null ? matches.take(limit).toList() : matches;
  }

  @override
  Future<List<ArtistAlias>> listAliases() async => const [];

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKey(String artistKey) {
    if (hangLoad) return Completer<List<AlbumSummary>>().future;
    if (emptyMode || noAlbumsMode) return Future.value(const []);
    return Future.value(_lenaAlbums);
  }

  @override
  Future<List<Track>> tracksOfArtist(String artist, {String? artistKey}) {
    if (hangLoad) return Completer<List<Track>>().future;
    if (emptyMode) return Future.value(const []);
    return Future.value(_lenaTracks);
  }

  @override
  Future<void> addNoSplit(String artistName) async {}

  @override
  Future<List<PlayEvent>> recentPlayEvents({int limit = 100}) async => const [];

  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;

  @override
  Future<Set<String>> favoritePaths() async => Set<String>.from(_favorites);

  @override
  Future<List<Track>> favoriteTracks() async => const [];

  @override
  Future<void> setFavorite(String path, bool favorite) async {
    if (favorite) {
      _favorites.add(path);
    } else {
      _favorites.remove(path);
    }
  }

  @override
  Future<Map<String, int>> allRatings() async => Map<String, int>.from(_ratings);

  @override
  Future<void> setRating(String path, int rating) async {
    if (rating <= 0) {
      _ratings.remove(path);
    } else {
      _ratings[path] = rating;
    }
  }

  @override
  Future<List<PlaylistSummary>> listPlaylists() async => List.of(_playlists);

  @override
  Future<void> ensureBuiltInSmartPlaylists() async {}

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({bool includeHidden = false}) async =>
      const [];

  @override
  Future<PlaylistSummary> createPlaylist(String name) async {
    final created = PlaylistSummary(
      id: _nextPlaylistId++,
      name: name,
      trackCount: 0,
      totalDurationMs: 0,
      createdAt: _galleryEpoch,
      updatedAt: _galleryEpoch,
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
