import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../audio/audio_models.dart';
import '../../../audio/playback_controller.dart';
import '../../../diagnostics/app_logger.dart';
import '../../../library/folder_availability_service.dart';
import '../../../library/library_repository.dart';
import '../../../library/models.dart';
import '../../../library/sort_key.dart';
import '../../../library/track_audio_source_mapper.dart';
import '../../../ui/library/library_data_cache.dart';
import '../../../ui/settings/settings_store.dart';
import '../../collections/user_collections.dart';
import 'tracks_models.dart';

/// UI-agnostic controller extracted from legacy `TracksView` and shared with
/// [FavouritesController].
///
/// Owns:
/// - Track loading / cache sync / reactive favourites source
/// - Locale-aware sorting & persistence in [SettingsStore]
/// - Stale-guarded in-view search filter (`libraryTracks` mode)
/// - Single, Ctrl-toggle, Shift-range, and Select-all selection state
/// - Playback commands (`playAt`, `playAll`, `shuffleAll`, `playNext`,
///   `addToQueue`) that skip unavailable/missing tracks
/// - Collection actions (`toggleFavorite`, `setRating`, `addTracksToPlaylist`,
///   `createPlaylistAndAdd`) forwarded to [UserCollections]
/// - Context-menu action descriptors matching legacy `TrackActionsMenu`
class TracksController extends ChangeNotifier implements TrackActionsHost {
  /// Default sort options for the Tracks screen (exact legacy order).
  static const List<TrackSortField> kTracksSortOptions = [
    TrackSortField.title,
    TrackSortField.artist,
    TrackSortField.album,
    TrackSortField.duration,
    TrackSortField.recentlyAdded,
  ];

  /// Default sort options for the Favourites screen (exact legacy order).
  static const List<TrackSortField> kFavouritesSortOptions = [
    TrackSortField.recentlyAdded,
    TrackSortField.title,
    TrackSortField.artist,
    TrackSortField.album,
    TrackSortField.duration,
  ];

  /// Screen mode (`libraryTracks` vs `favourites`).
  final TracksScreenMode mode;

  /// Library repository used for loading & searching tracks.
  final LibraryRepository? repository;

  /// Playback controller for play / shuffle / queue commands.
  final PlaybackController playbackController;

  /// Settings store for sort preferences and persistence.
  final SettingsStore settingsStore;

  /// Optional user collections store (favorites, ratings, playlists).
  final UserCollections? collections;

  /// Optional in-memory library data cache for stale-while-revalidate.
  final LibraryDataCache? dataCache;

  /// Optional folder availability service for dimming offline folders.
  final FolderAvailabilityService? folderAvailability;

  /// Optional custom predicate marking individual tracks unavailable/missing
  /// (useful for tests and gallery previews).
  final bool Function(Track track)? isTrackUnavailable;

  List<Track> _rawTracks = const [];
  List<Track> _rawSearchResults = const [];
  List<Track> _displayTracks = const [];
  int _totalDurationMs = 0;

  bool _isLoading = true;
  String? _errorMessageKey;
  String _searchQuery = '';
  int _loadToken = 0;
  int _searchToken = 0;
  int _lastCacheRevision = -1;

  String? _currentPlayingPath;
  bool _isPlaying = false;

  // Cached sort settings so unrelated settings updates do not re-sort 10k rows.
  late TrackSortField _lastSortField;
  late bool _lastSortReversed;
  late bool _lastIgnoreLeadingArticles;
  late SortScriptOrder _lastScriptOrder;

  // Selection state.
  final Set<int> _selectedIndices = <int>{};
  int? _anchorIndex;
  int? _focusedIndex;

  // Diagnostic counter for tests proving O(1) state updates do not re-sort.
  int _sortRecomputeCount = 0;

  StreamSubscription<AudioSource?>? _currentSub;
  StreamSubscription<PlaybackState>? _stateSub;
  bool _disposed = false;

