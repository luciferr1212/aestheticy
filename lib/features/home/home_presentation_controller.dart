import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/album_identity.dart';
import '../../library/file_path_utils.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/track_audio_source_mapper.dart';
import '../../ui/home/home_controller.dart';
import '../../ui/home/home_greeting.dart';
import '../../ui/library/library_data_cache.dart';
import '../../ui/settings/settings_store.dart';
import '../collections/user_collections.dart';
import '../session/saved_session.dart';
import '../session/session_restorer.dart';
import '../session/session_store.dart';
import '../smart_playlists/smart_playlist_models.dart';
import 'home_presentation_state.dart';

/// UI-agnostic presentation controller for the UI v2 Home screen.
///
/// Wraps the existing P0b [HomeController] (reusing its `resumeSavedSession`,
/// `playTrack`, and `playTracks` actions) and exposes clock-driven greeting
/// metadata, Continue listening / Up Next hero state, per-section loading /
/// loaded / empty / error states, and `settings.homeSections` visibility.
class HomePresentationController extends ChangeNotifier {
  /// Library storage repository (read-only Home queries).
  final LibraryRepository repository;

  /// Active playback controller.
  final PlaybackController playbackController;

  /// Shared library data cache used for track lookups and cache invalidation.
  final LibraryDataCache dataCache;

  /// Settings store providing `userName`, `resumeSession`, and `homeSections`.
  final SettingsStore settingsStore;

  /// Optional saved session store for the Continue listening hero card.
  final SessionStore? sessionStore;

  /// Optional user collections providing live smart-playlist updates.
  final UserCollections? collections;

  /// Wrapped P0b [HomeController] used for playback and session-resume actions.
  late final HomeController homeController;

  /// Injectable clock returning the current timestamp (never read `DateTime.now`
  /// directly in tests).
  final DateTime Function() clock;

  /// Optional file-existence checker injected for deterministic session restore.
  final Future<bool> Function(String path)? fileExistsChecker;

  /// Optional synchronous predicate reporting whether a track path is offline/missing.
  final bool Function(String path)? isTrackUnavailable;

  /// Optional injectable RNG for deterministic "Shuffle library" tests.
  final math.Random? shuffleRandom;

  /// Minimum inactivity window for the Rediscover (`forgottenFavorites`) row.
  final Duration forgottenOlderThan;

  /// Maximum items fetched per Home row.
  final int rowLimit;

  final bool _ownsHomeController;
  final List<StreamSubscription<dynamic>> _subs = [];

  bool _disposed = false;
  bool _isRefreshing = false;
  bool _pendingRefresh = false;
  bool _hasCompletedInitialLoad = false;
  int _lastCacheRevision = -1;
  int _libraryTrackCount = 0;
  int _lastPositionSec = -1;
  int _lastDurationSec = -1;

  bool _staleSessionDetected = false;
  int _staleDroppedCount = 0;
  SavedSession? _lastCheckedSession;

  final Map<HomeSectionId, HomeSectionStatus> _sectionStatuses = {
    for (final id in HomeSectionId.rowSections) id: HomeSectionStatus.loading,
  };
  final Map<HomeSectionId, List<HomeSectionItem>> _sectionItems = {
    for (final id in HomeSectionId.rowSections) id: const [],
  };
  final Map<HomeSectionId, String?> _sectionErrors = {
    for (final id in HomeSectionId.rowSections) id: null,
  };

  late HomePresentationState _state;

