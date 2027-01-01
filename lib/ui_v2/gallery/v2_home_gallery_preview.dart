import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../audio/fake_audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../../audio/playback_queue.dart';
import '../../features/home/home_presentation_controller.dart';
import '../../features/session/saved_session.dart';
import '../../features/session/session_store.dart';
import '../../features/shell/shell_destination.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/library/library_data_cache.dart';
import '../../ui/settings/app_settings.dart';
import '../../ui/settings/settings_scope.dart';
import '../../ui/settings/settings_store.dart';
import '../components/v2_inputs.dart';
import '../screens/home/v2_home_screen.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Preview state modes for [V2HomeGalleryPreview].
enum V2HomeGalleryState {
  /// Full populated Home screen with saved session + all 4 rows.
  loaded,

  /// Initial skeleton loading state.
  loading,

  /// Empty library / empty history state.
  empty,

  /// Full error state when queries fail.
  error,

  /// Saved session with missing files.
  stale,
}

/// Debug-only gallery preview wrapper for [V2HomeScreen] backed by fake
/// in-memory services and an injectable fake clock (no real date/time).
class V2HomeGalleryPreview extends StatefulWidget {
  /// Active gallery language (`'en'` or `'ar'`).
  final String language;

  /// Optional navigation callback forwarded to [V2HomeScreen].
  final ValueChanged<ShellDestination>? onNavigate;

  /// Creates a [V2HomeGalleryPreview].
  const V2HomeGalleryPreview({
    super.key,
    required this.language,
    this.onNavigate,
  });

  @override
  State<V2HomeGalleryPreview> createState() => _V2HomeGalleryPreviewState();
}

class _V2HomeGalleryPreviewState extends State<V2HomeGalleryPreview> {
  static final DateTime _galleryClockNow = DateTime(2026, 12, 25, 19, 30);

  late _GalleryHomeRepo _repo;
  late FakeAudioEngine _engine;
  late PlaybackController _playback;
  late LibraryDataCache _cache;
  late SettingsStore _settingsStore;
  late SessionStore _sessionStore;
  late HomePresentationController _homeController;
  V2HomeGalleryState _previewState = V2HomeGalleryState.loaded;
  bool _staleFlag = false;

  @override
  void initState() {
    super.initState();
    _repo = _GalleryHomeRepo();
    _engine = FakeAudioEngine();
    _playback = PlaybackController(engine: _engine, queue: PlaybackQueue());
    _cache = LibraryDataCache(repository: _repo);
    _settingsStore = SettingsStore(
      initialSettings: AppSettings(
        language: widget.language,
        arabicNumerals: widget.language == 'ar',
        userName: 'Mido',
        resumeSession: true,
      ),
    );
    _sessionStore = SessionStore(initialSession: _demoSession);
    _homeController = HomePresentationController(
      repository: _repo,
      playbackController: _playback,
      dataCache: _cache,
      settingsStore: _settingsStore,
      sessionStore: _sessionStore,
      clock: () => _galleryClockNow,
      fileExistsChecker: (_) async => !_staleFlag,
      isTrackUnavailable: (_) => _staleFlag,
      shuffleRandom: math.Random(7),
      autoRefresh: false,
    );
    unawaited(_initDemo());
  }

  @override
  void didUpdateWidget(covariant V2HomeGalleryPreview oldWidget) {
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
    await _engine.init();
    await _playback.init();
    await _homeController.refresh();
  }

  @override
  void dispose() {
    _homeController.dispose();
    _sessionStore.dispose();
    _settingsStore.dispose();
    _cache.dispose();
    unawaited(_playback.dispose());
    unawaited(_engine.dispose());
    super.dispose();
  }