  /// Creates a [TracksController].
  TracksController({
    this.mode = TracksScreenMode.libraryTracks,
    this.repository,
    required this.playbackController,
    required this.settingsStore,
    this.collections,
    this.dataCache,
    this.folderAvailability,
    this.isTrackUnavailable,
    bool autoLoad = true,
  }) {
    _syncSortPrefsSnapshot();
    _currentPlayingPath = playbackController.queue.current?.uri;
    _isPlaying = playbackController.currentState == PlaybackState.playing;
    _lastCacheRevision = dataCache?.revision ?? -1;

    _currentSub = playbackController.currentStream.listen(_onCurrentChanged);
    _stateSub = playbackController.stateStream.listen(_onStateChanged);
    settingsStore.addListener(_onSettingsChanged);
    dataCache?.addListener(_onCacheChanged);
    collections?.addListener(_onCollectionsChanged);
    folderAvailability?.addListener(_onFolderAvailabilityChanged);

    if (mode == TracksScreenMode.favourites) {
      _rawTracks = List<Track>.from(collections?.favoriteTracks ?? const []);
      _isLoading = false;
      _recomputeDisplayTracks();
    } else if (dataCache?.tracks != null) {
      _rawTracks = List<Track>.from(dataCache!.tracks!);
      _isLoading = false;
      _recomputeDisplayTracks();
      if (autoLoad && repository != null) {
        unawaited(load());
      }
    } else if (autoLoad && repository != null) {
      unawaited(load());
    } else {
      _isLoading = false;
    }
  }

  /// Available sort options for this screen mode.
  List<TrackSortField> get sortOptions => mode == TracksScreenMode.favourites
      ? kFavouritesSortOptions
      : kTracksSortOptions;

  /// Play source tag forwarded to [PlaybackController].
  String get playbackSource =>
      mode == TracksScreenMode.favourites ? 'favorites' : 'queue';

  /// Whether the initial load is still in progress.
  bool get isLoading => _isLoading;

  /// Optional localization error key if loading failed.
  String? get errorMessageKey => _errorMessageKey;

  /// Current sorted (and filtered, if search is active) track list.
  List<Track> get tracks => List<Track>.unmodifiable(_displayTracks);

  /// Count of currently visible tracks.
  int get trackCount => _displayTracks.length;

  /// Returns track at [index] in $O(1)$ without copying the list.
  Track trackAt(int index) => _displayTracks[index];

  /// Cached total duration in milliseconds of currently visible tracks.
  int get totalDurationMs => _totalDurationMs;

  /// Currently active sort field.
  TrackSortField get sortField => _lastSortField;

  /// Whether the active sort order is reversed.
  bool get sortReversed => _lastSortReversed;

  /// Current trimmed in-view search query (`''` when inactive).
  String get searchQuery => _searchQuery;

  /// Whether an in-view search query is active.
  bool get isSearchActive => _searchQuery.isNotEmpty;

  /// URI/path of the track currently loaded in playback.
  String? get currentPlayingPath => _currentPlayingPath;

  /// Whether playback is actively running.
  bool get isPlaying => _isPlaying;

  /// Unmodifiable view of currently selected row indices.
  Set<int> get selectedIndices => Set<int>.unmodifiable(_selectedIndices);

  /// Number of selected rows.
  int get selectedCount => _selectedIndices.length;

  /// Whether at least one row is selected.
  bool get hasSelection => _selectedIndices.isNotEmpty;

  /// Current keyboard-focused row index, if any.
  int? get focusedIndex => _focusedIndex;

  /// Anchor row index used for Shift-click range selection.
  int? get anchorIndex => _anchorIndex;

  /// Selected tracks ordered by their visible row index.
  List<Track> get selectedTracks {
    if (_selectedIndices.isEmpty) return const [];
    final sortedIdx = _selectedIndices.toList()..sort();
    return [
      for (final i in sortedIdx)
        if (i >= 0 && i < _displayTracks.length) _displayTracks[i],
    ];
  }

  /// Whether [index] is currently selected.
  bool isSelected(int index) => _selectedIndices.contains(index);

