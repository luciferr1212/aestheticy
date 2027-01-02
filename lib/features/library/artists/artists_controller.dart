import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../diagnostics/app_logger.dart';
import '../../../library/library_repository.dart';
import '../../../library/models.dart';
import '../../../library/sort_key.dart';
import '../../../library/text_normalizer.dart';
import '../../../ui/artist_names/artist_name_store.dart';
import '../../../ui/library/library_data_cache.dart';
import '../../../ui/settings/settings_store.dart';
import '../../shell/shell_controller.dart';
import 'artists_models.dart';

/// Pure UI-agnostic controller for the UI v2 Artists screen (`V2ArtistsScreen`).
///
/// Extracts all business logic previously embedded in legacy `ArtistsView`
/// (excluding artist merge dialogs and artist rules sheets, which belong to a
/// dedicated later prompt):
/// - Async artist loading + `LibraryDataCache` synchronization
/// - View mode (`circle` / `square` / `list`) persisted in `SettingsStore`
/// - Locale-aware sorting (`name` / `mostSongs` / `mostAlbums` /
///   `recentlyAdded`) + sort direction persisted in `SettingsStore`
/// - Display-name resolution through [ArtistNameStore] and `artistNameMode`
///   (`asTagged` / `alwaysArabic` / `followLanguage`)
/// - Stale-guarded search supporting original and translated artist names
/// - Selection state and navigation to Artist detail via [ShellController]
///
/// Note: Neither legacy `ArtistsView` nor `ArtistsList.dc.html` uses section
/// letters; artists are rendered in a flat sorted grid or list.
class ArtistsController extends ChangeNotifier {
  /// Library repository for artist and alias queries.
  final LibraryRepository repository;

  /// Settings store for persisting view mode, sort, direction, and reading
  /// `artistNameMode` / `language` / sort script order.
  final SettingsStore settingsStore;

  /// Optional shell navigation controller for opening Artist detail.
  final ShellController? shellController;

  /// Optional in-memory library data cache for instant paint & scan refresh.
  final LibraryDataCache? dataCache;

  /// Optional display-only artist name translation store.
  final ArtistNameStore? artistNameStore;

  /// Optional fallback callback invoked when [openArtist] is called.
  final void Function(ArtistSummary artist)? onOpenArtist;

  List<ArtistSummary> _rawArtists = const [];
  List<ArtistSummary> _searchResults = const [];
  Set<String> _mergedCanonicalKeys = const {};
  List<ArtistSummary> _displayArtists = const [];

  String _searchQuery = '';
  bool _isLoading = true;
  String? _errorMessageKey;

  ArtistViewMode _viewMode = ArtistViewMode.circle;
  ArtistSortField _sortField = ArtistSortField.name;
  bool _sortReversed = false;
  bool _ignoreLeadingArticles = true;
  SortScriptOrder _scriptOrder = SortScriptOrder.latinFirst;
  String _artistNameMode = 'asTagged';
  String _language = 'en';

  String? _selectedArtistKey;
  int _loadToken = 0;
  int _searchToken = 0;
  bool _disposed = false;

  /// Creates an [ArtistsController].
  ArtistsController({
    required this.repository,
    required this.settingsStore,
    this.shellController,
    this.dataCache,
    this.artistNameStore,
    this.onOpenArtist,
    bool autoLoad = true,
  }) {
    _syncSettingsFromStore();

    settingsStore.addListener(_onSettingsChanged);
    dataCache?.addListener(_onCacheChanged);
    artistNameStore?.addListener(_onArtistNamesChanged);

    if (dataCache?.artists != null) {
      _rawArtists = List<ArtistSummary>.unmodifiable(dataCache!.artists!);
      _mergedCanonicalKeys = Set<String>.unmodifiable(
        dataCache!.mergedCanonicalKeys ?? const <String>{},
      );
      _isLoading = false;
      _recomputeDisplay();
    }

    if (autoLoad) {
      unawaited(load());
    }
  }

  // ── Public read-only state ────────────────────────────────────────────────

  /// Whether initial artist loading is in progress.
  bool get isLoading => _isLoading;

  /// Optional localization error key if loading failed.
  String? get errorMessageKey => _errorMessageKey;

  /// Filtered and sorted artists to display.
  List<ArtistSummary> get artists => _displayArtists;