  /// Creates a [HomePresentationController].
  HomePresentationController({
    required this.repository,
    required this.playbackController,
    required this.dataCache,
    required this.settingsStore,
    this.sessionStore,
    this.collections,
    HomeController? homeController,
    DateTime Function()? clock,
    this.fileExistsChecker,
    this.isTrackUnavailable,
    this.shuffleRandom,
    this.forgottenOlderThan = const Duration(days: 30),
    this.rowLimit = 8,
    bool autoRefresh = true,
  })  : clock = clock ?? homeController?.clock ?? DateTime.now,
        _ownsHomeController = homeController == null {
    this.homeController = homeController ??
        HomeController(
          repository: repository,
          playbackController: playbackController,
          dataCache: dataCache,
          sessionStore: sessionStore,
          settingsStore: settingsStore,
          clock: this.clock,
          forgottenOlderThan: forgottenOlderThan,
          rowLimit: rowLimit,
        );

    _lastCacheRevision = dataCache.revision;
    _lastPositionSec = playbackController.currentPosition.inSeconds;
    _lastDurationSec = playbackController.currentDuration.inSeconds;
    _state = _buildState();

    this.homeController.addListener(_onUpstreamChanged);
    settingsStore.addListener(_onSettingsChanged);
    dataCache.addListener(_onDataCacheChanged);
    collections?.addListener(_onCollectionsChanged);

    _subs.add(
      playbackController.currentStream.listen((_) => _onPlaybackChanged()),
    );
    _subs.add(
      playbackController.stateStream.listen((_) => _onPlaybackChanged()),
    );
    _subs.add(
      playbackController.queueChangeStream.listen((_) => _onPlaybackChanged()),
    );
    _subs.add(
      playbackController.seekStream.listen((_) => _onPlaybackChanged()),
    );
    _subs.add(
      playbackController.engine.positionStream.listen(_onPositionTick),
    );
    _subs.add(
      playbackController.engine.durationStream.listen(_onDurationChanged),
    );

    if (autoRefresh) {
      unawaited(refresh());
    }
  }

  /// Current immutable UI v2 Home snapshot.
  HomePresentationState get state => _state;

  /// Whether a refresh pass is currently running.
  bool get isRefreshing => _isRefreshing;

  /// Returns whether [id] is enabled in `settings.homeSections`.
  bool isSectionVisible(HomeSectionId id) =>
      settingsStore.settings.homeSections[id.settingsKey] ?? true;

  /// Updates the visibility of [id] in `settings.homeSections`.
  ///
  /// The toggle UI lives in Settings; this setter updates persisted settings
  /// and notifies listeners immediately.
  void setSectionVisible(HomeSectionId id, bool visible) {
    if (_disposed) return;
    if (isSectionVisible(id) == visible) return;
    settingsStore.update((current) {
      final next = Map<String, bool>.from(current.homeSections);
      next[id.settingsKey] = visible;
      return current.copyWith(homeSections: next);
    });
  }

  /// Re-evaluates the injected [clock] and updates greeting/date metadata.
  void refreshGreeting() {
    if (_disposed) return;
    _rebuildAndNotify();
  }

  /// Refreshes all Home sections using read-only repository APIs.
  ///
  /// Uses stale-while-revalidate: existing loaded items stay visible while a
  /// subsequent refresh runs. Individual query failures mark only that section
  /// as [HomeSectionStatus.error] without discarding healthy sections.
  Future<void> refresh() async {
    if (_disposed) return;
    if (_isRefreshing) {
      _pendingRefresh = true;
      return;
    }
    _isRefreshing = true;

    try {
      final nowRaw = clock();

      final trackCountFuture = _runTrackCount();
      final jumpBackFuture = _runSectionQuery(
        HomeSectionId.jumpBackIn,
        () async {
          final albums = await repository.recentAlbumsPlayed(limit: rowLimit);
          return albums.map(_albumToItem).toList(growable: false);
        },
      );
      final recentlyAddedFuture = _runSectionQuery(
        HomeSectionId.recentlyAdded,
        () async {
          final albums = await repository.recentlyAddedAlbums(limit: rowLimit);
          return albums.map(_albumToItem).toList(growable: false);
        },
      );
      final rediscoverFuture = _runSectionQuery(
        HomeSectionId.rediscover,
        () async {
          final tracks = await repository.forgottenFavorites(
            olderThan: forgottenOlderThan,
            limit: rowLimit,
            now: nowRaw,
          );
          return tracks.map(_trackToItem).toList(growable: false);
        },
      );
      final smartPlaylistsFuture = _runSectionQuery(
        HomeSectionId.smartPlaylists,
        () async {
          final List<SmartPlaylist> smarts;
          if (collections != null && collections!.isLoaded) {
            smarts = collections!.smartPlaylists;
          } else {
            smarts = await repository.listSmartPlaylists();
          }
          return smarts
              .where((sp) => !sp.isHidden)
              .take(rowLimit)
              .map(_smartPlaylistToItem)
              .toList(growable: false);
        },
      );

      await Future.wait<void>([
        trackCountFuture,
        jumpBackFuture,
        recentlyAddedFuture,
        rediscoverFuture,
        smartPlaylistsFuture,
      ]);

      if (_disposed) return;
      _hasCompletedInitialLoad = true;
      _rebuildAndNotify();
    } finally {
      _isRefreshing = false;
      if (_pendingRefresh && !_disposed) {
        _pendingRefresh = false;
        await refresh();
      } else {
        _pendingRefresh = false;
      }
    }
  }

