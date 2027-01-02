import 'package:flutter/foundation.dart';

import '../../../library/models.dart';
import '../../../library/sort_key.dart';

/// Layout modes supported on the Artists screen (`ArtistsList.dc.html`,
/// `stage6-03`, legacy `ArtistsView`).
enum ArtistViewMode {
  /// Circular artist avatar cards (`V2ArtistCardShape.circle`, default).
  circle('circle', 'view.circle'),

  /// Rounded-square artist avatar cards (`V2ArtistCardShape.square`).
  square('square', 'view.square'),

  /// Compact table rows (`ArtistsList.dc.html` frame 3).
  list('list', 'view.list');

  /// Persisted value stored in `AppSettings.artistsViewMode`.
  final String settingsKey;

  /// `AppStrings` key for the view mode label / tooltip.
  final String labelKey;

  const ArtistViewMode(this.settingsKey, this.labelKey);

  /// Resolves an [ArtistViewMode] from a persisted [AppSettings] string.
  static ArtistViewMode fromSettingsKey(
    String key, {
    ArtistViewMode fallback = ArtistViewMode.circle,
  }) {
    for (final mode in values) {
      if (mode.settingsKey == key) return mode;
    }
    return fallback;
  }
}

/// Supported sort fields on the Artists screen, matching legacy `ArtistsView`.
enum ArtistSortField {
  /// Sort alphabetically by artist name (`sort.name`, default ascending).
  name('name', 'sort.name', defaultReversed: false),

  /// Sort by total track count (`sort.mostSongs`, default descending).
  mostSongs('mostSongs', 'sort.mostSongs', defaultReversed: true),

  /// Sort by total album count (`sort.mostAlbums`, default descending).
  mostAlbums('mostAlbums', 'sort.mostAlbums', defaultReversed: true),

  /// Sort by latest added track timestamp (`sort.recentlyAdded`, default descending).
  recentlyAdded('recentlyAdded', 'sort.recentlyAdded', defaultReversed: true);

  /// Persisted value stored in `AppSettings.artistsSort`.
  final String settingsKey;

  /// `AppStrings` key for the sort field label.
  final String labelKey;

  /// Natural default reversal state matching legacy `SortDirection.defaultReversedFor`.
  final bool defaultReversed;

  const ArtistSortField(
    this.settingsKey,
    this.labelKey, {
    required this.defaultReversed,
  });

  /// Resolves an [ArtistSortField] from a persisted [AppSettings] string.
  static ArtistSortField fromSettingsKey(
    String key, {
    ArtistSortField fallback = ArtistSortField.name,
  }) {
    for (final field in values) {
      if (field.settingsKey == key) return field;
    }
    return fallback;
  }
}

/// Supported track sort fields on the Artist detail screen, matching legacy
/// `ArtistDetailView`.
enum ArtistDetailTrackSortField {
  /// Sort by track title (`sort.title`, default ascending).
  title('title', 'sort.title', defaultReversed: false),

  /// Sort by album title (`sort.album`, default ascending).
  album('album', 'sort.album', defaultReversed: false),

  /// Sort by listening play count (`sort.mostPlayed`, default descending).
  mostPlayed('mostPlayed', 'sort.mostPlayed', defaultReversed: true),

  /// Sort by date added (`sort.recentlyAdded`, default descending).
  recentlyAdded('recentlyAdded', 'sort.recentlyAdded', defaultReversed: true),

  /// Sort by duration (`sort.duration`, default ascending).
  duration('duration', 'sort.duration', defaultReversed: false);

  /// Persisted value stored in `AppSettings.artistDetailTrackSort`.
  final String settingsKey;

  /// `AppStrings` key for the sort field label.
  final String labelKey;

  /// Natural default reversal state matching legacy `SortDirection.defaultReversedFor`.
  final bool defaultReversed;

  const ArtistDetailTrackSortField(
    this.settingsKey,
    this.labelKey, {
    required this.defaultReversed,
  });

  /// Resolves an [ArtistDetailTrackSortField] from a persisted [AppSettings] string.
  static ArtistDetailTrackSortField fromSettingsKey(
    String key, {
    ArtistDetailTrackSortField fallback = ArtistDetailTrackSortField.title,
  }) {
    for (final field in values) {
      if (field.settingsKey == key) return field;
    }
    return fallback;
  }
}

/// Outcome of invoking the `"Treat as one"` (`addNoSplit`) action on a track.
enum ArtistTreatAsOneResult {
  /// No-split rule was persisted and artist page data reloaded.
  success,

  /// Action was blocked because user data is in safe read-only mode.
  readOnly,

  /// Persisting the no-split rule failed unexpectedly.
  failed,
}

