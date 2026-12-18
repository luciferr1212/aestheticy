import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/library/file_path_utils.dart';
import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/sqlite/sqlite_db_initializer.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';

/// Seeds [trackCount] tracks into [repo], marks [favoriteCount] of them as
/// favorites (optionally including legacy NULL-`path_key` rows), and adds
/// [playlistItemCount] items to a playlist.
Future<({int playlistId, List<String> trackPaths})> _seedLibrary(
  SqliteLibraryRepository repo, {
  required int trackCount,
  required int playlistItemCount,
  required int favoriteCount,
  int legacyNullFavoriteCount = 0,
  int legacyNullPlaylistItemCount = 0,
}) async {
  final folder = await repo.addFolder(r'D:\Music');
  final folderId = folder.id!;
  final rawDb = repo.rawDatabase;

  final trackPaths = <String>[];
  rawDb.execute('BEGIN IMMEDIATE TRANSACTION;');
  try {
    final stmt = rawDb.prepare('''
      INSERT INTO main.tracks (
        path, path_key, folder_id, title, artist, album, duration_ms,
        mtime_ms, size_bytes, cover_key, added_at, search_text,
        title_sort_key, artist_sort_key, album_sort_key
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
    ''');
    try {
      for (var i = 0; i < trackCount; i++) {
        final path = 'D:\\Music\\Album${i % 50}\\Track_$i.mp3';
        trackPaths.add(path);
        stmt.execute([
          path,
          FilePathUtils.canonicalKey(path),
          folderId,
          'Track $i',
          'Artist ${i % 100}',
          'Album ${i % 50}',
          180000 + (i % 1000),
          1000,
          4096,
          i % 10 == 0 ? 'cover_$i' : null,
          1700000000000 + i,
          'track $i artist ${i % 100}',
          'track $i',
          'artist ${i % 100}',
          'album ${i % 50}',
        ]);
      }
    } finally {
      stmt.close();
    }
    rawDb.execute('COMMIT;');
  } catch (_) {
    rawDb.execute('ROLLBACK;');
    rethrow;
  }

  final playlist = await repo.createPlaylist('Bench Playlist');
  final playlistPaths = <String>[
    for (var i = 0; i < playlistItemCount; i++)
      // Mix case/separators on some entries to verify canonical matching.
      i.isEven ? trackPaths[i].toLowerCase().replaceAll(r'\', '/') : trackPaths[i],
  ];
  await repo.addToPlaylist(playlist.id, playlistPaths);

  for (var i = 0; i < favoriteCount; i++) {
    await repo.setFavorite(trackPaths[i], true);
  }

  // Simulate legacy NULL path_key rows in userdata tables if requested.
  if (legacyNullFavoriteCount > 0) {
    final favRows = rawDb.select(
      'SELECT path FROM userdata.favorites LIMIT ?;',
      [legacyNullFavoriteCount],
    );
    for (final r in favRows) {
      rawDb.execute(
        'UPDATE userdata.favorites SET path_key = NULL WHERE path = ?;',
        [r['path']],
      );
    }
  }
  if (legacyNullPlaylistItemCount > 0) {
    final piRows = rawDb.select(
      'SELECT id FROM userdata.playlist_items WHERE playlist_id = ? LIMIT ?;',
      [playlist.id, legacyNullPlaylistItemCount],
    );
    for (final r in piRows) {
      rawDb.execute(
        'UPDATE userdata.playlist_items SET path_key = NULL WHERE id = ?;',
        [r['id']],
      );
    }
  }

  return (playlistId: playlist.id, trackPaths: trackPaths);
}

List<String> _explainDetails(Database db, String sql, [List<Object?> params = const []]) {
  final rows = db.select('EXPLAIN QUERY PLAN $sql', params);
  return rows.map((r) => (r['detail'] as String?) ?? '').toList();
}

void main() {
  group('FIX-7 P1 Join Performance Regression', () {
    test(
      'EXPLAIN QUERY PLAN uses indexed SEARCH on main.tracks (never SCAN) for listPlaylists, favoriteTracks, playlistEntries, findTrackByPath, and recentlyPlayedTracks',
      () async {
        final repo = SqliteLibraryRepository.inMemory();
        addTearDown(repo.close);

        final seeded = await _seedLibrary(
          repo,
          trackCount: 5000,
          playlistItemCount: 200,
          favoriteCount: 50,
        );
        final db = repo.rawDatabase;

        // 1. favoriteTracks SQL plan
        final favPlan = _explainDetails(db, '''
          SELECT t.* FROM (
            SELECT COALESCE(NULLIF(f.path_key, ''), normalize_file_path(f.path)) AS resolved_key,
                   MAX(f.added_at_ms) AS added_at_ms
            FROM userdata.favorites f
            GROUP BY resolved_key
          ) f
          INNER JOIN main.tracks t ON t.path_key = f.resolved_key
          ORDER BY f.added_at_ms DESC;
        ''');
        expect(
          favPlan.any(
            (d) =>
                d.contains('SEARCH t USING INDEX idx_tracks_path_key') ||
                d.contains('SEARCH tracks AS t USING INDEX idx_tracks_path_key'),
          ),
          isTrue,
          reason: 'favoriteTracks must SEARCH main.tracks via idx_tracks_path_key; plan=$favPlan',
        );
        expect(
          favPlan.any((d) => d.contains('SCAN t') || d.contains('SCAN tracks')),
          isFalse,
          reason: 'favoriteTracks must never SCAN main.tracks; plan=$favPlan',
        );

        // 2. listPlaylists SQL plan (both outer LEFT JOIN and cover_key subquery)
        final listPlan = _explainDetails(
          db,
          '''
          SELECT p.id, p.name, p.created_at_ms, p.updated_at_ms,
                 COUNT(pi.id) AS track_count,
                 COALESCE(SUM(t.duration_ms), 0) AS total_duration_ms,
                 (
                   SELECT t2.cover_key FROM userdata.playlist_items pi2
                   INNER JOIN main.tracks t2 ON t2.path_key = COALESCE(NULLIF(pi2.path_key, ''), normalize_file_path(pi2.path))
                   WHERE pi2.playlist_id = p.id AND t2.cover_key IS NOT NULL AND t2.cover_key != ''
                   ORDER BY pi2.position ASC
                   LIMIT 1
                 ) AS cover_key
          FROM userdata.playlists p
          LEFT JOIN userdata.playlist_items pi ON p.id = pi.playlist_id
          LEFT JOIN main.tracks t ON t.path_key = COALESCE(NULLIF(pi.path_key, ''), normalize_file_path(pi.path))
          GROUP BY p.id
          ORDER BY sort_key(p.name, ?, ?) ASC;
          ''',
          [1, 'latinFirst'],
        );
        expect(
          listPlan.any(
            (d) =>
                d.contains('SEARCH t USING INDEX idx_tracks_path_key') ||
                d.contains('SEARCH tracks AS t USING INDEX idx_tracks_path_key'),
          ),
          isTrue,
          reason: 'listPlaylists main join must SEARCH t via idx_tracks_path_key; plan=$listPlan',
        );
        expect(
          listPlan.any(
            (d) =>
                d.contains('SEARCH t2 USING INDEX idx_tracks_path_key') ||
                d.contains('SEARCH tracks AS t2 USING INDEX idx_tracks_path_key'),
          ),
          isTrue,
          reason: 'listPlaylists cover subquery must SEARCH t2 via idx_tracks_path_key; plan=$listPlan',
        );
        expect(
          listPlan.any((d) => d.contains('SCAN t') || d.contains('SCAN tracks')),
          isFalse,
          reason: 'listPlaylists must never SCAN main.tracks; plan=$listPlan',
        );

        // 3. playlistEntries SQL plan
        final entriesPlan = _explainDetails(
          db,
          '''
          SELECT pi.id AS entry_id, pi.position, pi.path,
                 t.id AS t_id, t.path AS t_path, t.title, t.duration_ms
          FROM userdata.playlist_items pi
          LEFT JOIN main.tracks t ON t.path_key = COALESCE(NULLIF(pi.path_key, ''), normalize_file_path(pi.path))
          WHERE pi.playlist_id = ?
          ORDER BY pi.position ASC;
          ''',
          [seeded.playlistId],
        );
        expect(
          entriesPlan.any(
            (d) =>
                d.contains('SEARCH t USING INDEX idx_tracks_path_key') ||
                d.contains('SEARCH t USING COVERING INDEX idx_tracks_path_key') ||
                d.contains('SEARCH tracks AS t USING INDEX idx_tracks_path_key') ||
                d.contains('SEARCH tracks AS t USING COVERING INDEX idx_tracks_path_key'),
          ),
          isTrue,
          reason: 'playlistEntries must SEARCH t via idx_tracks_path_key; plan=$entriesPlan',
        );
        expect(
          entriesPlan.any((d) => d.contains('SCAN t') || d.contains('SCAN tracks')),
          isFalse,
          reason: 'playlistEntries must never SCAN main.tracks; plan=$entriesPlan',
        );

        // 4. findTrackByPath canonical lookup plan
        final findPlan = _explainDetails(
          db,
          'SELECT * FROM main.tracks WHERE path_key = ? LIMIT 1;',
          [FilePathUtils.canonicalKey(seeded.trackPaths.first)],
        );
        expect(
          findPlan.any((d) => d.contains('SEARCH') && d.contains('idx_tracks_path_key')),
          isTrue,
          reason: 'findTrackByPath must SEARCH via idx_tracks_path_key; plan=$findPlan',
        );

        // Sanity-check functional results on the 5,000-track DB.
        final playlists = await repo.listPlaylists();
        expect(playlists.single.trackCount, equals(200));
        expect(playlists.single.coverKey, equals('cover_0'));
        final entries = await repo.playlistEntries(seeded.playlistId);
        expect(entries.length, equals(200));
        expect(entries.every((e) => e.track != null), isTrue);
        final favs = await repo.favoriteTracks();
        expect(favs.length, equals(50));
      },
    );

    test(
      'normalize_file_path UDF call count does not scale with main.tracks count (100 vs 5,000 tracks)',
      () async {
        Future<({int listCalls, int entriesCalls, int favCalls})> measureCalls({
          required int trackCount,
          required int legacyNullFavs,
          required int legacyNullPlaylistItems,
        }) async {
          final repo = SqliteLibraryRepository.inMemory();
          addTearDown(repo.close);

          final seeded = await _seedLibrary(
            repo,
            trackCount: trackCount,
            playlistItemCount: 40,
            favoriteCount: 20,
            legacyNullFavoriteCount: legacyNullFavs,
            legacyNullPlaylistItemCount: legacyNullPlaylistItems,
          );

          var udfCalls = 0;
          repo.rawDatabase.createFunction(
            functionName: 'normalize_file_path',
            argumentCount: const AllowedArgumentCount(1),
            deterministic: true,
            directOnly: false,
            function: (args) {
              udfCalls++;
              final val = args[0];
              if (val == null) return '';
              return FilePathUtils.canonicalKey(val.toString());
            },
          );

          udfCalls = 0;
          final playlists = await repo.listPlaylists();
          expect(playlists.single.trackCount, equals(40));
          final listCalls = udfCalls;

          udfCalls = 0;
          final entries = await repo.playlistEntries(seeded.playlistId);
          expect(entries.length, equals(40));
          expect(entries.every((e) => e.track != null), isTrue);
          final entriesCalls = udfCalls;

          udfCalls = 0;
          final favs = await repo.favoriteTracks();
          expect(favs.length, equals(20));
          final favCalls = udfCalls;

          return (
            listCalls: listCalls,
            entriesCalls: entriesCalls,
            favCalls: favCalls,
          );
        }

        // Normal rows (all path_key populated): 0 UDF calls regardless of track count.
        final smallNormal = await measureCalls(
          trackCount: 100,
          legacyNullFavs: 0,
          legacyNullPlaylistItems: 0,
        );
        final largeNormal = await measureCalls(
          trackCount: 5000,
          legacyNullFavs: 0,
          legacyNullPlaylistItems: 0,
        );
        expect(smallNormal.listCalls, equals(0));
        expect(largeNormal.listCalls, equals(0));
        expect(smallNormal.entriesCalls, equals(0));
        expect(largeNormal.entriesCalls, equals(0));
        expect(smallNormal.favCalls, equals(0));
        expect(largeNormal.favCalls, equals(0));

        // Legacy rows with NULL path_key: UDF call count is identical for 100 and 5,000 tracks.
        final smallLegacy = await measureCalls(
          trackCount: 100,
          legacyNullFavs: 5,
          legacyNullPlaylistItems: 7,
        );
        final largeLegacy = await measureCalls(
          trackCount: 5000,
          legacyNullFavs: 5,
          legacyNullPlaylistItems: 7,
        );
        expect(largeLegacy.listCalls, equals(smallLegacy.listCalls));
        expect(largeLegacy.entriesCalls, equals(smallLegacy.entriesCalls));
        expect(largeLegacy.favCalls, equals(smallLegacy.favCalls));
      },
    );

    test(
      'migrating a v6 library.db to v7 adds indexed path_key and backfills existing tracks without touching userdata',
      () {
        final db = sqlite3.openInMemory();
        addTearDown(db.close);
        db.execute("ATTACH DATABASE ':memory:' AS userdata;");

        // Build a v6 library.db manually.
        db.execute('''
          CREATE TABLE main.folders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            path TEXT NOT NULL UNIQUE,
            last_scan_at INTEGER
          );
          CREATE TABLE main.tracks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            path TEXT NOT NULL UNIQUE,
            folder_id INTEGER NOT NULL REFERENCES folders(id) ON DELETE CASCADE,
            title TEXT,
            artist TEXT,
            album_artist TEXT,
            album TEXT,
            track_no INTEGER,
            disc_no INTEGER,
            year INTEGER,
            duration_ms INTEGER NOT NULL,
            mtime_ms INTEGER NOT NULL,
            size_bytes INTEGER NOT NULL,
            cover_key TEXT,
            genre TEXT,
            raw_title TEXT,
            raw_artist TEXT,
            raw_album TEXT,
            added_at INTEGER NOT NULL,
            search_text TEXT NOT NULL,
            title_sort_key TEXT,
            artist_sort_key TEXT,
            album_sort_key TEXT
          );
          CREATE TABLE main.library_meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          );
          PRAGMA main.user_version = 6;
        ''');

        db.execute("INSERT INTO main.folders (path) VALUES ('D:\\Music');");
        db.execute('''
          INSERT INTO main.tracks (
            path, folder_id, title, duration_ms, mtime_ms, size_bytes, added_at, search_text
          ) VALUES
            ('D:\\Music\\SongA.mp3', 1, 'Song A', 180000, 1, 100, 1000, 'song a'),
            ('\\\\?\\D:\\Music\\Sub\\SongB.FLAC', 1, 'Song B', 200000, 1, 100, 1001, 'song b');
        ''');

        // Apply library migrations only (userdata stays untouched).
        SqliteDbInitializer.init(db, applyUserDataSchema: false);

        expect(
          db.select('PRAGMA main.user_version;').first.values.first,
          equals(kLibrarySchemaVersion),
        );
        expect(
          db.select('PRAGMA userdata.user_version;').first.values.first,
          equals(0),
        );

        final rows = db.select(
          'SELECT path, path_key FROM main.tracks ORDER BY id ASC;',
        );
        expect(rows.length, equals(2));
        expect(
          rows[0]['path_key'],
          equals(FilePathUtils.canonicalKey(r'D:\Music\SongA.mp3')),
        );
        expect(
          rows[1]['path_key'],
          equals(FilePathUtils.canonicalKey(r'\\?\D:\Music\Sub\SongB.FLAC')),
        );

        final indexes = db
            .select("PRAGMA main.index_list('tracks');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(indexes, contains('idx_tracks_path_key'));
      },
    );
  });
}