  /// Resumes the saved session via the wrapped P0b [HomeController].
  ///
  /// When every saved track is missing (`restoredCount == 0 && droppedCount > 0`),
  /// transitions the hero card to [HomeHeroMode.staleSession].
  Future<SessionRestoreResult> resumeSavedSession({
    Future<bool> Function(String path)? fileExistsChecker,
  }) async {
    if (_disposed) return SessionRestoreResult.empty;
    final effectiveChecker = fileExistsChecker ?? this.fileExistsChecker;
    final result = await homeController.resumeSavedSession(
      settingsStore: settingsStore,
      fileExistsChecker: effectiveChecker,
    );
    if (_disposed) return result;
    if (result.restoredCount > 0) {
      _staleSessionDetected = false;
      _staleDroppedCount = 0;
    } else if (result.droppedCount > 0) {
      _staleSessionDetected = true;
      _staleDroppedCount = result.droppedCount;
      _lastCheckedSession = sessionStore?.session;
    }
    _rebuildAndNotify();
    return result;
  }

  /// Toggles play/pause on the active playback controller.
  Future<void> togglePlayPause() async {
    if (_disposed) return;
    await playbackController.togglePlayPause();
  }

  /// Jumps directly to an item from the hero card's "UP NEXT" well when live.
  Future<void> playUpNextItem(HomeUpNextItem item) async {
    if (_disposed) return;
    final index = item.queueIndex;
    if (index == null) return;
    await playbackController.playTrack(index);
  }