  /// Number of currently visible artists.
  int get artistCount => _displayArtists.length;

  /// Total album count summed across visible artists.
  int get totalAlbumCount =>
      _displayArtists.fold<int>(0, (sum, a) => sum + a.albumCount);

  /// Total track count summed across visible artists.
  int get totalTrackCount =>
      _displayArtists.fold<int>(0, (sum, a) => sum + a.trackCount);

  /// Whether the visible artist list is empty (and not loading).
  bool get isEmpty => !_isLoading && _displayArtists.isEmpty;

  /// Active layout mode (`circle`, `square`, or `list`).
  ArtistViewMode get viewMode => _viewMode;

  /// Active sort field.
  ArtistSortField get sortField => _sortField;

  /// Whether sort order is reversed (`true` = descending).
  bool get sortReversed => _sortReversed;

  /// Active `artistNameMode` setting (`asTagged`, `alwaysArabic`,
  /// `followLanguage`).
  String get artistNameMode => _artistNameMode;

  /// Current trimmed in-view search query (`''` when inactive).
  String get searchQuery => _searchQuery;

  /// Whether an in-view search filter is active.
  bool get isSearchActive => _searchQuery.isNotEmpty;

  /// Canonical keys of artists that have merged aliases.
  Set<String> get mergedCanonicalKeys => _mergedCanonicalKeys;

  /// Whether [artist] is a canonical target of merged aliases.
  bool isMerged(ArtistSummary artist) =>
      _mergedCanonicalKeys.contains(artist.key);

  /// Currently selected artist key (for list/grid focus & selection).
  String? get selectedArtistKey => _selectedArtistKey;

  /// Whether [artist] is currently selected.
  bool isSelected(ArtistSummary artist) =>
      _selectedArtistKey != null && _selectedArtistKey == artist.key;

