import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/text_normalizer.dart';
import '../../library/track_audio_source_mapper.dart';
import '../../ui/artist_names/artist_name_store.dart';
import '../shell/shell_controller.dart';
import '../shell/shell_destination.dart';
import 'quick_search_models.dart';

/// Factory signature for injectable one-shot debounce timers in tests.
typedef SearchTimerFactory = Timer Function(
  Duration duration,
  VoidCallback callback,
);

/// UI-agnostic controller extracted from legacy `QuickSearchOverlay`.
///
/// Preserves exact legacy search semantics:
/// - `120 ms` debounce with injectable timer factory.
/// - Stale-query token cancellation so older results never overwrite newer ones.
/// - Parallel search across Artists (limit 4 + translated artist name matches
///   deduplicated by `TextNormalizer.normalize`), Albums (limit 4), and Tracks
///   (limit 8).
/// - Clamped Up/Down keyboard navigation across the flattened
///   Artists -> Albums -> Tracks list.
/// - Activation forwarding to [PlaybackController] / [ShellController] (or
///   injected callbacks) and closing the search overlay.
class QuickSearchController extends ChangeNotifier {
  /// Debounce delay matching legacy `QuickSearchOverlay`.
  static const Duration kDebounceDuration = Duration(milliseconds: 120);

  /// Maximum artist results displayed.
  static const int kMaxArtists = 4;

  /// Maximum album results displayed.
  static const int kMaxAlbums = 4;

  /// Maximum track results displayed.
  static const int kMaxTracks = 8;

  /// Library repository queried for artists, albums, and tracks.
  final LibraryRepository repository;

  /// Optional playback controller used when activating a track result.
  final PlaybackController? playbackController;

  /// Optional shell controller used to close search and navigate to details.
  final ShellController? shellController;

  /// Optional artist name store for translated artist matching.
  final ArtistNameStore? artistNameStore;

  /// Optional explicit activation callbacks (override default shell/playback
  /// forwarding when provided, e.g. in tests or custom wiring).
  final ValueChanged<ArtistSummary>? onOpenArtist;
  final ValueChanged<AlbumSummary>? onOpenAlbum;
  final ValueChanged<Track>? onPlayTrack;
  final VoidCallback? onClose;

  final SearchTimerFactory _timerFactory;

  Timer? _debounceTimer;
  int _activeQueryToken = 0;
  String _query = '';
  QuickSearchStatus _status = QuickSearchStatus.idle;
  List<ArtistSummary> _artists = const [];
  List<AlbumSummary> _albums = const [];
  List<Track> _tracks = const [];
  List<QuickSearchItem> _flatItems = const [];
  int _selectedIndex = 0;
  bool _disposed = false;

