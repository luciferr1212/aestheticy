import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../audio/audio_models.dart';
import '../../../audio/playback_controller.dart';
import '../../../diagnostics/app_logger.dart';
import '../../../library/album_identity.dart';
import '../../../library/artist_splitter.dart';
import '../../../library/folder_availability_service.dart';
import '../../../library/library_repository.dart';
import '../../../library/models.dart';
import '../../../library/text_normalizer.dart';
import '../../../library/track_audio_source_mapper.dart';
import '../../../ui/artist_names/artist_name_store.dart';
import '../../../ui/library/library_data_cache.dart';
import '../../../ui/settings/settings_store.dart';
import '../../collections/user_collections.dart';
import '../../library/tracks/tracks_models.dart';
import '../../shell/shell_controller.dart';
import 'albums_models.dart';

/// Pure UI-agnostic controller for the UI v2 Album detail screen
/// (`V2AlbumDetailScreen`).
///
/// Extracts all business logic from legacy `AlbumDetailView` while reusing the
/// P8 [TrackActionsHost] / [TrackContextAction] contract for track-row actions:
/// - Async track loading with stale-request cancellation & metadata hydration
/// - Multi-disc grouping (`Track.discNo`) when >1 distinct positive disc exists
/// - Totals (`trackCount`, `totalDurationMs`)
/// - Album-level actions (`playAlbum`, `shuffleAlbum`, `addAlbumToQueue`)
/// - Track-level actions (`playAt`, `playNextTracks`, `addTracksToQueue`,
///   `toggleFavorite`, `setRating`, `addTracksToPlaylist`, `createPlaylistAndAdd`)
/// - Keyboard selection (`selectOnly`, `toggleSelection`, `selectRangeTo`,
///   `clearSelection`, `moveFocus`, `playFocusedOrSelected`)
/// - Artist link resolution & navigation via [ShellController]
class AlbumDetailController extends ChangeNotifier implements TrackActionsHost {
  /// Library repository for `tracksOfAlbum` and artist alias/no-split lookup.
  final LibraryRepository repository;

  /// Audio playback controller.
  final PlaybackController playbackController;

  /// Settings store (read for `artistNameMode`, etc.).
  final SettingsStore settingsStore;

  /// Optional user collections store (favorites, ratings, playlists).
  final UserCollections? collections;

  /// Optional shell controller for Back and Artist detail navigation.
  final ShellController? shellController;

  /// Optional in-memory library data cache for refresh after scans.
  final LibraryDataCache? dataCache;

  /// Optional folder availability service for unavailable-track guards.
  final FolderAvailabilityService? folderAvailability;

  /// Optional display-only artist name translation store.
  final ArtistNameStore? artistNameStore;

  /// Optional injectable predicate marking tracks unavailable in tests/previews.
  final bool Function(Track track)? isTrackUnavailable;

  /// Optional fallback callback invoked when opening an artist target.
  final void Function(String artistKey, {ArtistSummary? artist})? onOpenArtist;

  late AlbumSummary _album;
  List<Track> _tracks = const [];
  List<AlbumDiscGroup> _discGroups = const [];
  int _totalDurationMs = 0;
  bool _isLoading = true;
  bool _refreshedFromCache = false;
  String? _errorMessageKey;

  String? _currentPlayingPath;
  bool _isPlaying = false;

  final Set<int> _selectedIndices = <int>{};
  int? _focusedIndex;
  int? _anchorIndex;

  int _loadRequestId = 0;
  bool _disposed = false;

  StreamSubscription<AudioSource?>? _currentSub;
  StreamSubscription<PlaybackState>? _stateSub;

