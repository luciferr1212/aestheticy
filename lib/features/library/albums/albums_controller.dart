import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../audio/audio_models.dart';
import '../../../audio/playback_controller.dart';
import '../../../diagnostics/app_logger.dart';
import '../../../library/album_identity.dart';
import '../../../library/library_repository.dart';
import '../../../library/models.dart';
import '../../../library/sort_key.dart';
import '../../../library/text_normalizer.dart';
import '../../../library/track_audio_source_mapper.dart';
import '../../../ui/artist_names/artist_name_store.dart';
import '../../../ui/library/library_data_cache.dart';
import '../../../ui/settings/settings_store.dart';
import '../../shell/shell_controller.dart';
import 'albums_models.dart';

/// Pure UI-agnostic controller for the UI v2 Albums screen (`V2AlbumsScreen`).
///
/// Extracts all business logic previously embedded in legacy `AlbumsView`:
/// - Album & artist loading + `LibraryDataCache` sync
/// - View mode (`square` / `wide` / `list`) persisted in `SettingsStore`
/// - Locale-aware sorting (`recentlyAdded` / `title` / `artist` / `year`) +
///   sort direction persisted in `SettingsStore`
/// - Release-year grouping when sorted by `year` (`V2AlbumYearGroup`, unknown last)
/// - Multi-select artist filter chips (top 12 + extra selected + custom order
///   persistence + Reset order) and All-artists dialog data source
/// - Stale-guarded translated-artist album search
/// - Totals line (`albumCount`, `totalTrackCount`, `selectedArtistCount`)
/// - Navigation to Album detail through [ShellController]
/// - Optional `Play all` / `Shuffle` / `Play album` forwarding to [PlaybackController]
class AlbumsController extends ChangeNotifier {
  /// Maximum number of non-selected top artists shown inline in the chip row.
  static const int kTopArtistChipsLimit = 12;

  /// Library repository for album/artist/search/track queries.
  final LibraryRepository repository;

  /// Settings store for persisting view mode, sort, direction, and chip order.
  final SettingsStore settingsStore;

  /// Optional shell navigation controller for opening Album detail.
  final ShellController? shellController;

  /// Optional playback controller for Play all / Shuffle / Play album & now-playing.
  final PlaybackController? playbackController;

  /// Optional in-memory library data cache for instant paint & scan refresh.
  final LibraryDataCache? dataCache;

  /// Optional display-only artist name translation store.
  final ArtistNameStore? artistNameStore;

  /// Optional fallback callback invoked when [openAlbum] is called.
  final void Function(AlbumSummary album)? onOpenAlbum;

  List<AlbumSummary> _rawAlbums = const [];
  List<AlbumSummary> _artistAlbums = const [];
  List<AlbumSummary> _searchResults = const [];
  List<ArtistSummary> _rawArtists = const [];
  Set<String> _selectedArtistKeys = const {};
  String _searchQuery = '';
  bool _isLoading = true;
  String? _errorMessageKey;

  List<AlbumSummary> _displayAlbums = const [];
  List<V2AlbumYearGroup> _yearGroups = const [];
  int _totalTrackCount = 0;
  List<AlbumArtistChip> _artistChips = const [];
  List<AlbumArtistChip> _allArtists = const [];

  AlbumViewMode _viewMode = AlbumViewMode.square;
  AlbumSortField _sortField = AlbumSortField.recentlyAdded;
  bool _sortReversed = true;
  bool _ignoreLeadingArticles = true;
  SortScriptOrder _scriptOrder = SortScriptOrder.latinFirst;
  List<String> _chipsOrder = const [];
  String _artistNameMode = 'asTagged';

  String? _selectedAlbumKey;
  String? _nowPlayingAlbumTitle;
  String? _nowPlayingAlbumArtist;

  int _loadToken = 0;
  int _artistFilterToken = 0;
  int _searchToken = 0;
  bool _disposed = false;

  StreamSubscription<AudioSource?>? _currentSub;

