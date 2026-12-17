import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../../core/result.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/file_path_utils.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/user_data_access_mode.dart';
import '../smart_playlists/smart_playlist_models.dart';

/// State coordinator for user favorites, ratings, and playlists.
///
/// Features optimistic in-memory updates with rollback on persistence failure.
class UserCollections extends ChangeNotifier {
  /// The underlying library database repository.
  final LibraryRepository repository;

  /// Optional callback invoked with a localization key when a write is blocked
  /// by [UserDataAccessMode.safeReadOnly].
  void Function(String messageKey)? onReadOnlyBlocked;

  /// Optional callback notified when a user-visible persistence failure occurs.
  void Function(AppError error)? onError;

  final Set<String> _favorites = {};
  final List<Track> _favoriteTracks = [];
  final Map<String, int> _ratings = {};
  List<PlaylistSummary> _playlists = [];
  List<SmartPlaylist> _smartPlaylists = [];
  bool _loaded = false;

  /// Creates a [UserCollections] instance wired to [repository].
  UserCollections({
    required this.repository,
    this.onReadOnlyBlocked,
    this.onError,
  });

  /// Whether user data is currently in [UserDataAccessMode.safeReadOnly].
  bool get isReadOnly =>
      repository.userDataAccessMode == UserDataAccessMode.safeReadOnly;

  /// Whether collections data has finished loading from [repository].
  bool get isLoaded => _loaded;

  static String _pathKey(String path) => FilePathUtils.canonicalKey(path);

  /// Synchronously returns whether track at [path] is a favorite.
  bool isFavorite(String path) => _favorites.contains(_pathKey(path));

  /// Synchronously returns the list of all favorite tracks, newest first.
  List<Track> get favoriteTracks => List.unmodifiable(_favoriteTracks);

  /// Synchronously returns star rating (1..5) for track at [path], or 0 if unrated.
  int ratingOf(String path) => _ratings[_pathKey(path)] ?? 0;

  /// Synchronously returns all playlist summaries.
  List<PlaylistSummary> get playlists => List.unmodifiable(_playlists);

  /// Synchronously returns visible smart playlists (built-in + user-created).
  List<SmartPlaylist> get smartPlaylists => List.unmodifiable(_smartPlaylists);

  /// Looks up a cached smart playlist by [id], or `null` if not loaded.
  SmartPlaylist? smartPlaylistById(String id) {
    for (final sp in _smartPlaylists) {
      if (sp.id == id) return sp;
    }
    return null;
  }

  /// Fast testing initialization for benchmark tests.
  @visibleForTesting
  void initForTesting(List<Track> favorites) {
    _favoriteTracks.clear();
    _favoriteTracks.addAll(favorites);
    _favorites.clear();
    _favorites.addAll(favorites.map((t) => _pathKey(t.path)));
    _loaded = true;
    notifyListeners();
  }