  static const SavedSession _demoSession = SavedSession(
    queue: [
      SavedSessionItem(
        entryId: 1,
        uri: 'gallery://home/slow_tide.flac',
        extras: {
          'title': 'Slow Tide',
          'artist': 'Lena Marwan',
          'album': 'Salt & Cedar',
          'durationMs': '252000',
        },
      ),
      SavedSessionItem(
        entryId: 2,
        uri: 'gallery://home/paper_sun.flac',
        extras: {
          'title': 'Paper Sun',
          'artist': 'Sami Rahal',
          'durationMs': '245000',
        },
      ),
      SavedSessionItem(
        entryId: 3,
        uri: 'gallery://home/quiet_gardens.flac',
        extras: {
          'title': 'Quiet Gardens',
          'artist': 'Elias & Noor',
          'durationMs': '311000',
        },
      ),
    ],
    currentIndex: 0,
    currentEntryId: 1,
    currentUri: 'gallery://home/slow_tide.flac',
    positionMs: 108000,
  );

  Future<void> _selectPreviewState(V2HomeGalleryState next) async {
    setState(() => _previewState = next);
    await _playback.stop();
    _staleFlag = false;
    _repo.failAll = false;
    _repo.emptyMode = false;

    switch (next) {
      case V2HomeGalleryState.loaded:
        _sessionStore.save(_demoSession, debounce: false);
        await _homeController.refresh();
      case V2HomeGalleryState.loading:
        _homeController.dispose();
        _sessionStore.save(_demoSession, debounce: false);
        _homeController = HomePresentationController(
          repository: _repo,
          playbackController: _playback,
          dataCache: _cache,
          settingsStore: _settingsStore,
          sessionStore: _sessionStore,
          clock: () => _galleryClockNow,
          fileExistsChecker: (_) async => true,
          shuffleRandom: math.Random(7),
          autoRefresh: false,
        );
        setState(() {});
      case V2HomeGalleryState.empty:
        _repo.emptyMode = true;
        _sessionStore.save(SavedSession.empty, debounce: false);
        await _homeController.refresh();
      case V2HomeGalleryState.error:
        _repo.failAll = true;
        _sessionStore.save(_demoSession, debounce: false);
        await _homeController.refresh();
      case V2HomeGalleryState.stale:
        _staleFlag = true;
        _sessionStore.save(_demoSession, debounce: false);
        await _homeController.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    return SettingsScope(
      store: _settingsStore,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: V2SegmentedControl<V2HomeGalleryState>(
              key: const Key('v2_home_gallery_state_switcher'),
              value: _previewState,
              semanticLabel: context.t('nav.home'),
              options: [
                V2SegmentedOption(
                  value: V2HomeGalleryState.loaded,
                  label: context.t('home.galleryStateLoaded'),
                ),
                V2SegmentedOption(
                  value: V2HomeGalleryState.loading,
                  label: context.t('home.galleryStateLoading'),
                ),
                V2SegmentedOption(
                  value: V2HomeGalleryState.empty,
                  label: context.t('home.galleryStateEmpty'),
                ),
                V2SegmentedOption(
                  value: V2HomeGalleryState.error,
                  label: context.t('home.galleryStateError'),
                ),
                V2SegmentedOption(
                  value: V2HomeGalleryState.stale,
                  label: context.t('home.galleryStateStale'),
                ),
              ],
              onChanged: (next) => unawaited(_selectPreviewState(next)),
            ),
          ),
          const SizedBox(height: V2Space.s3),
          Expanded(
            child: V2HomeScreen(
              controller: _homeController,
              onNavigate: widget.onNavigate,
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryHomeRepo implements LibraryRepository {
  bool emptyMode = false;
  bool failAll = false;

  static final List<AlbumSummary> _albums = [
    AlbumSummary(
      album: 'Salt & Cedar',
      albumArtist: 'Lena Marwan',
      trackCount: 10,
      addedAt: DateTime.utc(2026, 12, 23),
    ),
    AlbumSummary(
      album: 'Low Tide Radio',
      albumArtist: 'Sami Rahal',
      trackCount: 8,
      addedAt: DateTime.utc(2026, 12, 21),
    ),
    AlbumSummary(
      album: 'Quiet Gardens',
      albumArtist: 'Elias & Noor',
      trackCount: 12,
      addedAt: DateTime.utc(2026, 12, 16),
    ),
    AlbumSummary(
      album: 'Amber Hours',
      albumArtist: 'Dahab',
      trackCount: 9,
      addedAt: DateTime.utc(2026, 12, 10),
    ),
  ];

  static final List<Track> _tracks = [
    Track(
      id: 1,
      folderId: 1,
      path: 'gallery://home/night_ferries.flac',
      title: 'Night Ferries',
      artist: 'Lena Marwan',
      album: 'Salt & Cedar',
      durationMs: 252000,
      mtimeMs: 1000,
      sizeBytes: 40000000,
      addedAt: DateTime.utc(2026, 3, 1),
    ),
    Track(
      id: 2,
      folderId: 1,
      path: 'gallery://home/paper_sun.flac',
      title: 'Paper Sun',
      artist: 'Sami Rahal',
      album: 'Low Tide Radio',
      durationMs: 245000,
      mtimeMs: 1000,
      sizeBytes: 38000000,
      addedAt: DateTime.utc(2026, 4, 1),
    ),
    Track(
      id: 3,
      folderId: 1,
      path: 'gallery://home/low_light.flac',
      title: 'Low Light',
      artist: 'Dahab',
      album: 'Amber Hours',
      durationMs: 221000,
      mtimeMs: 1000,
      sizeBytes: 32000000,
      addedAt: DateTime.utc(2026, 5, 1),
    ),
  ];

  static final List<SmartPlaylist> _smartPlaylists = [
    SmartPlaylist(
      id: 'sp-most-played',
      name: 'Most played',
      rulesJson: '{}',
      rules: SmartPlaylistRules(),
      builtinKey: SmartPlaylistBuiltIns.mostPlayed,
      createdMs: 1000,
      updatedMs: 1000,
      trackCount: 100,
    ),
    SmartPlaylist(
      id: 'sp-favorites',
      name: 'Favorites',
      rulesJson: '{}',
      rules: SmartPlaylistRules(),
      builtinKey: SmartPlaylistBuiltIns.favorites,
      createdMs: 1000,
      updatedMs: 1000,
      trackCount: 64,
    ),
    SmartPlaylist(
      id: 'sp-added-year',
      name: 'Added this year',
      rulesJson: '{}',
      rules: SmartPlaylistRules(),
      builtinKey: SmartPlaylistBuiltIns.addedThisYear,
      createdMs: 1000,
      updatedMs: 1000,
      trackCount: 212,
    ),
  ];

  @override
  Future<int> trackCount() async {
    if (failAll) throw StateError('gallery error');
    return emptyMode ? 0 : _tracks.length;
  }

  @override
  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
  }) async {
    if (failAll) throw StateError('gallery error');
    return emptyMode ? const [] : _tracks;
  }

  @override
  Future<List<AlbumSummary>> recentAlbumsPlayed({int limit = 8}) async {
    if (failAll) throw StateError('gallery error');
    return emptyMode ? const [] : _albums.take(limit).toList();
  }

  @override
  Future<List<AlbumSummary>> recentlyAddedAlbums({int limit = 8}) async {
    if (failAll) throw StateError('gallery error');
    return emptyMode ? const [] : _albums.take(limit).toList();
  }

  @override
  Future<List<Track>> forgottenFavorites({
    required Duration olderThan,
    int limit = 8,
    DateTime? now,
  }) async {
    if (failAll) throw StateError('gallery error');
    return emptyMode ? const [] : _tracks.take(limit).toList();
  }

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({
    bool includeHidden = false,
  }) async {
    if (failAll) throw StateError('gallery error');
    return emptyMode ? const [] : _smartPlaylists;
  }

  @override
  Future<List<Track>> tracksOfAlbum(
    String album, {
    String? albumArtist,
    String? albumKey,
  }) async =>
      emptyMode ? const [] : _tracks;

  @override
  Future<List<Track>> evaluateSmartPlaylist(String id) async =>
      emptyMode ? const [] : _tracks;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