  /// Resolves the localized display name for [rawName] via [ArtistNameStore]
  /// and active `AppSettings` (`artistNameMode` + `language`).
  String resolveArtistName(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty || trimmed == 'various') return trimmed;
    final store = artistNameStore;
    if (store == null) return rawName;
    return store.displayArtist(rawName, settings: settingsStore.settings);
  }

  /// Resolves the localized display name for [artist].
  String displayNameFor(ArtistSummary artist) => resolveArtistName(artist.name);

  /// Returns presentation items pairing each visible artist with its resolved
  /// display name and merge status.
  List<ArtistPresentationItem> get presentationItems =>
      List<ArtistPresentationItem>.unmodifiable([
        for (final artist in _displayArtists)
          ArtistPresentationItem(
            summary: artist,
            displayName: displayNameFor(artist),
            isMerged: isMerged(artist),
          ),
      ]);

  // ── Loading & refresh ─────────────────────────────────────────────────────

  /// Loads artists and aliases from [repository] with stale-request guarding.
  Future<void> load() async {
    if (_disposed) return;
    final token = ++_loadToken;

    if (_rawArtists.isEmpty) {
      _isLoading = true;
      _errorMessageKey = null;
      notifyListeners();
    }

    try {
      final results = await Future.wait<Object?>([
        repository.listArtists(limit: 5000),
        repository.listAliases(),
      ]);
      if (_disposed || token != _loadToken) return;

      final loadedArtists = results[0]! as List<ArtistSummary>;
      final aliases = results[1]! as List<ArtistAlias>;
      final mergedKeys = aliases.map((a) => a.canonicalKey).toSet();

      _rawArtists = List<ArtistSummary>.unmodifiable(loadedArtists);
      _mergedCanonicalKeys = Set<String>.unmodifiable(mergedKeys);
      _isLoading = false;
      _errorMessageKey = null;

      if (_searchQuery.isNotEmpty) {
        await _runSearch(_searchQuery);
      } else {
        _recomputeDisplay();
        if (!_disposed) notifyListeners();
      }
    } catch (e, st) {
      AppLogger.instance.error(
        'ArtistsController',
        'Failed loading artists',
        e,
        st,
      );
      if (_disposed || token != _loadToken) return;
      _isLoading = false;
      _errorMessageKey = 'artists.loadErrorTitle';
      notifyListeners();
    }
  }

  // ── View mode & sorting ───────────────────────────────────────────────────

  /// Switches layout mode (`circle`, `square`, or `list`) and persists to settings.
  void setViewMode(ArtistViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    settingsStore.update((s) => s.copyWith(artistsViewMode: mode.settingsKey));
    notifyListeners();
  }

  /// Changes the active sort field, resets direction to that field's natural
  /// default, and persists both to settings.
  void setSortField(ArtistSortField field) {
    final nextReversed = field.defaultReversed;
    if (_sortField == field && _sortReversed == nextReversed) return;
    _sortField = field;
    _sortReversed = nextReversed;
    settingsStore.update(
      (s) => s.copyWith(
        artistsSort: field.settingsKey,
        artistsSortReversed: nextReversed,
      ),
    );
    _recomputeDisplay();
    notifyListeners();
  }

  /// Explicitly sets sort direction (`true` = descending) and persists.
  void setSortReversed(bool reversed) {
    if (_sortReversed == reversed) return;
    _sortReversed = reversed;
    settingsStore.update((s) => s.copyWith(artistsSortReversed: reversed));
    _recomputeDisplay();
    notifyListeners();
  }

  /// Toggles sort direction between ascending and descending.
  void toggleSortDirection() => setSortReversed(!_sortReversed);

  /// Handles clicking a list-view column header: toggles direction when already
  /// sorted by [field], otherwise selects [field] with its natural default.
  void onColumnHeaderTap(ArtistSortField field) {
    if (_sortField == field) {
      toggleSortDirection();
    } else {
      setSortField(field);
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  /// Updates the in-view search query with stale-request guarding and
  /// translated-name expansion through [ArtistNameStore].
  Future<void> setSearchQuery(String query) async {
    final trimmed = query.trim();
    if (_searchQuery == trimmed) return;
    _searchQuery = trimmed;

    if (trimmed.isEmpty) {
      _searchToken++;
      _searchResults = const [];
      _recomputeDisplay();
      if (!_disposed) notifyListeners();
      return;
    }

    await _runSearch(trimmed);
  }

  /// Clears the active in-view search query.
  Future<void> clearSearch() => setSearchQuery('');

  Future<void> _runSearch(String trimmed) async {
    final reqToken = ++_searchToken;
    try {
      final repoMatches = await repository.searchArtists(trimmed);
      if (_disposed || reqToken != _searchToken || _searchQuery != trimmed) {
        return;
      }

      // Also include artists whose resolved display name (or ArtistNameStore
      // translation entry) matches the normalized search query.
      final byKey = <String, ArtistSummary>{
        for (final a in repoMatches) a.key: a,
      };
      final normQuery = TextNormalizer.normalizeForSearch(trimmed);
      if (normQuery.isNotEmpty) {
        final matchedOriginals =
            artistNameStore?.findOriginalNamesMatching(trimmed, limit: 100) ??
                const <String>[];
        final matchedOriginalKeys = {
          for (final name in matchedOriginals) TextNormalizer.normalize(name),
        };
        for (final artist in _rawArtists) {
          if (byKey.containsKey(artist.key)) continue;
          final normDisplay =
              TextNormalizer.normalizeForSearch(displayNameFor(artist));
          final normRaw = TextNormalizer.normalizeForSearch(artist.name);
          final normExact = TextNormalizer.normalize(artist.name);
          if (normDisplay.contains(normQuery) ||
              normRaw.contains(normQuery) ||
              matchedOriginalKeys.contains(normExact)) {
            byKey[artist.key] = artist;
          }
        }
      }

      _searchResults = List<ArtistSummary>.unmodifiable(byKey.values);
      _recomputeDisplay();
      if (!_disposed) notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warn(
        'ArtistsController',
        'Artist search failed for query "$trimmed"',
        e,
        st,
      );
    }
  }

  // ── Selection & navigation ────────────────────────────────────────────────

  /// Selects [artistKey] (or clears selection when `null`).
  void selectArtist(String? artistKey) {
    if (_selectedArtistKey == artistKey) return;
    _selectedArtistKey = artistKey;
    notifyListeners();
  }

  /// Moves selection by [delta] rows/cards within [_displayArtists].
  void moveSelection(int delta) {
    if (_displayArtists.isEmpty) return;
    final currentIndex = _selectedArtistKey == null
        ? -1
        : _displayArtists.indexWhere((a) => a.key == _selectedArtistKey);
    final nextIndex = currentIndex < 0
        ? (delta >= 0 ? 0 : _displayArtists.length - 1)
        : (currentIndex + delta).clamp(0, _displayArtists.length - 1);
    selectArtist(_displayArtists[nextIndex].key);
  }

  /// Navigates to the detail screen for [artist] through [ShellController].
  void openArtist(ArtistSummary artist) {
    _selectedArtistKey = artist.key;
    shellController?.openArtistDetail(artist.key, artist: artist);
    onOpenArtist?.call(artist);
    notifyListeners();
  }

  /// Opens the currently selected artist, if any.
  void openSelectedArtist() {
    final key = _selectedArtistKey;
    if (key == null) return;
    for (final artist in _displayArtists) {
      if (artist.key == key) {
        openArtist(artist);
        return;
      }
    }
  }

  // ── Internal helpers ──────────────────────────────────────────────────────

  void _syncSettingsFromStore() {
    final s = settingsStore.settings;
    _viewMode = ArtistViewMode.fromSettingsKey(s.artistsViewMode);
    _sortField = ArtistSortField.fromSettingsKey(s.artistsSort);
    _sortReversed = s.artistsSortReversed;
    _ignoreLeadingArticles = s.ignoreLeadingArticles;
    _scriptOrder = s.effectiveSortScriptOrder;
    _artistNameMode = s.artistNameMode;
    _language = s.language;
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final s = settingsStore.settings;
    final nextView = ArtistViewMode.fromSettingsKey(s.artistsViewMode);
    final nextSort = ArtistSortField.fromSettingsKey(s.artistsSort);
    final nextRev = s.artistsSortReversed;
    final nextArticles = s.ignoreLeadingArticles;
    final nextScript = s.effectiveSortScriptOrder;
    final nextNameMode = s.artistNameMode;
    final nextLang = s.language;

    final changed = nextView != _viewMode ||
        nextSort != _sortField ||
        nextRev != _sortReversed ||
        nextArticles != _ignoreLeadingArticles ||
        nextScript != _scriptOrder ||
        nextNameMode != _artistNameMode ||
        nextLang != _language;

    if (!changed) return;

    _viewMode = nextView;
    _sortField = nextSort;
    _sortReversed = nextRev;
    _ignoreLeadingArticles = nextArticles;
    _scriptOrder = nextScript;
    _artistNameMode = nextNameMode;
    _language = nextLang;

    _recomputeDisplay();
    notifyListeners();
  }

  void _onCacheChanged() {
    if (_disposed) return;
    final cache = dataCache;
    if (cache == null) return;
    if (cache.artists != null) {
      final nextMerged = cache.mergedCanonicalKeys ?? const <String>{};
      if (!listEquals(_rawArtists, cache.artists) ||
          !setEquals(_mergedCanonicalKeys, nextMerged) ||
          _isLoading) {
        _rawArtists = List<ArtistSummary>.unmodifiable(cache.artists!);
        _mergedCanonicalKeys = Set<String>.unmodifiable(nextMerged);
        _isLoading = false;
        _errorMessageKey = null;
        if (_searchQuery.isNotEmpty) {
          unawaited(_runSearch(_searchQuery));
        } else {
          _recomputeDisplay();
          notifyListeners();
        }
      }
    } else {
      unawaited(load());
    }
  }

  void _onArtistNamesChanged() {
    if (_disposed) return;
    if (_searchQuery.isNotEmpty) {
      unawaited(_runSearch(_searchQuery));
    } else {
      _recomputeDisplay();
      notifyListeners();
    }
  }

  void _recomputeDisplay() {
    final base = _searchQuery.isNotEmpty ? _searchResults : _rawArtists;
    _displayArtists = List<ArtistSummary>.unmodifiable(
      sortArtistList(
        base,
        field: _sortField,
        reversed: _sortReversed,
        ignoreLeadingArticles: _ignoreLeadingArticles,
        scriptOrder: _scriptOrder,
        displayNameFor: displayNameFor,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    settingsStore.removeListener(_onSettingsChanged);
    dataCache?.removeListener(_onCacheChanged);
    artistNameStore?.removeListener(_onArtistNamesChanged);
    super.dispose();
  }
}
