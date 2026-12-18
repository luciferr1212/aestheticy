import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/file_path_utils.dart';
import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/sqlite/sqlite_row_mappers.dart';
import 'package:aestheticy/library/text_normalizer.dart';

/// Internal SQLite store for folder, track, and track-search operations.
class SqliteTracksStore {
  final Database _db;
  final String Function() _userSchema;

  /// Creates a [SqliteTracksStore] backed by [_db].
  SqliteTracksStore(
    this._db, {
    String Function()? userSchema,
  }) : _userSchema = userSchema ?? (() => 'userdata');

  Future<LibraryFolder> addFolder(String path) async {
    final existingRows = _db.select(
      'SELECT id, path, last_scan_at FROM main.folders;',
    );

    for (final row in existingRows) {
      final existingPath = row['path'] as String;
      final relation = FilePathUtils.folderRelation(path, existingPath);
      switch (relation) {
        case FolderPathRelation.duplicate:
          final scanAtMs = row['last_scan_at'] as int?;
          return LibraryFolder(
            id: row['id'] as int,
            path: existingPath,
            lastScanAt: scanAtMs != null
                ? DateTime.fromMillisecondsSinceEpoch(scanAtMs, isUtc: true)
                : null,
          );
        case FolderPathRelation.insideExisting:
          throw const ValidationFailure(
            code: 'folder_inside_existing',
            messageKey: 'error.folderInsideExisting',
          );
        case FolderPathRelation.containsExisting:
          throw const ValidationFailure(
            code: 'folder_contains_existing',
            messageKey: 'error.folderContainsExisting',
          );
        case FolderPathRelation.unrelated:
          break;
      }
    }

    _db.execute('INSERT INTO main.folders (path) VALUES (?);', [path]);
    final id = _db.lastInsertRowId;
    return LibraryFolder(id: id, path: path);
  }

  Future<void> removeFolder(int folderId) async {
    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      _db.execute('DELETE FROM main.tracks WHERE folder_id = ?;', [folderId]);
      _db.execute('DELETE FROM main.folders WHERE id = ?;', [folderId]);
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'TracksStore',
        'Tracks write transaction failed',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
    SchemaMigrator.rebuildArtistLinksSync(_db, userDataSchema: _userSchema());
  }