  /// Creates an [AlbumDetailController].
  AlbumDetailController({
    required AlbumSummary album,
    required this.repository,
    required this.playbackController,
    required this.settingsStore,
    this.collections,
    this.shellController,
    this.dataCache,
    this.folderAvailability,
    this.artistNameStore,
    this.isTrackUnavailable,
    this.onOpenArtist,
    bool autoLoad = true,
  }) {
    _album = album;
    _syncPlaybackSnapshot();

    collections?.addListener(_onCollectionsChanged);
    dataCache?.addListener(_onCacheChanged);
    folderAvailability?.addListener(_onAvailabilityChanged);
    artistNameStore?.addListener(_onArtistNamesChanged);

    _currentSub = playbackController.currentStream.listen((_) {
      _syncPlaybackSnapshot();
      if (!_disposed) notifyListeners();
    });
    _stateSub = playbackController.stateStream.listen((_) {
      _syncPlaybackSnapshot();
      if (!_disposed) notifyListeners();
    });

    if (autoLoad) {
      unawaited(load());
    }
  }

  // ── Public read-only state ────────────────────────────────────────────────

  /// Hydrated album metadata summary.
  AlbumSummary get album => _album;

  /// Ordered flat list of tracks on this album.
  List<Track> get tracks => _tracks;

  /// Track count displayed in the header (live loaded count once loaded).
  int get trackCount =>
      (_tracks.isNotEmpty || !_isLoading || _refreshedFromCache)
          ? _tracks.length
          : _album.trackCount;

  /// Total duration of all loaded tracks in milliseconds.
  int get totalDurationMs => _totalDurationMs;

  /// Whether track loading is still in progress.
  bool get isLoading => _isLoading;

  /// Optional localization error key if loading failed.
  String? get errorMessageKey => _errorMessageKey;

  /// Whether the loaded album has zero tracks.
  bool get isEmpty => !_isLoading && _tracks.isEmpty;

  /// Ordered disc sections (`discNumber`, `tracks`, `startIndex`).
  List<AlbumDiscGroup> get discGroups => _discGroups;

  /// `true` only when loaded tracks span more than one distinct positive disc.
  bool get hasMultipleDiscs => _discGroups.length > 1;

