import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../audio/audio_models.dart';
import '../../../audio/playback_controller.dart';
import '../../../diagnostics/app_logger.dart';
import '../../../library/folder_availability_service.dart';
import '../../../library/library_repository.dart';
import '../../../library/models.dart';
import '../../../library/sort_key.dart';
import '../../../library/text_normalizer.dart';
import '../../../library/track_audio_source_mapper.dart';
import '../../../library/user_data_access_mode.dart';
import '../../../ui/artist_names/artist_name_store.dart';
import '../../../ui/library/library_data_cache.dart';
import '../../../ui/library/sort_direction_button.dart';
import '../../../ui/settings/settings_store.dart';
import '../../collections/user_collections.dart';
import '../../library_view/artist_page_model.dart';
import '../../shell/shell_controller.dart';
import '../tracks/tracks_models.dart';
import 'artists_models.dart';

/// Pure UI-agnostic controller for the UI v2 Artist page (`V2ArtistScreen`).
///
/// Extracts all business logic previously embedded in legacy `ArtistDetailView`
/// and implements [TrackActionsHost] so the Tracks section reuses P8's
/// `showV2TrackContextMenu` directly:
/// - Async loading of tracks, albums, aliases, and play counts with
///   stale-request cancellation
/// - Release classification into `Albums`, `Singles & EPs`, `Compilations`,
///   `Appears on`, and `Tracks` via [ArtistPageModel.fromData] (non-empty
///   sections only)
/// - Section expand/collapse state (`Show all` / `Show less`)
/// - Display-name resolution via [ArtistNameStore] and `artistNameMode`
/// - Header totals (`albumCount`, `trackCount`, `totalDurationMs`)
/// - Track sorting (`title` / `album` / `mostPlayed` / `recentlyAdded` /
///   `duration`, persisted in `SettingsStore`) and normalized track search
/// - `Play`, `Shuffle`, track context actions, and `"Treat as one"`
///   (`repository.addNoSplit`)
/// - Album card navigation through [ShellController]
///
/// Note: The `Popular` section drawn in `Artist.dc.html` does not exist in
/// legacy `ArtistDetailView` / `ArtistPageModel` and is intentionally omitted
/// ("drawn but not in code"). Artist Merge & Rules belong to a later prompt.
class ArtistDetailController extends ChangeNotifier
    implements TrackActionsHost {
  /// Library repository for artist tracks, albums, aliases, and no-split rules.
  final LibraryRepository repository;

  /// Audio playback controller.
  final PlaybackController playbackController;

  /// Settings store for persisting track sort and reading `artistNameMode` and
  /// `artistsViewMode`.
  final SettingsStore settingsStore;

  /// Optional user collections store (favorites, ratings, playlists).
  final UserCollections? collections;

  /// Optional shell controller for Back and Album detail navigation.
  final ShellController? shellController;

  /// Optional in-memory library data cache for automatic refresh after scans.
  final LibraryDataCache? dataCache;

  /// Optional folder availability service for unavailable-track guards.
  final FolderAvailabilityService? folderAvailability;

  /// Optional display-only artist name translation store.
  final ArtistNameStore? artistNameStore;

  /// Optional play count source for sorting tracks by `mostPlayed`.
  final TrackPlayCountSource? playCountSource;

  /// Optional injectable predicate marking tracks unavailable in tests/previews.
  final bool Function(Track track)? isTrackUnavailable;

  /// Optional random generator for deterministic shuffle tests.
  final math.Random? random;

  /// Optional fallback callback invoked when opening an album card.
  final void Function(AlbumSummary album)? onOpenAlbum;

  late ArtistSummary _artist;
  ArtistPageModel? _model;
  Map<String, int> _playCounts = const {};
  bool _isLoading = true;
  String? _errorMessageKey;

  final Set<ArtistPageSectionKind> _expandedSections = {};
  String _trackSearchQuery = '';
  ArtistDetailTrackSortField _trackSortField = ArtistDetailTrackSortField.title;
  bool _trackSortReversed = false;
  bool _ignoreLeadingArticles = true;
  SortScriptOrder _scriptOrder = SortScriptOrder.latinFirst;
  String _artistNameMode = 'asTagged';
  String _language = 'en';
  ArtistViewMode _artistsViewMode = ArtistViewMode.circle;

  List<Track> _allTracks = const [];
  List<Track> _visibleTracks = const [];
  int _totalDurationMs = 0;

  String? _currentPlayingPath;
  bool _isPlaying = false;

  final Set<int> _selectedIndices = <int>{};
  int? _focusedIndex;
  int? _anchorIndex;

  int _loadRequestId = 0;
  bool _disposed = false;

  StreamSubscription<AudioSource?>? _currentSub;
  StreamSubscription<PlaybackState>? _stateSub;

  /// Creates an [ArtistDetailController].
  ArtistDetailController({
    required ArtistSummary artist,
    required this.repository,
    required this.playbackController,
    required this.settingsStore,
    this.collections,
    this.shellController,
    this.dataCache,
    this.folderAvailability,
    this.artistNameStore,
    this.playCountSource,
    this.isTrackUnavailable,
    this.random,
    this.onOpenAlbum,
    bool autoLoad = true,
  }) {
    _artist = artist;
    _syncSettingsFromStore();
    _syncPlaybackSnapshot();

    settingsStore.addListener(_onSettingsChanged);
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

  /// Current artist summary.
  ArtistSummary get artist => _artist;

  /// Loaded presentation model, or `null` while loading / on error.
  ArtistPageModel? get model => _model;

  /// Whether loading is still in progress.
  bool get isLoading => _isLoading;

  /// Optional localization error key if loading failed.
  String? get errorMessageKey => _errorMessageKey;

  /// Resolved display name via [ArtistNameStore] and `artistNameMode`.
  String get displayName => resolveArtistName(_artist.name);

  /// Active artists list view mode (determines circle vs rounded-square
  /// portrait on the Artist page header, matching `stage6-03` §3).
  ArtistViewMode get headerAvatarShapeMode => _artistsViewMode;

  /// Whether the Artist header portrait should render as a rounded square.
  bool get usesSquareHeaderAvatar => _artistsViewMode == ArtistViewMode.square;

  /// Total classified releases across the four album sections.
  int get albumCount => _model?.albumCount ?? _artist.albumCount;

  /// Total track count for this artist.
  int get trackCount => _model?.trackCount ?? _artist.trackCount;

  /// Total duration across all loaded artist tracks in milliseconds.
  int get totalDurationMs => _totalDurationMs;

  /// Non-empty album release sections in display order.
  List<ArtistAlbumSection> get albumSections =>
      _model?.albumSections ?? const <ArtistAlbumSection>[];

  /// Ordered non-empty section kinds.
  List<ArtistPageSectionKind> get visibleSections =>
      _model?.visibleSections ?? const <ArtistPageSectionKind>[];

  /// Whether the artist has any tracks at all.
  bool get hasTracks => _model?.hasTracks ?? false;

  /// Whether the loaded artist has neither album sections nor tracks.
  bool get isEmpty => !_isLoading && albumSections.isEmpty && !hasTracks;

  /// All artist tracks sorted according to [trackSortField] and
  /// [trackSortReversed].
  List<Track> get allTracks => _allTracks;

  /// Tracks filtered by [trackSearchQuery] and sorted according to
  /// [trackSortField] and [trackSortReversed].
  List<Track> get visibleTracks => _visibleTracks;

  /// Active track sort field.
  ArtistDetailTrackSortField get trackSortField => _trackSortField;

  /// Whether track sort direction is reversed (`true` = descending).
  bool get trackSortReversed => _trackSortReversed;

  /// Active in-view track search query.
  String get trackSearchQuery => _trackSearchQuery;

  /// Whether an in-view track search filter is active.
  bool get isTrackSearchActive => _trackSearchQuery.trim().isNotEmpty;

  /// Play counts map loaded from [playCountSource].
  Map<String, int> get playCounts => _playCounts;

  /// Whether [kind] is currently expanded to show all releases.
  bool isSectionExpanded(ArtistPageSectionKind kind) =>
      _expandedSections.contains(kind);

  /// Currently loaded playback track URI.
  String? get currentPlayingPath => _currentPlayingPath;

  /// Whether audio playback is actively playing.
  bool get isPlaying => _isPlaying;

  /// Unmodifiable set of selected row indices inside [visibleTracks].
  Set<int> get selectedIndices => Set<int>.unmodifiable(_selectedIndices);

  /// Number of selected rows.
  int get selectedCount => _selectedIndices.length;

  /// Whether at least one track row is selected.
  bool get hasSelection => _selectedIndices.isNotEmpty;

  /// Currently keyboard-focused row index inside [visibleTracks].
  int? get focusedIndex => _focusedIndex;

  /// Anchor row index for Shift range selection.
  int? get anchorIndex => _anchorIndex;

  /// Whether row [index] is selected.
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

  /// Whether at least one artist track is playable.
  bool get hasPlayableTracks => _allTracks.any((t) => !isUnavailable(t));

  /// Whether at least one visible filtered track is playable.
  bool get hasPlayableVisibleTracks =>
      _visibleTracks.any((t) => !isUnavailable(t));

  /// Resolves [rawName] through [ArtistNameStore] and active [SettingsStore].
  String resolveArtistName(String? rawName) {
    final raw = (rawName ?? '').trim();
    if (raw.isEmpty || raw == 'various') return raw;
    final store = artistNameStore;
    if (store == null) return raw;
    return store.displayArtist(raw, settings: settingsStore.settings);
  }

  /// Whether the `"Treat as one"` (`addNoSplit`) action is available for [track].
  ///
  /// Mirrors legacy `ArtistDetailView._buildTrackActionWidget`: requires a
  /// persisted `track.id` and a non-empty `track.artist`.
  bool canTreatAsOne(Track track) {
    final rawArtist = track.artist?.trim();
    return track.id != null && rawArtist != null && rawArtist.isNotEmpty;
  }

  // ── Loading & switching artist ────────────────────────────────────────────

  /// Replaces the displayed artist and triggers a fresh load.
  Future<void> setArtist(ArtistSummary next) async {
    if (_disposed) return;
    if (_artist.key == next.key && _artist.name == next.name) return;
    _artist = next;
    _expandedSections.clear();
    _trackSearchQuery = '';
    _selectedIndices.clear();
    _focusedIndex = null;
    _anchorIndex = null;
    _model = null;
    _allTracks = const [];
    _visibleTracks = const [];
    _totalDurationMs = 0;
    _isLoading = true;
    _errorMessageKey = null;
    notifyListeners();
    await load();
  }

  /// Loads tracks, albums, aliases, and play counts with stale-request guarding.
  Future<void> load() async {
    if (_disposed) return;
    final reqId = ++_loadRequestId;
    final effectiveKey =
        _artist.key.trim().isNotEmpty ? _artist.key : _artist.name;
    final countSource =
        playCountSource ?? RepositoryPlayCountSource(repository);

    if (_model == null) {
      _isLoading = true;
      _errorMessageKey = null;
      notifyListeners();
    }

    try {
      final results = await Future.wait<Object?>([
        repository.tracksOfArtist(_artist.name, artistKey: _artist.key),
        repository.listAlbumsByArtistKey(effectiveKey),
        repository.listAliases(),
        countSource.getPlayCounts(),
      ]);
      if (_disposed || reqId != _loadRequestId) return;

      final tracks = results[0]! as List<Track>;
      final albums = results[1]! as List<AlbumSummary>;
      final aliases = results[2]! as List<ArtistAlias>;
      final counts = results[3]! as Map<String, int>;

      final normalizedKey = TextNormalizer.normalize(effectiveKey);
      final normalizedName = TextNormalizer.normalize(_artist.name);
      final aliasKeys = <String>{};
      for (final alias in aliases) {
        final canonical = TextNormalizer.normalize(alias.canonicalKey);
        final aliasKey = TextNormalizer.normalize(alias.aliasKey);
        if (canonical == normalizedKey ||
            canonical == normalizedName ||
            aliasKey == normalizedKey ||
            aliasKey == normalizedName) {
          if (alias.aliasKey.isNotEmpty) aliasKeys.add(alias.aliasKey);
          if (alias.canonicalKey.isNotEmpty) aliasKeys.add(alias.canonicalKey);
        }
      }

      _model = ArtistPageModel.fromData(
        artistName: _artist.name,
        artistKey: effectiveKey,
        albums: albums,
        tracks: tracks,
        aliasKeys: aliasKeys,
      );
      _playCounts = Map<String, int>.unmodifiable(counts);
      _totalDurationMs =
          tracks.fold<int>(0, (sum, t) => sum + (t.durationMs > 0 ? t.durationMs : 0));
      _isLoading = false;
      _errorMessageKey = null;
      _recomputeTracks();
      _clampSelection();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.error(
        'ArtistDetailController',
        'Failed loading artist "${_artist.name}"',
        e,
        st,
      );
      if (_disposed || reqId != _loadRequestId) return;
      _isLoading = false;
      _errorMessageKey = 'artist.loadErrorTitle';
      notifyListeners();
    }
  }

  // ── Section expand / track sort / track search ────────────────────────────

  /// Toggles expanded state (`Show all` / `Show less`) for album section [kind].
  void toggleSectionExpanded(ArtistPageSectionKind kind) {
    if (!_expandedSections.remove(kind)) {
      _expandedSections.add(kind);
    }
    notifyListeners();
  }

  /// Sets the active track sort field, resets direction to its natural default,
  /// and persists both to `SettingsStore`.
  void setTrackSortField(ArtistDetailTrackSortField field) {
    final nextRev = field.defaultReversed;
    if (_trackSortField == field && _trackSortReversed == nextRev) return;
    _trackSortField = field;
    _trackSortReversed = nextRev;
    settingsStore.update(
      (s) => s.copyWith(
        artistDetailTrackSort: field.settingsKey,
        artistDetailTrackSortReversed: nextRev,
      ),
    );
    _recomputeTracks();
    _clampSelection();
    notifyListeners();
  }

  /// Explicitly sets track sort direction (`true` = descending) and persists.
  void setTrackSortReversed(bool reversed) {
    if (_trackSortReversed == reversed) return;
    _trackSortReversed = reversed;
    settingsStore.update(
      (s) => s.copyWith(artistDetailTrackSortReversed: reversed),
    );
    _recomputeTracks();
    _clampSelection();
    notifyListeners();
  }

  /// Toggles track sort direction.
  void toggleTrackSortDirection() => setTrackSortReversed(!_trackSortReversed);

  /// Updates the in-view track search filter.
  void setTrackSearchQuery(String query) {
    if (_trackSearchQuery == query) return;
    _trackSearchQuery = query;
    _recomputeTracks();
    _clampSelection();
    notifyListeners();
  }

  /// Clears the in-view track search filter.
  void clearTrackSearch() => setTrackSearchQuery('');

  // ── Playback actions ──────────────────────────────────────────────────────

  /// Plays all playable artist tracks sequentially starting from the first.
  Future<void> playAll() => _playList(_allTracks, startIndex: 0);

  /// Shuffles and plays all playable artist tracks.
  Future<void> shuffleAll() => _shuffleList(_allTracks);

  /// Shuffles and plays currently visible (filtered) artist tracks.
  Future<void> shuffleVisibleTracks() => _shuffleList(_visibleTracks);

  @override
  Future<void> playAt(int index) async {
    if (index < 0 || index >= _visibleTracks.length) return;
    final clicked = _visibleTracks[index];
    if (isUnavailable(clicked)) return;
    final playable = <Track>[];
    var targetIndex = 0;
    for (var i = 0; i < _visibleTracks.length; i++) {
      final t = _visibleTracks[i];
      if (isUnavailable(t)) continue;
      if (i == index) targetIndex = playable.length;
      playable.add(t);
    }
    await _playList(playable, startIndex: targetIndex);
  }

  Future<void> _playList(List<Track> tracks, {int startIndex = 0}) async {
    final playable = tracks.where((t) => !isUnavailable(t)).toList();
    if (playable.isEmpty) return;
    final sources = playable.map((t) => t.toAudioSource()).toList();
    final safeIndex = startIndex.clamp(0, sources.length - 1);
    await playbackController.playQueue(
      sources,
      startIndex: safeIndex,
      source: 'artist',
    );
  }

  Future<void> _shuffleList(List<Track> tracks) async {
    final playable = tracks.where((t) => !isUnavailable(t)).toList();
    if (playable.isEmpty) return;
    final sources = playable.map((t) => t.toAudioSource()).toList();
    await playbackController.playShuffled(
      sources,
      random: random,
      source: 'artist',
    );
  }

  // ── TrackActionsHost implementation ───────────────────────────────────────

  @override
  List<TrackContextAction> contextActionsFor(Track track) {
    final unavailable = isUnavailable(track);
    final hasCollections = collections != null;
    final canMutate = hasCollections && !isReadOnly;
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
        enabled: canMutate && !unavailable,
        visible: hasCollections,
      ),
      TrackContextAction(
        id: TrackContextActionId.toggleFavorite,
        labelKey: fav ? 'menu.removeFromFavorites' : 'menu.addToFavorites',
        enabled: canMutate,
        visible: hasCollections,
        isFavorite: fav,
      ),
      TrackContextAction(
        id: TrackContextActionId.rate,
        labelKey: 'menu.rate',
        enabled: canMutate,
        visible: hasCollections,
        currentRating: rating,
      ),
    ];
  }

  @override
  Future<void> playNextTracks(List<Track> targets) async {
    final playable = targets.where((t) => !isUnavailable(t)).toList();
    if (playable.isEmpty) return;
    await playbackController.playNext(
      playable.map((t) => t.toAudioSource()).toList(),
    );
  }

  @override
  Future<void> addTracksToQueue(List<Track> targets) async {
    final playable = targets.where((t) => !isUnavailable(t)).toList();
    if (playable.isEmpty) return;
    await playbackController.addToQueue(
      playable.map((t) => t.toAudioSource()).toList(),
    );
  }

  @override
  Future<void> toggleFavorite(Track track) async {
    final col = collections;
    if (col == null || col.isReadOnly) return;
    await col.toggleFavorite(track.path, track: track);
  }

  @override
  Future<void> setRating(Track track, int rating) async {
    final col = collections;
    if (col == null || col.isReadOnly) return;
    await col.setRating(track.path, rating);
  }

  @override
  Future<void> addTracksToPlaylist(int playlistId, List<Track> targets) async {
    final col = collections;
    if (col == null || col.isReadOnly) return;
    final paths = [
      for (final t in targets)
        if (!isUnavailable(t)) t.path,
    ];
    if (paths.isEmpty) return;
    await col.addToPlaylist(playlistId, paths);
  }

  @override
  Future<PlaylistSummary?> createPlaylistAndAdd(
    String name,
    List<Track> targets,
  ) async {
    final col = collections;
    if (col == null || col.isReadOnly) return null;
    if (validateNewPlaylistName(name, playlists) != null) return null;
    final created = await col.createPlaylist(name.trim());
    if (targets.isNotEmpty) {
      await addTracksToPlaylist(created.id, targets);
    }
    return created;
  }

  // ── "Treat as one" (in code, restyled) ────────────────────────────────────

  /// Registers [track]'s artist string in the no-split table via
  /// `repository.addNoSplit` and reloads artist data, mirroring legacy
  /// `ArtistTrackActionMenu`.
  Future<ArtistTreatAsOneResult> treatTrackArtistAsOne(Track track) async {
    final rawArtist = track.artist?.trim();
    if (rawArtist == null || rawArtist.isEmpty) {
      return ArtistTreatAsOneResult.failed;
    }
    try {
      await repository.addNoSplit(rawArtist);
      await load();
      return ArtistTreatAsOneResult.success;
    } on UserDataReadOnlyException catch (e, st) {
      AppLogger.instance.warn(
        'ArtistDetailController',
        'addNoSplit blocked in safe read-only mode',
        e,
        st,
      );
      return ArtistTreatAsOneResult.readOnly;
    } catch (e, st) {
      AppLogger.instance.error(
        'ArtistDetailController',
        'Failed adding no-split rule for "$rawArtist"',
        e,
        st,
      );
      return ArtistTreatAsOneResult.failed;
    }
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  /// Navigates to the detail screen for [album] through [ShellController].
  void openAlbum(AlbumSummary album) {
    shellController?.openAlbumDetail(album.album, album: album);
    onOpenAlbum?.call(album);
  }

  /// Navigates back through [ShellController].
  bool goBack() => shellController?.goBack() ?? false;

  // ── Keyboard & row selection ──────────────────────────────────────────────

  /// Selects a single row [index], updating focus and anchor.
  void selectOnly(int index) {
    if (index < 0 || index >= _visibleTracks.length) return;
    _selectedIndices
      ..clear()
      ..add(index);
    _focusedIndex = index;
    _anchorIndex = index;
    notifyListeners();
  }

  /// Toggles selection of row [index] (Ctrl+click).
  void toggleSelection(int index) {
    if (index < 0 || index >= _visibleTracks.length) return;
    if (!_selectedIndices.remove(index)) {
      _selectedIndices.add(index);
    }
    _focusedIndex = index;
    _anchorIndex = index;
    notifyListeners();
  }

  /// Selects inclusive range from [_anchorIndex] to [index] (Shift+click).
  void selectRangeTo(int index) {
    if (index < 0 || index >= _visibleTracks.length) return;
    final anchor = _anchorIndex ?? _focusedIndex ?? index;
    final start = anchor < index ? anchor : index;
    final end = anchor < index ? index : anchor;
    _selectedIndices
      ..clear()
      ..addAll(List<int>.generate(end - start + 1, (i) => start + i));
    _focusedIndex = index;
    notifyListeners();
  }

  /// Clears all selected rows.
  void clearSelection() {
    if (_selectedIndices.isEmpty) return;
    _selectedIndices.clear();
    notifyListeners();
  }

  /// Moves keyboard focus by [delta] rows, optionally extending selection.
  void moveFocus(int delta, {bool extendSelection = false}) {
    if (_visibleTracks.isEmpty) return;
    final current = _focusedIndex;
    final next = current == null
        ? (delta >= 0 ? 0 : _visibleTracks.length - 1)
        : (current + delta).clamp(0, _visibleTracks.length - 1);
    if (extendSelection) {
      _anchorIndex ??= current ?? next;
      selectRangeTo(next);
    } else {
      selectOnly(next);
    }
  }

  /// Plays the focused or first selected row in [visibleTracks].
  Future<void> playFocusedOrSelected() async {
    if (_visibleTracks.isEmpty) return;
    if (_focusedIndex != null &&
        _focusedIndex! >= 0 &&
        _focusedIndex! < _visibleTracks.length) {
      await playAt(_focusedIndex!);
      return;
    }
    if (_selectedIndices.isNotEmpty) {
      final sorted = _selectedIndices.toList()..sort();
      await playAt(sorted.first);
    }
  }

  // ── Internal helpers ──────────────────────────────────────────────────────

  void _syncSettingsFromStore() {
    final s = settingsStore.settings;
    _trackSortField =
        ArtistDetailTrackSortField.fromSettingsKey(s.artistDetailTrackSort);
    _trackSortReversed = s.artistDetailTrackSortReversed;
    _ignoreLeadingArticles = s.ignoreLeadingArticles;
    _scriptOrder = s.effectiveSortScriptOrder;
    _artistNameMode = s.artistNameMode;
    _language = s.language;
    _artistsViewMode = ArtistViewMode.fromSettingsKey(s.artistsViewMode);
  }

  void _syncPlaybackSnapshot() {
    _currentPlayingPath = playbackController.queue.current?.uri;
    _isPlaying = playbackController.currentState == PlaybackState.playing;
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final s = settingsStore.settings;
    final nextSort =
        ArtistDetailTrackSortField.fromSettingsKey(s.artistDetailTrackSort);
    final nextRev = s.artistDetailTrackSortReversed;
    final nextArticles = s.ignoreLeadingArticles;
    final nextScript = s.effectiveSortScriptOrder;
    final nextNameMode = s.artistNameMode;
    final nextLang = s.language;
    final nextViewMode = ArtistViewMode.fromSettingsKey(s.artistsViewMode);

    final changed = nextSort != _trackSortField ||
        nextRev != _trackSortReversed ||
        nextArticles != _ignoreLeadingArticles ||
        nextScript != _scriptOrder ||
        nextNameMode != _artistNameMode ||
        nextLang != _language ||
        nextViewMode != _artistsViewMode;
    if (!changed) return;

    _trackSortField = nextSort;
    _trackSortReversed = nextRev;
    _ignoreLeadingArticles = nextArticles;
    _scriptOrder = nextScript;
    _artistNameMode = nextNameMode;
    _language = nextLang;
    _artistsViewMode = nextViewMode;

    _recomputeTracks();
    _clampSelection();
    notifyListeners();
  }

  void _onCollectionsChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onCacheChanged() {
    if (!_disposed) unawaited(load());
  }

  void _onAvailabilityChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onArtistNamesChanged() {
    if (!_disposed) notifyListeners();
  }

  void _recomputeTracks() {
    final model = _model;
    if (model == null) {
      _allTracks = const [];
      _visibleTracks = const [];
      return;
    }
    _allTracks = List<Track>.unmodifiable(
      sortArtistDetailTracks(
        model.tracks,
        field: _trackSortField,
        reversed: _trackSortReversed,
        ignoreLeadingArticles: _ignoreLeadingArticles,
        scriptOrder: _scriptOrder,
        playCounts: _playCounts,
      ),
    );
    final filtered = model.filterTracks(_trackSearchQuery);
    _visibleTracks = List<Track>.unmodifiable(
      sortArtistDetailTracks(
        filtered,
        field: _trackSortField,
        reversed: _trackSortReversed,
        ignoreLeadingArticles: _ignoreLeadingArticles,
        scriptOrder: _scriptOrder,
        playCounts: _playCounts,
      ),
    );
  }

  void _clampSelection() {
    final len = _visibleTracks.length;
    _selectedIndices.removeWhere((i) => i < 0 || i >= len);
    if (_focusedIndex != null && _focusedIndex! >= len) {
      _focusedIndex = len == 0 ? null : len - 1;
    }
    if (_anchorIndex != null && _anchorIndex! >= len) {
      _anchorIndex = len == 0 ? null : len - 1;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    settingsStore.removeListener(_onSettingsChanged);
    collections?.removeListener(_onCollectionsChanged);
    dataCache?.removeListener(_onCacheChanged);
    folderAvailability?.removeListener(_onAvailabilityChanged);
    artistNameStore?.removeListener(_onArtistNamesChanged);
    unawaited(_currentSub?.cancel());
    unawaited(_stateSub?.cancel());
    super.dispose();
  }
}
