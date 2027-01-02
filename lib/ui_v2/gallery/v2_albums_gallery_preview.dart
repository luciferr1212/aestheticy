import 'dart:async';

import 'package:flutter/material.dart';

import '../../audio/fake_audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../../audio/playback_queue.dart';
import '../../features/collections/user_collections.dart';
import '../../features/library/albums/album_detail_controller.dart';
import '../../features/library/albums/albums_controller.dart';
import '../../features/shell/shell_controller.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/user_data_access_mode.dart';
import '../../ui/glass/glass_quality.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/settings/app_settings.dart';
import '../../ui/settings/settings_scope.dart';
import '../components/v2_inputs.dart';
import '../screens/library/v2_album_detail_screen.dart';
import '../screens/library/v2_albums_screen.dart';
import '../theme/v2_theme_builder.dart';
import '../theme/v2_theme_id.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'gallery_fakes.dart';
import 'v2_gallery_host.dart';

/// Preview modes for [V2AlbumsGalleryPreview].
enum V2AlbumsGalleryState {
  loaded,
  yearGrouped,
  loading,
  empty,
}

/// Preview modes for [V2AlbumDetailGalleryPreview].
enum V2AlbumDetailGalleryState {
  loaded,
  multiDisc,
  loading,
  empty,
}

/// Pure in-memory gallery preview for [V2AlbumsScreen] supporting all 5 themes,
/// EN/AR RTL, view modes (square / wide / list), year grouping, and All-artists
/// dialog without touching SQLite, disk, or libmpv.
class V2AlbumsGalleryPreview extends StatefulWidget {
  final V2ThemeId initialTheme;
  final String language;
  final ShellController? shellController;
  final bool embeddedInShell;

  const V2AlbumsGalleryPreview({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.language = 'en',
    this.shellController,
    this.embeddedInShell = false,
  });

  @override
  State<V2AlbumsGalleryPreview> createState() => _V2AlbumsGalleryPreviewState();
}

class _V2AlbumsGalleryPreviewState extends State<V2AlbumsGalleryPreview> {
  V2AlbumsGalleryState _previewState = V2AlbumsGalleryState.yearGrouped;
  late GallerySettingsStore _settings;
  late FakeAudioEngine _engine;
  late PlaybackController _playback;
  late _GalleryAlbumsRepo _repo;
  late AlbumsController _controller;

  @override
  void initState() {
    super.initState();
    _settings = GallerySettingsStore(
      initialSettings: AppSettings(
        language: widget.language,
        arabicNumerals: widget.language == 'ar',
        libraryViewMode: 'wide',
        albumSort: 'year',
        albumsSortReversed: true,
      ),
    );
    _engine = FakeAudioEngine();
    _playback = PlaybackController(engine: _engine, queue: PlaybackQueue());
    _repo = _GalleryAlbumsRepo();
    _controller = _buildControllerFor(_previewState);
    unawaited(_initAudio());
  }

  Future<void> _initAudio() async {
    await _engine.init();
    await _playback.init();
  }