  /// Creates an [AlbumsController].
  AlbumsController({
    required this.repository,
    required this.settingsStore,
    this.shellController,
    this.playbackController,
    this.dataCache,
    this.artistNameStore,
    this.onOpenAlbum,
    bool autoLoad = true,
  }) {
    _syncSettingsFromStore();
    _syncPlaybackSnapshot();

    settingsStore.addListener(_onSettingsChanged);
    dataCache?.addListener(_onCacheChanged);
    artistNameStore?.addListener(_onArtistNamesChanged);
    _currentSub = playbackController?.currentStream.listen((_) {
      _syncPlaybackSnapshot();
      if (!_disposed) notifyListeners();
    });

    if (dataCache?.albums != null) {
      _rawAlbums = List<AlbumSummary>.unmodifiable(dataCache!.albums!);
      _rawArtists = List<ArtistSummary>.unmodifiable(dataCache!.artists ?? const []);
      _isLoading = false;
      _recomputeAll();
    }

    if (autoLoad) {
      unawaited(load());
    }
  }

  // ── Public read-only state ────────────────────────────────────────────────

  /// Whether initial album loading is in progress.
  bool get isLoading => _isLoading;

  /// Optional localization error key if loading failed.
  String? get errorMessageKey => _errorMessageKey;

  /// Filtered and sorted albums to render.
  List<AlbumSummary> get albums => _displayAlbums;

  /// Number of visible albums.
  int get albumCount => _displayAlbums.length;

  /// Whether the visible album list is empty (and not loading).
  bool get isEmpty => !_isLoading && _displayAlbums.isEmpty;

  /// Total track count across all currently visible albums.
  int get totalTrackCount => _totalTrackCount;

  /// Release-year sections when [isGroupedByYear] is `true`; empty otherwise.
  List<V2AlbumYearGroup> get yearGroups => _yearGroups;

  /// Whether albums are currently grouped into release-year sections.
  bool get isGroupedByYear => _sortField == AlbumSortField.year;

  /// Active layout mode (`square`, `wide`, or `list`).
  AlbumViewMode get viewMode => _viewMode;

  /// Active sort field.
  AlbumSortField get sortField => _sortField;

  /// Whether sort order is reversed (`true` = descending).
  bool get sortReversed => _sortReversed;

  /// Current trimmed in-view search query (`''` when inactive).
  String get searchQuery => _searchQuery;

  /// Whether an in-view search filter is active.
  bool get isSearchActive => _searchQuery.isNotEmpty;

  /// Currently selected artist filter keys (`empty` means All artists).
  Set<String> get selectedArtistKeys => _selectedArtistKeys;

  /// Whether any artist filter chip is selected.
  bool get hasArtistFilter => _selectedArtistKeys.isNotEmpty;

  /// Number of currently selected artists.
  int get selectedArtistCount => _selectedArtistKeys.length;

  /// All artists with at least one album, ordered by custom order then track count.
  List<AlbumArtistChip> get artistChips => _artistChips;

  /// Chips displayed inline in the horizontal chip row: extra selected artists
  /// outside the top 12 followed by the top 12 chips (exact legacy parity).
  List<AlbumArtistChip> get displayedArtistChips {
    final top = _artistChips.take(kTopArtistChipsLimit).toList();
    if (_selectedArtistKeys.isEmpty) {
      return List<AlbumArtistChip>.unmodifiable(top);
    }
    final topKeys = {for (final a in top) a.key};
    final extraSelected = <AlbumArtistChip>[];
    final seen = <String>{};
    for (final artist in _allArtists) {
      if (_selectedArtistKeys.contains(artist.key) &&
          !topKeys.contains(artist.key) &&
          seen.add(artist.key)) {
        extraSelected.add(artist);
      }
    }
    return List<AlbumArtistChip>.unmodifiable([...extraSelected, ...top]);
  }

  /// Complete artist list for the All-artists dialog, ordered by track count
  /// descending then locale-aware name.
  List<AlbumArtistChip> get allArtists => _allArtists;

  /// Whether a custom artist chip drag order is currently saved.
  bool get hasCustomChipOrder => _chipsOrder.isNotEmpty;

  /// Currently selected album identity key (for visual focus/selection highlight).
  String? get selectedAlbumKey => _selectedAlbumKey;

  /// Whether [album] is currently selected in the view.
  bool isAlbumSelected(AlbumSummary album) =>
      _selectedAlbumKey != null &&
      _selectedAlbumKey == AlbumIdentity.forSummary(album);