  /// Raw album artist tag used for display and artist-link navigation.
  String? get rawAlbumArtist {
    final candidate = _album.displayArtist ?? _album.albumArtist;
    if (candidate == null) return null;
    final trimmed = candidate.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Whether the album header artist text can navigate to an Artist detail screen.
  bool get canOpenArtist {
    final raw = rawAlbumArtist;
    return raw != null && raw.isNotEmpty && raw != 'various';
  }

  /// Currently loaded track URI in playback.
  String? get currentPlayingPath => _currentPlayingPath;

  /// Whether audio playback is actively playing.
  bool get isPlaying => _isPlaying;

  /// Unmodifiable view of selected flat row indices.
  Set<int> get selectedIndices => Set<int>.unmodifiable(_selectedIndices);

  /// Count of selected rows.
  int get selectedCount => _selectedIndices.length;

  /// Whether at least one row is selected.
  bool get hasSelection => _selectedIndices.isNotEmpty;

  /// Currently keyboard-focused flat row index.
  int? get focusedIndex => _focusedIndex;

  /// Anchor row index for Shift range selection.
  int? get anchorIndex => _anchorIndex;

  /// Selected tracks ordered by flat index.
  List<Track> get selectedTracks {
    if (_selectedIndices.isEmpty) return const [];
    final indices = _selectedIndices.toList()..sort();
    return [
      for (final i in indices)
        if (i >= 0 && i < _tracks.length) _tracks[i],
    ];
  }

  /// Whether flat row [index] is selected.
  bool isSelected(int index) => _selectedIndices.contains(index);

  /// Whether [track] matches the currently loaded playback track.
  bool isNowPlaying(Track track) {
    final active = _currentPlayingPath;
    if (active == null) return false;
    return active == track.path || active == 'file://${track.path}';
  }

  /// Whether [track] belongs to an unavailable folder or is marked missing.
  bool isUnavailable(Track track) {
    if (isTrackUnavailable?.call(track) ?? false) return true;
    if (track.folderId > 0) {
      final entry = folderAvailability?.entryFor(track.folderId);
      if (entry?.status == FolderStatus.unavailable) return true;
    }
    return false;
  }

  /// Optional unavailable folder path tooltip for [track].
  String? unavailableFolderPath(Track track) {
    if (track.folderId <= 0) return null;
    final entry = folderAvailability?.entryFor(track.folderId);
    if (entry?.status == FolderStatus.unavailable) {
      return entry?.path;
    }
    return null;
  }

  /// Whether [track] is marked favourite.
  bool isFavorite(Track track) => collections?.isFavorite(track.path) ?? false;

  @override
  int ratingOf(Track track) => collections?.ratingOf(track.path) ?? 0;

  @override
  List<PlaylistSummary> get playlists =>
      collections?.playlists ?? const <PlaylistSummary>[];

  /// Whether user data is currently in safe read-only mode.
  bool get isReadOnly => collections?.isReadOnly ?? false;

  /// Whether at least one track on the album is playable.
  bool get hasPlayableTracks => _tracks.any((t) => !isUnavailable(t));

  // ── Loading & album switching ─────────────────────────────────────────────

  /// Switches the controller to a new [album] and reloads if its identity changed.
  void setAlbum(AlbumSummary album) {
    if (_disposed) return;
    if (AlbumIdentity.forSummary(_album) == AlbumIdentity.forSummary(album)) {
      if (_album != album) {
        _album = album;
        notifyListeners();
      }
      return;
    }
    _album = album;
    _tracks = const [];
    _discGroups = const [];
    _totalDurationMs = 0;
    _refreshedFromCache = false;
    _isLoading = true;
    _errorMessageKey = null;
    _clearSelectionInternal();
    notifyListeners();
    unawaited(load());
  }

  /// Loads tracks for [_album] from [repository] and hydrates summary metadata.
  Future<void> load() async {
    if (_disposed) return;
    final reqId = ++_loadRequestId;
    if (_tracks.isEmpty) {
      _isLoading = true;
      _errorMessageKey = null;
      notifyListeners();
    }

    try {
      final loaded = await repository.tracksOfAlbum(
        _album.album,
        albumArtist: _album.albumArtist ??
            (_album.displayArtist != 'various' ? _album.displayArtist : null),
        albumKey: _album.identityKey,
      );
      if (_disposed || reqId != _loadRequestId) return;

      _tracks = List<Track>.unmodifiable(loaded);
      _album = hydrateAlbumSummary(_album, loaded);
      _discGroups = groupAlbumTracksByDisc(loaded);
      _totalDurationMs = _computeDurationMs(loaded);
      _isLoading = false;
      _errorMessageKey = null;
      _pruneSelection();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumDetailController',
        'Failed loading tracks for album "${_album.album}"',
        e,
        st,
      );
      if (_disposed || reqId != _loadRequestId) return;
      _isLoading = false;
      _errorMessageKey = 'error.libraryLoadFailed';
      notifyListeners();
    }
  }

  // ── Album-level actions ───────────────────────────────────────────────────

  /// Plays the album sequentially starting at [startIndex], skipping unavailable tracks.
  Future<void> playAlbum({int startIndex = 0}) async {
    if (_disposed || _tracks.isEmpty) return;
    final playable = <Track>[];
    var mappedStart = 0;
    for (var i = 0; i < _tracks.length; i++) {
      final t = _tracks[i];
      if (isUnavailable(t)) continue;
      if (i == startIndex) mappedStart = playable.length;
      playable.add(t);
    }
    if (playable.isEmpty) return;
    if (startIndex >= 0 &&
        startIndex < _tracks.length &&
        isUnavailable(_tracks[startIndex])) {
      return;
    }
    final sources = [for (final t in playable) t.toAudioSource()];
    await playbackController.playQueue(
      sources,
      startIndex: mappedStart,
      source: 'album',
    );
  }

