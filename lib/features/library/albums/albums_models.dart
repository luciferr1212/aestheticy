import '../../../library/album_identity.dart';
import '../../../library/models.dart';
import '../../../library/sort_key.dart';

/// Persisted layout mode for the UI v2 Albums screen, matching legacy
/// `AppSettings.libraryViewMode` (`'square'`, `'wide'`, `'list'`).
enum AlbumViewMode {
  /// Square 1:1 album cover grid (`Library.dc.html`, `stage6-03`).
  square('square', 'view.square'),

  /// Wide 16:9 3-column album grid (`AlbumsWide.dc.html`, `stage6-15`).
  wide('wide', 'view.wide'),

  /// Tabular album list rows (`AlbumsList.dc.html` REFERENCE).
  list('list', 'view.list');

  /// Persisted settings key in `AppSettings.libraryViewMode`.
  final String settingsKey;

  /// `AppStrings` key for this view mode label.
  final String labelKey;

  const AlbumViewMode(this.settingsKey, this.labelKey);

  /// Resolves a persisted settings string to an [AlbumViewMode].
  static AlbumViewMode fromSettingsKey(String value) {
    for (final mode in values) {
      if (mode.settingsKey == value) return mode;
    }
    return AlbumViewMode.square;
  }
}

/// Sort fields supported on the Albums screen (exact legacy `AlbumsView` parity).
enum AlbumSortField {
  /// Sort by `addedAt` (newest first by default).
  recentlyAdded('recentlyAdded', 'sort.recentlyAdded', true),

  /// Sort by album title (A-Z by default).
  title('title', 'sort.title', false),

  /// Sort by displayed artist name, tie-broken by album title (A-Z by default).
  artist('artist', 'sort.artist', false),

  /// Sort and group by release year (newest first by default, unknown last).
  year('year', 'sort.year', true);

  /// Persisted settings key in `AppSettings.albumSort`.
  final String settingsKey;

  /// `AppStrings` key for this sort option label.
  final String labelKey;

  /// Default `albumsSortReversed` state when switching to this sort field
  /// (matching `SortDirection.defaultReversedFor`).
  final bool defaultReversed;

  const AlbumSortField(this.settingsKey, this.labelKey, this.defaultReversed);

  /// Resolves a persisted settings string to an [AlbumSortField].
  static AlbumSortField fromSettingsKey(String value) {
    for (final field in values) {
      if (field.settingsKey == value) return field;
    }
    return AlbumSortField.recentlyAdded;
  }
}

/// Artist filter chip descriptor used by `AlbumsController`, the chip bar,
/// and the All-artists dialog.
class AlbumArtistChip {
  /// Canonical artist key.
  final String key;

  /// Display name (after optional `ArtistNameStore` resolution).
  final String name;

  /// Total track count for ordering and display.
  final int songCount;

  /// Number of albums for this artist.
  final int albumCount;