  /// Clears all rebuildable library tables (`main.track_artists`, `main.tracks`,
  /// `main.folders`) inside a single `main`-only transaction without touching
  /// `userdata`.
  Future<void> resetLibrary() async {
    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      _db.execute('DELETE FROM main.track_artists;');
      _db.execute('DELETE FROM main.tracks;');
      _db.execute('DELETE FROM main.folders;');
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'TracksStore',
        'Tracks write transaction failed',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  Future<List<LibraryFolder>> listFolders() async {
    final rows = _db.select(
      'SELECT id, path, last_scan_at FROM main.folders ORDER BY path COLLATE NOCASE ASC;',
    );

    return rows.map((row) {
      final scanAtMs = row['last_scan_at'] as int?;
      return LibraryFolder(
        id: row['id'] as int,
        path: row['path'] as String,
        lastScanAt: scanAtMs != null
            ? DateTime.fromMillisecondsSinceEpoch(scanAtMs, isUtc: true)
            : null,
      );
    }).toList();
  }

  Future<void> markFolderScanned(int folderId, DateTime timestamp) async {
    _db.execute(
      'UPDATE main.folders SET last_scan_at = ? WHERE id = ?;',
      [timestamp.toUtc().millisecondsSinceEpoch, folderId],
    );
  }

  Future<void> upsertTracks(List<Track> tracks) async {
    if (tracks.isEmpty) return;

    final sortCfg = SchemaMigrator.readSortConfig(_db);

    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      final folderIds = tracks.map((t) => t.folderId).toSet();
      final existingFolderIds = <int>{};
      for (final fid in folderIds) {
        final rows = _db.select(
          'SELECT id FROM main.folders WHERE id = ? LIMIT 1;',
          [fid],
        );
        if (rows.isNotEmpty) {
          existingFolderIds.add(fid);
        }
      }
      final validTracks =
          tracks.where((t) => existingFolderIds.contains(t.folderId)).toList();
      if (validTracks.length < tracks.length) {
        final missingIds = folderIds.difference(existingFolderIds);
        AppLogger.instance.warn(
          'TracksStore',
          'Skipping upsert of ${tracks.length - validTracks.length} track(s) for removed folder(s): $missingIds',
        );
      }
      if (validTracks.isEmpty) {
        _db.execute('COMMIT;');
        return;
      }

      final stmt = _db.prepare('''
        INSERT INTO main.tracks (
          path, path_key, folder_id, title, artist, album_artist, album,
          track_no, disc_no, year, duration_ms, mtime_ms, size_bytes,
          cover_key, genre, raw_title, raw_artist, raw_album, added_at, search_text,
          title_sort_key, artist_sort_key, album_sort_key
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(path) DO UPDATE SET
          path_key = excluded.path_key,
          folder_id = excluded.folder_id,
          title = excluded.title,
          artist = excluded.artist,
          album_artist = excluded.album_artist,
          album = excluded.album,
          track_no = excluded.track_no,
          disc_no = excluded.disc_no,
          year = excluded.year,
          duration_ms = excluded.duration_ms,
          mtime_ms = excluded.mtime_ms,
          size_bytes = excluded.size_bytes,
          cover_key = excluded.cover_key,
          genre = excluded.genre,
          raw_title = excluded.raw_title,
          raw_artist = excluded.raw_artist,
          raw_album = excluded.raw_album,
          search_text = excluded.search_text,
          title_sort_key = excluded.title_sort_key,
          artist_sort_key = excluded.artist_sort_key,
          album_sort_key = excluded.album_sort_key;
      ''');

      for (final track in validTracks) {
        final pathKey = FilePathUtils.canonicalKey(track.path);
        final searchText = TextNormalizer.normalizeForSearch(
          '${track.title ?? ''} ${track.artist ?? ''} ${track.album ?? ''} ${track.albumArtist ?? ''}',
        );
        final effectiveTitle =
            (track.title != null && track.title!.trim().isNotEmpty)
                ? track.title!
                : track.path;
        final titleSortKey = SortKey.compute(
          effectiveTitle,
          ignoreLeadingArticles: sortCfg.ignoreLeadingArticles,
          scriptOrder: sortCfg.scriptOrder,
        );
        final artistSortKey = SortKey.compute(
          track.artist ?? '',
          ignoreLeadingArticles: sortCfg.ignoreLeadingArticles,
          scriptOrder: sortCfg.scriptOrder,
        );
        final albumSortKey = SortKey.compute(
          track.album ?? '',
          ignoreLeadingArticles: sortCfg.ignoreLeadingArticles,
          scriptOrder: sortCfg.scriptOrder,
        );

        stmt.execute([
          track.path,
          pathKey,
          track.folderId,
          track.title,
          track.artist,
          track.albumArtist,
          track.album,
          track.trackNo,
          track.discNo,
          track.year,
          track.durationMs,
          track.mtimeMs,
          track.sizeBytes,
          track.coverKey,
          track.genre,
          track.rawTitle,
          track.rawArtist,
          track.rawAlbum,
          track.addedAt.millisecondsSinceEpoch,
          searchText,
          titleSortKey,
          artistSortKey,
          albumSortKey,
        ]);
      }

      stmt.close();
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'TracksStore',
        'Tracks write transaction failed',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  Future<Map<String, ({int mtimeMs, int sizeBytes})>> existingFiles(
    int folderId,
  ) async {
    final rows = _db.select(
      'SELECT path, mtime_ms, size_bytes FROM main.tracks WHERE folder_id = ?;',
      [folderId],
    );

    final result = <String, ({int mtimeMs, int sizeBytes})>{};
    for (final row in rows) {
      result[row['path'] as String] = (
        mtimeMs: row['mtime_ms'] as int,
        sizeBytes: row['size_bytes'] as int,
      );
    }
    return result;
  }

  Future<void> removeTracksByPath(List<String> paths) async {
    if (paths.isEmpty) return;

    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      final stmt = _db.prepare('DELETE FROM main.tracks WHERE path = ?;');
      for (final path in paths) {
        stmt.execute([path]);
      }
      stmt.close();
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'TracksStore',
        'Tracks write transaction failed',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
    bool? ignoreLeadingArticles,
    SortScriptOrder? scriptOrder,
  }) async {
    final storedCfg = SchemaMigrator.readSortConfig(_db);
    final effectiveIgnore = ignoreLeadingArticles ?? storedCfg.ignoreLeadingArticles;
    final effectiveScript = scriptOrder ?? storedCfg.scriptOrder;
    final useStoredColumns =
        storedCfg.ignoreLeadingArticles == effectiveIgnore &&
        storedCfg.scriptOrder == effectiveScript;
    final ignoreParam = effectiveIgnore ? 1 : 0;
    final scriptParam = effectiveScript.name;

    final params = <Object?>[];
    String orderBy;
    if (useStoredColumns) {
      orderBy = switch (sort) {
        TrackSort.titleAsc => 'title_sort_key ASC, id ASC',
        TrackSort.titleDesc => 'title_sort_key DESC, id DESC',
        TrackSort.artistAsc => 'artist_sort_key ASC, title_sort_key ASC',
        TrackSort.artistDesc => 'artist_sort_key DESC, title_sort_key ASC',
        TrackSort.albumAsc =>
          'album_sort_key ASC, COALESCE(disc_no, 1) ASC, COALESCE(track_no, 0) ASC, title_sort_key ASC',
        TrackSort.albumDesc =>
          'album_sort_key DESC, COALESCE(disc_no, 1) ASC, COALESCE(track_no, 0) ASC, title_sort_key ASC',
        TrackSort.addedAtAsc => 'added_at ASC, id ASC',
        TrackSort.addedAtDesc => 'added_at DESC, id DESC',
      };
    } else {
      switch (sort) {
        case TrackSort.titleAsc:
          orderBy = "sort_key(COALESCE(NULLIF(TRIM(title), ''), path), ?, ?) ASC, id ASC";
          params.addAll([ignoreParam, scriptParam]);
        case TrackSort.titleDesc:
          orderBy = "sort_key(COALESCE(NULLIF(TRIM(title), ''), path), ?, ?) DESC, id DESC";
          params.addAll([ignoreParam, scriptParam]);
        case TrackSort.artistAsc:
          orderBy =
              "sort_key(COALESCE(artist, ''), ?, ?) ASC, sort_key(COALESCE(NULLIF(TRIM(title), ''), path), ?, ?) ASC";
          params.addAll([ignoreParam, scriptParam, ignoreParam, scriptParam]);
        case TrackSort.artistDesc:
          orderBy =
              "sort_key(COALESCE(artist, ''), ?, ?) DESC, sort_key(COALESCE(NULLIF(TRIM(title), ''), path), ?, ?) ASC";
          params.addAll([ignoreParam, scriptParam, ignoreParam, scriptParam]);
        case TrackSort.albumAsc:
          orderBy =
              "sort_key(COALESCE(album, ''), ?, ?) ASC, COALESCE(disc_no, 1) ASC, COALESCE(track_no, 0) ASC";
          params.addAll([ignoreParam, scriptParam]);
        case TrackSort.albumDesc:
          orderBy =
              "sort_key(COALESCE(album, ''), ?, ?) DESC, COALESCE(disc_no, 1) ASC, COALESCE(track_no, 0) ASC";
          params.addAll([ignoreParam, scriptParam]);
        case TrackSort.addedAtAsc:
          orderBy = 'added_at ASC, id ASC';
        case TrackSort.addedAtDesc:
          orderBy = 'added_at DESC, id DESC';
      }
    }

    final sql = StringBuffer('SELECT * FROM main.tracks ORDER BY $orderBy');

    if (limit != null) {
      sql.write(' LIMIT ?');
      params.add(limit);
      if (offset != null) {
        sql.write(' OFFSET ?');
        params.add(offset);
      }
    }

    final rows = _db.select(sql.toString(), params);
    return rows.map(SqliteRowMappers.mapTrack).toList();
  }

  Future<List<Track>> search(String query) async {
    final normalized = TextNormalizer.normalizeForSearch(query);
    if (normalized.isEmpty) return [];

    final terms = normalized
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList();
    if (terms.isEmpty) return [];

    final whereClauses =
        List.filled(terms.length, "search_text LIKE ? ESCAPE '\\'");
    final sql = '''
      SELECT * FROM main.tracks
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY title_sort_key ASC, id ASC
      LIMIT 100;
    ''';

    final params =
        terms.map((t) => '%${SqliteRowMappers.escapeLike(t)}%').toList();
    final rows = _db.select(sql, params);
    return rows.map(SqliteRowMappers.mapTrack).toList();
  }

  Future<int> trackCount() async {
    final row = _db.select('SELECT COUNT(*) AS total FROM main.tracks;').first;
    return row['total'] as int;
  }

  Future<Track?> findTrackByPath(String path) async {
    final exact = _db.select(
      'SELECT * FROM main.tracks WHERE path = ? LIMIT 1;',
      [path],
    );
    if (exact.isNotEmpty) {
      return SqliteRowMappers.mapTrack(exact.first);
    }

    final key = FilePathUtils.canonicalKey(path);
    if (key.isEmpty) return null;
    final canonical = _db.select(
      'SELECT * FROM main.tracks WHERE path_key = ? LIMIT 1;',
      [key],
    );
    if (canonical.isEmpty) return null;
    return SqliteRowMappers.mapTrack(canonical.first);
  }
}
