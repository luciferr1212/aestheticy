import 'package:flutter/foundation.dart';

import '../../../library/models.dart';
import '../../../library/sort_key.dart';

/// Supported sort fields matching legacy `TracksView` and `FavoritesView`.
enum TrackSortField {
  /// Sort by track title (`sort.title`).
  title('title', 'sort.title'),

  /// Sort by artist name (`sort.artist`).
  artist('artist', 'sort.artist'),

  /// Sort by album title (`sort.album`).
  album('album', 'sort.album'),

  /// Sort by track duration (`sort.duration`).
  duration('duration', 'sort.duration'),

  /// Sort by date added (`sort.recentlyAdded`, newest first when ascending/not reversed).
  recentlyAdded('recentlyAdded', 'sort.recentlyAdded');

  /// Persistence key stored in `AppSettings.trackSort` / `favoritesSort`.
  final String settingsKey;

  /// `AppStrings` key for the sort field label.
  final String labelKey;

  const TrackSortField(this.settingsKey, this.labelKey);

  /// Resolves a [TrackSortField] from a persisted [AppSettings] sort key.
  static TrackSortField fromSettingsKey(
    String key, {
    TrackSortField fallback = TrackSortField.title,
  }) {
    for (final field in values) {
      if (field.settingsKey == key) return field;
    }
    return fallback;
  }
}

/// Mode configuring [TracksController] for either the full Tracks screen or
/// the Favourites screen.
enum TracksScreenMode {
  /// Full library tracks backed by `LibraryRepository` / `LibraryDataCache`.
  libraryTracks,

  /// User favourites backed by `UserCollections.favoriteTracks`.
  favourites,
}

/// Context-menu action identifiers matching legacy `TrackActionsMenu`.
enum TrackContextActionId {
  /// Play from this track.
  play,

  /// Insert track next in playback queue.
  playNext,

  /// Append track to playback queue.
  addToQueue,

  /// Add track to an existing or new playlist.
  addToPlaylist,

  /// Add or remove track from favourites.
  toggleFavorite,

  /// Rate track 1–5 stars or clear rating.
  rate,
}

/// Read-only descriptor for a single context-menu item on a track row.
@immutable
class TrackContextAction {
  /// Stable action identifier.
  final TrackContextActionId id;

  /// `AppStrings` key for the item label.
  final String labelKey;

  /// Whether the item can be activated.
  final bool enabled;

  /// Whether the item should be shown in the menu.
  final bool visible;

  /// Current favourite state (used by [TrackContextActionId.toggleFavorite]).
  final bool isFavorite;

  /// Current star rating `0..5` (used by [TrackContextActionId.rate]).
  final int currentRating;