/// Sorts [source] stably according to [field], [reversed], locale-aware
/// [SortKey] rules, and optional display-name resolution ([displayNameFor]).
///
/// Mirrors legacy `ArtistsView._sortArtists`:
/// - `name`: locale-aware name comparison
/// - `mostSongs`: track count, tie-broken by name
/// - `mostAlbums`: album count, tie-broken by name
/// - `recentlyAdded`: `addedAt` epoch ms (null as 0), tie-broken by name
/// - [reversed] negates the comparator (`true` = descending).
List<ArtistSummary> sortArtistList(
  List<ArtistSummary> source, {
  required ArtistSortField field,
  required bool reversed,
  required bool ignoreLeadingArticles,
  required SortScriptOrder scriptOrder,
  String Function(ArtistSummary artist)? displayNameFor,
}) {
  if (source.length <= 1) {
    return List<ArtistSummary>.from(source);
  }

  final keyed = List<({ArtistSummary artist, String nameKey})>.generate(
    source.length,
    (i) {
      final artist = source[i];
      final resolvedName = displayNameFor?.call(artist) ?? artist.name;
      return (
        artist: artist,
        nameKey: SortKey.compute(
          resolvedName,
          ignoreLeadingArticles: ignoreLeadingArticles,
          scriptOrder: scriptOrder,
        ),
      );
    },
    growable: false,
  );

  keyed.sort((a, b) {
    int cmp;
    switch (field) {
      case ArtistSortField.mostSongs:
        cmp = a.artist.trackCount.compareTo(b.artist.trackCount);
        if (cmp == 0) cmp = a.nameKey.compareTo(b.nameKey);
      case ArtistSortField.mostAlbums:
        cmp = a.artist.albumCount.compareTo(b.artist.albumCount);
        if (cmp == 0) cmp = a.nameKey.compareTo(b.nameKey);
      case ArtistSortField.recentlyAdded:
        final aTime = a.artist.addedAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.artist.addedAt?.millisecondsSinceEpoch ?? 0;
        cmp = aTime.compareTo(bTime);
        if (cmp == 0) cmp = a.nameKey.compareTo(b.nameKey);
      case ArtistSortField.name:
        cmp = a.nameKey.compareTo(b.nameKey);
    }
    return reversed ? -cmp : cmp;
  });

  return List<ArtistSummary>.generate(
    keyed.length,
    (i) => keyed[i].artist,
    growable: false,
  );
}

/// Sorts [source] stably for the Artist detail tracks section, matching legacy
/// `ArtistDetailView._sortArtistTracks`.
List<Track> sortArtistDetailTracks(
  List<Track> source, {
  required ArtistDetailTrackSortField field,
  required bool reversed,
  required bool ignoreLeadingArticles,
  required SortScriptOrder scriptOrder,
  Map<String, int> playCounts = const {},
}) {
  if (source.length <= 1) {
    return List<Track>.from(source);
  }

  final keyed = List<({Track track, String titleKey, String albumKey})>.generate(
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
        albumKey: field == ArtistDetailTrackSortField.album
            ? SortKey.compute(
                track.album ?? '',
                ignoreLeadingArticles: ignoreLeadingArticles,
                scriptOrder: scriptOrder,
              )
            : '',
      );
    },
    growable: false,
  );

  keyed.sort((a, b) {
    int cmp;
    switch (field) {
      case ArtistDetailTrackSortField.album:
        cmp = a.albumKey.compareTo(b.albumKey);
        if (cmp == 0) cmp = a.titleKey.compareTo(b.titleKey);
      case ArtistDetailTrackSortField.mostPlayed:
        final aCount = playCounts[a.track.path] ?? 0;
        final bCount = playCounts[b.track.path] ?? 0;
        cmp = aCount.compareTo(bCount);
        if (cmp == 0) cmp = a.titleKey.compareTo(b.titleKey);
      case ArtistDetailTrackSortField.recentlyAdded:
        cmp = a.track.addedAt.compareTo(b.track.addedAt);
        if (cmp == 0) cmp = a.titleKey.compareTo(b.titleKey);
      case ArtistDetailTrackSortField.duration:
        cmp = a.track.durationMs.compareTo(b.track.durationMs);
        if (cmp == 0) cmp = a.titleKey.compareTo(b.titleKey);
      case ArtistDetailTrackSortField.title:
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

/// Lightweight read-only summary for an artist card or list row.
@immutable
class ArtistPresentationItem {
  /// Underlying library artist summary.
  final ArtistSummary summary;

  /// Display name resolved via [ArtistNameStore] and `artistNameMode`.
  final String displayName;

  /// Whether this artist is a canonical target of at least one alias merge.
  final bool isMerged;

  /// Creates an [ArtistPresentationItem].
  const ArtistPresentationItem({
    required this.summary,
    required this.displayName,
    this.isMerged = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArtistPresentationItem &&
          summary == other.summary &&
          displayName == other.displayName &&
          isMerged == other.isMerged;

  @override
  int get hashCode => Object.hash(summary, displayName, isMerged);
}
