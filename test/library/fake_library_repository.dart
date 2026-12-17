import 'dart:math';

import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/album_identity.dart';
import 'package:aestheticy/library/file_path_utils.dart';
import 'package:aestheticy/library/history_models.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import 'package:aestheticy/library/track_identity_models.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';

/// Pure-Dart in-memory implementation of [LibraryRepository] for fast, deterministic unit testing.
class FakeLibraryRepository implements LibraryRepository {
  /// Injectable clock used for smart-playlist and date-sensitive queries.
  final DateTime Function() clock;

  /// Creates a [FakeLibraryRepository].
  FakeLibraryRepository({DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;
  final List<LibraryFolder> _folders = [];
  final Map<String, Track> _tracks = {};
  final List<ArtistAlias> _aliases = [];
  final List<ArtistNoSplit> _noSplit = [];
  final List<PlayEvent> _playEvents = [];

  final Set<String> _favorites = {};
  final Map<String, int> _favTimestamps = {};
  final Map<String, int> _ratings = {};

  int _nextFolderId = 1;
  int _nextTrackId = 1;
  int _nextPlayEventId = 1;
  int _nextPlaylistId = 1;
  int _nextEntryId = 1;

  final Map<int, ({String name, int createdAt, int updatedAt})> _playlists = {};
  final List<({int id, int playlistId, int position, String path, int addedAt})>
      _playlistItems = [];
  final Map<String, SmartPlaylist> _smartPlaylists = {};
  int _nextSmartId = 1;

  @override
  Future<LibraryFolder> addFolder(String path) async {
    for (final f in _folders) {
      if (f.path == path) return f;
    }
    final folder = LibraryFolder(id: _nextFolderId++, path: path);
    _folders.add(folder);
    return folder;
  }

  @override
  Future<void> removeFolder(int folderId) async {
    _folders.removeWhere((f) => f.id == folderId);
    _tracks.removeWhere((k, v) => v.folderId == folderId);
  }

  @override
  Future<List<LibraryFolder>> listFolders() async => List.unmodifiable(_folders);

  @override
  Future<void> markFolderScanned(int folderId, DateTime timestamp) async {
    final idx = _folders.indexWhere((f) => f.id == folderId);
    if (idx != -1) {
      _folders[idx] = _folders[idx].copyWith(lastScanAt: timestamp);
    }
  }

  @override
  Future<void> upsertTracks(List<Track> tracks) async {
    for (final t in tracks) {
      final existing = _tracks[t.path];
      final trackToSave = t.copyWith(
        id: existing?.id ?? _nextTrackId++,
        addedAt: existing?.addedAt ?? t.addedAt,
      );
      _tracks[t.path] = trackToSave;
    }
  }

  @override
  Future<void> upsertTracksFromScan(List<Track> tracks) =>
      upsertTracks(tracks);

  @override
  Future<Map<String, ({int mtimeMs, int sizeBytes})>> existingFiles(int folderId) async {
    final result = <String, ({int mtimeMs, int sizeBytes})>{};
    for (final t in _tracks.values) {
      if (t.folderId == folderId) {
        result[t.path] = (mtimeMs: t.mtimeMs, sizeBytes: t.sizeBytes);
      }
    }
    return result;
  }

  @override
  Future<void> removeTracksByPath(List<String> paths) async {
    for (final p in paths) {
      _tracks.remove(p);
    }
  }

  @override
  Future<Track?> findTrackByPath(String path) async {
    final exact = _tracks[path];
    if (exact != null) return exact;
    final key = FilePathUtils.canonicalKey(path);
    if (key.isEmpty) return null;
    for (final track in _tracks.values) {
      if (FilePathUtils.canonicalKey(track.path) == key) {
        return track;
      }
    }
    return null;
  }

  @override
  Future<List<AlbumSummary>> listAlbums({int? limit, int? offset}) async => [];

  /// Optional hook for [listAlbumsByArtistKey].
  List<AlbumSummary> Function(String artistKey)? onListAlbumsByArtistKey;

  /// Optional hook for [listAlbumsByArtistKeys].
  List<AlbumSummary> Function(List<String> artistKeys)? onListAlbumsByArtistKeys;

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKey(String artistKey) async {
    if (onListAlbumsByArtistKey != null) {
      return onListAlbumsByArtistKey!(artistKey);
    }
    return [];
  }

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKeys(
    List<String> artistKeys,
  ) async {
    if (onListAlbumsByArtistKeys != null) {
      return onListAlbumsByArtistKeys!(artistKeys);
    }
    if (artistKeys.isEmpty) return [];
    final seen = <String, AlbumSummary>{};
    for (final key in artistKeys) {
      final albums = await listAlbumsByArtistKey(key);
      for (final album in albums) {
        seen.putIfAbsent(
          AlbumIdentity.forSummary(album),
          () => album,
        );
      }
    }
    final result = seen.values.toList()
      ..sort((a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()));
    return result;
  }

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) async => [];

  @override
  Future<int> albumCount() async => 0;

  @override
  Future<int> artistCount() async => 0;

  @override
  Future<List<Track>> tracksOfAlbum(
    String album, {
    String? albumArtist,
    String? albumKey,
  }) async {
    final trimmedKey = albumKey?.trim() ?? '';
    final targetKey = trimmedKey.isNotEmpty
        ? trimmedKey
        : AlbumIdentity.key(
            album: album.trim() == AlbumIdentity.unknownAlbumTitle
                ? null
                : album,
            albumArtist: albumArtist,
          );
    return _tracks.values
        .where((t) => AlbumIdentity.forTrack(t) == targetKey)
        .toList();
  }

  @override
  Future<List<Track>> tracksOfArtist(String artist, {String? artistKey}) async {
    return _tracks.values.where((t) => t.artist == artist).toList();
  }

  @override
  Future<void> mergeArtists(String sourceKey, String targetKey, {String? targetName}) async {}

  @override
  Future<void> unmergeArtist(String aliasKey) async {}

  @override
  Future<List<ArtistAlias>> listAliases() async => List.unmodifiable(_aliases);

  @override
  Future<void> addNoSplit(String name) async {}

  @override
  Future<void> removeNoSplit(String key) async {}

  @override
  Future<List<ArtistNoSplit>> listNoSplit() async => List.unmodifiable(_noSplit);

  @override
  Future<void> rebuildArtistLinks() async {}

  bool _ignoreLeadingArticles = true;
  SortScriptOrder _scriptOrder = SortScriptOrder.latinFirst;

  @override
  Future<void> syncSortPreferences({
    bool ignoreLeadingArticles = true,
    SortScriptOrder scriptOrder = SortScriptOrder.latinFirst,
  }) async {
    _ignoreLeadingArticles = ignoreLeadingArticles;
    _scriptOrder = scriptOrder;
  }

  @override
  Future<List<Track>> listTracks({TrackSort sort = TrackSort.titleAsc, int? limit, int? offset}) async {
    final list = _tracks.values.toList();
    list.sort((a, b) {
      return switch (sort) {
        TrackSort.titleAsc => SortKey.compare(
            a.title ?? a.path,
            b.title ?? b.path,
            ignoreLeadingArticles: _ignoreLeadingArticles,
            scriptOrder: _scriptOrder,
          ),
        TrackSort.titleDesc => -SortKey.compare(
            a.title ?? a.path,
            b.title ?? b.path,
            ignoreLeadingArticles: _ignoreLeadingArticles,
            scriptOrder: _scriptOrder,
          ),
        TrackSort.artistAsc => SortKey.compare(
            a.artist ?? '',
            b.artist ?? '',
            ignoreLeadingArticles: _ignoreLeadingArticles,
            scriptOrder: _scriptOrder,
          ),
        TrackSort.artistDesc => -SortKey.compare(
            a.artist ?? '',
            b.artist ?? '',
            ignoreLeadingArticles: _ignoreLeadingArticles,
            scriptOrder: _scriptOrder,
          ),
        TrackSort.albumAsc => SortKey.compare(
            a.album ?? '',
            b.album ?? '',
            ignoreLeadingArticles: _ignoreLeadingArticles,
            scriptOrder: _scriptOrder,
          ),
        TrackSort.albumDesc => -SortKey.compare(
            a.album ?? '',
            b.album ?? '',
            ignoreLeadingArticles: _ignoreLeadingArticles,
            scriptOrder: _scriptOrder,
          ),
        TrackSort.addedAtAsc => a.addedAt.compareTo(b.addedAt),
        TrackSort.addedAtDesc => b.addedAt.compareTo(a.addedAt),
      };
    });
    return list;
  }

  @override
  Future<List<Track>> search(String query) async {
    final norm = TextNormalizer.normalizeForSearch(query);
    if (norm.isEmpty) return [];
    final terms = norm.split(' ').where((t) => t.isNotEmpty).toList();
    return _tracks.values.where((t) {
      final hay = TextNormalizer.normalizeForSearch(
        '${t.title ?? ''} ${t.artist ?? ''} ${t.album ?? ''} ${t.albumArtist ?? ''}',
      );
      return terms.every(hay.contains);
    }).toList();
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) async => [];

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) async => [];