  /// Creates a [TrackContextAction].
  const TrackContextAction({
    required this.id,
    required this.labelKey,
    required this.enabled,
    required this.visible,
    this.isFavorite = false,
    this.currentRating = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackContextAction &&
          id == other.id &&
          labelKey == other.labelKey &&
          enabled == other.enabled &&
          visible == other.visible &&
          isFavorite == other.isFavorite &&
          currentRating == other.currentRating;

  @override
  int get hashCode =>
      Object.hash(id, labelKey, enabled, visible, isFavorite, currentRating);
}

/// Maximum playlist name length enforced by legacy `_PlaylistNameDialog`.
const int kMaxPlaylistNameLength = 60;

/// Validates a new playlist name using the exact legacy rules (non-empty,
/// <= 60 chars, case-insensitive uniqueness). Returns an `AppStrings` error
/// key or `null` when valid.
String? validateNewPlaylistName(
  String rawName,
  List<PlaylistSummary> existingPlaylists,
) {
  final trimmed = rawName.trim();
  if (trimmed.isEmpty) {
    return 'playlist.nameEmpty';
  }
  if (trimmed.length > kMaxPlaylistNameLength) {
    return 'playlist.nameTooLong';
  }
  final lower = trimmed.toLowerCase();
  final duplicate = existingPlaylists.any(
    (p) => p.name.trim().toLowerCase() == lower,
  );
  if (duplicate) {
    return 'playlist.nameDuplicate';
  }
  return null;
}

/// Sorts [source] stably according to [field], [reversed], and the active
/// locale-aware sort preferences ([ignoreLeadingArticles], [scriptOrder]).
///
/// Uses Schwartzian key precomputation (`O(N)` key builds instead of
/// `O(N log N)`) so sorting 10,000+ tracks stays fast while preserving exact
/// stability for equal sort keys.
List<Track> sortTrackList(
  List<Track> source, {
  required TrackSortField field,
  required bool reversed,
  required bool ignoreLeadingArticles,
  required SortScriptOrder scriptOrder,
  bool tieBreakRecentlyAddedByTitle = false,
}) {
  if (source.length <= 1) {
    return List<Track>.from(source);
  }

  switch (field) {
    case TrackSortField.title:
    case TrackSortField.artist:
    case TrackSortField.album:
      final keyed = List<({Track track, String key})>.generate(
        source.length,
        (i) {
          final track = source[i];
          final raw = switch (field) {
            TrackSortField.title => track.title ?? '',
            TrackSortField.artist => track.artist ?? '',
            TrackSortField.album => track.album ?? '',
            _ => '',
          };
          return (
            track: track,
            key: SortKey.compute(
              raw,
              ignoreLeadingArticles: ignoreLeadingArticles,
              scriptOrder: scriptOrder,
            ),
          );
        },
        growable: false,
      );
      keyed.sort((a, b) {
        final cmp = a.key.compareTo(b.key);
        return reversed ? -cmp : cmp;
      });
      return List<Track>.generate(
        keyed.length,
        (i) => keyed[i].track,
        growable: false,
      );

    case TrackSortField.duration:
      final copy = List<Track>.from(source);
      copy.sort((a, b) {
        final cmp = a.durationMs.compareTo(b.durationMs);
        return reversed ? -cmp : cmp;
      });
      return copy;

    case TrackSortField.recentlyAdded:
      if (!tieBreakRecentlyAddedByTitle) {
        final copy = List<Track>.from(source);
        copy.sort((a, b) {
          final cmp = b.addedAt.compareTo(a.addedAt);
          return reversed ? -cmp : cmp;
        });
        return copy;
      }
      final keyed = List<({Track track, String titleKey})>.generate(
        source.length,
        (i) {
          final track = source[i];
          return (
            track: track,
            titleKey: SortKey.compute(
              track.title ?? '',
              ignoreLeadingArticles: ignoreLeadingArticles,
              scriptOrder: scriptOrder,
            ),
          );
        },
        growable: false,
      );
      keyed.sort((a, b) {
        var cmp = b.track.addedAt.compareTo(a.track.addedAt);
        if (cmp == 0) {
          cmp = a.titleKey.compareTo(b.titleKey);
        }
        return reversed ? -cmp : cmp;
      });
      return List<Track>.generate(
        keyed.length,
        (i) => keyed[i].track,
        growable: false,
      );
  }
}

/// Shared track-action contract implemented by [TracksController] and
/// `AlbumDetailController` so `v2_track_context_menu.dart` can be reused across
/// library screens without duplicating menu or dialog code.
abstract interface class TrackActionsHost {
  /// Returns the ordered list of context-menu actions for [track].
  List<TrackContextAction> contextActionsFor(Track track);

  /// Available user playlists for the "Add to playlist" submenu.
  List<PlaylistSummary> get playlists;

  /// Current star rating (`0..5`) for [track].
  int ratingOf(Track track);

  /// Plays starting from visible row [index].
  Future<void> playAt(int index);

  /// Inserts [targets] to play next in the queue.
  Future<void> playNextTracks(List<Track> targets);

  /// Appends [targets] to the end of the queue.
  Future<void> addTracksToQueue(List<Track> targets);

  /// Toggles the favourite status of [track].
  Future<void> toggleFavorite(Track track);

  /// Sets or clears (`0`) the star rating of [track].
  Future<void> setRating(Track track, int rating);

  /// Adds [targets] to playlist [playlistId].
  Future<void> addTracksToPlaylist(int playlistId, List<Track> targets);

  /// Validates and creates a new playlist named [name], adding [targets].
  /// Returns the created [PlaylistSummary] or `null` if invalid/read-only.
  Future<PlaylistSummary?> createPlaylistAndAdd(String name, List<Track> targets);
}