  /// Whether [track] matches the currently loaded playback track.
  bool isNowPlaying(Track track) {
    final active = _currentPlayingPath;
    if (active == null) return false;
    return active == track.path || active == 'file://${track.path}';
  }

  /// Whether [track] belongs to an unavailable folder or is flagged missing.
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

  /// Whether [track] is currently marked favourite.
  bool isFavorite(Track track) => collections?.isFavorite(track.path) ?? false;

  /// Current star rating (`0..5`) for [track].
  @override
  int ratingOf(Track track) => collections?.ratingOf(track.path) ?? 0;

  /// Available user playlists for the "Add to playlist" submenu.
  @override
  List<PlaylistSummary> get playlists =>
      collections?.playlists ?? const <PlaylistSummary>[];

  /// Whether user data is in safe read-only mode.
  bool get isCollectionsReadOnly => collections?.isReadOnly ?? false;

  /// Number of times the display track list was re-sorted (test hook).
  @visibleForTesting
  int get sortRecomputeCount => _sortRecomputeCount;

  /// Returns the ordered list of context-menu actions and their enabled/visible
  /// state for [track], matching legacy `TrackActionsMenu`.
  @override
  List<TrackContextAction> contextActionsFor(Track track) {
    final unavailable = isUnavailable(track);
    final hasCollections = collections != null;
    final fav = isFavorite(track);
    final rating = ratingOf(track);

    return [
      TrackContextAction(
        id: TrackContextActionId.play,
        labelKey: 'menu.play',
        enabled: !unavailable,
        visible: true,
      ),
      TrackContextAction(
        id: TrackContextActionId.playNext,
        labelKey: 'menu.playNext',
        enabled: !unavailable,
        visible: true,
      ),
      TrackContextAction(
        id: TrackContextActionId.addToQueue,
        labelKey: 'menu.addToQueue',
        enabled: !unavailable,
        visible: true,
      ),
      TrackContextAction(
        id: TrackContextActionId.addToPlaylist,
        labelKey: 'menu.addToPlaylist',
        enabled: !unavailable && hasCollections,
        visible: !unavailable && hasCollections,
      ),
      TrackContextAction(
        id: TrackContextActionId.toggleFavorite,
        labelKey: fav ? 'menu.removeFromFavorites' : 'menu.addToFavorites',
        enabled: hasCollections,
        visible: hasCollections,
        isFavorite: fav,
      ),
      TrackContextAction(
        id: TrackContextActionId.rate,
        labelKey: 'menu.rate',
        enabled: !unavailable && hasCollections,
        visible: !unavailable && hasCollections,
        currentRating: rating,
      ),
    ];
  }

  /// Loads or reloads tracks from the repository (or refreshes collections in
  /// `favourites` mode).
  Future<void> load() async {
    if (_disposed) return;
    if (mode == TracksScreenMode.favourites) {
      try {
        await collections?.refresh();
        if (_disposed) return;
        _errorMessageKey = null;
        _isLoading = false;
        _syncFromFavorites(forceNotify: true);
      } catch (e, st) {
        AppLogger.instance.warn(
          'TracksController',
          'Failed refreshing favourites',
          e,
          st,
        );
        if (_disposed) return;
        _isLoading = false;
        _errorMessageKey = 'error.userDataActionFailed';
        notifyListeners();
      }
      return;
    }

    final repo = repository;
    if (repo == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    final token = ++_loadToken;
    try {
      final repoSort = switch (_lastSortField) {
        TrackSortField.artist => TrackSort.artistAsc,
        TrackSortField.album => TrackSort.albumAsc,
        _ => TrackSort.titleAsc,
      };
      final loaded = await repo.listTracks(sort: repoSort, limit: 100000);
      if (_disposed || token != _loadToken) return;

      _errorMessageKey = null;
      _isLoading = false;
      if (!listEquals(_rawTracks, loaded)) {
        _rawTracks = loaded;
        if (!isSearchActive) {
          _clearSelectionInternal();
          _recomputeDisplayTracks();
        }
      } else if (_displayTracks.isEmpty && _rawTracks.isNotEmpty && !isSearchActive) {
        _recomputeDisplayTracks();
      }
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'TracksController',
        'Failed loading library tracks',
        e,
        st,
      );
      if (_disposed || token != _loadToken) return;
      _isLoading = false;
      _errorMessageKey = 'error.libraryLoadFailed';
      notifyListeners();
    }
  }