  /// Creates an [AlbumArtistChip].
  const AlbumArtistChip({
    required this.key,
    required this.name,
    required this.songCount,
    this.albumCount = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlbumArtistChip &&
          key == other.key &&
          name == other.name &&
          songCount == other.songCount &&
          albumCount == other.albumCount;

  @override
  int get hashCode => Object.hash(key, name, songCount, albumCount);
}

/// A release-year section of albums (with `year == null` for unknown years).
class V2AlbumYearGroup {
  /// Positive release year, or `null` for missing / non-positive years.
  final int? year;

  /// Albums belonging to this year, sorted locale-aware by artist then title.
  final List<AlbumSummary> albums;

  /// Creates a [V2AlbumYearGroup].
  const V2AlbumYearGroup({
    required this.year,
    required this.albums,
  });
}

/// Groups [albums] by release year.
///
/// When [descending] is `true` (default for `AlbumSortField.year` with down
/// arrow), known years appear newest-first (`2024`, `2023`, ...); when `false`,
/// oldest-first. Null or non-positive (`<= 0`) years are always placed in a
/// single trailing group with `year == null`. Within each group, albums are
/// sorted locale-aware by artist then album title using `SortKey`.
List<V2AlbumYearGroup> groupAlbumsByYearV2(
  List<AlbumSummary> albums, {
  bool descending = true,
  bool ignoreLeadingArticles = true,
  SortScriptOrder scriptOrder = SortScriptOrder.latinFirst,
  String Function(AlbumSummary)? artistResolver,
}) {
  if (albums.isEmpty) return const [];

  final byYear = <int, List<AlbumSummary>>{};
  final unknown = <AlbumSummary>[];

  for (final album in albums) {
    final y = album.year;
    if (y != null && y > 0) {
      byYear.putIfAbsent(y, () => <AlbumSummary>[]).add(album);
    } else {
      unknown.add(album);
    }
  }

  String resolveArtist(AlbumSummary album) =>
      artistResolver?.call(album) ??
      album.displayArtist ??
      album.albumArtist ??
      '';

  List<AlbumSummary> sortWithinGroup(List<AlbumSummary> items) {
    final keyed = List<({AlbumSummary album, String artistKey, String titleKey})>.generate(
      items.length,
      (i) {
        final album = items[i];
        return (
          album: album,
          artistKey: SortKey.compute(
            resolveArtist(album),
            ignoreLeadingArticles: ignoreLeadingArticles,
            scriptOrder: scriptOrder,
          ),
          titleKey: SortKey.compute(
            album.album,
            ignoreLeadingArticles: ignoreLeadingArticles,
            scriptOrder: scriptOrder,
          ),
        );
      },
      growable: false,
    );
    keyed.sort((a, b) {
      final cmp = a.artistKey.compareTo(b.artistKey);
      if (cmp != 0) return cmp;
      return a.titleKey.compareTo(b.titleKey);
    });
    return List<AlbumSummary>.unmodifiable(
      [for (final k in keyed) k.album],
    );
  }

  final years = byYear.keys.toList()
    ..sort((a, b) => descending ? b.compareTo(a) : a.compareTo(b));

  final groups = <V2AlbumYearGroup>[
    for (final y in years)
      V2AlbumYearGroup(year: y, albums: sortWithinGroup(byYear[y]!)),
    if (unknown.isNotEmpty)
      V2AlbumYearGroup(year: null, albums: sortWithinGroup(unknown)),
  ];

  return List<V2AlbumYearGroup>.unmodifiable(groups);
}

/// Sorts [source] according to [field] and [reversed] using Schwartzian
/// `SortKey` precomputation (O(N) key derivations, stable ties).
List<AlbumSummary> sortAlbumList(
  List<AlbumSummary> source, {
  required AlbumSortField field,
  required bool reversed,
  bool ignoreLeadingArticles = true,
  SortScriptOrder scriptOrder = SortScriptOrder.latinFirst,
  String Function(AlbumSummary)? artistResolver,
}) {
  if (source.length <= 1) return List<AlbumSummary>.unmodifiable(source);

  String resolveArtist(AlbumSummary album) =>
      artistResolver?.call(album) ??
      album.displayArtist ??
      album.albumArtist ??
      '';

  switch (field) {
    case AlbumSortField.title:
      final keyed = List<({AlbumSummary album, String key})>.generate(
        source.length,
        (i) => (
          album: source[i],
          key: SortKey.compute(
            source[i].album,
            ignoreLeadingArticles: ignoreLeadingArticles,
            scriptOrder: scriptOrder,
          ),
        ),
        growable: false,
      );
      keyed.sort((a, b) {
        final cmp = a.key.compareTo(b.key);
        return reversed ? -cmp : cmp;
      });
      return List<AlbumSummary>.unmodifiable([for (final k in keyed) k.album]);

    case AlbumSortField.artist:
      final keyed =
          List<({AlbumSummary album, String artistKey, String titleKey})>.generate(
        source.length,
        (i) {
          final album = source[i];
          return (
            album: album,
            artistKey: SortKey.compute(
              resolveArtist(album),
              ignoreLeadingArticles: ignoreLeadingArticles,
              scriptOrder: scriptOrder,
            ),
            titleKey: SortKey.compute(
              album.album,
              ignoreLeadingArticles: ignoreLeadingArticles,
              scriptOrder: scriptOrder,
            ),
          );
        },
        growable: false,
      );
      keyed.sort((a, b) {
        var cmp = a.artistKey.compareTo(b.artistKey);
        if (cmp == 0) cmp = a.titleKey.compareTo(b.titleKey);
        return reversed ? -cmp : cmp;
      });
      return List<AlbumSummary>.unmodifiable([for (final k in keyed) k.album]);

    case AlbumSortField.year:
      final groups = groupAlbumsByYearV2(
        source,
        descending: reversed,
        ignoreLeadingArticles: ignoreLeadingArticles,
        scriptOrder: scriptOrder,
        artistResolver: artistResolver,
      );
      return List<AlbumSummary>.unmodifiable(
        [for (final g in groups) ...g.albums],
      );

    case AlbumSortField.recentlyAdded:
      final keyed = List<({AlbumSummary album, int addedMs, String titleKey})>.generate(
        source.length,
        (i) {
          final album = source[i];
          return (
            album: album,
            addedMs: album.addedAt?.millisecondsSinceEpoch ?? 0,
            titleKey: SortKey.compute(
              album.album,
              ignoreLeadingArticles: ignoreLeadingArticles,
              scriptOrder: scriptOrder,
            ),
          );
        },
        growable: false,
      );
      keyed.sort((a, b) {
        final cmp = reversed
            ? b.addedMs.compareTo(a.addedMs)
            : a.addedMs.compareTo(b.addedMs);
        if (cmp != 0) return cmp;
        return a.titleKey.compareTo(b.titleKey);
      });
      return List<AlbumSummary>.unmodifiable([for (final k in keyed) k.album]);
  }
}

/// A single disc section inside a multi-disc album (`Track.discNo`).
class AlbumDiscGroup {
  /// 1-based disc number (`discNo` or `1` when missing).
  final int discNumber;

  /// Tracks belonging to this disc in album playback order.
  final List<Track> tracks;

  /// Starting index of [tracks.first] inside the flat album tracklist.
  final int startIndex;

  /// Creates an [AlbumDiscGroup].
  const AlbumDiscGroup({
    required this.discNumber,
    required this.tracks,
    required this.startIndex,
  });
}

/// Returns `true` when [tracks] spans more than one distinct positive disc
/// number (`Track.discNo`). Single-disc albums and albums without disc numbers
/// return `false`.
bool albumHasMultipleDiscs(List<Track> tracks) {
  final discs = <int>{};
  for (final t in tracks) {
    final d = t.discNo;
    if (d != null && d > 0) {
      discs.add(d);
      if (discs.length > 1) return true;
    }
  }
  return false;
}

/// Groups [tracks] into ordered [AlbumDiscGroup] sections while preserving
/// exact flat indices for playback and selection.
///
/// If [tracks] does not have multiple distinct positive disc numbers, returns
/// a single group with `discNumber = 1` covering all tracks.
List<AlbumDiscGroup> groupAlbumTracksByDisc(List<Track> tracks) {
  if (tracks.isEmpty) return const [];
  if (!albumHasMultipleDiscs(tracks)) {
    return List<AlbumDiscGroup>.unmodifiable([
      AlbumDiscGroup(
        discNumber: 1,
        tracks: List<Track>.unmodifiable(tracks),
        startIndex: 0,
      ),
    ]);
  }

  final groups = <AlbumDiscGroup>[];
  int? currentDisc;
  var currentStart = 0;
  var bucket = <Track>[];

  for (var i = 0; i < tracks.length; i++) {
    final t = tracks[i];
    final disc = (t.discNo != null && t.discNo! > 0) ? t.discNo! : 1;
    if (currentDisc == null) {
      currentDisc = disc;
      currentStart = i;
      bucket.add(t);
    } else if (disc == currentDisc) {
      bucket.add(t);
    } else {
      groups.add(
        AlbumDiscGroup(
          discNumber: currentDisc,
          tracks: List<Track>.unmodifiable(bucket),
          startIndex: currentStart,
        ),
      );
      currentDisc = disc;
      currentStart = i;
      bucket = <Track>[t];
    }
  }

  if (currentDisc != null && bucket.isNotEmpty) {
    groups.add(
      AlbumDiscGroup(
        discNumber: currentDisc,
        tracks: List<Track>.unmodifiable(bucket),
        startIndex: currentStart,
      ),
    );
  }

  return List<AlbumDiscGroup>.unmodifiable(groups);
}

/// Hydrates missing metadata fields on [current] from loaded [tracks], matching
/// legacy `AlbumDetailView._hydrateSummaryFromTracks`.
AlbumSummary hydrateAlbumSummary(
  AlbumSummary current,
  List<Track> tracks,
) {
  if (tracks.isEmpty) return current;

  String? albumArtist = current.albumArtist;
  if (albumArtist == null || albumArtist.trim().isEmpty) {
    for (final t in tracks) {
      if (t.albumArtist != null && t.albumArtist!.trim().isNotEmpty) {
        albumArtist = t.albumArtist!.trim();
        break;
      }
    }
  }

  String? displayArtist = current.displayArtist;
  if (displayArtist == null || displayArtist.trim().isEmpty) {
    if (albumArtist != null && albumArtist.trim().isNotEmpty) {
      displayArtist = albumArtist;
    } else {
      final distinctArtists = tracks
          .map((t) => t.artist?.trim())
          .where((a) => a != null && a.isNotEmpty)
          .cast<String>()
          .toSet();
      if (distinctArtists.length == 1) {
        displayArtist = distinctArtists.first;
      } else if (distinctArtists.length > 1) {
        displayArtist = 'various';
      }
    }
  }

  String? coverKey = current.coverKey;
  if (coverKey == null || coverKey.isEmpty) {
    for (final t in tracks) {
      if (t.coverKey != null && t.coverKey!.isNotEmpty) {
        coverKey = t.coverKey;
        break;
      }
    }
  }

  int? year = current.year;
  if (year == null) {
    for (final t in tracks) {
      if (t.year != null && (year == null || t.year! > year)) {
        year = t.year;
      }
    }
  }

  final trackCount =
      current.trackCount > 0 ? current.trackCount : tracks.length;
  final identityKey = current.identityKey ??
      AlbumIdentity.key(
        album: current.album,
        albumArtist: albumArtist,
        artist: tracks.first.artist,
        trackPath: tracks.first.path,
      );

  return AlbumSummary(
    identityKey: identityKey,
    album: current.album,
    albumArtist: albumArtist,
    displayArtist: displayArtist,
    year: year,
    trackCount: trackCount,
    coverKey: coverKey,
    addedAt: current.addedAt,
  );
}

/// Resolved navigation target when activating an album's artist link.
class ResolvedArtistTarget {
  /// Canonical artist key.
  final String key;

  /// Canonical display name (before optional `ArtistNameStore` translation).
  final String name;

  /// Summary passed to `ShellController.openArtistDetail`.
  final ArtistSummary summary;

  /// Creates a [ResolvedArtistTarget].
  const ResolvedArtistTarget({
    required this.key,
    required this.name,
    required this.summary,
  });
}