  /// Loads initial collections data from the repository.
  Future<void> init() async {
    try {
      await repository.ensureBuiltInSmartPlaylists();
      final favTracks = await repository.favoriteTracks();
      final favPaths = await repository.favoritePaths();
      final rates = await repository.allRatings();
      final pls = await repository.listPlaylists();
      final smart = await repository.listSmartPlaylists();

      _favoriteTracks.clear();
      _favoriteTracks.addAll(favTracks);

      _favorites.clear();
      _favorites.addAll(favPaths.map(_pathKey));

      _ratings.clear();
      for (final entry in rates.entries) {
        _ratings[_pathKey(entry.key)] = entry.value;
      }

      _playlists = pls;
      _smartPlaylists = smart;
      _loaded = true;
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.error(
        'Collections',
        'Failed to load user collections: $e',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Optimistically toggles favorite status for [path]. Reverts on repository failure.
  Future<void> toggleFavorite(String path, {Track? track}) async {
    final key = _pathKey(path);
    final wasFavorite = _favorites.contains(key);
    final targetState = !wasFavorite;

    Track? removedTrack;
    int? removedIndex;

    // Optimistic update
    if (targetState) {
      _favorites.add(key);
      final effectiveTrack = track ??
          Track(
            folderId: 0,
            path: path,
            title: p.basenameWithoutExtension(path),
            durationMs: 0,
            mtimeMs: 0,
            sizeBytes: 0,
            addedAt: DateTime.now(),
          );
      _favoriteTracks.removeWhere((t) => _pathKey(t.path) == key);
      _favoriteTracks.insert(0, effectiveTrack);
    } else {
      _favorites.remove(key);
      removedIndex = _favoriteTracks.indexWhere((t) => _pathKey(t.path) == key);
      if (removedIndex >= 0) {
        removedTrack = _favoriteTracks.removeAt(removedIndex);
      }
    }
    notifyListeners();

    try {
      await repository.setFavorite(path, targetState);
      if (targetState && track == null) {
        final favs = await repository.favoriteTracks();
        final match = favs.where((t) => _pathKey(t.path) == key).firstOrNull;
        if (match != null && _favorites.contains(key)) {
          final idx = _favoriteTracks.indexWhere((t) => _pathKey(t.path) == key);
          if (idx != -1) {
            _favoriteTracks[idx] = match;
            notifyListeners();
          }
        }
      }
      await refreshSmartPlaylists();
    } catch (e, st) {
      // Revert optimistic update
      if (wasFavorite) {
        _favorites.add(key);
        if (removedTrack != null) {
          final insertIndex = (removedIndex != null &&
                  removedIndex >= 0 &&
                  removedIndex <= _favoriteTracks.length)
              ? removedIndex
              : 0;
          _favoriteTracks.insert(insertIndex, removedTrack);
        }
      } else {
        _favorites.remove(key);
        _favoriteTracks.removeWhere((t) => _pathKey(t.path) == key);
      }
      notifyListeners();

      final fileName = p.basename(path);
      AppLogger.instance.warning(
        'Collections',
        'Failed to toggle favorite for $fileName: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
        if (onReadOnlyBlocked != null) return;
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Optimistically sets star rating for [path]. Reverts on repository failure.
  Future<void> setRating(String path, int stars) async {
    final key = _pathKey(path);
    final oldStars = _ratings[key] ?? 0;

    // Optimistic update
    if (stars == 0) {
      _ratings.remove(key);
    } else {
      _ratings[key] = stars;
    }
    notifyListeners();

    try {
      await repository.setRating(path, stars);
      await refreshSmartPlaylists();
    } catch (e, st) {
      // Revert optimistic update
      if (oldStars == 0) {
        _ratings.remove(key);
      } else {
        _ratings[key] = oldStars;
      }
      notifyListeners();

      final fileName = p.basename(path);
      AppLogger.instance.warning(
        'Collections',
        'Failed to set rating for $fileName: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
        if (onReadOnlyBlocked != null) return;
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Creates a new playlist with [name].
  Future<PlaylistSummary> createPlaylist(String name) async {
    try {
      final created = await repository.createPlaylist(name);
      _playlists = await repository.listPlaylists();
      notifyListeners();
      return created;
    } catch (e, st) {
      AppLogger.instance.warning(
        'Collections',
        'Failed to create playlist "$name": $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Renames playlist [id] to [name]. Optimistically updates list and reloads.
  Future<void> renamePlaylist(int id, String name) async {
    final oldList = List<PlaylistSummary>.from(_playlists);
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (idx != -1) {
      _playlists[idx] = _playlists[idx].copyWith(name: name.trim());
      notifyListeners();
    }

    try {
      await repository.renamePlaylist(id, name);
      _playlists = await repository.listPlaylists();
      notifyListeners();
    } catch (e, st) {
      _playlists = oldList;
      notifyListeners();
      AppLogger.instance.warning(
        'Collections',
        'Failed to rename playlist $id: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Deletes playlist [id]. Optimistically removes from list and reloads.
  Future<void> deletePlaylist(int id) async {
    final oldList = List<PlaylistSummary>.from(_playlists);
    _playlists.removeWhere((p) => p.id == id);
    notifyListeners();

    try {
      await repository.deletePlaylist(id);
      _playlists = await repository.listPlaylists();
      notifyListeners();
    } catch (e, st) {
      _playlists = oldList;
      notifyListeners();
      AppLogger.instance.warning(
        'Collections',
        'Failed to delete playlist $id: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Adds [paths] to playlist [id] and updates summary statistics.
  Future<int> addToPlaylist(int id, List<String> paths) async {
    try {
      final added = await repository.addToPlaylist(id, paths);
      _playlists = await repository.listPlaylists();
      _smartPlaylists = await repository.listSmartPlaylists();
      notifyListeners();
      return added;
    } catch (e, st) {
      AppLogger.instance.warning(
        'Collections',
        'Failed to add ${paths.length} tracks to playlist $id: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
        if (onReadOnlyBlocked != null) return 0;
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Removes entries from playlist [id] and updates summary statistics.
  Future<void> removeFromPlaylist(int id, List<int> entryIds) async {
    try {
      await repository.removePlaylistEntries(id, entryIds);
      _playlists = await repository.listPlaylists();
      _smartPlaylists = await repository.listSmartPlaylists();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warning(
        'Collections',
        'Failed to remove entries from playlist $id: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
        if (onReadOnlyBlocked != null) return;
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Moves entry [entryId] in playlist [id] to [newPosition].
  Future<void> moveEntry(int id, int entryId, int newPosition) async {
    try {
      await repository.movePlaylistEntry(id, entryId, newPosition);
      _playlists = await repository.listPlaylists();
      notifyListeners();
    } catch (e, st) {
      AppLogger.instance.warning(
        'Collections',
        'Failed to move entry in playlist $id: $e',
        e,
        st,
      );
      if (e is UserDataReadOnlyException) {
        onError?.call(
          DatabaseFailure(
            code: 'userdata_read_only',
            messageKey: e.messageKey,
            cause: e,
            stackTrace: st,
          ),
        );
        onReadOnlyBlocked?.call(e.messageKey);
        if (onReadOnlyBlocked != null) return;
      } else {
        onError?.call(
          AppError.fromException(e, st, 'error.userDataActionFailed'),
        );
      }
      rethrow;
    }
  }

  /// Refreshes playlist summaries and smart playlists from repository.
  Future<void> refreshPlaylists() async {
    _playlists = await repository.listPlaylists();
    _smartPlaylists = await repository.listSmartPlaylists();
    notifyListeners();
  }

  /// Re-evaluates smart playlist metadata and track counts.
  Future<void> refreshSmartPlaylists() async {
    _smartPlaylists = await repository.listSmartPlaylists();
    notifyListeners();
  }

  /// Creates a user-authored smart playlist.
  Future<SmartPlaylist> createSmartPlaylist({
    required String name,
    required SmartPlaylistRules rules,
  }) async {
    try {
      final created =
          await repository.createSmartPlaylist(name: name, rules: rules);
      _smartPlaylists = await repository.listSmartPlaylists();
      notifyListeners();
      return created;
    } catch (e, st) {
      _reportSmartPlaylistError('create smart playlist "$name"', e, st);
      rethrow;
    }
  }

  /// Updates an existing smart playlist.
  Future<void> updateSmartPlaylist({
    required String id,
    required String name,
    required SmartPlaylistRules rules,
  }) async {
    try {
      await repository.updateSmartPlaylist(id: id, name: name, rules: rules);
      _smartPlaylists = await repository.listSmartPlaylists();
      notifyListeners();
    } catch (e, st) {
      _reportSmartPlaylistError('update smart playlist $id', e, st);
      rethrow;
    }
  }

  /// Hides or unhides a smart playlist (allowed for built-ins).
  Future<void> setSmartPlaylistHidden(String id, bool hidden) async {
    try {
      await repository.setSmartPlaylistHidden(id, hidden);
      _smartPlaylists = await repository.listSmartPlaylists();
      notifyListeners();
    } catch (e, st) {
      _reportSmartPlaylistError('toggle visibility for smart playlist $id', e, st);
      rethrow;
    }
  }

  /// Deletes a user-authored smart playlist.
  Future<void> deleteSmartPlaylist(String id) async {
    try {
      await repository.deleteSmartPlaylist(id);
      _smartPlaylists = await repository.listSmartPlaylists();
      notifyListeners();
    } catch (e, st) {
      _reportSmartPlaylistError('delete smart playlist $id', e, st);
      rethrow;
    }
  }

  /// Evaluates tracks matching the smart playlist identified by [id].
  Future<List<Track>> evaluateSmartPlaylist(String id) =>
      repository.evaluateSmartPlaylist(id);

  /// Evaluates live match count for [rules] in the editor sheet.
  Future<int> countSmartPlaylistRules(SmartPlaylistRules rules) =>
      repository.countSmartPlaylistRules(rules);

  void _reportSmartPlaylistError(String action, Object e, StackTrace st) {
    AppLogger.instance.warning(
      'Collections',
      'Failed to $action: $e',
      e,
      st,
    );
    if (e is UserDataReadOnlyException) {
      onError?.call(
        DatabaseFailure(
          code: 'userdata_read_only',
          messageKey: e.messageKey,
          cause: e,
          stackTrace: st,
        ),
      );
      onReadOnlyBlocked?.call(e.messageKey);
    } else {
      onError?.call(
        AppError.fromException(e, st, 'error.userDataActionFailed'),
      );
    }
  }

  /// Revalidates favorites, ratings, and playlist summaries in memory without
  /// clearing existing data first (stale-while-revalidate).
  Future<void> refresh() async {
    try {
      await repository.ensureBuiltInSmartPlaylists();
      final favTracks = await repository.favoriteTracks();
      final favPaths = await repository.favoritePaths();
      final rates = await repository.allRatings();
      final pls = await repository.listPlaylists();
      final smart = await repository.listSmartPlaylists();

      final favKeys = favPaths.map(_pathKey).toSet();
      final rateMap = <String, int>{
        for (final entry in rates.entries) _pathKey(entry.key): entry.value,
      };

      final changed = !_loaded ||
          !listEquals(_favoriteTracks, favTracks) ||
          !setEquals(_favorites, favKeys) ||
          !mapEquals(_ratings, rateMap) ||
          !listEquals(_playlists, pls) ||
          !_smartListsEqual(_smartPlaylists, smart);

      _favoriteTracks
        ..clear()
        ..addAll(favTracks);
      _favorites
        ..clear()
        ..addAll(favKeys);
      _ratings
        ..clear()
        ..addAll(rateMap);
      _playlists = pls;
      _smartPlaylists = smart;
      _loaded = true;

      if (changed) {
        notifyListeners();
      }
    } catch (e, st) {
      AppLogger.instance.warning(
        'Collections',
        'Failed to refresh user collections: $e',
        e,
        st,
      );
      onError?.call(
        AppError.fromException(e, st, 'error.userDataActionFailed'),
      );
    }
  }

  static bool _smartListsEqual(
    List<SmartPlaylist> a,
    List<SmartPlaylist> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.name != y.name ||
          x.rulesJson != y.rulesJson ||
          x.trackCount != y.trackCount ||
          x.isHidden != y.isHidden ||
          x.updatedMs != y.updatedMs) {
        return false;
      }
    }
    return true;
  }
}

/// An inherited notifier exposing [UserCollections] to the widget tree.
class UserCollectionsScope extends InheritedNotifier<UserCollections> {
  /// Creates a [UserCollectionsScope].
  const UserCollectionsScope({
    super.key,
    required UserCollections collections,
    required super.child,
  }) : super(notifier: collections);

  /// Obtains the ambient [UserCollections] if present.
  static UserCollections? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<UserCollectionsScope>()
        ?.notifier;
  }

  /// Obtains the ambient [UserCollections] or throws.
  static UserCollections of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'No UserCollectionsScope found in context');
    return scope!;
  }
}

/// Extension providing convenient access to [UserCollections] on [BuildContext].
extension UserCollectionsContext on BuildContext {
  /// Resolves the ambient [UserCollections] controller, if present.
  UserCollections? get userCollections => UserCollectionsScope.maybeOf(this);
}