  @override
  Future<int> trackCount() async => _tracks.length;

  @override
  Future<int> insertPlayEvent(PlayEvent e) async {
    final id = _nextPlayEventId++;
    _playEvents.add(e.copyWith(id: id));
    return id;
  }

  @override
  Future<void> updatePlayEvent(
    int id, {
    required int listenedMs,
    required bool counted,
    required bool completed,
    String? endedReason,
  }) async {
    final idx = _playEvents.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _playEvents[idx] = _playEvents[idx].copyWith(
        listenedMs: listenedMs,
        counted: counted,
        completed: completed,
        endedReason: endedReason ?? _playEvents[idx].endedReason,
      );
    }
  }

  @override
  Future<void> updatePlayEventHeartbeat(int id, int listenedMs) async {
    final idx = _playEvents.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _playEvents[idx] = _playEvents[idx].copyWith(listenedMs: listenedMs);
    }
  }

  @override
  Future<int> closeInterruptedPlayEvents() async {
    var count = 0;
    for (var i = 0; i < _playEvents.length; i++) {
      if (_playEvents[i].endedReason == null) {
        _playEvents[i] = _playEvents[i].copyWith(endedReason: 'interrupted');
        count++;
      }
    }
    return count;
  }

  @override
  Future<int> backfillPlayEventTrackUids() async => 0;

  @override
  Future<List<PlayEvent>> playEventsBetween(
    DateTime start,
    DateTime end, {
    bool countedOnly = false,
  }) async {
    final startMs = start.toUtc().millisecondsSinceEpoch;
    final endMs = end.toUtc().millisecondsSinceEpoch;
    return _playEvents.where((e) {
      final ms = e.startedAt.toUtc().millisecondsSinceEpoch;
      if (ms < startMs || ms > endMs) return false;
      if (countedOnly && !e.counted) return false;
      return true;
    }).toList();
  }

  @override
  Future<List<RankedTrackStat>> topTracksInRange(
    DateTime start,
    DateTime end, {
    HistoryRankingMetric metric = HistoryRankingMetric.listenedMs,
    int limit = 20,
    bool countedOnly = false,
  }) async {
    final events = await playEventsBetween(start, end, countedOnly: countedOnly);
    final grouped = <String,
        ({
      String? uid,
      String uri,
      String? title,
      String? artist,
      String? album,
      int count,
      int listenedMs
    })>{};
    for (final e in events) {
      final key = e.trackUid ?? FilePathUtils.canonicalKey(e.uri);
      final prev = grouped[key];
      if (prev == null) {
        grouped[key] = (
          uid: e.trackUid,
          uri: e.uri,
          title: e.title?.trim().isNotEmpty == true ? e.title!.trim() : null,
          artist: e.artist?.trim().isNotEmpty == true ? e.artist!.trim() : null,
          album: e.album?.trim().isNotEmpty == true ? e.album!.trim() : null,
          count: 1,
          listenedMs: e.listenedMs,
        );
      } else {
        grouped[key] = (
          uid: prev.uid ?? e.trackUid,
          uri: e.uri,
          title: (e.title?.trim().isNotEmpty == true ? e.title!.trim() : null) ??
              prev.title,
          artist:
              (e.artist?.trim().isNotEmpty == true ? e.artist!.trim() : null) ??
                  prev.artist,
          album: (e.album?.trim().isNotEmpty == true ? e.album!.trim() : null) ??
              prev.album,
          count: prev.count + 1,
          listenedMs: prev.listenedMs + e.listenedMs,
        );
      }
    }
    final list = grouped.values
        .map(
          (g) => RankedTrackStat(
            trackUid: g.uid,
            uri: g.uri,
            title: g.title,
            artist: g.artist,
            album: g.album,
            playCount: g.count,
            totalListenedMs: g.listenedMs,
          ),
        )
        .toList()
      ..sort((a, b) {
        if (metric == HistoryRankingMetric.playCount) {
          final c = b.playCount.compareTo(a.playCount);
          return c != 0 ? c : b.totalListenedMs.compareTo(a.totalListenedMs);
        }
        final l = b.totalListenedMs.compareTo(a.totalListenedMs);
        return l != 0 ? l : b.playCount.compareTo(a.playCount);
      });
    return list.take(limit).toList();
  }

  @override
  Future<List<RankedArtistStat>> topArtistsInRange(
    DateTime start,
    DateTime end, {
    HistoryRankingMetric metric = HistoryRankingMetric.listenedMs,
    int limit = 20,
    bool countedOnly = false,
  }) async {
    final events = await playEventsBetween(start, end, countedOnly: countedOnly);
    final grouped = <String, ({String name, int count, int listenedMs})>{};
    for (final e in events) {
      final raw = e.artist?.trim() ?? '';
      if (raw.isEmpty) continue;
      final key = TextNormalizer.normalize(raw);
      final prev = grouped[key];
      if (prev == null) {
        grouped[key] = (name: raw, count: 1, listenedMs: e.listenedMs);
      } else {
        grouped[key] = (
          name: prev.name,
          count: prev.count + 1,
          listenedMs: prev.listenedMs + e.listenedMs,
        );
      }
    }
    final list = grouped.values
        .map(
          (g) => RankedArtistStat(
            artist: g.name,
            playCount: g.count,
            totalListenedMs: g.listenedMs,
          ),
        )
        .toList()
      ..sort((a, b) {
        if (metric == HistoryRankingMetric.playCount) {
          final c = b.playCount.compareTo(a.playCount);
          return c != 0 ? c : b.totalListenedMs.compareTo(a.totalListenedMs);
        }
        final l = b.totalListenedMs.compareTo(a.totalListenedMs);
        return l != 0 ? l : b.playCount.compareTo(a.playCount);
      });
    return list.take(limit).toList();
  }

  @override
  Future<List<RankedAlbumStat>> topAlbumsInRange(
    DateTime start,
    DateTime end, {
    HistoryRankingMetric metric = HistoryRankingMetric.listenedMs,
    int limit = 20,
    bool countedOnly = false,
  }) async {
    final events = await playEventsBetween(start, end, countedOnly: countedOnly);
    final grouped =
        <String, ({String album, String? artist, int count, int listenedMs})>{};
    for (final e in events) {
      final rawAlbum = e.album?.trim() ?? '';
      if (rawAlbum.isEmpty) continue;
      final key = AlbumIdentity.key(
        album: rawAlbum,
        albumArtist: e.albumArtist,
        artist: e.artist,
        trackPath: e.uri,
      );
      final artistName = (e.albumArtist?.trim().isNotEmpty == true)
          ? e.albumArtist!.trim()
          : (e.artist?.trim().isNotEmpty == true ? e.artist!.trim() : null);
      final prev = grouped[key];
      if (prev == null) {
        grouped[key] = (
          album: rawAlbum,
          artist: artistName,
          count: 1,
          listenedMs: e.listenedMs,
        );
      } else {
        grouped[key] = (
          album: prev.album,
          artist: prev.artist ?? artistName,
          count: prev.count + 1,
          listenedMs: prev.listenedMs + e.listenedMs,
        );
      }
    }
    final list = grouped.values
        .map(
          (g) => RankedAlbumStat(
            album: g.album,
            artist: g.artist,
            playCount: g.count,
            totalListenedMs: g.listenedMs,
          ),
        )
        .toList()
      ..sort((a, b) {
        if (metric == HistoryRankingMetric.playCount) {
          final c = b.playCount.compareTo(a.playCount);
          return c != 0 ? c : b.totalListenedMs.compareTo(a.totalListenedMs);
        }
        final l = b.totalListenedMs.compareTo(a.totalListenedMs);
        return l != 0 ? l : b.playCount.compareTo(a.playCount);
      });
    return list.take(limit).toList();
  }

  @override
  Future<List<DailyListeningStat>> listeningMinutesPerDay(
    DateTime start,
    DateTime end, {
    bool countedOnly = false,
  }) async {
    final events = await playEventsBetween(start, end, countedOnly: countedOnly);
    final byDay = <String, int>{};
    for (final e in events) {
      final utc = e.startedAt.toUtc();
      final key = '${utc.year.toString().padLeft(4, '0')}-'
          '${utc.month.toString().padLeft(2, '0')}-'
          '${utc.day.toString().padLeft(2, '0')}';
      byDay[key] = (byDay[key] ?? 0) + e.listenedMs;
    }
    final keys = byDay.keys.toList()..sort();
    return keys
        .map((k) => DailyListeningStat(dateKey: k, totalListenedMs: byDay[k]!))
        .toList();
  }

  @override
  Future<List<WeekdayHourListeningStat>> listeningByWeekdayAndHour(
    DateTime start,
    DateTime end, {
    bool countedOnly = true,
  }) async {
    final events = await playEventsBetween(start, end, countedOnly: countedOnly);
    final buckets = <({int weekday, int hour}), ({int count, int ms})>{};
    for (final e in events) {
      final local = e.startedAt.toLocal();
      final key = (weekday: local.weekday, hour: local.hour);
      final prev = buckets[key];
      if (prev == null) {
        buckets[key] = (count: 1, ms: e.listenedMs);
      } else {
        buckets[key] = (count: prev.count + 1, ms: prev.ms + e.listenedMs);
      }
    }
    final entries = buckets.entries.toList()
      ..sort((a, b) {
        final w = a.key.weekday.compareTo(b.key.weekday);
        return w != 0 ? w : a.key.hour.compareTo(b.key.hour);
      });
    return entries
        .map(
          (e) => WeekdayHourListeningStat(
            weekday: e.key.weekday,
            hour: e.key.hour,
            totalListenedMs: e.value.ms,
            playCount: e.value.count,
          ),
        )
        .toList();
  }

  @override
  Future<int> distinctTracksFirstPlayedInRange(
    DateTime start,
    DateTime end, {
    bool countedOnly = false,
  }) async {
    final firstByTrack = <String, int>{};
    for (final e in _playEvents) {
      if (countedOnly && !e.counted) continue;
      final key = e.trackUid ?? FilePathUtils.canonicalKey(e.uri);
      final ms = e.startedAt.toUtc().millisecondsSinceEpoch;
      final prev = firstByTrack[key];
      if (prev == null || ms < prev) {
        firstByTrack[key] = ms;
      }
    }
    final startMs = start.toUtc().millisecondsSinceEpoch;
    final endMs = end.toUtc().millisecondsSinceEpoch;
    return firstByTrack.values
        .where((ms) => ms >= startMs && ms <= endMs)
        .length;
  }

  List<AlbumSummary> _buildAlbumSummaries() {
    final grouped = <String, List<Track>>{};
    for (final t in _tracks.values) {
      grouped.putIfAbsent(AlbumIdentity.forTrack(t), () => []).add(t);
    }
    return grouped.entries.map((entry) {
      final tracks = entry.value;
      final albumName = tracks
              .map((t) => t.album?.trim())
              .firstWhere((a) => a != null && a.isNotEmpty, orElse: () => null) ??
          AlbumIdentity.unknownAlbumTitle;
      final albumArtist = tracks
          .map((t) => t.albumArtist?.trim())
          .firstWhere((a) => a != null && a.isNotEmpty, orElse: () => null);
      final distinctArtists = tracks
          .map((t) => t.artist?.trim())
          .where((a) => a != null && a.isNotEmpty)
          .toSet();
      final displayArtist = (albumArtist != null && albumArtist.isNotEmpty)
          ? albumArtist
          : (distinctArtists.length == 1
              ? distinctArtists.first
              : (distinctArtists.length > 1 ? 'various' : null));
      int? year;
      String? coverKey;
      DateTime? latestAdded;
      for (final t in tracks) {
        if (t.year != null && (year == null || t.year! > year)) year = t.year;
        if ((coverKey == null || coverKey.isEmpty) &&
            t.coverKey != null &&
            t.coverKey!.isNotEmpty) {
          coverKey = t.coverKey;
        }
        if (latestAdded == null || t.addedAt.isAfter(latestAdded)) {
          latestAdded = t.addedAt;
        }
      }
      return AlbumSummary(
        album: albumName,
        albumArtist: albumArtist,
        year: year,
        trackCount: tracks.length,
        coverKey: coverKey,
        displayArtist: displayArtist,
        identityKey: entry.key,
        addedAt: latestAdded,
      );
    }).toList();
  }

  @override
  Future<List<AlbumSummary>> recentAlbumsPlayed({int limit = 8}) async {
    if (limit <= 0) return const [];
    final tracksByKey = <String, Track>{
      for (final e in _tracks.entries) FilePathUtils.canonicalKey(e.key): e.value,
    };
    final lastByAlbum = <String, DateTime>{};
    for (final ev in _playEvents.where((e) => e.counted)) {
      final track = tracksByKey[FilePathUtils.canonicalKey(ev.uri)];
      if (track == null) continue;
      final albumKey = AlbumIdentity.forTrack(track);
      final prev = lastByAlbum[albumKey];
      if (prev == null || ev.startedAt.isAfter(prev)) {
        lastByAlbum[albumKey] = ev.startedAt;
      }
    }
    final summaries = {
      for (final a in _buildAlbumSummaries())
        if (a.identityKey != null) a.identityKey!: a,
    };
    final keys = lastByAlbum.keys.where(summaries.containsKey).toList()
      ..sort((a, b) {
        final cmp = lastByAlbum[b]!.compareTo(lastByAlbum[a]!);
        if (cmp != 0) return cmp;
        return summaries[a]!.album.toLowerCase().compareTo(
              summaries[b]!.album.toLowerCase(),
            );
      });
    return keys.take(limit).map((k) => summaries[k]!).toList();
  }

  @override
  Future<List<Track>> forgottenFavorites({
    required Duration olderThan,
    int limit = 8,
    DateTime? now,
  }) async {
    if (limit <= 0) return const [];
    final cutoff = (now ?? DateTime.now()).toUtc().subtract(olderThan);
    final lastPlayByKey = <String, DateTime>{};
    for (final ev in _playEvents.where((e) => e.counted)) {
      final k = FilePathUtils.canonicalKey(ev.uri);
      final prev = lastPlayByKey[k];
      if (prev == null || ev.startedAt.isAfter(prev)) {
        lastPlayByKey[k] = ev.startedAt;
      }
    }
    final tracksByKey = <String, Track>{
      for (final e in _tracks.entries) FilePathUtils.canonicalKey(e.key): e.value,
    };
    final candidates = <({Track track, DateTime? lastPlay, int favAt})>[];
    for (final favPath in _favorites) {
      final k = FilePathUtils.canonicalKey(favPath);
      final track = tracksByKey[k];
      if (track == null) continue;
      final lastPlay = lastPlayByKey[k];
      if (lastPlay == null || lastPlay.isBefore(cutoff)) {
        candidates.add((
          track: track,
          lastPlay: lastPlay,
          favAt: _favTimestamps[favPath] ?? 0,
        ));
      }
    }
    candidates.sort((a, b) {
      if (a.lastPlay == null && b.lastPlay != null) return -1;
      if (a.lastPlay != null && b.lastPlay == null) return 1;
      if (a.lastPlay != null && b.lastPlay != null) {
        final cmp = a.lastPlay!.compareTo(b.lastPlay!);
        if (cmp != 0) return cmp;
      }
      final favCmp = a.favAt.compareTo(b.favAt);
      if (favCmp != 0) return favCmp;
      return (a.track.title ?? a.track.path)
          .toLowerCase()
          .compareTo((b.track.title ?? b.track.path).toLowerCase());
    });
    return candidates.take(limit).map((c) => c.track).toList();
  }

  @override
  Future<List<Track>> onThisDay(DateTime today, {int limit = 8}) async {
    if (limit <= 0) return const [];
    final tracksByKey = <String, Track>{
      for (final e in _tracks.entries) FilePathUtils.canonicalKey(e.key): e.value,
    };
    final byPath = <String, ({Track track, DateTime lastPlay})>{};
    for (final ev in _playEvents.where((e) => e.counted)) {
      final evDate = today.isUtc ? ev.startedAt.toUtc() : ev.startedAt.toLocal();
      if (evDate.year < today.year &&
          evDate.month == today.month &&
          evDate.day == today.day) {
        final track = tracksByKey[FilePathUtils.canonicalKey(ev.uri)];
        if (track == null) continue;
        final prev = byPath[track.path];
        if (prev == null || ev.startedAt.isAfter(prev.lastPlay)) {
          byPath[track.path] = (track: track, lastPlay: ev.startedAt);
        }
      }
    }
    final list = byPath.values.toList()
      ..sort((a, b) {
        final cmp = b.lastPlay.compareTo(a.lastPlay);
        if (cmp != 0) return cmp;
        return (a.track.title ?? a.track.path)
            .toLowerCase()
            .compareTo((b.track.title ?? b.track.path).toLowerCase());
      });
    return list.take(limit).map((e) => e.track).toList();
  }

  @override
  Future<List<Track>> mostPlayedThisMonth({
    int limit = 8,
    DateTime? now,
  }) async {
    if (limit <= 0) return const [];
    final ref = now ?? DateTime.now();
    final monthStart = ref.isUtc
        ? DateTime.utc(ref.year, ref.month, 1)
        : DateTime(ref.year, ref.month, 1);
    final tracksByKey = <String, Track>{
      for (final e in _tracks.entries) FilePathUtils.canonicalKey(e.key): e.value,
    };
    final stats =
        <String, ({Track track, int count, int listenedMs, DateTime lastPlay})>{};
    for (final ev in _playEvents.where((e) => e.counted)) {
      final ts = ref.isUtc ? ev.startedAt.toUtc() : ev.startedAt.toLocal();
      if (ts.isBefore(monthStart) || ts.isAfter(ref)) continue;
      final track = tracksByKey[FilePathUtils.canonicalKey(ev.uri)];
      if (track == null) continue;
      final prev = stats[track.path];
      if (prev == null) {
        stats[track.path] = (
          track: track,
          count: 1,
          listenedMs: ev.listenedMs,
          lastPlay: ev.startedAt,
        );
      } else {
        stats[track.path] = (
          track: track,
          count: prev.count + 1,
          listenedMs: prev.listenedMs + ev.listenedMs,
          lastPlay: ev.startedAt.isAfter(prev.lastPlay)
              ? ev.startedAt
              : prev.lastPlay,
        );
      }
    }
    final list = stats.values.toList()
      ..sort((a, b) {
        final c = b.count.compareTo(a.count);
        if (c != 0) return c;
        final l = b.listenedMs.compareTo(a.listenedMs);
        if (l != 0) return l;
        final t = b.lastPlay.compareTo(a.lastPlay);
        if (t != 0) return t;
        return (a.track.title ?? a.track.path)
            .toLowerCase()
            .compareTo((b.track.title ?? b.track.path).toLowerCase());
      });
    return list.take(limit).map((e) => e.track).toList();
  }

  @override
  Future<List<AlbumSummary>> recentlyAddedAlbums({int limit = 8}) async {
    if (limit <= 0) return const [];
    final list = _buildAlbumSummaries()
      ..sort((a, b) {
        final cmp = (b.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0));
        if (cmp != 0) return cmp;
        return a.album.toLowerCase().compareTo(b.album.toLowerCase());
      });
    return list.take(limit).toList();
  }

  @override
  Future<List<PlayEvent>> recentPlayEvents({int limit = 50}) async {
    final sorted = List.of(_playEvents)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return sorted.take(limit).toList();
  }

  @override
  Future<int> playEventCount({bool countedOnly = false}) async {
    if (countedOnly) {
      return _playEvents.where((e) => e.counted).length;
    }
    return _playEvents.length;
  }

  @override
  Future<void> clearPlayEvents() async {
    _playEvents.clear();
  }

  // ── Favorites ────────────────────────────────────────────────────────

  @override
  Future<Set<String>> favoritePaths() async => Set.unmodifiable(_favorites);

  @override
  Future<void> setFavorite(String path, bool value) async {
    if (value) {
      _favorites.add(path);
      _favTimestamps[path] = DateTime.now().millisecondsSinceEpoch;
    } else {
      _favorites.remove(path);
      _favTimestamps.remove(path);
    }
  }

  @override
  Future<List<Track>> favoriteTracks() async {
    final list = <Track>[];
    final favList = _favorites.toList()
      ..sort((a, b) => (_favTimestamps[b] ?? 0).compareTo(_favTimestamps[a] ?? 0));
    for (final p in favList) {
      final t = _tracks[p];
      if (t != null) list.add(t);
    }
    return list;
  }

  // ── Ratings ──────────────────────────────────────────────────────────

  @override
  Future<Map<String, int>> allRatings() async => Map.unmodifiable(_ratings);

  @override
  Future<void> setRating(String path, int stars) async {
    if (stars < 0 || stars > 5) {
      throw ArgumentError.value(stars, 'stars', 'Rating stars must be between 0 and 5');
    }
    if (stars == 0) {
      _ratings.remove(path);
    } else {
      _ratings[path] = stars;
    }
  }

  // ── Playlists ────────────────────────────────────────────────────────

  static String _validatePlaylistName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const PlaylistNameException(PlaylistNameError.empty);
    }
    if (trimmed.length > 60) {
      throw PlaylistNameException(PlaylistNameError.tooLong, name: trimmed);
    }
    return trimmed;
  }

  @override
  Future<PlaylistSummary> createPlaylist(String name) async {
    final trimmed = _validatePlaylistName(name);
    if (_playlists.length >= 500) {
      throw const PlaylistLimitException('Maximum 500 playlists limit reached');
    }
    for (final p in _playlists.values) {
      if (p.name.toLowerCase() == trimmed.toLowerCase()) {
        throw PlaylistNameException(PlaylistNameError.duplicate, name: trimmed);
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = _nextPlaylistId++;
    _playlists[id] = (name: trimmed, createdAt: now, updatedAt: now);
    final nowDt = DateTime.fromMillisecondsSinceEpoch(now, isUtc: true);
    return PlaylistSummary(
      id: id,
      name: trimmed,
      trackCount: 0,
      totalDurationMs: 0,
      createdAt: nowDt,
      updatedAt: nowDt,
      coverKey: null,
    );
  }

  @override
  Future<void> renamePlaylist(int id, String name) async {
    final trimmed = _validatePlaylistName(name);
    for (final entry in _playlists.entries) {
      if (entry.key != id && entry.value.name.toLowerCase() == trimmed.toLowerCase()) {
        throw PlaylistNameException(PlaylistNameError.duplicate, name: trimmed);
      }
    }
    final existing = _playlists[id];
    if (existing != null) {
      _playlists[id] = (
        name: trimmed,
        createdAt: existing.createdAt,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  @override
  Future<void> deletePlaylist(int id) async {
    _playlists.remove(id);
    _playlistItems.removeWhere((item) => item.playlistId == id);
  }

  @override
  Future<List<PlaylistSummary>> listPlaylists() async {
    final list = <PlaylistSummary>[];
    final sortedKeys = _playlists.keys.toList()
      ..sort((a, b) => _playlists[a]!.name.toLowerCase().compareTo(_playlists[b]!.name.toLowerCase()));

    for (final id in sortedKeys) {
      final info = _playlists[id]!;
      final items = _playlistItems.where((i) => i.playlistId == id).toList()
        ..sort((a, b) => a.position.compareTo(b.position));

      var dur = 0;
      String? cover;
      for (final it in items) {
        final t = _tracks[it.path];
        if (t != null) {
          dur += t.durationMs;
          if (cover == null && t.coverKey != null && t.coverKey!.isNotEmpty) {
            cover = t.coverKey;
          }
        }
      }

      list.add(PlaylistSummary(
        id: id,
        name: info.name,
        trackCount: items.length,
        totalDurationMs: dur,
        createdAt: DateTime.fromMillisecondsSinceEpoch(info.createdAt, isUtc: true),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(info.updatedAt, isUtc: true),
        coverKey: cover,
      ));
    }
    return list;
  }

  @override
  Future<List<PlaylistEntry>> playlistEntries(int id) async {
    final items = _playlistItems.where((i) => i.playlistId == id).toList()
      ..sort((a, b) => a.position.compareTo(b.position));

    return items.map((it) {
      Track? t = _tracks[it.path];
      if (t == null) {
        final key = FilePathUtils.canonicalKey(it.path);
        for (final entry in _tracks.entries) {
          if (FilePathUtils.canonicalKey(entry.key) == key) {
            t = entry.value;
            break;
          }
        }
      }
      return PlaylistEntry(
        entryId: it.id,
        position: it.position,
        path: it.path,
        track: t,
      );
    }).toList();
  }

  @override
  Future<int> addToPlaylist(int id, List<String> paths) async {
    if (paths.isEmpty) return 0;
    final currentItems = _playlistItems.where((i) => i.playlistId == id).toList();
    if (currentItems.length + paths.length > 20000) {
      throw const PlaylistLimitException('Playlist entry limit of 20000 exceeded');
    }
    final maxPos = currentItems.isEmpty
        ? -1
        : currentItems.map((i) => i.position).reduce(max);
    var nextPos = maxPos + 1;
    final now = DateTime.now().millisecondsSinceEpoch;

    for (final p in paths) {
      _playlistItems.add((
        id: _nextEntryId++,
        playlistId: id,
        position: nextPos++,
        path: p,
        addedAt: now,
      ));
    }

    final pInfo = _playlists[id];
    if (pInfo != null) {
      _playlists[id] = (name: pInfo.name, createdAt: pInfo.createdAt, updatedAt: now);
    }
    return paths.length;
  }

  @override
  Future<void> removePlaylistEntries(int id, List<int> entryIds) async {
    if (entryIds.isEmpty) return;
    final idSet = entryIds.toSet();
    _playlistItems.removeWhere((i) => i.playlistId == id && idSet.contains(i.id));

    final remaining = _playlistItems.where((i) => i.playlistId == id).toList()
      ..sort((a, b) => a.position.compareTo(b.position));

    for (var i = 0; i < remaining.length; i++) {
      final item = remaining[i];
      final idx = _playlistItems.indexOf(item);
      _playlistItems[idx] = (
        id: item.id,
        playlistId: item.playlistId,
        position: i,
        path: item.path,
        addedAt: item.addedAt,
      );
    }

    final pInfo = _playlists[id];
    if (pInfo != null) {
      _playlists[id] = (
        name: pInfo.name,
        createdAt: pInfo.createdAt,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  @override
  Future<void> movePlaylistEntry(int id, int entryId, int newPosition) async {
    final items = _playlistItems.where((i) => i.playlistId == id).toList()
      ..sort((a, b) => a.position.compareTo(b.position));

    final oldIndex = items.indexWhere((i) => i.id == entryId);
    if (oldIndex == -1) return;

    final targetIndex = newPosition.clamp(0, items.length - 1);
    if (oldIndex == targetIndex) return;

    final moving = items.removeAt(oldIndex);
    items.insert(targetIndex, moving);

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final idx = _playlistItems.indexOf(item);
      _playlistItems[idx] = (
        id: item.id,
        playlistId: item.playlistId,
        position: i,
        path: item.path,
        addedAt: item.addedAt,
      );
    }

    final pInfo = _playlists[id];
    if (pInfo != null) {
      _playlists[id] = (
        name: pInfo.name,
        createdAt: pInfo.createdAt,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  // ── Recently Played ──────────────────────────────────────────────────

  @override
  Future<List<Track>> recentlyPlayedTracks({int limit = 200}) async {
    final countedEvents = _playEvents.where((e) => e.counted).toList();
    final latestPlayByCleanPath = <String, DateTime>{};

    for (final e in countedEvents) {
      final clean = FilePathUtils.canonicalKey(e.uri);
      final existing = latestPlayByCleanPath[clean];
      if (existing == null || e.startedAt.isAfter(existing)) {
        latestPlayByCleanPath[clean] = e.startedAt;
      }
    }

    final tracksByCanonicalKey = <String, Track>{
      for (final entry in _tracks.entries)
        FilePathUtils.canonicalKey(entry.key): entry.value,
    };

    final sortedEntries = latestPlayByCleanPath.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final result = <Track>[];
    for (final entry in sortedEntries) {
      final t = tracksByCanonicalKey[entry.key];
      if (t != null) {
        result.add(t);
        if (result.length >= limit) break;
      }
    }
    return result;
  }

  @override
  Future<RelinkReport> reconcileTrackIdentities({
    DateTime? now,
    bool markUnmatchedMissing = true,
  }) async =>
      RelinkReport.empty;

  @override
  Future<String?> resolveTrackUid(String path) async => null;

  @override
  Future<List<TrackIdentity>> listTrackIdentities() async => const [];

  @override
  Future<void> ensureBuiltInSmartPlaylists() async {
    final now = clock();
    final nowMs = now.millisecondsSinceEpoch;
    for (final def in SmartPlaylistBuiltIns.definitions(now)) {
      final id = 'builtin_${def.builtinKey}';
      if (_smartPlaylists.values.any((s) => s.builtinKey == def.builtinKey)) {
        continue;
      }
      _smartPlaylists[id] = SmartPlaylist(
        id: id,
        name: def.defaultName,
        rulesJson: def.rules.toJsonString(),
        rules: def.rules,
        builtinKey: def.builtinKey,
        sortField: def.rules.sort.field.wireName,
        sortDir: def.rules.sort.dir.wireName,
        limitCount: def.rules.limit,
        createdMs: nowMs,
        updatedMs: nowMs,
        position: def.position,
      );
    }
  }

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({
    bool includeHidden = false,
  }) async {
    final list = _smartPlaylists.values
        .where((s) => includeHidden || !s.isHidden)
        .toList()
      ..sort((a, b) {
        final builtInCmp = (a.isBuiltIn ? 0 : 1).compareTo(b.isBuiltIn ? 0 : 1);
        if (builtInCmp != 0) return builtInCmp;
        final posCmp = a.position.compareTo(b.position);
        return posCmp != 0 ? posCmp : a.createdMs.compareTo(b.createdMs);
      });
    final out = <SmartPlaylist>[];
    for (final sp in list) {
      final count = sp.hasInvalidRules ? 0 : await countSmartPlaylistRules(sp.rules!);
      out.add(sp.copyWith(trackCount: count));
    }
    return out;
  }

  @override
  Future<SmartPlaylist?> getSmartPlaylist(String id) async {
    final sp = _smartPlaylists[id];
    if (sp == null) return null;
    final count = sp.hasInvalidRules ? 0 : await countSmartPlaylistRules(sp.rules!);
    return sp.copyWith(trackCount: count);
  }

  @override
  Future<SmartPlaylist> createSmartPlaylist({
    required String name,
    required SmartPlaylistRules rules,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Smart playlist name must not be empty');
    }
    final now = clock();
    final nowMs = now.millisecondsSinceEpoch;
    final pos = _nextSmartId++;
    final id = 'sp_$pos';
    final count = await countSmartPlaylistRules(rules);
    final created = SmartPlaylist(
      id: id,
      name: trimmed,
      rulesJson: rules.toJsonString(),
      rules: rules,
      sortField: rules.sort.field.wireName,
      sortDir: rules.sort.dir.wireName,
      limitCount: rules.limit,
      createdMs: nowMs,
      updatedMs: nowMs,
      position: pos,
      trackCount: count,
    );
    _smartPlaylists[id] = created;
    return created;
  }

  @override
  Future<void> updateSmartPlaylist({
    required String id,
    required String name,
    required SmartPlaylistRules rules,
  }) async {
    final existing = _smartPlaylists[id];
    if (existing == null) return;
    _smartPlaylists[id] = existing.copyWith(
      name: name.trim(),
      rulesJson: rules.toJsonString(),
      rules: rules,
      sortField: rules.sort.field.wireName,
      sortDir: rules.sort.dir.wireName,
      limitCount: rules.limit,
      updatedMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> setSmartPlaylistHidden(String id, bool hidden) async {
    final existing = _smartPlaylists[id];
    if (existing == null) return;
    _smartPlaylists[id] = existing.copyWith(isHidden: hidden);
  }

  @override
  Future<void> deleteSmartPlaylist(String id) async {
    final existing = _smartPlaylists[id];
    if (existing == null) return;
    if (existing.isBuiltIn) {
      throw StateError('Built-in smart playlists cannot be deleted');
    }
    _smartPlaylists.remove(id);
  }

  @override
  Future<List<Track>> evaluateSmartPlaylist(String id) async {
    final sp = _smartPlaylists[id];
    if (sp == null || sp.hasInvalidRules) return const [];
    return evaluateSmartPlaylistRules(sp.rules!);
  }

  @override
  Future<List<Track>> evaluateSmartPlaylistRules(
    SmartPlaylistRules rules,
  ) async {
    final now = clock();
    final nowMs = now.millisecondsSinceEpoch;
    bool matchesRule(Track t, SmartRule r) {
      final pathKey = FilePathUtils.canonicalKey(t.path);
      switch (r.field) {
        case SmartField.title:
        case SmartField.artist:
        case SmartField.album:
        case SmartField.genre:
        case SmartField.format:
          final rawField = switch (r.field) {
            SmartField.title => t.title ?? '',
            SmartField.artist => t.artist ?? '',
            SmartField.album => t.album ?? '',
            SmartField.genre => t.genre ?? '',
            SmartField.format => t.path.contains('.')
                ? t.path.split('.').last.toLowerCase()
                : '',
            _ => '',
          };
          final hay = TextNormalizer.normalize(rawField);
          final needle = TextNormalizer.normalize((r.value as String?) ?? '');
          return switch (r.op) {
            SmartOp.contains => hay.contains(needle),
            SmartOp.notContains => !hay.contains(needle),
            SmartOp.equals => hay == needle,
            SmartOp.startsWith => hay.startsWith(needle),
            _ => false,
          };
        case SmartField.year:
        case SmartField.durationSec:
        case SmartField.rating:
        case SmartField.playCount:
        case SmartField.skipCount:
          final num? lhs = switch (r.field) {
            SmartField.year => t.year,
            SmartField.durationSec => t.durationMs / 1000.0,
            SmartField.rating => _ratings[t.path] ?? 0,
            SmartField.playCount => _playEvents
                .where(
                  (e) =>
                      e.counted && FilePathUtils.canonicalKey(e.uri) == pathKey,
                )
                .length,
            SmartField.skipCount => _playEvents
                .where(
                  (e) =>
                      e.endedReason == 'skipped' &&
                      FilePathUtils.canonicalKey(e.uri) == pathKey,
                )
                .length,
            _ => null,
          };
          if (lhs == null) return false;
          if (r.op == SmartOp.between && r.value is List) {
            final vals = r.value as List;
            final lo = min((vals[0] as num), (vals[1] as num));
            final hi = max((vals[0] as num), (vals[1] as num));
            return lhs >= lo && lhs <= hi;
          }
          final rhs = r.value as num;
          return switch (r.op) {
            SmartOp.eq => lhs == rhs,
            SmartOp.neq => lhs != rhs,
            SmartOp.gt => lhs > rhs,
            SmartOp.gte => lhs >= rhs,
            SmartOp.lt => lhs < rhs,
            SmartOp.lte => lhs <= rhs,
            _ => false,
          };
        case SmartField.dateAdded:
        case SmartField.lastPlayed:
          int? ts;
          if (r.field == SmartField.dateAdded) {
            ts = t.addedAt.millisecondsSinceEpoch;
          } else {
            for (final e in _playEvents) {
              if (e.counted && FilePathUtils.canonicalKey(e.uri) == pathKey) {
                final ms = e.startedAt.millisecondsSinceEpoch;
                if (ts == null || ms > ts) ts = ms;
              }
            }
          }
          if (r.op == SmartOp.neverPlayed) return (ts ?? 0) <= 0;
          if (r.op == SmartOp.thisYear) {
            final yearStart = (now.isUtc
                    ? DateTime.utc(now.year, 1, 1)
                    : DateTime(now.year, 1, 1))
                .millisecondsSinceEpoch;
            final nextYearStart = (now.isUtc
                    ? DateTime.utc(now.year + 1, 1, 1)
                    : DateTime(now.year + 1, 1, 1))
                .millisecondsSinceEpoch;
            return ts != null && ts >= yearStart && ts < nextYearStart;
          }
          final v = (r.value as num).round();
          if (r.op == SmartOp.withinLastDays) {
            final cutoff = nowMs - (v * Duration.millisecondsPerDay);
            return ts != null && ts >= cutoff;
          }
          if (r.op == SmartOp.notPlayedInDays) {
            final cutoff = nowMs - (v * Duration.millisecondsPerDay);
            return ts == null || ts <= cutoff;
          }
          if (r.op == SmartOp.before) return ts != null && ts < v;
          if (r.op == SmartOp.after) return ts != null && ts >= v;
          return false;
        case SmartField.isFavorite:
          final fav = _favorites.contains(t.path);
          return r.op == SmartOp.isTrue ? fav : !fav;
        case SmartField.inPlaylist:
          final pid = r.value as int;
          final inList = _playlistItems.any(
            (pi) =>
                pi.playlistId == pid &&
                FilePathUtils.canonicalKey(pi.path) == pathKey,
          );
          return r.op == SmartOp.neq ? !inList : inList;
      }
    }

    final matched = _tracks.values.where((t) {
      if (rules.rules.isEmpty) return true;
      return rules.match == SmartMatchMode.any
          ? rules.rules.any((r) => matchesRule(t, r))
          : rules.rules.every((r) => matchesRule(t, r));
    }).toList();

    matched.sort((a, b) {
      int cmp;
      switch (rules.sort.field) {
        case SmartField.title:
          cmp = SortKey.compare(a.title ?? '', b.title ?? '');
        case SmartField.artist:
          cmp = SortKey.compare(a.artist ?? '', b.artist ?? '');
        case SmartField.album:
          cmp = SortKey.compare(a.album ?? '', b.album ?? '');
        case SmartField.year:
          cmp = (a.year ?? 0).compareTo(b.year ?? 0);
        case SmartField.durationSec:
          cmp = a.durationMs.compareTo(b.durationMs);
        case SmartField.dateAdded:
          cmp = a.addedAt.compareTo(b.addedAt);
        case SmartField.rating:
          cmp = (_ratings[a.path] ?? 0).compareTo(_ratings[b.path] ?? 0);
        default:
          cmp = (a.id ?? 0).compareTo(b.id ?? 0);
      }
      return rules.sort.dir == SmartSortDir.desc ? -cmp : cmp;
    });

    final cap =
        (rules.limit ?? kSmartPlaylistMaxResults).clamp(1, kSmartPlaylistMaxResults);
    return matched.take(cap).toList();
  }

  @override
  Future<int> countSmartPlaylistRules(SmartPlaylistRules rules) async {
    final res = await evaluateSmartPlaylistRules(rules);
    return res.length;
  }

  @override
  Future<void> close() async {}
}