  @override
  void didUpdateWidget(covariant V2AlbumsGalleryPreview oldWidget) {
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

  AlbumsController _buildControllerFor(V2AlbumsGalleryState state) {
    _repo.emptyMode = state == V2AlbumsGalleryState.empty;
    _repo.hangLoad = state == V2AlbumsGalleryState.loading;
    if (state == V2AlbumsGalleryState.yearGrouped) {
      _settings.update(
        (s) => s.copyWith(
          albumSort: 'year',
          albumsSortReversed: true,
          libraryViewMode: 'wide',
        ),
      );
    } else if (state == V2AlbumsGalleryState.loaded) {
      _settings.update(
        (s) => s.copyWith(
          albumSort: 'title',
          albumsSortReversed: false,
        ),
      );
    }
    return AlbumsController(
      repository: _repo,
      settingsStore: _settings,
      shellController: widget.shellController,
      playbackController: _playback,
      autoLoad: true,
    );
  }

  void _setPreviewState(V2AlbumsGalleryState next) {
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
    _settings.dispose();
    unawaited(_playback.dispose());
    unawaited(_engine.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) return const SizedBox.shrink();

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: V2Space.s2),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: V2SegmentedControl<V2AlbumsGalleryState>(
              key: const Key('v2_albums_gallery_state_switcher'),
              value: _previewState,
              onChanged: _setPreviewState,
              options: [
                V2SegmentedOption(
                  value: V2AlbumsGalleryState.yearGrouped,
                  label: context.t('albums.galleryStateYearGrouped'),
                ),
                V2SegmentedOption(
                  value: V2AlbumsGalleryState.loaded,
                  label: context.t('albums.galleryStateLoaded'),
                ),
                V2SegmentedOption(
                  value: V2AlbumsGalleryState.loading,
                  label: context.t('albums.galleryStateLoading'),
                ),
                V2SegmentedOption(
                  value: V2AlbumsGalleryState.empty,
                  label: context.t('albums.galleryStateEmpty'),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: V2AlbumsScreen(controller: _controller)),
      ],
    );

    if (widget.embeddedInShell) {
      return body;
    }

    final isArabic = widget.language == 'ar';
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
        child: Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: GlassScope(
            controller: GlassController(quality: GlassQuality.light),
            child: Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              body: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: V2Space.s6,
                  vertical: V2Space.s4,
                ),
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pure in-memory gallery preview for [V2AlbumDetailScreen].
class V2AlbumDetailGalleryPreview extends StatefulWidget {
  final V2ThemeId initialTheme;
  final String language;
  final AlbumSummary? initialAlbum;
  final ShellController? shellController;
  final bool embeddedInShell;

  const V2AlbumDetailGalleryPreview({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.language = 'en',
    this.initialAlbum,
    this.shellController,
    this.embeddedInShell = false,
  });

  @override
  State<V2AlbumDetailGalleryPreview> createState() =>
      _V2AlbumDetailGalleryPreviewState();
}

class _V2AlbumDetailGalleryPreviewState
    extends State<V2AlbumDetailGalleryPreview> {
  V2AlbumDetailGalleryState _previewState = V2AlbumDetailGalleryState.loaded;
  late GallerySettingsStore _settings;
  late FakeAudioEngine _engine;
  late PlaybackController _playback;
  late _GalleryAlbumsRepo _repo;
  late UserCollections _collections;
  late AlbumDetailController _controller;

  @override
  void initState() {
    super.initState();
    _settings = GallerySettingsStore(
      initialSettings: AppSettings(
        language: widget.language,
        arabicNumerals: widget.language == 'ar',
      ),
    );
    _engine = FakeAudioEngine();
    _playback = PlaybackController(engine: _engine, queue: PlaybackQueue());
    _repo = _GalleryAlbumsRepo();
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
  void didUpdateWidget(covariant V2AlbumDetailGalleryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.language != widget.language) {
      _settings.update(
        (s) => s.copyWith(
          language: widget.language,
          arabicNumerals: widget.language == 'ar',
        ),
      );
    }
    if (oldWidget.initialAlbum != widget.initialAlbum &&
        widget.initialAlbum != null) {
      _controller.setAlbum(widget.initialAlbum!);
    }
  }

  AlbumDetailController _buildControllerFor(V2AlbumDetailGalleryState state) {
    _repo.emptyMode = state == V2AlbumDetailGalleryState.empty;
    _repo.hangLoad = state == V2AlbumDetailGalleryState.loading;
    _repo.multiDiscMode = state == V2AlbumDetailGalleryState.multiDisc;
    final album = widget.initialAlbum ??
        (state == V2AlbumDetailGalleryState.multiDisc
            ? _GalleryAlbumsRepo.sampleAlbums[1]
            : _GalleryAlbumsRepo.sampleAlbums.first);
    return AlbumDetailController(
      album: album,
      repository: _repo,
      playbackController: _playback,
      settingsStore: _settings,
      collections: _collections,
      shellController: widget.shellController,
      autoLoad: true,
    );
  }

  void _setPreviewState(V2AlbumDetailGalleryState next) {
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
    _settings.dispose();
    unawaited(_playback.dispose());
    unawaited(_engine.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) return const SizedBox.shrink();

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: V2Space.s2),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: V2SegmentedControl<V2AlbumDetailGalleryState>(
              key: const Key('v2_album_detail_gallery_state_switcher'),
              value: _previewState,
              onChanged: _setPreviewState,
              options: [
                V2SegmentedOption(
                  value: V2AlbumDetailGalleryState.loaded,
                  label: context.t('albums.galleryStateLoaded'),
                ),
                V2SegmentedOption(
                  value: V2AlbumDetailGalleryState.multiDisc,
                  label: context.t('albums.galleryStateMultiDisc'),
                ),
                V2SegmentedOption(
                  value: V2AlbumDetailGalleryState.loading,
                  label: context.t('albums.galleryStateLoading'),
                ),
                V2SegmentedOption(
                  value: V2AlbumDetailGalleryState.empty,
                  label: context.t('albums.galleryStateEmpty'),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: V2AlbumDetailScreen(controller: _controller)),
      ],
    );

    if (widget.embeddedInShell) {
      return body;
    }

    final isArabic = widget.language == 'ar';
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
        child: Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: GlassScope(
            controller: GlassController(quality: GlassQuality.light),
            child: Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              body: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: V2Space.s6,
                  vertical: V2Space.s4,
                ),
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GalleryAlbumsRepo implements LibraryRepository {
  bool emptyMode = false;
  bool hangLoad = false;
  bool multiDiscMode = false;

  final Set<String> _favorites = {'gallery://slow_tide_1.flac'};
  final Map<String, int> _ratings = {'gallery://slow_tide_1.flac': 5};
  final List<PlaylistSummary> _playlists = [
    PlaylistSummary(
      id: 1,
      name: 'Late Night',
      createdAt: DateTime.utc(2025, 1, 1),
      updatedAt: DateTime.utc(2025, 1, 1),
      trackCount: 8,
      totalDurationMs: 1800000,
    ),
  ];

  static final DateTime _epoch = DateTime.utc(2025, 1, 1);

  static final List<AlbumSummary> sampleAlbums = [
    AlbumSummary(
      identityKey: 'gallery::slow_tide',
      album: 'Slow Tide',
      albumArtist: 'Lena Marwan',
      displayArtist: 'Lena Marwan',
      year: 2024,
      trackCount: 8,
      addedAt: DateTime.utc(2025, 2, 10),
    ),
    AlbumSummary(
      identityKey: 'gallery::amber_hours',
      album: 'Amber Hours',
      albumArtist: 'Dahab',
      displayArtist: 'Dahab',
      year: 2024,
      trackCount: 9,
      addedAt: DateTime.utc(2025, 2, 5),
    ),
    AlbumSummary(
      identityKey: 'gallery::quiet_gardens',
      album: 'Quiet Gardens',
      albumArtist: 'Elias & Noor',
      displayArtist: 'Elias & Noor',
      year: 2023,
      trackCount: 11,
      addedAt: DateTime.utc(2025, 1, 20),
    ),
    AlbumSummary(
      identityKey: 'gallery::cairo_nights',
      album: 'ليالي القاهرة',
      albumArtist: 'أم كلثوم',
      displayArtist: 'أم كلثوم',
      year: 2023,
      trackCount: 6,
      addedAt: DateTime.utc(2025, 1, 15),
    ),
    AlbumSummary(
      identityKey: 'gallery::harbour_songs',
      album: 'Harbour Songs',
      albumArtist: 'Okoro Quartet',
      displayArtist: 'Okoro Quartet',
      year: 2018,
      trackCount: 6,
      addedAt: DateTime.utc(2024, 12, 1),
    ),
    AlbumSummary(
      identityKey: 'gallery::untitled_demos',
      album: 'Untitled Demos',
      albumArtist: 'Sami Rahal',
      displayArtist: 'Sami Rahal',
      year: null,
      trackCount: 5,
      addedAt: DateTime.utc(2024, 11, 1),
    ),
  ];

  static const List<ArtistSummary> sampleArtists = [
    ArtistSummary(key: 'lena marwan', name: 'Lena Marwan', albumCount: 2, trackCount: 41),
    ArtistSummary(key: 'dahab', name: 'Dahab', albumCount: 2, trackCount: 26),
    ArtistSummary(key: 'elias & noor', name: 'Elias & Noor', albumCount: 1, trackCount: 24),
    ArtistSummary(key: 'أم كلثوم', name: 'أم كلثوم', albumCount: 1, trackCount: 18),
    ArtistSummary(key: 'okoro quartet', name: 'Okoro Quartet', albumCount: 1, trackCount: 12),
    ArtistSummary(key: 'sami rahal', name: 'Sami Rahal', albumCount: 1, trackCount: 9),
  ];

  @override
  Future<List<AlbumSummary>> listAlbums({int? limit, int? offset}) async {
    if (hangLoad) return Completer<List<AlbumSummary>>().future;
    if (emptyMode) return const [];
    return sampleAlbums;
  }

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) async {
    if (emptyMode) return const [];
    return sampleArtists;
  }

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKeys(
    List<String> artistKeys,
  ) async {
    if (emptyMode) return const [];
    final keys = artistKeys.map((k) => k.toLowerCase()).toSet();
    return sampleAlbums
        .where(
          (a) => keys.contains(
            (a.albumArtist ?? a.displayArtist ?? '').toLowerCase(),
          ),
        )
        .toList();
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) async {
    if (emptyMode) return const [];
    final q = query.trim().toLowerCase();
    return sampleAlbums
        .where(
          (a) =>
              a.album.toLowerCase().contains(q) ||
              (a.displayArtist ?? '').toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<List<Track>> tracksOfAlbum(
    String album, {
    String? albumArtist,
    String? albumKey,
  }) async {
    if (hangLoad) return Completer<List<Track>>().future;
    if (emptyMode) return const [];
    final artist = albumArtist ?? 'Lena Marwan';
    if (multiDiscMode) {
      return [
        for (var i = 1; i <= 3; i++)
          Track(
            id: i,
            path: 'gallery://d1_$i.flac',
            folderId: 1,
            title: 'Disc One Track $i',
            artist: artist,
            albumArtist: artist,
            album: album,
            trackNo: i,
            discNo: 1,
            year: 2024,
            durationMs: 210000 + i * 15000,
            mtimeMs: 1000,
            sizeBytes: 12000000,
            addedAt: _epoch,
          ),
        for (var i = 1; i <= 3; i++)
          Track(
            id: 10 + i,
            path: 'gallery://d2_$i.flac',
            folderId: 1,
            title: 'Disc Two Track $i',
            artist: artist,
            albumArtist: artist,
            album: album,
            trackNo: i,
            discNo: 2,
            year: 2024,
            durationMs: 230000 + i * 12000,
            mtimeMs: 1000,
            sizeBytes: 13000000,
            addedAt: _epoch,
          ),
      ];
    }
    const titles = [
      'Slow Tide',
      'Harbour Lights',
      'Salt on the Glass',
      'Keep Time',
      'Low Water',
      'Paper Sun',
    ];
    return [
      for (var i = 0; i < titles.length; i++)
        Track(
          id: i + 1,
          path: 'gallery://slow_tide_${i + 1}.flac',
          folderId: 1,
          title: titles[i],
          artist: i == 2 ? '$artist, Mira Costa' : artist,
          albumArtist: artist,
          album: album,
          trackNo: i + 1,
          discNo: 1,
          year: 2024,
          durationMs: 200000 + i * 24000,
          mtimeMs: 1000,
          sizeBytes: 14000000,
          addedAt: _epoch,
        ),
    ];
  }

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
  Future<List<PlaylistSummary>> listPlaylists() async =>
      List<PlaylistSummary>.from(_playlists);

  @override
  Future<PlaylistSummary> createPlaylist(String name) async {
    final id = _playlists.length + 1;
    final created = PlaylistSummary(
      id: id,
      name: name,
      createdAt: _epoch,
      updatedAt: _epoch,
      trackCount: 0,
      totalDurationMs: 0,
    );
    _playlists.add(created);
    return created;
  }

  @override
  Future<int> addToPlaylist(int playlistId, List<String> trackPaths) async =>
      trackPaths.length;

  @override
  Future<List<ArtistAlias>> listAliases() async => const [];

  @override
  Future<List<ArtistNoSplit>> listNoSplit() async => const [];

  @override
  Future<void> ensureBuiltInSmartPlaylists() async {}

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({bool includeHidden = false}) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