  /// Updates the active sort field and persists it in [SettingsStore].
  void setSortField(TrackSortField field) {
    if (_disposed || !sortOptions.contains(field)) return;
    if (_lastSortField == field) return;
    if (mode == TracksScreenMode.favourites) {
      settingsStore.update((s) => s.copyWith(favoritesSort: field.settingsKey));
    } else {
      settingsStore.update((s) => s.copyWith(trackSort: field.settingsKey));
    }
  }

  /// Updates the active sort direction and persists it in [SettingsStore].
  void setSortReversed(bool reversed) {
    if (_disposed || _lastSortReversed == reversed) return;
    if (mode == TracksScreenMode.favourites) {
      settingsStore.update((s) => s.copyWith(favoritesSortReversed: reversed));
    } else {
      settingsStore.update((s) => s.copyWith(tracksSortReversed: reversed));
    }
  }

  /// Toggles the active sort direction and persists it in [SettingsStore].
  void toggleSortDirection() => setSortReversed(!_lastSortReversed);

  /// Handles tapping a sortable column header: toggles direction if already
  /// sorted by [field], otherwise switches to [field] ascending (`reversed = false`).
  void onColumnHeaderTap(TrackSortField field) {
    if (_disposed || !sortOptions.contains(field)) return;
    if (_lastSortField == field) {
      toggleSortDirection();
      return;
    }
    if (mode == TracksScreenMode.favourites) {
      settingsStore.update(
        (s) => s.copyWith(
          favoritesSort: field.settingsKey,
          favoritesSortReversed: false,
        ),
      );
    } else {
      settingsStore.update(
        (s) => s.copyWith(
          trackSort: field.settingsKey,
          tracksSortReversed: false,
        ),
      );
    }
  }