  /// Shuffles all playable tracks on the album.
  Future<void> shuffleAlbum() async {
    if (_disposed || _tracks.isEmpty) return;
    final sources = [
      for (final t in _tracks)
        if (!isUnavailable(t)) t.toAudioSource(),
    ];
    if (sources.isEmpty) return;
    await playbackController.playShuffled(sources, source: 'album');
  }

  /// Appends all playable tracks of this album to the playback queue.
  Future<void> addAlbumToQueue() => addTracksToQueue(_tracks);

  /// Inserts all playable tracks of this album to play next in the queue.
  Future<void> playNextAlbum() => playNextTracks(_tracks);

  // ── TrackActionsHost & selection ──────────────────────────────────────────

  @override
  Future<void> playAt(int index) {
    if (index < 0 || index >= _tracks.length) return Future<void>.value();
    return playAlbum(startIndex: index);
  }

  /// Plays the focused or first selected row, or the album from start if none.
  Future<void> playFocusedOrSelected() {
    if (_focusedIndex != null &&
        _focusedIndex! >= 0 &&
        _focusedIndex! < _tracks.length) {
      return playAt(_focusedIndex!);
    }
    if (_selectedIndices.isNotEmpty) {
      final first = _selectedIndices.reduce((a, b) => a < b ? a : b);
      return playAt(first);
    }
    return playAlbum();
  }

  @override
  Future<void> playNextTracks(List<Track> targets) async {
    if (_disposed) return;
    final sources = [
      for (final t in targets)
        if (!isUnavailable(t)) t.toAudioSource(),
    ];
    if (sources.isEmpty) return;
    await playbackController.playNext(sources);
  }

  @override
  Future<void> addTracksToQueue(List<Track> targets) async {
    if (_disposed) return;
    final sources = [
      for (final t in targets)
        if (!isUnavailable(t)) t.toAudioSource(),
    ];
    if (sources.isEmpty) return;
    await playbackController.addToQueue(sources);
  }

  @override
  Future<void> toggleFavorite(Track track) async {
    final c = collections;
    if (_disposed || c == null || c.isReadOnly) return;
    await c.toggleFavorite(track.path, track: track);
  }

  @override
  Future<void> setRating(Track track, int rating) async {
    final c = collections;
    if (_disposed || c == null || c.isReadOnly) return;
    await c.setRating(track.path, rating);
  }

  @override
  Future<void> addTracksToPlaylist(int playlistId, List<Track> targets) async {
    final c = collections;
    if (_disposed || c == null || c.isReadOnly) return;
    final paths = [
      for (final t in targets)
        if (!isUnavailable(t)) t.path,
    ];
    if (paths.isEmpty) return;
    await c.addToPlaylist(playlistId, paths);
  }

  @override
  Future<PlaylistSummary?> createPlaylistAndAdd(
    String name,
    List<Track> targets,
  ) async {
    final c = collections;
    if (_disposed || c == null || c.isReadOnly) return null;
    final validationError = validateNewPlaylistName(name, c.playlists);
    if (validationError != null) return null;
    final trimmed = name.trim();
    final created = await c.createPlaylist(trimmed);
    await addTracksToPlaylist(created.id, targets);
    return created;
  }

  @override
  List<TrackContextAction> contextActionsFor(Track track) {
    final playable = !isUnavailable(track);
    final hasCollections = collections != null;
    final writable = hasCollections && !isReadOnly;
    final fav = isFavorite(track);
    final rating = ratingOf(track);

    return [
      TrackContextAction(
        id: TrackContextActionId.play,
        labelKey: 'menu.play',
        enabled: playable,
        visible: true,
      ),
      TrackContextAction(
        id: TrackContextActionId.playNext,
        labelKey: 'menu.playNext',
        enabled: playable,
        visible: true,
      ),
      TrackContextAction(
        id: TrackContextActionId.addToQueue,
        labelKey: 'menu.addToQueue',
        enabled: playable,
        visible: true,
      ),
      TrackContextAction(
        id: TrackContextActionId.addToPlaylist,
        labelKey: 'menu.addToPlaylist',
        enabled: playable && writable,
        visible: hasCollections,
      ),
      TrackContextAction(
        id: TrackContextActionId.toggleFavorite,
        labelKey: fav ? 'menu.removeFromFavorites' : 'menu.addToFavorites',
        enabled: writable,
        visible: hasCollections,
        isFavorite: fav,
      ),
      TrackContextAction(
        id: TrackContextActionId.rate,
        labelKey: 'menu.rate',
        enabled: writable,
        visible: hasCollections,
        currentRating: rating,
      ),
    ];
  }