  /// Whether [album] matches the currently playing track's album metadata.
  bool isAlbumNowPlaying(AlbumSummary album) {
    final activeTitle = _nowPlayingAlbumTitle;
    if (activeTitle == null || activeTitle.isEmpty) return false;
    if (activeTitle.toLowerCase() != album.album.trim().toLowerCase()) {
      return false;
    }
    final activeArtist = _nowPlayingAlbumArtist;
    if (activeArtist == null || activeArtist.isEmpty) return true;
    final albumArtist = (album.albumArtist ?? album.displayArtist ?? '').trim();
    if (albumArtist.isEmpty || albumArtist == 'various') return true;
    return activeArtist.toLowerCase() == albumArtist.toLowerCase();
  }

  /// Resolves the localized display name for [rawArtist] using optional
  /// [ArtistNameStore] and active [SettingsStore].
  String resolveArtistName(String? rawArtist) {
    final raw = (rawArtist ?? '').trim();
    if (raw.isEmpty || raw == 'various') return raw;
    final store = artistNameStore;
    if (store == null) return raw;
    return store.displayArtist(raw, settings: settingsStore.settings);
  }

  // ── Loading & refresh ─────────────────────────────────────────────────────

  /// Loads albums and artists from [repository] with stale-request protection.
  Future<void> load() async {
    if (_disposed) return;
    final reqToken = ++_loadToken;
    final selectedSnapshot = Set<String>.from(_selectedArtistKeys);
    final filterToken = ++_artistFilterToken;

    if (_rawAlbums.isEmpty) {
      _isLoading = true;
      _errorMessageKey = null;
      notifyListeners();
    }

    try {
      final albums = await repository.listAlbums();
      final artists = await repository.listArtists();
      List<AlbumSummary> artistAlbums = const [];
      if (selectedSnapshot.isNotEmpty) {
        artistAlbums = await repository.listAlbumsByArtistKeys(
          selectedSnapshot.toList(growable: false),
        );
      }
      if (_disposed || reqToken != _loadToken) return;

      _rawAlbums = List<AlbumSummary>.unmodifiable(albums);
      _rawArtists = List<ArtistSummary>.unmodifiable(artists);
      if (filterToken == _artistFilterToken &&
          setEquals(_selectedArtistKeys, selectedSnapshot)) {
        _artistAlbums = List<AlbumSummary>.unmodifiable(artistAlbums);
      }
      _isLoading = false;
      _errorMessageKey = null;
      _recomputeAll();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumsController',
        'Failed loading albums',
        e,
        st,
      );
      if (_disposed || reqToken != _loadToken) return;
      _isLoading = false;
      _errorMessageKey = 'error.libraryLoadFailed';
      notifyListeners();
    }
  }

  // ── View mode, sort & direction ───────────────────────────────────────────

  /// Switches the view mode (`square` / `wide` / `list`) and persists it in
  /// `SettingsStore.settings.libraryViewMode`.
  void setViewMode(AlbumViewMode mode) {
    if (_disposed || _viewMode == mode) return;
    settingsStore.update(
      (s) => s.copyWith(libraryViewMode: mode.settingsKey),
    );
  }

  /// Switches the active sort field, applying its natural default direction
  /// (`SortDirection.defaultReversedFor`) and persisting in [SettingsStore].
  void setSortField(AlbumSortField field) {
    if (_disposed) return;
    if (_sortField == field && _sortReversed == field.defaultReversed) return;
    settingsStore.update(
      (s) => s.copyWith(
        albumSort: field.settingsKey,
        albumsSortReversed: field.defaultReversed,
      ),
    );
  }

  /// Updates sort direction (`true` = descending) and persists in [SettingsStore].
  void setSortReversed(bool reversed) {
    if (_disposed || _sortReversed == reversed) return;
    settingsStore.update((s) => s.copyWith(albumsSortReversed: reversed));
  }

  /// Toggles sort direction between ascending and descending.
  void toggleSortDirection() => setSortReversed(!_sortReversed);

  /// Handles tapping a sortable column header in List view.
  void onListColumnHeaderTap(AlbumSortField field) {
    if (_disposed) return;
    if (_sortField == field) {
      toggleSortDirection();
    } else {
      setSortField(field);
    }
  }

  // ── Artist filter chips & All-artists dialog ──────────────────────────────

  /// Toggles selection of a single artist chip by canonical [artistKey].
  Future<void> toggleArtistKey(String artistKey) {
    final next = Set<String>.from(_selectedArtistKeys);
    if (!next.remove(artistKey)) {
      next.add(artistKey);
    }
    return setSelectedArtistKeys(next);
  }

  /// Replaces the selected artist filter set and queries matching albums with
  /// stale-response cancellation.
  Future<void> setSelectedArtistKeys(Set<String> keys) async {
    if (_disposed) return;
    final nextKeys = Set<String>.unmodifiable(keys);
    if (setEquals(_selectedArtistKeys, nextKeys)) return;

    final reqToken = ++_artistFilterToken;
    _selectedArtistKeys = nextKeys;
    if (nextKeys.isEmpty) {
      _artistAlbums = const [];
      _recomputeDisplayAlbums();
      notifyListeners();
      return;
    }

    notifyListeners();
    try {
      final albums = await repository.listAlbumsByArtistKeys(
        nextKeys.toList(growable: false),
      );
      if (_disposed ||
          reqToken != _artistFilterToken ||
          !setEquals(_selectedArtistKeys, nextKeys)) {
        return;
      }
      _artistAlbums = List<AlbumSummary>.unmodifiable(albums);
      _recomputeDisplayAlbums();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumsController',
        'Failed loading albums for selected artists',
        e,
        st,
      );
    }
  }

  /// Clears all selected artist filters (returns to All artists).
  Future<void> clearArtistFilter() => setSelectedArtistKeys(const {});

  /// Reorders the displayed artist chips (using post-removal target index from
  /// `ReorderableListView.onReorderItem`) and persists the resulting key order
  /// in `SettingsStore.settings.albumsArtistChipsOrder`.
  void reorderArtistChips(int oldIndex, int newIndex) {
    if (_disposed) return;
    final displayed = displayedArtistChips;
    if (oldIndex < 0 || oldIndex >= displayed.length) return;
    final target = newIndex.clamp(0, displayed.length - 1);
    if (target == oldIndex) return;

    final keys = [for (final c in displayed) c.key];
    final moved = keys.removeAt(oldIndex);
    keys.insert(target, moved);
    setArtistChipsOrder(keys);
  }

  /// Persists an explicit custom artist chip key order.
  void setArtistChipsOrder(List<String> order) {
    if (_disposed) return;
    settingsStore.update(
      (s) => s.copyWith(albumsArtistChipsOrder: List<String>.unmodifiable(order)),
    );
  }

  /// Resets custom artist chip order back to track-count descending order.
  void resetArtistChipsOrder() {
    if (_disposed) return;
    settingsStore.update(
      (s) => s.copyWith(albumsArtistChipsOrder: const []),
    );
  }

  // ── In-view search ────────────────────────────────────────────────────────

  /// Updates the in-view search query with translated-artist expansion and
  /// stale-response token cancellation (exact legacy `AlbumsView` parity).
  Future<void> setSearchQuery(String query) async {
    if (_disposed) return;
    final trimmed = query.trim();
    final reqToken = ++_searchToken;
    _searchQuery = trimmed;

    if (trimmed.isEmpty) {
      _searchResults = const [];
      _recomputeDisplayAlbums();
      notifyListeners();
      return;
    }

    if (_selectedArtistKeys.isNotEmpty) {
      // Filtered locally over `_artistAlbums` when artist chips are active.
      _recomputeDisplayAlbums();
      notifyListeners();
      return;
    }

    notifyListeners();
    try {
      final settings = settingsStore.settings;
      final store = artistNameStore;
      final expanded = (store != null && settings.artistNameMode != 'asTagged')
          ? store.expandedSearchQueries(trimmed)
          : const <String>[];

      final resultLists = await Future.wait<List<AlbumSummary>>([
        repository.searchAlbums(trimmed),
        for (final extra in expanded) repository.searchAlbums(extra),
      ]);
      if (_disposed || reqToken != _searchToken || _searchQuery != trimmed) {
        return;
      }

      final merged = <AlbumSummary>[];
      final seen = <String>{};
      for (final list in resultLists) {
        for (final album in list) {
          if (seen.add(AlbumIdentity.forSummary(album))) {
            merged.add(album);
          }
        }
      }

      if (store != null && settings.artistNameMode != 'asTagged') {
        final normQuery = TextNormalizer.normalizeForSearch(trimmed);
        final terms = normQuery.split(' ').where((t) => t.isNotEmpty).toList();
        if (terms.isNotEmpty) {
          for (final album in _rawAlbums) {
            final key = AlbumIdentity.forSummary(album);
            if (seen.contains(key)) continue;
            final rawArtist = album.displayArtist ?? album.albumArtist ?? '';
            if (rawArtist.isEmpty) continue;
            final displayed = store.displayArtist(rawArtist, settings: settings);
            final entry = store.getEntry(rawArtist);
            if (displayed == rawArtist && entry == null) continue;
            final normCombined = TextNormalizer.normalizeForSearch(
              '${album.album} $rawArtist $displayed ${entry?.ar ?? ''} ${entry?.en ?? ''}',
            );
            if (terms.every((t) => normCombined.contains(t))) {
              seen.add(key);
              merged.add(album);
            }
          }
        }
      }

      _searchResults = List<AlbumSummary>.unmodifiable(merged);
      _recomputeDisplayAlbums();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumsController',
        'In-view album search failed',
        e,
        st,
      );
    }
  }

  /// Clears any active in-view album search query.
  Future<void> clearSearch() => setSearchQuery('');

  // ── Selection, navigation & playback actions ──────────────────────────────

  /// Marks [album] as selected (single click highlight).
  void selectAlbum(AlbumSummary? album) {
    if (_disposed) return;
    final nextKey = album != null ? AlbumIdentity.forSummary(album) : null;
    if (_selectedAlbumKey == nextKey) return;
    _selectedAlbumKey = nextKey;
    notifyListeners();
  }

  /// Navigates to Album detail via [ShellController] (and optional [onOpenAlbum]).
  void openAlbum(AlbumSummary album) {
    if (_disposed) return;
    shellController?.openAlbumDetail(album.album, album: album);
    onOpenAlbum?.call(album);
  }

  /// Plays all tracks of a single [album] (used by card hover Play button).
  Future<void> playAlbum(AlbumSummary album, {bool shuffle = false}) async {
    final playback = playbackController;
    if (_disposed || playback == null) return;
    try {
      final tracks = await repository.tracksOfAlbum(
        album.album,
        albumArtist: album.albumArtist ??
            (album.displayArtist != 'various' ? album.displayArtist : null),
        albumKey: album.identityKey,
      );
      if (_disposed || tracks.isEmpty) return;
      final sources = [for (final t in tracks) t.toAudioSource()];
      if (shuffle) {
        await playback.playShuffled(sources, source: 'album');
      } else {
        await playback.playQueue(sources, startIndex: 0, source: 'album');
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumsController',
        'Failed playing album "${album.album}"',
        e,
        st,
      );
    }
  }

  /// Plays all tracks across currently visible albums in display order.
  Future<void> playAll() => _playVisibleAlbums(shuffle: false);

  /// Shuffles all tracks across currently visible albums.
  Future<void> shuffleAll() => _playVisibleAlbums(shuffle: true);

  Future<void> _playVisibleAlbums({required bool shuffle}) async {
    final playback = playbackController;
    if (_disposed || playback == null || _displayAlbums.isEmpty) return;
    try {
      final tracks = <Track>[];
      for (final album in _displayAlbums) {
        final albumTracks = await repository.tracksOfAlbum(
          album.album,
          albumArtist: album.albumArtist ??
              (album.displayArtist != 'various' ? album.displayArtist : null),
          albumKey: album.identityKey,
        );
        tracks.addAll(albumTracks);
      }
      if (_disposed || tracks.isEmpty) return;
      final sources = [for (final t in tracks) t.toAudioSource()];
      if (shuffle) {
        await playback.playShuffled(sources, source: 'album');
      } else {
        await playback.playQueue(sources, startIndex: 0, source: 'album');
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'AlbumsController',
        'Failed playing visible albums',
        e,
        st,
      );
    }
  }

  // ── Internal state recomputation & listeners ──────────────────────────────

  void _syncSettingsFromStore() {
    final s = settingsStore.settings;
    _viewMode = AlbumViewMode.fromSettingsKey(s.libraryViewMode);
    _sortField = AlbumSortField.fromSettingsKey(s.albumSort);
    _sortReversed = s.albumsSortReversed;
    _ignoreLeadingArticles = s.ignoreLeadingArticles;
    _scriptOrder = s.effectiveSortScriptOrder;
    _chipsOrder = List<String>.unmodifiable(s.albumsArtistChipsOrder);
    _artistNameMode = s.artistNameMode;
  }

  void _syncPlaybackSnapshot() {
    final extras = playbackController?.queue.current?.extras;
    _nowPlayingAlbumTitle = extras?['album']?.toString().trim();
    _nowPlayingAlbumArtist =
        (extras?['albumArtist'] ?? extras?['artist'])?.toString().trim();
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final s = settingsStore.settings;
    final nextMode = AlbumViewMode.fromSettingsKey(s.libraryViewMode);
    final nextSort = AlbumSortField.fromSettingsKey(s.albumSort);
    final nextRev = s.albumsSortReversed;
    final nextIgnore = s.ignoreLeadingArticles;
    final nextScript = s.effectiveSortScriptOrder;
    final nextOrder = s.albumsArtistChipsOrder;
    final nextNameMode = s.artistNameMode;

    final modeChanged = nextMode != _viewMode;
    final sortChanged = nextSort != _sortField ||
        nextRev != _sortReversed ||
        nextIgnore != _ignoreLeadingArticles ||
        nextScript != _scriptOrder ||
        nextNameMode != _artistNameMode;
    final chipsChanged =
        !listEquals(nextOrder, _chipsOrder) || sortChanged;

    if (!modeChanged && !sortChanged && !chipsChanged) return;

    _viewMode = nextMode;
    _sortField = nextSort;
    _sortReversed = nextRev;
    _ignoreLeadingArticles = nextIgnore;
    _scriptOrder = nextScript;
    _chipsOrder = List<String>.unmodifiable(nextOrder);
    _artistNameMode = nextNameMode;

    if (chipsChanged) _recomputeArtistLists();
    if (sortChanged) _recomputeDisplayAlbums();
    notifyListeners();
  }

  void _onCacheChanged() {
    if (_disposed) return;
    final cache = dataCache;
    if (cache == null) return;
    if (_selectedArtistKeys.isEmpty && cache.albums != null) {
      _rawAlbums = List<AlbumSummary>.unmodifiable(cache.albums!);
      _rawArtists =
          List<ArtistSummary>.unmodifiable(cache.artists ?? _rawArtists);
      _isLoading = false;
      _recomputeAll();
      notifyListeners();
      if (_searchQuery.isNotEmpty) {
        unawaited(setSearchQuery(_searchQuery));
      }
    } else {
      unawaited(load());
    }
  }

  void _onArtistNamesChanged() {
    if (_disposed) return;
    _recomputeAll();
    notifyListeners();
  }

  void _recomputeAll() {
    _recomputeArtistLists();
    _recomputeDisplayAlbums();
  }

  void _recomputeArtistLists() {
    final allMap = <String, ({String name, int songCount, int albumCount})>{};
    final chipMap = <String, ({String name, int songCount, int albumCount})>{};

    for (final a in _rawArtists) {
      final displayName = resolveArtistName(a.name);
      final existingAll = allMap[a.key];
      allMap[a.key] = existingAll == null
          ? (name: displayName, songCount: a.trackCount, albumCount: a.albumCount)
          : (
              name: displayName,
              songCount: existingAll.songCount + a.trackCount,
              albumCount: existingAll.albumCount + a.albumCount,
            );

      if (a.albumCount > 0) {
        final existingChip = chipMap[a.key];
        chipMap[a.key] = existingChip == null
            ? (name: displayName, songCount: a.trackCount, albumCount: a.albumCount)
            : (
                name: displayName,
                songCount: existingChip.songCount + a.trackCount,
                albumCount: existingChip.albumCount + a.albumCount,
              );
      }
    }

    int compareChip(AlbumArtistChip a, AlbumArtistChip b) {
      final cmp = b.songCount.compareTo(a.songCount);
      if (cmp != 0) return cmp;
      return SortKey.compare(
        a.name,
        b.name,
        ignoreLeadingArticles: _ignoreLeadingArticles,
        scriptOrder: _scriptOrder,
      );
    }

    final allItems = [
      for (final e in allMap.entries)
        AlbumArtistChip(
          key: e.key,
          name: e.value.name,
          songCount: e.value.songCount,
          albumCount: e.value.albumCount,
        ),
    ]..sort(compareChip);
    _allArtists = List<AlbumArtistChip>.unmodifiable(allItems);

    final chipItems = [
      for (final e in chipMap.entries)
        AlbumArtistChip(
          key: e.key,
          name: e.value.name,
          songCount: e.value.songCount,
          albumCount: e.value.albumCount,
        ),
    ]..sort(compareChip);

    if (_chipsOrder.isEmpty) {
      _artistChips = List<AlbumArtistChip>.unmodifiable(chipItems);
      return;
    }

    final byKey = {for (final c in chipItems) c.key: c};
    final ordered = <AlbumArtistChip>[];
    for (final k in _chipsOrder) {
      final item = byKey.remove(k);
      if (item != null) ordered.add(item);
    }
    ordered.addAll(byKey.values);
    _artistChips = List<AlbumArtistChip>.unmodifiable(ordered);
  }

  void _recomputeDisplayAlbums() {
    List<AlbumSummary> base;
    if (_selectedArtistKeys.isNotEmpty) {
      base = _artistAlbums;
      if (_searchQuery.isNotEmpty) {
        final normQuery = TextNormalizer.normalizeForSearch(_searchQuery);
        final terms = normQuery.split(' ').where((t) => t.isNotEmpty).toList();
        base = [
          for (final a in base)
            if (_matchesSearchTerms(a, terms)) a,
        ];
      }
    } else {
      base = _searchQuery.isNotEmpty ? _searchResults : _rawAlbums;
    }

    String artistOf(AlbumSummary a) =>
        resolveArtistName(a.displayArtist ?? a.albumArtist);

    if (_sortField == AlbumSortField.year) {
      _yearGroups = groupAlbumsByYearV2(
        base,
        descending: _sortReversed,
        ignoreLeadingArticles: _ignoreLeadingArticles,
        scriptOrder: _scriptOrder,
        artistResolver: artistOf,
      );
      _displayAlbums = List<AlbumSummary>.unmodifiable([
        for (final g in _yearGroups) ...g.albums,
      ]);
    } else {
      _yearGroups = const [];
      _displayAlbums = sortAlbumList(
        base,
        field: _sortField,
        reversed: _sortReversed,
        ignoreLeadingArticles: _ignoreLeadingArticles,
        scriptOrder: _scriptOrder,
        artistResolver: artistOf,
      );
    }

    var tracksTotal = 0;
    for (final a in _displayAlbums) {
      tracksTotal += a.trackCount;
    }
    _totalTrackCount = tracksTotal;
  }

  bool _matchesSearchTerms(AlbumSummary album, List<String> terms) {
    if (terms.isEmpty) return true;
    final rawArtist = album.displayArtist ?? album.albumArtist ?? '';
    final displayedArtist = resolveArtistName(rawArtist);
    final entry = rawArtist.isNotEmpty ? artistNameStore?.getEntry(rawArtist) : null;
    final normCombined = TextNormalizer.normalizeForSearch(
      '${album.album} $displayedArtist $rawArtist ${album.albumArtist ?? ''} ${entry?.ar ?? ''} ${entry?.en ?? ''}',
    );
    return terms.every((t) => normCombined.contains(t));
  }

  @override
  void dispose() {
    _disposed = true;
    settingsStore.removeListener(_onSettingsChanged);
    dataCache?.removeListener(_onCacheChanged);
    artistNameStore?.removeListener(_onArtistNamesChanged);
    unawaited(_currentSub?.cancel());
    super.dispose();
  }
}