  /// Shuffles all library tracks and begins playback using existing read-only
  /// repository APIs and [PlaybackController.playShuffled].
  Future<void> shuffleLibrary() async {
    if (_disposed) return;
    try {
      final cached = dataCache.tracks;
      final tracks = (cached != null && cached.isNotEmpty)
          ? cached
          : await repository.listTracks();
      if (_disposed || tracks.isEmpty) return;
      final sources =
          tracks.map((t) => t.toAudioSource()).toList(growable: false);
      await playbackController.playShuffled(
        sources,
        random: shuffleRandom,
      );
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'Failed to shuffle library from Home',
        e,
        st,
      );
    }
  }

  /// Plays all tracks of [album] via [HomeController.playTracks].
  Future<void> playAlbum(AlbumSummary album) async {
    if (_disposed) return;
    try {
      final tracks = await repository.tracksOfAlbum(
        album.album,
        albumArtist: album.albumArtist,
        albumKey: album.identityKey,
      );
      if (_disposed || tracks.isEmpty) return;
      await homeController.playTracks(tracks, source: 'album');
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'Failed to play album "${album.album}" from Home',
        e,
        st,
      );
    }
  }

  /// Plays a single [track] via [HomeController.playTrack].
  Future<void> playTrack(Track track) async {
    if (_disposed) return;
    await homeController.playTrack(track);
  }

  /// Plays all resolvable tracks of [playlist] via [HomeController.playTracks].
  Future<void> playPlaylist(PlaylistSummary playlist) async {
    if (_disposed) return;
    try {
      final entries = await repository.playlistEntries(playlist.id);
      final tracks = entries
          .map((entry) => entry.track)
          .whereType<Track>()
          .toList(growable: false);
      if (_disposed || tracks.isEmpty) return;
      await homeController.playTracks(tracks, source: 'playlist');
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'Failed to play playlist "${playlist.name}" from Home',
        e,
        st,
      );
    }
  }

  /// Evaluates and plays [smartPlaylist] via [HomeController.playTracks].
  Future<void> playSmartPlaylist(SmartPlaylist smartPlaylist) async {
    if (_disposed || smartPlaylist.hasInvalidRules) return;
    try {
      final tracks = await repository.evaluateSmartPlaylist(smartPlaylist.id);
      if (_disposed || tracks.isEmpty) return;
      await homeController.playTracks(tracks, source: 'playlist');
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'Failed to play smart playlist "${smartPlaylist.name}" from Home',
        e,
        st,
      );
    }
  }

  /// Plays all tracks of [artist] via [HomeController.playTracks].
  Future<void> playArtist(ArtistSummary artist) async {
    if (_disposed) return;
    try {
      final tracks = await repository.tracksOfArtist(
        artist.name,
        artistKey: artist.key,
      );
      if (_disposed || tracks.isEmpty) return;
      await homeController.playTracks(tracks, source: 'artist');
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'Failed to play artist "${artist.name}" from Home',
        e,
        st,
      );
    }
  }

  /// Dispatches card playback according to [item.kind].
  Future<void> playSectionItem(HomeSectionItem item) async {
    if (item.unavailable) return;
    switch (item.kind) {
      case HomeCardKind.album:
        final album = item.album;
        if (album != null) await playAlbum(album);
      case HomeCardKind.track:
        final track = item.track;
        if (track != null) await playTrack(track);
      case HomeCardKind.playlist:
        final playlist = item.playlist;
        if (playlist != null) await playPlaylist(playlist);
      case HomeCardKind.smartPlaylist:
        final smart = item.smartPlaylist;
        if (smart != null) await playSmartPlaylist(smart);
      case HomeCardKind.artist:
        final artist = item.artist;
        if (artist != null) await playArtist(artist);
    }
  }

  Future<void> _runTrackCount() async {
    try {
      final count = await repository.trackCount();
      if (_disposed) return;
      _libraryTrackCount = count;
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'trackCount query failed on Home refresh',
        e,
        st,
      );
    }
  }

  Future<void> _runSectionQuery(
    HomeSectionId id,
    Future<List<HomeSectionItem>> Function() run,
  ) async {
    try {
      final items = await run();
      if (_disposed) return;
      _sectionItems[id] = List<HomeSectionItem>.unmodifiable(items);
      _sectionStatuses[id] =
          items.isEmpty ? HomeSectionStatus.empty : HomeSectionStatus.loaded;
      _sectionErrors[id] = null;
    } catch (e, st) {
      AppLogger.instance.warn(
        'HomePresentationController',
        'Home section "${id.settingsKey}" query failed',
        e,
        st,
      );
      if (_disposed) return;
      _sectionItems[id] = const [];
      _sectionStatuses[id] = HomeSectionStatus.error;
      _sectionErrors[id] = 'error.unexpected';
    }
  }

  HomeSectionItem _albumToItem(AlbumSummary album) {
    final identity = AlbumIdentity.forSummary(album);
    return HomeSectionItem(
      id: identity,
      kind: HomeCardKind.album,
      title: album.album,
      subtitle: album.displayArtist ?? album.albumArtist,
      coverKey: album.coverKey,
      trackCount: album.trackCount,
      addedAt: album.addedAt,
      album: album,
    );
  }

  HomeSectionItem _trackToItem(Track track) {
    final rawTitle = track.title?.trim();
    final title = (rawTitle != null && rawTitle.isNotEmpty)
        ? rawTitle
        : p.basenameWithoutExtension(track.path);
    final unavailable = isTrackUnavailable?.call(track.path) ?? false;
    return HomeSectionItem(
      id: track.path,
      kind: HomeCardKind.track,
      title: title,
      subtitle: (track.artist?.trim().isNotEmpty == true)
          ? track.artist!.trim()
          : track.album,
      coverKey: track.coverKey,
      addedAt: track.addedAt,
      unavailable: unavailable,
      track: track,
    );
  }

  HomeSectionItem _smartPlaylistToItem(SmartPlaylist sp) {
    return HomeSectionItem(
      id: sp.id,
      kind: HomeCardKind.smartPlaylist,
      title: sp.name,
      trackCount: sp.trackCount,
      smartPlaylist: sp,
    );
  }

  void _onUpstreamChanged() {
    if (_disposed) return;
    _rebuildAndNotify();
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    _rebuildAndNotify();
  }

  void _onDataCacheChanged() {
    if (_disposed) return;
    final nextRevision = dataCache.revision;
    if (nextRevision != _lastCacheRevision) {
      _lastCacheRevision = nextRevision;
      unawaited(refresh());
    }
  }

  void _onCollectionsChanged() {
    if (_disposed) return;
    final col = collections;
    if (col == null || !col.isLoaded) return;
    final items = col.smartPlaylists
        .where((sp) => !sp.isHidden)
        .take(rowLimit)
        .map(_smartPlaylistToItem)
        .toList(growable: false);
    _sectionItems[HomeSectionId.smartPlaylists] =
        List<HomeSectionItem>.unmodifiable(items);
    _sectionStatuses[HomeSectionId.smartPlaylists] =
        items.isEmpty ? HomeSectionStatus.empty : HomeSectionStatus.loaded;
    _sectionErrors[HomeSectionId.smartPlaylists] = null;
    _rebuildAndNotify();
  }

  void _onPlaybackChanged() {
    if (_disposed) return;
    _lastPositionSec = playbackController.currentPosition.inSeconds;
    _lastDurationSec = playbackController.currentDuration.inSeconds;
    if (playbackController.queue.current != null) {
      _staleSessionDetected = false;
      _staleDroppedCount = 0;
    }
    _rebuildAndNotify();
  }

  void _onPositionTick(Duration position) {
    if (_disposed) return;
    final sec = position.inSeconds;
    if (sec == _lastPositionSec) return;
    _lastPositionSec = sec;
    if (!homeController.nowPlaying.hasTrack) return;
    _rebuildAndNotify();
  }

  void _onDurationChanged(Duration duration) {
    if (_disposed) return;
    final sec = duration.inSeconds;
    if (sec == _lastDurationSec) return;
    _lastDurationSec = sec;
    if (!homeController.nowPlaying.hasTrack) return;
    _rebuildAndNotify();
  }

  Track? _findCachedTrack(String uri) {
    final tracks = dataCache.tracks;
    if (tracks == null || tracks.isEmpty || uri.isEmpty) return null;
    final key = FilePathUtils.canonicalKey(uri);
    for (final track in tracks) {
      if (track.path == uri || FilePathUtils.canonicalKey(track.path) == key) {
        return track;
      }
    }
    return null;
  }

  HomeGreetingData _buildGreeting() {
    final nowRaw = clock();
    final localNow = nowRaw.isUtc ? nowRaw.toLocal() : nowRaw;
    final trimmedName = settingsStore.settings.userName.trim();
    return HomeGreetingData(
      now: localNow,
      period: homeGreetingPeriodFor(localNow),
      greetingKey: homeGreetingKey(localNow, hasName: trimmedName.isNotEmpty),
      userName: trimmedName,
    );
  }

  HomeContinueState _buildContinueState() {
    final hasTracks = _libraryTrackCount > 0 ||
        (dataCache.tracks != null && dataCache.tracks!.isNotEmpty);
    final liveCurrent = playbackController.queue.current;

    if (liveCurrent != null) {
      final np = homeController.nowPlaying;
      final extras = liveCurrent.extras ?? const <String, String>{};
      final cached = _findCachedTrack(liveCurrent.uri);
      final rawTitle = extras['title']?.trim();
      final title = (rawTitle != null && rawTitle.isNotEmpty)
          ? rawTitle
          : (np.hasTrack && np.uri == liveCurrent.uri && np.title.isNotEmpty
              ? np.title
              : (cached?.title?.trim().isNotEmpty == true
                  ? cached!.title!.trim()
                  : p.basenameWithoutExtension(liveCurrent.uri)));
      final artist = (extras['artist']?.trim().isNotEmpty == true)
          ? extras['artist']!.trim()
          : (cached?.artist ?? np.artist);
      final album = (extras['album']?.trim().isNotEmpty == true)
          ? extras['album']!.trim()
          : (cached?.album ?? np.album);
      final coverKey = (extras['coverKey']?.trim().isNotEmpty == true)
          ? extras['coverKey']!.trim()
          : (cached?.coverKey ?? np.coverKey);
      final posMs = playbackController.currentPosition.inMilliseconds;
      var durMs = playbackController.currentDuration.inMilliseconds;
      if (durMs <= 0) {
        durMs = cached?.durationMs ?? 0;
      }
      return HomeContinueState(
        mode: HomeHeroMode.nowPlaying,
        title: title,
        artist: artist,
        album: album,
        coverKey: coverKey,
        isPlaying: playbackController.currentState == PlaybackState.playing,
        positionMs: posMs < 0 ? 0 : posMs,
        durationMs: durMs < 0 ? 0 : durMs,
        upNext: _buildLiveUpNext(),
        hasLibraryTracks: hasTracks,
      );
    }

    final liveSession = sessionStore?.session ?? homeController.resumeSession?.session;
    final sessionAllowed = settingsStore.settings.resumeSession;
    if (liveSession != null && liveSession.isNotEmpty && sessionAllowed) {
      if (_lastCheckedSession != liveSession) {
        _staleSessionDetected = false;
        _staleDroppedCount = 0;
      }

      final targetItem = _resolveSavedTargetItem(liveSession);
      final targetUri = targetItem?.uri;
      final cached = targetUri != null ? _findCachedTrack(targetUri) : null;
      final extras = targetItem?.extras ?? const <String, String>{};
      final rawTitle = extras['title']?.trim();
      final title = (rawTitle != null && rawTitle.isNotEmpty)
          ? rawTitle
          : (cached?.title?.trim().isNotEmpty == true
              ? cached!.title!.trim()
              : (targetUri != null ? p.basenameWithoutExtension(targetUri) : ''));
      final artist = (extras['artist']?.trim().isNotEmpty == true)
          ? extras['artist']!.trim()
          : cached?.artist;
      final coverKey = (extras['coverKey']?.trim().isNotEmpty == true)
          ? extras['coverKey']!.trim()
          : cached?.coverKey;
      final isUnavailable = targetUri != null &&
          (isTrackUnavailable?.call(targetUri) ?? false);

      if (_staleSessionDetected || isUnavailable) {
        return HomeContinueState(
          mode: HomeHeroMode.staleSession,
          title: title,
          artist: artist,
          coverKey: coverKey,
          savedTrackCount: liveSession.queue.length,
          hasLibraryTracks: hasTracks,
          staleDroppedCount: _staleDroppedCount > 0
              ? _staleDroppedCount
              : liveSession.queue.length,
        );
      }

      final rawDur = int.tryParse(extras['durationMs'] ?? '') ?? 0;
      final durationMs = rawDur > 0 ? rawDur : (cached?.durationMs ?? 0);
      final album = (extras['album']?.trim().isNotEmpty == true)
          ? extras['album']!.trim()
          : cached?.album;

      return HomeContinueState(
        mode: HomeHeroMode.resume,
        title: title,
        artist: artist,
        album: album,
        coverKey: coverKey,
        positionMs: liveSession.positionMs < 0 ? 0 : liveSession.positionMs,
        durationMs: durationMs < 0 ? 0 : durationMs,
        savedTrackCount: liveSession.queue.length,
        upNext: _buildSavedUpNext(liveSession, targetItem),
        hasLibraryTracks: hasTracks,
      );
    }

    return HomeContinueState(
      mode: HomeHeroMode.idle,
      hasLibraryTracks: hasTracks,
    );
  }

  SavedSessionItem? _resolveSavedTargetItem(SavedSession session) {
    if (session.queue.isEmpty) return null;
    if (session.currentEntryId != null) {
      for (final item in session.queue) {
        if (item.entryId == session.currentEntryId) return item;
      }
    }
    if (session.currentIndex >= 0 &&
        session.currentIndex < session.queue.length) {
      return session.queue[session.currentIndex];
    }
    return session.queue.first;
  }

  List<HomeUpNextItem> _buildLiveUpNext() {
    final queue = playbackController.queue;
    final currentIdx = queue.currentIndex;
    if (currentIdx < 0) return const [];
    final items = queue.items;
    final result = <HomeUpNextItem>[];
    for (var i = currentIdx + 1; i < items.length && result.length < 2; i++) {
      final src = items[i];
      result.add(_audioSourceToUpNext(src, queueIndex: i));
    }
    return List<HomeUpNextItem>.unmodifiable(result);
  }

  List<HomeUpNextItem> _buildSavedUpNext(
    SavedSession session,
    SavedSessionItem? target,
  ) {
    if (session.queue.isEmpty) return const [];
    var startIdx = 0;
    if (target != null) {
      final found = session.queue.indexOf(target);
      if (found >= 0) {
        startIdx = found + 1;
      }
    }
    final result = <HomeUpNextItem>[];
    for (var i = startIdx; i < session.queue.length && result.length < 2; i++) {
      final item = session.queue[i];
      result.add(_audioSourceToUpNext(item.toAudioSource()));
    }
    return List<HomeUpNextItem>.unmodifiable(result);
  }

  HomeUpNextItem _audioSourceToUpNext(AudioSource src, {int? queueIndex}) {
    final extras = src.extras ?? const <String, String>{};
    final cached = _findCachedTrack(src.uri);
    final rawTitle = extras['title']?.trim();
    final title = (rawTitle != null && rawTitle.isNotEmpty)
        ? rawTitle
        : (cached?.title?.trim().isNotEmpty == true
            ? cached!.title!.trim()
            : p.basenameWithoutExtension(src.uri));
    final artist = (extras['artist']?.trim().isNotEmpty == true)
        ? extras['artist']!.trim()
        : cached?.artist;
    final coverKey = (extras['coverKey']?.trim().isNotEmpty == true)
        ? extras['coverKey']!.trim()
        : cached?.coverKey;
    final rawDur = int.tryParse(extras['durationMs'] ?? '') ?? 0;
    final durationMs = rawDur > 0 ? rawDur : (cached?.durationMs ?? 0);
    return HomeUpNextItem(
      title: title,
      artist: artist,
      coverKey: coverKey,
      durationMs: durationMs < 0 ? 0 : durationMs,
      queueIndex: queueIndex,
    );
  }

  HomePresentationState _buildState() {
    final visibility = <HomeSectionId, bool>{
      for (final id in HomeSectionId.values) id: isSectionVisible(id),
    };
    final sections = <HomeSectionState>[
      for (final id in HomeSectionId.rowSections)
        HomeSectionState(
          id: id,
          visible: visibility[id] ?? true,
          status: _sectionStatuses[id] ?? HomeSectionStatus.loading,
          items: _sectionItems[id] ?? const [],
          errorMessageKey: _sectionErrors[id],
        ),
    ];

    final allRowsErrored = _hasCompletedInitialLoad &&
        sections.every((s) => s.status == HomeSectionStatus.error);
    final hasAnyItems = sections.any((s) => s.hasItems);
    final isLibraryEmpty =
        _hasCompletedInitialLoad && _libraryTrackCount == 0 && !hasAnyItems;

    return HomePresentationState(
      greeting: _buildGreeting(),
      continueListeningVisible:
          visibility[HomeSectionId.continueListening] ?? true,
      continueState: _buildContinueState(),
      sections: List<HomeSectionState>.unmodifiable(sections),
      sectionVisibility: Map<HomeSectionId, bool>.unmodifiable(visibility),
      isInitialLoading: !_hasCompletedInitialLoad,
      isLibraryEmpty: isLibraryEmpty,
      errorMessageKey: allRowsErrored ? 'error.unexpected' : null,
    );
  }

  void _rebuildAndNotify() {
    _state = _buildState();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    homeController.removeListener(_onUpstreamChanged);
    settingsStore.removeListener(_onSettingsChanged);
    dataCache.removeListener(_onDataCacheChanged);
    collections?.removeListener(_onCollectionsChanged);
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    if (_ownsHomeController) {
      homeController.dispose();
    }
    super.dispose();
  }
}