  // ── Keyboard & mouse selection ────────────────────────────────────────────

  /// Selects a single row at [index].
  void selectOnly(int index) {
    if (_disposed || index < 0 || index >= _tracks.length) return;
    _selectedIndices
      ..clear()
      ..add(index);
    _anchorIndex = index;
    _focusedIndex = index;
    notifyListeners();
  }

  /// Toggles selection of [index] (Ctrl+click).
  void toggleSelection(int index) {
    if (_disposed || index < 0 || index >= _tracks.length) return;
    if (!_selectedIndices.remove(index)) {
      _selectedIndices.add(index);
    }
    _anchorIndex = index;
    _focusedIndex = index;
    notifyListeners();
  }

  /// Selects an inclusive range from anchor to [index] (Shift+click).
  void selectRangeTo(int index) {
    if (_disposed || index < 0 || index >= _tracks.length) return;
    final anchor =
        (_anchorIndex ?? _focusedIndex ?? index).clamp(0, _tracks.length - 1);
    final start = anchor < index ? anchor : index;
    final end = anchor < index ? index : anchor;
    _selectedIndices.clear();
    for (var i = start; i <= end; i++) {
      _selectedIndices.add(i);
    }
    _anchorIndex = anchor;
    _focusedIndex = index;
    notifyListeners();
  }

  /// Clears all selected rows while preserving keyboard focus index.
  void clearSelection() {
    if (_disposed || _selectedIndices.isEmpty) return;
    _selectedIndices.clear();
    notifyListeners();
  }

  /// Moves keyboard focus by [delta] (`+1` down, `-1` up).
  void moveFocus(int delta, {bool extendSelection = false}) {
    if (_disposed || _tracks.isEmpty) return;
    final int next;
    if (_focusedIndex == null) {
      next = delta >= 0 ? 0 : _tracks.length - 1;
    } else {
      next = (_focusedIndex! + delta).clamp(0, _tracks.length - 1);
    }
    if (extendSelection) {
      selectRangeTo(next);
    } else {
      selectOnly(next);
    }
  }

  // ── Artist link & Back navigation ─────────────────────────────────────────

  /// Resolves the album's artist string into one or more navigation targets,
  /// honouring user `noSplit` and merged `alias` rules (matching
  /// `MetadataNavHelper.openArtist`).
  Future<List<ResolvedArtistTarget>> resolveArtistTargets() async {
    final raw = rawAlbumArtist;
    if (raw == null || raw.isEmpty || raw == 'various') return const [];

    Set<String> noSplitKeys = const {};
    final rawAliases = <String, String>{};
    final canonicalNames = <String, String>{};
    try {
      final noSplits = await repository.listNoSplit();
      noSplitKeys = {for (final e in noSplits) e.artistKey};
      final aliases = await repository.listAliases();
      for (final a in aliases) {
        rawAliases[a.aliasKey] = a.canonicalKey;
        canonicalNames[a.canonicalKey] = a.canonicalName;
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumDetailController',
        'Failed loading artist alias/no-split rules',
        e,
        st,
      );
    }

    final resolvedAliases = <String, String>{};
    for (final aliasKey in rawAliases.keys) {
      var cur = aliasKey;
      final visited = <String>{cur};
      while (rawAliases.containsKey(cur)) {
        final next = rawAliases[cur]!;
        if (!visited.add(next)) break;
        cur = next;
      }
      resolvedAliases[aliasKey] = cur;
    }

    String resolveAlias(String key) => resolvedAliases[key] ?? key;

    ArtistSummary resolveSummary(String key, String fallbackName) {
      final cachedArtists = dataCache?.artists;
      if (cachedArtists != null) {
        for (final a in cachedArtists) {
          if (a.key == key) return a;
        }
      }
      return ArtistSummary(
        key: key,
        name: canonicalNames[key] ?? fallbackName,
        albumCount: 0,
        trackCount: 0,
      );
    }

    final splits = ArtistSplitter.split(
      raw,
      noSplitKeys: noSplitKeys,
      resolveAlias: resolveAlias,
    );
    if (splits.isEmpty) {
      final key = resolveAlias(TextNormalizer.normalize(raw));
      final summary = resolveSummary(key, raw);
      return [
        ResolvedArtistTarget(
          key: key,
          name: canonicalNames[key] ?? raw,
          summary: summary,
        ),
      ];
    }

    return [
      for (final s in splits)
        ResolvedArtistTarget(
          key: s.key,
          name: canonicalNames[s.key] ?? s.name,
          summary: resolveSummary(s.key, s.name),
        ),
    ];
  }