  /// Updates the in-view search filter (used on `libraryTracks` mode) with
  /// stale-response token cancellation matching legacy `TracksView`.
  Future<void> setSearchQuery(String query) async {
    if (_disposed || mode != TracksScreenMode.libraryTracks) return;
    final trimmed = query.trim();
    final token = ++_searchToken;
    _searchQuery = trimmed;

    if (trimmed.isEmpty) {
      _rawSearchResults = const [];
      _clearSelectionInternal();
      _recomputeDisplayTracks();
      notifyListeners();
      return;
    }

    final repo = repository;
    if (repo == null) return;
    try {
      final results = await repo.search(trimmed);
      if (_disposed || token != _searchToken || _searchQuery != trimmed) {
        return;
      }
      _rawSearchResults = results;
      _clearSelectionInternal();
      _recomputeDisplayTracks();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'TracksController',
        'In-view track search failed',
        e,
        st,
      );
    }
  }

  /// Clears any active in-view search query.
  Future<void> clearSearch() => setSearchQuery('');

  // ── Selection ─────────────────────────────────────────────────────────────

  /// Selects a single row at [index], setting it as anchor and focus.
  void selectOnly(int index) {
    if (_disposed || index < 0 || index >= _displayTracks.length) return;
    _selectedIndices
      ..clear()
      ..add(index);
    _anchorIndex = index;
    _focusedIndex = index;
    notifyListeners();
  }

  /// Toggles selection of [index] (Ctrl+click).
  void toggleSelection(int index) {
    if (_disposed || index < 0 || index >= _displayTracks.length) return;
    if (_selectedIndices.contains(index)) {
      _selectedIndices.remove(index);
    } else {
      _selectedIndices.add(index);
    }
    _anchorIndex = index;
    _focusedIndex = index;
    notifyListeners();
  }

  /// Selects an inclusive range between [anchorIndex] (or [focusedIndex]) and
  /// [index] (Shift+click).
  void selectRangeTo(int index) {
    if (_disposed || index < 0 || index >= _displayTracks.length) return;
    final anchor = (_anchorIndex ?? _focusedIndex ?? index)
        .clamp(0, _displayTracks.length - 1);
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

  /// Selects every track in the current visible list.
  void selectAll() {
    if (_disposed || _displayTracks.isEmpty) return;
    _selectedIndices.clear();
    for (var i = 0; i < _displayTracks.length; i++) {
      _selectedIndices.add(i);
    }
    _anchorIndex ??= 0;
    _focusedIndex ??= 0;
    notifyListeners();
  }

  /// Clears all selected rows.
  void clearSelection() {
    if (_disposed || (_selectedIndices.isEmpty && _anchorIndex == null)) return;
    _clearSelectionInternal();
    notifyListeners();
  }

  /// Moves keyboard focus by [delta] rows, selecting the target or extending
  /// the selection range when [extendSelection] is true.
  void moveFocus(int delta, {bool extendSelection = false}) {
    if (_disposed || _displayTracks.isEmpty) return;
    final current = _focusedIndex;
    final next = current == null
        ? (delta >= 0 ? 0 : _displayTracks.length - 1)
        : (current + delta).clamp(0, _displayTracks.length - 1);
    if (extendSelection) {
      selectRangeTo(next);
    } else {
      selectOnly(next);
    }
  }

  // ── Playback & Queue Commands ─────────────────────────────────────────────

  /// Plays the current sorted list starting at visible row [index].
  /// No-op if [index] is out of bounds or the target track is unavailable.
  @override
  Future<void> playAt(int index) async {
    if (_disposed || index < 0 || index >= _displayTracks.length) return;
    final target = _displayTracks[index];
    if (isUnavailable(target)) return;

    final playable = <AudioSource>[];
    var mappedStart = 0;
    for (var i = 0; i < _displayTracks.length; i++) {
      final t = _displayTracks[i];
      if (isUnavailable(t)) continue;
      if (i == index) {
        mappedStart = playable.length;
      }
      playable.add(t.toAudioSource());
    }
    if (playable.isEmpty) return;

    await playbackController.playQueue(
      playable,
      startIndex: mappedStart,
      source: playbackSource,
    );
  }

  /// Plays the focused track (if set) or the first selected track.
  Future<void> playFocusedOrSelected() async {
    if (_disposed) return;
    final focus = _focusedIndex;
    if (focus != null && focus >= 0 && focus < _displayTracks.length) {
      await playAt(focus);
      return;
    }
    if (_selectedIndices.isNotEmpty) {
      final first = _selectedIndices.reduce((a, b) => a < b ? a : b);
      await playAt(first);
    }
  }

  /// Plays all playable visible tracks in current sort order from the top.
  Future<void> playAll() async {
    if (_disposed || _displayTracks.isEmpty) return;
    final sources = _playableSources(_displayTracks);
    if (sources.isEmpty) return;
    await playbackController.playQueue(
      sources,
      startIndex: 0,
      source: playbackSource,
    );
  }

  /// Plays all playable visible tracks shuffled.
  Future<void> shuffleAll() async {
    if (_disposed || _displayTracks.isEmpty) return;
    final sources = _playableSources(_displayTracks);
    if (sources.isEmpty) return;
    await playbackController.playShuffled(
      sources,
      source: playbackSource,
    );
  }

  /// Inserts playable [targets] next in the playback queue.
  @override
  Future<void> playNextTracks(List<Track> targets) async {
    if (_disposed) return;
    final sources = _playableSources(targets);
    if (sources.isEmpty) return;
    await playbackController.playNext(sources);
  }

  /// Appends playable [targets] to the end of the playback queue.
  @override
  Future<void> addTracksToQueue(List<Track> targets) async {
    if (_disposed) return;
    final sources = _playableSources(targets);
    if (sources.isEmpty) return;
    await playbackController.addToQueue(sources);
  }

  // ── Collection Commands ───────────────────────────────────────────────────

  /// Toggles favourite state for [track] (allowed even when unavailable).
  @override
  Future<void> toggleFavorite(Track track) async {
    if (_disposed || collections == null) return;
    await collections!.toggleFavorite(track.path, track: track);
  }

  /// Toggles favourite state across [selectedTracks]. If every selected track
  /// is already a favourite, unfavourites them; otherwise favourites all
  /// unfavorited selected tracks.
  Future<void> toggleFavoriteForSelection() async {
    if (_disposed || collections == null) return;
    final targets = selectedTracks;
    if (targets.isEmpty) return;
    final allFav = targets.every(isFavorite);
    for (final track in targets) {
      if (allFav || !isFavorite(track)) {
        await collections!.toggleFavorite(track.path, track: track);
      }
    }
  }

  /// Sets star rating (`0..5`, where `0` clears rating) for [track].
  @override
  Future<void> setRating(Track track, int stars) async {
    if (_disposed || collections == null || isUnavailable(track)) return;
    final clamped = stars.clamp(0, 5);
    await collections!.setRating(track.path, clamped);
  }

  /// Adds playable [targets] to playlist [playlistId].
  @override
  Future<int> addTracksToPlaylist(int playlistId, List<Track> targets) async {
    if (_disposed || collections == null) return 0;
    final paths = [
      for (final t in targets)
        if (!isUnavailable(t)) t.path,
    ];
    if (paths.isEmpty) return 0;
    return collections!.addToPlaylist(playlistId, paths);
  }

  /// Validates [rawName], creates a new playlist, and adds playable [targets].
  /// Returns `null` if collections is absent or name fails validation.
  @override
  Future<PlaylistSummary?> createPlaylistAndAdd(
    String rawName,
    List<Track> targets,
  ) async {
    if (_disposed || collections == null) return null;
    if (validateNewPlaylistName(rawName, collections!.playlists) != null) {
      return null;
    }
    final created = await collections!.createPlaylist(rawName.trim());
    final paths = [
      for (final t in targets)
        if (!isUnavailable(t)) t.path,
    ];
    if (paths.isNotEmpty) {
      await collections!.addToPlaylist(created.id, paths);
    }
    return created;
  }

  // ── Internal Reactive Wiring ──────────────────────────────────────────────

  List<AudioSource> _playableSources(List<Track> tracks) {
    return [
      for (final t in tracks)
        if (!isUnavailable(t)) t.toAudioSource(),
    ];
  }

  void _syncSortPrefsSnapshot() {
    final s = settingsStore.settings;
    if (mode == TracksScreenMode.favourites) {
      _lastSortField = TrackSortField.fromSettingsKey(
        s.favoritesSort,
        fallback: TrackSortField.recentlyAdded,
      );
      _lastSortReversed = s.favoritesSortReversed;
    } else {
      _lastSortField = TrackSortField.fromSettingsKey(
        s.trackSort,
        fallback: TrackSortField.title,
      );
      _lastSortReversed = s.tracksSortReversed;
    }
    _lastIgnoreLeadingArticles = s.ignoreLeadingArticles;
    _lastScriptOrder = s.effectiveSortScriptOrder;
  }

  void _recomputeDisplayTracks() {
    final base = isSearchActive ? _rawSearchResults : _rawTracks;
    _displayTracks = sortTrackList(
      base,
      field: _lastSortField,
      reversed: _lastSortReversed,
      ignoreLeadingArticles: _lastIgnoreLeadingArticles,
      scriptOrder: _lastScriptOrder,
      tieBreakRecentlyAddedByTitle: mode == TracksScreenMode.favourites,
    );
    var sum = 0;
    for (var i = 0; i < _displayTracks.length; i++) {
      sum += _displayTracks[i].durationMs;
    }
    _totalDurationMs = sum;
    _sortRecomputeCount++;
    _pruneSelectionBounds();
  }

  void _pruneSelectionBounds() {
    if (_displayTracks.isEmpty) {
      _clearSelectionInternal();
      return;
    }
    final maxIdx = _displayTracks.length - 1;
    _selectedIndices.removeWhere((i) => i < 0 || i > maxIdx);
    if (_anchorIndex != null && _anchorIndex! > maxIdx) {
      _anchorIndex = maxIdx;
    }
    if (_focusedIndex != null && _focusedIndex! > maxIdx) {
      _focusedIndex = maxIdx;
    }
  }

  void _clearSelectionInternal() {
    _selectedIndices.clear();
    _anchorIndex = null;
  }

  void _onCurrentChanged(AudioSource? source) {
    if (_disposed) return;
    final nextPath = source?.uri;
    if (nextPath != _currentPlayingPath) {
      _currentPlayingPath = nextPath;
      notifyListeners();
    }
  }

  void _onStateChanged(PlaybackState state) {
    if (_disposed) return;
    final nextPlaying = state == PlaybackState.playing;
    if (nextPlaying != _isPlaying) {
      _isPlaying = nextPlaying;
      notifyListeners();
    }
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final s = settingsStore.settings;
    final nextField = mode == TracksScreenMode.favourites
        ? TrackSortField.fromSettingsKey(
            s.favoritesSort,
            fallback: TrackSortField.recentlyAdded,
          )
        : TrackSortField.fromSettingsKey(
            s.trackSort,
            fallback: TrackSortField.title,
          );
    final nextReversed = mode == TracksScreenMode.favourites
        ? s.favoritesSortReversed
        : s.tracksSortReversed;
    final nextIgnore = s.ignoreLeadingArticles;
    final nextScript = s.effectiveSortScriptOrder;

    final sortChanged = nextField != _lastSortField ||
        nextReversed != _lastSortReversed ||
        nextIgnore != _lastIgnoreLeadingArticles ||
        nextScript != _lastScriptOrder;

    if (!sortChanged) return;

    _lastSortField = nextField;
    _lastSortReversed = nextReversed;
    _lastIgnoreLeadingArticles = nextIgnore;
    _lastScriptOrder = nextScript;
    _recomputeDisplayTracks();
    notifyListeners();
  }

  void _onCacheChanged() {
    if (_disposed) return;
    final cache = dataCache;
    if (cache == null) return;

    if (mode == TracksScreenMode.favourites) {
      if (cache.revision != _lastCacheRevision) {
        _lastCacheRevision = cache.revision;
        unawaited(collections?.refresh());
      }
      return;
    }

    if (cache.tracks != null) {
      final incoming = List<Track>.from(cache.tracks!);
      if (!listEquals(_rawTracks, incoming) || _isLoading) {
        _rawTracks = incoming;
        _isLoading = false;
        if (!isSearchActive) {
          _recomputeDisplayTracks();
        } else {
          unawaited(setSearchQuery(_searchQuery));
        }
        notifyListeners();
      }
    } else {
      unawaited(load());
    }
  }

  void _onCollectionsChanged() {
    if (_disposed) return;
    if (mode == TracksScreenMode.favourites) {
      _syncFromFavorites(forceNotify: true);
      return;
    }
    // On libraryTracks mode, favorite/rating/playlist updates never re-sort the
    // track list — just notify listeners for O(1) row/menu state refresh.
    notifyListeners();
  }

  void _syncFromFavorites({required bool forceNotify}) {
    final incoming = List<Track>.from(collections?.favoriteTracks ?? const []);
    final listChanged = !listEquals(_rawTracks, incoming);
    if (listChanged) {
      _rawTracks = incoming;
      _recomputeDisplayTracks();
      notifyListeners();
    } else if (forceNotify) {
      notifyListeners();
    }
  }

  void _onFolderAvailabilityChanged() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_currentSub?.cancel());
    unawaited(_stateSub?.cancel());
    settingsStore.removeListener(_onSettingsChanged);
    dataCache?.removeListener(_onCacheChanged);
    collections?.removeListener(_onCollectionsChanged);
    folderAvailability?.removeListener(_onFolderAvailabilityChanged);
    super.dispose();
  }
}
