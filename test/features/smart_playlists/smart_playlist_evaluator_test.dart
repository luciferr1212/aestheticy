import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/sqlite/legacy_userdata_migrator.dart';
import 'package:aestheticy/library/sqlite/sqlite_db_initializer.dart';
import 'package:aestheticy/library/sqlite/sqlite_smart_playlists_store.dart';
import 'package:aestheticy/library/sqlite/userdata_migrator.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';

void main() {
  group('Part B2: SmartPlaylistRules JSON model & validation', () {
    test('round-trips valid v1 rules JSON cleanly', () {
      final original = SmartPlaylistRules(
        match: SmartMatchMode.any,
        rules: const [
          SmartRule(field: SmartField.artist, op: SmartOp.contains, value: 'فيروز'),
          SmartRule(field: SmartField.year, op: SmartOp.between, value: [1970, 1985]),
          SmartRule(field: SmartField.rating, op: SmartOp.gte, value: 4),
          SmartRule(field: SmartField.isFavorite, op: SmartOp.isTrue),
          SmartRule(field: SmartField.lastPlayed, op: SmartOp.neverPlayed),
        ],
        sort: const SmartSortSpec(field: SmartField.title, dir: SmartSortDir.desc),
        limit: 25,
      );

      final encoded = original.toJsonString();
      final parsed = SmartPlaylistRules.tryParseJsonString(encoded);
      expect(parsed, isNotNull);
      expect(parsed, equals(original));
      expect(parsed!.toJson()['v'], equals(1));
    });

    test('rejects unknown version, unknown field, unknown op, mismatched op, and invalid JSON', () {
      expect(
        SmartPlaylistRules.tryParseJsonString('{"v":2,"match":"all","rules":[]}'),
        isNull,
      );
      expect(
        SmartPlaylistRules.tryParseJsonString('{"v":1,"match":"xor","rules":[]}'),
        isNull,
      );
      expect(
        SmartPlaylistRules.tryParseJsonString(
          '{"v":1,"match":"all","rules":[{"field":"unknown_col","op":"equals","value":"x"}]}',
        ),
        isNull,
      );
      expect(
        SmartPlaylistRules.tryParseJsonString(
          '{"v":1,"match":"all","rules":[{"field":"title","op":"regex_hack","value":".*"}]}',
        ),
        isNull,
      );
      expect(
        SmartPlaylistRules.tryParseJsonString(
          '{"v":1,"match":"all","rules":[{"field":"title","op":"gt","value":5}]}',
        ),
        isNull,
      );
      expect(
        SmartPlaylistRules.tryParseJsonString(
          '{"v":1,"match":"all","rules":[{"field":"date_added","op":"never_played"}]}',
        ),
        isNull,
      );
      expect(
        SmartPlaylistRules.tryParseJsonString('not valid json {'),
        isNull,
      );
    });
  });

  group('Part B1/B3/B4: Parameterized SQLite Evaluator, Built-ins & Security', () {
    late Directory tempDir;
    late SqliteLibraryRepository repo;
    late DateTime fixedNow;
    late SqliteSmartPlaylistsStore store;
    late int folderId;
    late int chillPlaylistId;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('smart_pl_eval_test_');
      fixedNow = DateTime.utc(2026, 6, 15, 12, 0);
      final libPath = p.join(tempDir.path, 'library.db');
      final userPath = p.join(tempDir.path, 'userdata.db');
      final backupsDir = Directory(p.join(tempDir.path, 'backups'));
      repo = SqliteLibraryRepository.openFile(
        libPath,
        userDataPath: userPath,
        backupsDir: backupsDir,
        clock: () => fixedNow,
      );
      store = SqliteSmartPlaylistsStore(
        repo.rawDatabase,
        userSchema: () => repo.userDataSchema,
        accessMode: () => repo.userDataAccessMode,
        clock: () => fixedNow,
      );

      final folder = await repo.addFolder(p.join(tempDir.path, 'Music'));
      folderId = folder.id!;

      await repo.upsertTracks([
        Track(
          path: p.join(tempDir.path, 'Music', '01.flac'),
          folderId: folderId,
          title: 'القَمَرُ ١٠٠%',
          artist: 'فيروز',
          album: 'ليلى',
          genre: 'Arabic Classic',
          year: 1974,
          durationMs: 240000,
          mtimeMs: 1,
          sizeBytes: 1000,
          addedAt: fixedNow.subtract(const Duration(days: 5)),
        ),
        Track(
          path: p.join(tempDir.path, 'Music', '02.mp3'),
          folderId: folderId,
          title: 'The Moonlight 2',
          artist: 'Fairouz Band',
          album: 'Night_Session',
          genre: 'Jazz',
          year: 2026,
          durationMs: 120000,
          mtimeMs: 1,
          sizeBytes: 1000,
          addedAt: fixedNow.subtract(const Duration(days: 120)),
        ),
        Track(
          path: p.join(tempDir.path, 'Music', '03.flac'),
          folderId: folderId,
          title: 'The Moonlight 10',
          artist: 'Amr Diab',
          album: 'Summer',
          genre: 'Pop',
          year: 2020,
          durationMs: 360000,
          mtimeMs: 1,
          sizeBytes: 1000,
          addedAt: fixedNow.subtract(const Duration(days: 200)),
        ),
        Track(
          path: p.join(tempDir.path, 'Music', '04_missing.mp3'),
          folderId: folderId,
          title: 'Ghost Track',
          artist: 'Unknown',
          album: 'Missing',
          genre: 'Ambient',
          year: 2026,
          durationMs: 150000,
          mtimeMs: 1,
          sizeBytes: 1000,
          addedAt: fixedNow.subtract(const Duration(days: 1)),
        ),
      ]);

      final p01 = p.join(tempDir.path, 'Music', '01.flac');
      final p02 = p.join(tempDir.path, 'Music', '02.mp3');
      final p03 = p.join(tempDir.path, 'Music', '03.flac');
      final p04 = p.join(tempDir.path, 'Music', '04_missing.mp3');

      await repo.setFavorite(p01, true);
      await repo.setRating(p01, 5);
      await repo.setRating(p02, 4);
      await repo.setRating(p03, 2);

      final pl = await repo.createPlaylist('Chill');
      chillPlaylistId = pl.id;
      await repo.addToPlaylist(chillPlaylistId, [p01, p03]);

      // Track 01 played 2 days ago (counted), Track 02 played 100 days ago & skipped twice, Track 03 never played
      await repo.insertPlayEvent(
        PlayEvent(
          uri: p01,
          startedAt: fixedNow.subtract(const Duration(days: 2)),
          listenedMs: 180000,
          counted: true,
          completed: true,
        ),
      );
      await repo.insertPlayEvent(
        PlayEvent(
          uri: p01,
          startedAt: fixedNow.subtract(const Duration(days: 3)),
          listenedMs: 180000,
          counted: true,
          completed: true,
        ),
      );
      await repo.insertPlayEvent(
        PlayEvent(
          uri: p02,
          startedAt: fixedNow.subtract(const Duration(days: 100)),
          listenedMs: 100000,
          counted: true,
          completed: false,
          endedReason: 'skipped',
        ),
      );
      await repo.insertPlayEvent(
        PlayEvent(
          uri: p02,
          startedAt: fixedNow.subtract(const Duration(days: 99)),
          listenedMs: 10000,
          counted: false,
          completed: false,
          endedReason: 'skipped',
        ),
      );

      // Seed track_identity via reconcile, then mark 04_missing.mp3 as missing
      await repo.reconcileTrackIdentities(
        now: fixedNow,
        markUnmatchedMissing: false,
      );
      repo.rawDatabase.execute(
        '''
        UPDATE userdata.track_identity
        SET missing_since_ms = ?
        WHERE path = ?;
        ''',
        [
          fixedNow.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
          p04,
        ],
      );
    });

    tearDown(() async {
      await repo.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('treats SQL injection payloads and LIKE wildcards % / _ as plain literal data', () async {
      final injectionRules = SmartPlaylistRules(
        rules: const [
          SmartRule(
            field: SmartField.title,
            op: SmartOp.contains,
            value: "'; DROP TABLE tracks;--",
          ),
        ],
      );
      expect(await store.evaluateRules(injectionRules), isEmpty);
      expect(await repo.trackCount(), equals(4));

      // '%' must match ONLY literal '%', NOT every track
      final pctTracks = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.title, op: SmartOp.contains, value: '%'),
          ],
        ),
      );
      expect(pctTracks.map((t) => t.title), equals(['القَمَرُ ١٠٠%']));

      // '_' must match ONLY literal '_', NOT any single char
      final underscoreTracks = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.album, op: SmartOp.contains, value: '_'),
          ],
        ),
      );
      expect(underscoreTracks.map((t) => t.album), equals(['Night_Session']));
    });

    test('evaluates text ops with Arabic tashkeel, digits, ي/ى, and format', () async {
      // Arabic contains ignoring tashkeel & Arabic-Indic digit -> Western digit
      final arRes = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.title, op: SmartOp.contains, value: 'القمر 100'),
          ],
        ),
      );
      expect(arRes.map((t) => t.title), equals(['القَمَرُ ١٠٠%']));

      // ي/ى normalization in album equals
      final albumEq = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.album, op: SmartOp.equals, value: 'ليلي'),
          ],
        ),
      );
      expect(albumEq.map((t) => t.title), equals(['القَمَرُ ١٠٠%']));

      // genre starts_with + format equals + not_contains
      final flacJazzExclude = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.format, op: SmartOp.equals, value: 'flac'),
            SmartRule(field: SmartField.genre, op: SmartOp.notContains, value: 'pop'),
          ],
        ),
      );
      expect(flacJazzExclude.map((t) => t.title), equals(['القَمَرُ ١٠٠%']));

      final startsPop = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.genre, op: SmartOp.startsWith, value: 'ar'),
          ],
        ),
      );
      expect(startsPop.map((t) => t.title), equals(['القَمَرُ ١٠٠%']));
    });

    test('evaluates numeric, date, boolean, skip_count, and in_playlist ops', () async {
      // between year
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: const [
              SmartRule(field: SmartField.year, op: SmartOp.between, value: [2019, 2026]),
            ],
          ),
        ))
            .map((t) => t.title),
        containsAll(['The Moonlight 2', 'The Moonlight 10']),
      );

      // eq / neq / gt / gte / lt / lte on duration_sec and skip_count
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: const [
              SmartRule(field: SmartField.durationSec, op: SmartOp.eq, value: 120),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['The Moonlight 2']),
      );
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: const [
              SmartRule(field: SmartField.durationSec, op: SmartOp.lt, value: 200),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['The Moonlight 2']),
      );
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: const [
              SmartRule(field: SmartField.durationSec, op: SmartOp.lte, value: 240),
              SmartRule(field: SmartField.year, op: SmartOp.neq, value: 1974),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['The Moonlight 2']),
      );
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: const [
              SmartRule(field: SmartField.skipCount, op: SmartOp.gt, value: 1),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['The Moonlight 2']),
      );

      // date_added before / after
      final cutoff = fixedNow.subtract(const Duration(days: 50)).millisecondsSinceEpoch;
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: [
              SmartRule(field: SmartField.dateAdded, op: SmartOp.before, value: cutoff),
            ],
          ),
        ))
            .length,
        equals(2),
      );
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: [
              SmartRule(field: SmartField.dateAdded, op: SmartOp.after, value: cutoff),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['القَمَرُ ١٠٠%']), // Ghost Track excluded (missing)
      );

      // is_favorite false
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: const [
              SmartRule(field: SmartField.isFavorite, op: SmartOp.isFalse),
            ],
          ),
        ))
            .map((t) => t.title),
        containsAll(['The Moonlight 2', 'The Moonlight 10']),
      );

      // in_playlist equals & neq
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: [
              SmartRule(field: SmartField.inPlaylist, op: SmartOp.equals, value: chillPlaylistId),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['The Moonlight 10', 'القَمَرُ ١٠٠%']),
      );
      expect(
        (await store.evaluateRules(
          SmartPlaylistRules(
            rules: [
              SmartRule(field: SmartField.inPlaylist, op: SmartOp.neq, value: chillPlaylistId),
            ],
          ),
        ))
            .map((t) => t.title),
        equals(['The Moonlight 2']),
      );
    });

    test('uses SortKey natural ordering, respects limit, excludes missing files unless included', () async {
      // Natural order puts 'The Moonlight 2' before 'The Moonlight 10' ignoring 'The'
      final ordered = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [
            SmartRule(field: SmartField.title, op: SmartOp.contains, value: 'Moonlight'),
          ],
          sort: const SmartSortSpec(field: SmartField.title, dir: SmartSortDir.asc),
        ),
      );
      expect(
        ordered.map((t) => t.title).toList(),
        equals(['The Moonlight 2', 'The Moonlight 10']),
      );

      // Limit caps results
      final limited = await store.evaluateRules(
        SmartPlaylistRules(
          rules: const [],
          sort: const SmartSortSpec(field: SmartField.title, dir: SmartSortDir.asc),
          limit: 1,
        ),
      );
      expect(limited, hasLength(1));

      // Missing track excluded by default, included when includeMissingFiles is true
      final allWithMissing = await store.evaluateRules(
        SmartPlaylistRules(rules: const [], includeMissingFiles: true),
      );
      expect(
        allWithMissing.map((t) => t.title),
        contains('Ghost Track'),
      );
    });

    test('built-ins are idempotent, evaluate expected tracks, cannot be deleted, can be hidden, and skip invalid stored rules', () async {
      await store.ensureBuiltIns();
      await store.ensureBuiltIns();
      final builtIns = await store.listSmartPlaylists();
      expect(builtIns, hasLength(7));

      final keys = builtIns.map((b) => b.builtinKey).toSet();
      expect(
        keys,
        equals({
          SmartPlaylistBuiltIns.recentlyAdded,
          SmartPlaylistBuiltIns.mostPlayed,
          SmartPlaylistBuiltIns.neverPlayed,
          SmartPlaylistBuiltIns.favorites,
          SmartPlaylistBuiltIns.topRated,
          SmartPlaylistBuiltIns.notPlayed90d,
          SmartPlaylistBuiltIns.addedThisYear,
        }),
      );

      // Favorites built-in -> track 01
      final favBuiltin = builtIns
          .firstWhere((b) => b.builtinKey == SmartPlaylistBuiltIns.favorites);
      expect(
        (await store.evaluateSmartPlaylist(favBuiltin.id)).map((t) => t.title),
        equals(['القَمَرُ ١٠٠%']),
      );

      // Top rated (4-5 stars) -> tracks 01 & 02
      final topRated = builtIns
          .firstWhere((b) => b.builtinKey == SmartPlaylistBuiltIns.topRated);
      expect(
        (await store.evaluateSmartPlaylist(topRated.id)).map((t) => t.title),
        equals(['القَمَرُ ١٠٠%', 'The Moonlight 2']),
      );

      // Never played -> track 03
      final neverPlayed = builtIns
          .firstWhere((b) => b.builtinKey == SmartPlaylistBuiltIns.neverPlayed);
      expect(
        (await store.evaluateSmartPlaylist(neverPlayed.id)).map((t) => t.title),
        equals(['The Moonlight 10']),
      );

      // Not played in 90 days -> track 02 (100d ago) & track 03 (never)
      final notPlayed90d = builtIns
          .firstWhere((b) => b.builtinKey == SmartPlaylistBuiltIns.notPlayed90d);
      expect(
        (await store.evaluateSmartPlaylist(notPlayed90d.id)).map((t) => t.title),
        containsAll(['The Moonlight 2', 'The Moonlight 10']),
      );

      // Added this year (2026) -> tracks 01 & 02 (excluding 04 missing)
      final addedThisYear = builtIns
          .firstWhere((b) => b.builtinKey == SmartPlaylistBuiltIns.addedThisYear);
      expect(
        (await store.evaluateSmartPlaylist(addedThisYear.id)).map((t) => t.title),
        containsAll(['القَمَرُ ١٠٠%', 'The Moonlight 2']),
      );

      // Built-in delete blocked, hiding allowed
      await expectLater(
        () => store.deleteSmartPlaylist(favBuiltin.id),
        throwsStateError,
      );
      await store.setSmartPlaylistHidden(favBuiltin.id, true);
      expect(await store.listSmartPlaylists(), hasLength(6));
      expect(await store.listSmartPlaylists(includeHidden: true), hasLength(7));

      // Corrupt/unknown JSON row stored directly -> shows invalid & skipped safely
      repo.rawDatabase.execute(
        '''
        INSERT INTO userdata.smart_playlists (id, name, rules_json, created_ms, updated_ms, position)
        VALUES ('corrupt_row', 'Broken', '{"v":99,"match":"all","rules":[{"field":"hack","op":"x"}]}', 1, 1, 99);
        ''',
      );
      final broken = await store.getSmartPlaylist('corrupt_row');
      expect(broken, isNotNull);
      expect(broken!.hasInvalidRules, isTrue);
      expect(await store.evaluateSmartPlaylist('corrupt_row'), isEmpty);
    });
  });

  group('Part B1/B6: userdata v3->v4 migration, backup gate, and Safe Read-Only', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('userdata_v4_migr_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    void seedV3Pair(String libPath, String userPath) {
      final userDb = sqlite3.open(userPath);
      userDb.execute('PRAGMA user_version = 3;');
      userDb.execute('''
        CREATE TABLE artist_aliases (alias_key TEXT PRIMARY KEY, canonical_key TEXT NOT NULL, canonical_name TEXT NOT NULL);
        CREATE TABLE artist_no_split (artist_key TEXT PRIMARY KEY, artist_name TEXT NOT NULL);
        CREATE TABLE play_events (
          id INTEGER PRIMARY KEY AUTOINCREMENT, uri TEXT NOT NULL, uri_key TEXT,
          title TEXT, artist TEXT, album TEXT, album_artist TEXT,
          duration_ms INTEGER, started_at_ms INTEGER NOT NULL,
          listened_ms INTEGER NOT NULL, counted INTEGER NOT NULL, completed INTEGER NOT NULL,
          track_uid TEXT, source TEXT, session_id TEXT, ended_reason TEXT
        );
        CREATE TABLE favorites (path TEXT PRIMARY KEY, path_key TEXT, added_at_ms INTEGER NOT NULL);
        CREATE TABLE ratings (path TEXT PRIMARY KEY, path_key TEXT, stars INTEGER NOT NULL, rated_at_ms INTEGER NOT NULL);
        CREATE TABLE playlists (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, created_at_ms INTEGER NOT NULL, updated_at_ms INTEGER NOT NULL);
        CREATE TABLE playlist_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT, playlist_id INTEGER NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
          position INTEGER NOT NULL, path TEXT NOT NULL, path_key TEXT, added_at_ms INTEGER NOT NULL
        );
        CREATE TABLE track_identity (
          uid TEXT PRIMARY KEY, path TEXT NOT NULL, path_key TEXT, size_bytes INTEGER,
          duration_ms INTEGER, title_key TEXT, artist_key TEXT, album_key TEXT,
          first_seen_ms INTEGER, last_seen_ms INTEGER, missing_since_ms INTEGER
        );
        CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        INSERT INTO meta VALUES ('legacy_migration_state', 'complete');
      ''');
      userDb.close();

      final libDb = sqlite3.open(libPath);
      SqliteDbInitializer.registerFunctions(libDb);
      SchemaMigrator.apply(libDb);
      libDb.execute(
        '''
        CREATE TABLE IF NOT EXISTS main.meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        INSERT OR REPLACE INTO main.meta VALUES ('legacy_migration_state', 'complete');
        ''',
      );
      libDb.close();
    }

    test('upgrades userdata v3 -> v4 after verified backup', () async {
      final libPath = p.join(tempDir.path, 'library.db');
      final userPath = p.join(tempDir.path, 'userdata.db');
      final backupsDir = Directory(p.join(tempDir.path, 'backups'));
      seedV3Pair(libPath, userPath);

      final repo = SqliteLibraryRepository.openFile(
        libPath,
        userDataPath: userPath,
        backupsDir: backupsDir,
        clock: () => DateTime.utc(2026, 6, 15, 12, 0),
      );
      addTearDown(repo.close);

      expect(repo.userDataAccessMode, equals(UserDataAccessMode.normal));
      expect(
        repo.rawDatabase.select('PRAGMA userdata.user_version;').first.values.first,
        equals(kUserDataSchemaVersion),
      );

      final userBackups = Directory(p.join(backupsDir.path, 'userdata'))
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).contains('pre-v3-to-v4'))
          .toList();
      expect(userBackups, hasLength(1));

      await repo.ensureBuiltInSmartPlaylists();
      expect(await repo.listSmartPlaylists(), hasLength(7));
    });

    test('aborts upgrade to Safe Read-Only on backup failure and blocks smart_playlists writes while permitting reads', () async {
      final libPath = p.join(tempDir.path, 'library.db');
      final userPath = p.join(tempDir.path, 'userdata.db');
      final backupsDir = Directory(p.join(tempDir.path, 'backups'));
      seedV3Pair(libPath, userPath);

      // Case 1: Backup fails before v3 -> v4 upgrade: stays Safe Read-Only, no table created, reads return empty
      final roV3 = SqliteLibraryRepository.openFile(
        libPath,
        userDataPath: userPath,
        backupsDir: backupsDir,
        migrationHooks: LegacyMigrationTestHooks(failBackup: () => true),
      );
      expect(roV3.userDataAccessMode, equals(UserDataAccessMode.safeReadOnly));
      expect(
        roV3.rawDatabase.select('PRAGMA userdata.user_version;').first.values.first,
        equals(3),
      );
      expect(await roV3.listSmartPlaylists(), isEmpty);
      await expectLater(
        () => roV3.createSmartPlaylist(
          name: 'Blocked',
          rules: SmartPlaylistRules(),
        ),
        throwsA(isA<UserDataReadOnlyException>()),
      );
      await roV3.close();

      // Case 2: Upgrade succeeds, seed a smart playlist, then reopen with SafeReadOnly hook: reads allowed, writes blocked
      final rwRepo = SqliteLibraryRepository.openFile(
        libPath,
        userDataPath: userPath,
        backupsDir: backupsDir,
      );
      final created = await rwRepo.createSmartPlaylist(
        name: 'My Mix',
        rules: SmartPlaylistRules(),
      );
      await rwRepo.close();

      final roV4 = SqliteLibraryRepository.openFile(
        libPath,
        userDataPath: userPath,
        backupsDir: backupsDir,
        onBeforeUserDataUpgrade: (_, _) {},
      );
      // Verify normal read works; then simulate Safe Read-Only on v4 schema directly via SqliteSmartPlaylistsStore
      final roStore = SqliteSmartPlaylistsStore(
        roV4.rawDatabase,
        userSchema: () => 'userdata',
        accessMode: () => UserDataAccessMode.safeReadOnly,
        clock: () => DateTime.utc(2026, 6, 15, 12, 0),
      );
      final readList = await roStore.listSmartPlaylists();
      expect(readList.map((s) => s.id), contains(created.id));
      await expectLater(
        () => roStore.createSmartPlaylist(
          name: 'Blocked',
          rules: SmartPlaylistRules(),
        ),
        throwsA(isA<UserDataReadOnlyException>()),
      );
      await expectLater(
        () => roStore.updateSmartPlaylist(
          id: created.id,
          name: 'Blocked',
          rules: SmartPlaylistRules(),
        ),
        throwsA(isA<UserDataReadOnlyException>()),
      );
      await expectLater(
        () => roStore.setSmartPlaylistHidden(created.id, true),
        throwsA(isA<UserDataReadOnlyException>()),
      );
      await expectLater(
        () => roStore.deleteSmartPlaylist(created.id),
        throwsA(isA<UserDataReadOnlyException>()),
      );
      await roV4.close();
    });

    test('enforces 5,000 result hard cap even without user limit', () async {
      final db = sqlite3.openInMemory();
      addTearDown(db.close);
      SqliteDbInitializer.init(db, attachMemoryUserData: true);
      db.execute("INSERT INTO main.folders (path) VALUES ('M');");
      db.execute('BEGIN TRANSACTION;');
      final stmt = db.prepare('''
        INSERT INTO main.tracks (path, folder_id, title, duration_ms, mtime_ms, size_bytes, added_at, search_text, title_sort_key)
        VALUES (?, 1, ?, 1000, 1, 100, 1000, 'song', ?);
      ''');
      for (var i = 0; i < 5100; i++) {
        final t = 'Track $i';
        stmt.execute(['M/$i.mp3', t, SortKey.compute(t)]);
      }
      stmt.close();
      db.execute('COMMIT;');

      final store = SqliteSmartPlaylistsStore(
        db,
        clock: () => DateTime.utc(2026, 6, 15, 12, 0),
      );
      final results = await store.evaluateRules(SmartPlaylistRules(rules: const []));
      expect(results.length, equals(kSmartPlaylistMaxResults));
    });

    test('B10: Added this year updates dynamically from 2026-12-31 to 2027-01-01, migrates legacy row, and leaves user playlists untouched', () async {
      final db = sqlite3.openInMemory();
      addTearDown(db.close);
      SqliteDbInitializer.init(db, attachMemoryUserData: true);
      db.execute("INSERT INTO main.folders (path) VALUES ('M');");

      final added2026 = DateTime.utc(2026, 12, 31, 20, 0).millisecondsSinceEpoch;
      final added2027 = DateTime.utc(2027, 1, 1, 2, 0).millisecondsSinceEpoch;
      db.execute(
        '''
        INSERT INTO main.tracks (path, folder_id, title, duration_ms, mtime_ms, size_bytes, added_at, search_text, title_sort_key)
        VALUES
          ('M/2026.mp3', 1, 'Song 2026', 180000, 1, 100, ?, 'song 2026', ?),
          ('M/2027.mp3', 1, 'Song 2027', 180000, 1, 100, ?, 'song 2027', ?);
        ''',
        [added2026, SortKey.compute('Song 2026'), added2027, SortKey.compute('Song 2027')],
      );

      // Seed a legacy static 2026-01-01 built-in row AND a user-created playlist with the same static rule.
      final legacyJan1Ms = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
      final legacyRulesJson = SmartPlaylistRules(
        rules: [
          SmartRule(field: SmartField.dateAdded, op: SmartOp.after, value: legacyJan1Ms),
        ],
        sort: const SmartSortSpec(field: SmartField.dateAdded, dir: SmartSortDir.desc),
      ).toJsonString();
      db.execute(
        '''
        INSERT INTO userdata.smart_playlists (
          id, name, rules_json, builtin_key, sort_field, sort_dir, created_ms, updated_ms, position
        ) VALUES
          ('builtin_added_this_year', 'Added this year', ?, 'added_this_year', 'date_added', 'desc', 100, 100, 6),
          ('user_custom_2026', 'Since 2026', ?, NULL, 'date_added', 'desc', 200, 200, 0);
        ''',
        [legacyRulesJson, legacyRulesJson],
      );

      var currentNow = DateTime.utc(2026, 12, 31, 23, 50);
      final dynamicStore = SqliteSmartPlaylistsStore(
        db,
        clock: () => currentNow,
      );

      await dynamicStore.ensureBuiltIns();

      final tracks2026 =
          await dynamicStore.evaluateSmartPlaylist('builtin_added_this_year');
      expect(tracks2026.map((t) => t.title), equals(['Song 2026']));

      // Advance fake clock to 2027-01-01 without recreating playlists.
      currentNow = DateTime.utc(2027, 1, 1, 12, 0);
      final tracks2027 =
          await dynamicStore.evaluateSmartPlaylist('builtin_added_this_year');
      expect(tracks2027.map((t) => t.title), equals(['Song 2027']));

      // User-authored playlist must remain completely untouched.
      final userPl = await dynamicStore.getSmartPlaylist('user_custom_2026');
      expect(userPl, isNotNull);
      expect(userPl!.rulesJson, equals(legacyRulesJson));
      final userTracks =
          await dynamicStore.evaluateSmartPlaylist('user_custom_2026');
      expect(userTracks.map((t) => t.title), containsAll(['Song 2026', 'Song 2027']));
    });
  });
}