  /// Creates a [QuickSearchController].
  QuickSearchController({
    required this.repository,
    this.playbackController,
    this.shellController,
    this.artistNameStore,
    this.onOpenArtist,
    this.onOpenAlbum,
    this.onPlayTrack,
    this.onClose,
    SearchTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new;

  /// Current raw query string.
  String get query => _query;

  /// Trimmed query string used for execution and highlight matching.
  String get trimmedQuery => _query.trim();

  /// Current search lifecycle status.
  QuickSearchStatus get status => _status;

  /// Whether a search request is currently running.
  bool get isLoading => _status == QuickSearchStatus.loading;

  /// Matched artists (up to [kMaxArtists]).
  List<ArtistSummary> get artists => _artists;

  /// Matched albums (up to [kMaxAlbums]).
  List<AlbumSummary> get albums => _albums;

  /// Matched tracks (up to [kMaxTracks]).
  List<Track> get tracks => _tracks;

  /// Flattened ordered list of all results (`Artists -> Albums -> Tracks`).
  List<QuickSearchItem> get flatItems => _flatItems;

  /// Total number of displayed results across all groups.
  int get totalCount => _flatItems.length;

  /// Currently highlighted flat result index (`0..flatItems.length - 1`).
  int get selectedIndex => _selectedIndex;

  /// Currently highlighted [QuickSearchItem], or `null` when empty.
  QuickSearchItem? get selectedItem =>
      (_selectedIndex >= 0 && _selectedIndex < _flatItems.length)
          ? _flatItems[_selectedIndex]
          : null;

  /// Updates the search query, cancelling any pending debounce timer and
  /// scheduling a debounced search (or resetting to idle if blank).
  void setQuery(String text) {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = null;

    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      _activeQueryToken++;
      _query = '';
      _artists = const [];
      _albums = const [];
      _tracks = const [];
      _flatItems = const [];
      _selectedIndex = 0;
      _status = QuickSearchStatus.idle;
      _notify();
      return;
    }

    _query = text;
    _notify();

    _debounceTimer = _timerFactory(kDebounceDuration, () {
      if (!_disposed) {
        unawaited(_executeSearch(trimmed));
      }
    });
  }

  /// Clears the query and resets all results to [QuickSearchStatus.idle].
  void clear() => setQuery('');

  /// Retries the current non-empty query immediately.
  Future<void> retry() async {
    if (_disposed) return;
    final trimmed = _query.trim();
    if (trimmed.isEmpty) return;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    await _executeSearch(trimmed);
  }

  /// Moves selection down by one row, clamping at the last item (matching
  /// legacy `QuickSearchOverlay`).
  void moveSelectionDown() {
    if (_disposed || _flatItems.isEmpty) return;
    final next = (_selectedIndex + 1).clamp(0, _flatItems.length - 1);
    if (next != _selectedIndex) {
      _selectedIndex = next;
      _notify();
    }
  }

  /// Moves selection up by one row, clamping at `0` (matching legacy
  /// `QuickSearchOverlay`).
  void moveSelectionUp() {
    if (_disposed || _flatItems.isEmpty) return;
    final next = (_selectedIndex - 1).clamp(0, _flatItems.length - 1);
    if (next != _selectedIndex) {
      _selectedIndex = next;
      _notify();
    }
  }

  /// Sets the highlighted index explicitly (e.g. pointer hover).
  void setSelectedIndex(int index) {
    if (_disposed || _flatItems.isEmpty) return;
    final clamped = index.clamp(0, _flatItems.length - 1);
    if (clamped != _selectedIndex) {
      _selectedIndex = clamped;
      _notify();
    }
  }

  /// Activates the currently highlighted result item, if any.
  Future<void> activateSelected() async {
    final item = selectedItem;
    if (item == null) return;
    await activate(item);
  }

  /// Activates [item], closing the search overlay and forwarding to the
  /// corresponding playback or navigation handler.
  Future<void> activate(QuickSearchItem item) async {
    if (_disposed) return;
    shellController?.closeSearch();
    onClose?.call();

    switch (item) {
      case QuickSearchArtistItem(:final artist):
        if (onOpenArtist != null) {
          onOpenArtist!(artist);
        } else {
          shellController?.navigateTo(ShellDestination.artistDetail);
        }
      case QuickSearchAlbumItem(:final album):
        if (onOpenAlbum != null) {
          onOpenAlbum!(album);
        } else {
          shellController?.navigateTo(ShellDestination.albumDetail);
        }
      case QuickSearchTrackItem(:final track):
        if (onPlayTrack != null) {
          onPlayTrack!(track);
        } else if (playbackController != null) {
          try {
            await playbackController!.playQueue(
              [track.toAudioSource()],
              startIndex: 0,
              source: 'search',
            );
          } catch (e, st) {
            AppLogger.instance.warn(
              'QuickSearchController',
              'Failed playing track from quick search: ${e.runtimeType}',
              e,
              st,
            );
          }
        }
    }
  }

  Future<void> _executeSearch(String trimmed) async {
    final token = ++_activeQueryToken;
    _status = QuickSearchStatus.loading;
    _notify();

    try {
      final artistFuture = repository.searchArtists(trimmed, limit: kMaxArtists);
      final albumFuture = repository.searchAlbums(trimmed, limit: kMaxAlbums);
      final trackFuture = repository.search(trimmed);

      final matchingOriginals =
          artistNameStore?.findOriginalNamesMatching(trimmed, limit: 5) ??
              const <String>[];

      final translatedFutures = matchingOriginals.map((orig) async {
        final matches = await repository.searchArtists(orig, limit: 3);
        final normOrig = TextNormalizer.normalize(orig);
        return matches
            .where((a) => TextNormalizer.normalize(a.name) == normOrig)
            .toList();
      });

      final results = await Future.wait([
        artistFuture,
        albumFuture,
        trackFuture,
        Future.wait(translatedFutures),
      ]);

      if (_disposed || token != _activeQueryToken) return;

      final directArtists = results[0] as List<ArtistSummary>;
      final albums = results[1] as List<AlbumSummary>;
      final rawTracks = results[2] as List<Track>;
      final translatedGroups = results[3] as List<List<ArtistSummary>>;

      final mergedArtists = <ArtistSummary>[];
      final seenKeys = <String>{};

      for (final a in directArtists) {
        if (seenKeys.add(TextNormalizer.normalize(a.name))) {
          mergedArtists.add(a);
          if (mergedArtists.length >= kMaxArtists) break;
        }
      }

      if (mergedArtists.length < kMaxArtists) {
        for (final group in translatedGroups) {
          for (final a in group) {
            if (seenKeys.add(TextNormalizer.normalize(a.name))) {
              mergedArtists.add(a);
              if (mergedArtists.length >= kMaxArtists) break;
            }
          }
          if (mergedArtists.length >= kMaxArtists) break;
        }
      }

      final tracks = rawTracks.take(kMaxTracks).toList(growable: false);
      final flat = <QuickSearchItem>[
        for (final a in mergedArtists) QuickSearchArtistItem(a),
        for (final al in albums) QuickSearchAlbumItem(al),
        for (final t in tracks) QuickSearchTrackItem(t),
      ];

      _artists = List.unmodifiable(mergedArtists);
      _albums = List.unmodifiable(albums);
      _tracks = List.unmodifiable(tracks);
      _flatItems = List.unmodifiable(flat);
      _selectedIndex = 0;
      _status = flat.isEmpty ? QuickSearchStatus.empty : QuickSearchStatus.results;
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QuickSearchController',
        'Quick search query failed: ${e.runtimeType}',
        e,
        st,
      );
      if (_disposed || token != _activeQueryToken) return;
      _artists = const [];
      _albums = const [];
      _tracks = const [];
      _flatItems = const [];
      _selectedIndex = 0;
      _status = QuickSearchStatus.error;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _activeQueryToken++;
    super.dispose();
  }
}