  /// Navigates to Artist detail for [target].
  void openArtistTarget(ResolvedArtistTarget target) {
    if (_disposed) return;
    shellController?.openArtistDetail(target.key, artist: target.summary);
    onOpenArtist?.call(target.key, artist: target.summary);
  }

  /// Resolves the album artist and immediately opens it if unambiguous (1 target);
  /// returns all resolved targets so the UI can show a picker when >1.
  Future<List<ResolvedArtistTarget>> openArtistIfSingle() async {
    final targets = await resolveArtistTargets();
    if (_disposed) return const [];
    if (targets.length == 1) {
      openArtistTarget(targets.first);
    }
    return targets;
  }

  /// Navigates back through [ShellController].
  bool goBack() => shellController?.goBack() ?? false;

  // ── Internal listeners ────────────────────────────────────────────────────

  int _computeDurationMs(List<Track> list) {
    var total = 0;
    for (final t in list) {
      total += t.durationMs;
    }
    return total;
  }

  void _syncPlaybackSnapshot() {
    _currentPlayingPath = playbackController.queue.current?.uri;
    _isPlaying = playbackController.currentState == PlaybackState.playing;
  }

  void _clearSelectionInternal() {
    _selectedIndices.clear();
    _focusedIndex = null;
    _anchorIndex = null;
  }

  void _pruneSelection() {
    _selectedIndices.removeWhere((i) => i < 0 || i >= _tracks.length);
    if (_focusedIndex != null && _focusedIndex! >= _tracks.length) {
      _focusedIndex = _tracks.isEmpty ? null : _tracks.length - 1;
    }
    if (_anchorIndex != null && _anchorIndex! >= _tracks.length) {
      _anchorIndex = _tracks.isEmpty ? null : _tracks.length - 1;
    }
  }

  void _onCollectionsChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onAvailabilityChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onArtistNamesChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onCacheChanged() {
    if (_disposed) return;
    _refreshedFromCache = true;
    final cachedAlbums = dataCache?.albums;
    if (cachedAlbums != null) {
      final targetKey = AlbumIdentity.forSummary(_album);
      for (final a in cachedAlbums) {
        if (AlbumIdentity.forSummary(a) == targetKey) {
          if (a != _album) {
            _album = a;
            notifyListeners();
          }
          break;
        }
      }
    }
    unawaited(load());
  }

  @override
  void dispose() {
    _disposed = true;
    collections?.removeListener(_onCollectionsChanged);
    dataCache?.removeListener(_onCacheChanged);
    folderAvailability?.removeListener(_onAvailabilityChanged);
    artistNameStore?.removeListener(_onArtistNamesChanged);
    unawaited(_currentSub?.cancel());
    unawaited(_stateSub?.cancel());
    super.dispose();
  }
}
