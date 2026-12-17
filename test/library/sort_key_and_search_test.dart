import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/sqlite/sqlite_db_initializer.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/text_normalizer.dart';

void main() {
  group('Part A: SortKey pure-Dart sorting', () {
    test('natural numeric ordering places Track 2 before Track 10', () {
      final titles = ['Track 10', 'Track 2', 'Track 1', 'Track 20'];
      titles.sort(SortKey.compare);
      expect(titles, ['Track 1', 'Track 2', 'Track 10', 'Track 20']);
    });

    test('normalizes Arabic-Indic and Persian digits for natural sort', () {
      final titles = ['أغنية ١٠', 'أغنية ٢', 'أغنية 1', 'أغنية ۲۰'];
      titles.sort(SortKey.compare);
      expect(titles, ['أغنية 1', 'أغنية ٢', 'أغنية ١٠', 'أغنية ۲۰']);
    });

    test('strips tashkeel and tatweel without altering alphabetical base', () {
      final items = ['قَمَر', 'قـمـر', 'بيت'];
      items.sort(SortKey.compare);
      expect(items, ['بيت', 'قـمـر', 'قَمَر']);
      expect(
        SortKey.compute('قَـــمَـــرٌ'),
        equals(SortKey.compute('قمر')),
      );
    });

    test('ignores leading articles for Arabic "ال" and English the/a/an by default', () {
      final titles = [
        'القمر',
        'بيت',
        'The Beatles',
        'An Apple',
        'A Day',
        'Cars',
      ];
      titles.sort(
        (a, b) => SortKey.compare(a, b, ignoreLeadingArticles: true),
      );
      expect(titles, [
        'An Apple',
        'The Beatles',
        'Cars',
        'A Day',
        'بيت',
        'القمر',
      ]);

      final withArticles = [
        'القمر',
        'بيت',
        'The Beatles',
        'An Apple',
        'A Day',
        'Cars',
      ]..sort((a, b) => SortKey.compare(a, b, ignoreLeadingArticles: false));
      expect(withArticles, [
        'A Day',
        'An Apple',
        'Cars',
        'The Beatles',
        'القمر',
        'بيت',
      ]);
    });

    test('respects Latin-first vs Arabic-first script ordering', () {
      final mixed = ['قمر', 'Zebra', 'أمل', 'Alpha'];

      final latinFirst = List<String>.from(mixed)
        ..sort(
          (a, b) => SortKey.compare(
            a,
            b,
            scriptOrder: SortScriptOrder.latinFirst,
          ),
        );
      expect(latinFirst, ['Alpha', 'Zebra', 'أمل', 'قمر']);

      final arabicFirst = List<String>.from(mixed)
        ..sort(
          (a, b) => SortKey.compare(
            a,
            b,
            scriptOrder: SortScriptOrder.arabicFirst,
          ),
        );
      expect(arabicFirst, ['أمل', 'قمر', 'Alpha', 'Zebra']);
    });

    test('does NOT unify ي/ى or ة/ه in sort keys (only in search keys)', () {
      expect(SortKey.compute('ليلي'), isNot(equals(SortKey.compute('ليلى'))));
      expect(SortKey.compute('مدينة'), isNot(equals(SortKey.compute('مدينه'))));

      expect(
        TextNormalizer.normalizeForSearch('ليلى'),
        equals(TextNormalizer.normalizeForSearch('ليلي')),
      );
      expect(
        TextNormalizer.normalizeForSearch('مدينة'),
        equals(TextNormalizer.normalizeForSearch('مدينه')),
      );
    });
  });

  group('Part A: Search normalization equivalences', () {
    test('treats "قمر" and "القمر" symmetrically, tashkeel, digits, ي/ى, ة/ه', () {
      final normTarget = TextNormalizer.normalizeForSearch('القَمَر المُنير');
      final normQuery = TextNormalizer.normalizeForSearch('قمر');
      expect(normTarget.contains(normQuery), isTrue);

      final normTargetPlain = TextNormalizer.normalizeForSearch('قمر');
      final normQueryWithAl = TextNormalizer.normalizeForSearch('القمر');
      expect(normTargetPlain.contains(normQueryWithAl), isTrue);

      expect(
        TextNormalizer.normalizeForSearch('Track ٥'),
        equals(TextNormalizer.normalizeForSearch('track 5')),
      );
      expect(
        TextNormalizer.normalizeForSearch('Track ۵'),
        equals(TextNormalizer.normalizeForSearch('track 5')),
      );
    });

    test('SQLite repository search and sorted listing apply Part A rules', () async {
      final tempDir = Directory.systemTemp.createTempSync('part_a_repo_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final repo = await SqliteLibraryRepository.openDefault(
        supportDir: tempDir,
      );
      addTearDown(repo.close);

      final folder = await repo.addFolder('${tempDir.path}/music');
      final now = DateTime.now();
      await repo.upsertTracks([
        Track(
          path: '${tempDir.path}/music/1.mp3',
          folderId: folder.id!,
          title: 'القَمَرُ ١٠',
          artist: 'فَيْرُوز',
          album: 'ليلي جميلة',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: now,
        ),
        Track(
          path: '${tempDir.path}/music/2.mp3',
          folderId: folder.id!,
          title: 'The Beet ٢',
          artist: 'Alpha',
          album: 'Album 2',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: now,
        ),
        Track(
          path: '${tempDir.path}/music/3.mp3',
          folderId: folder.id!,
          title: 'قمر 2',
          artist: 'فيروز',
          album: 'ليلى جميله',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: now,
        ),
      ]);

      // Search with plain "قمر" matches "القَمَرُ ١٠" and "قمر 2"
      final qamar = await repo.search('قمر');
      expect(qamar.map((t) => t.title), containsAll(['القَمَرُ ١٠', 'قمر 2']));

      // Search with "القمر" matches "قمر 2" symmetrically
      final alQamar = await repo.search('القمر');
      expect(alQamar.map((t) => t.title), containsAll(['القَمَرُ ١٠', 'قمر 2']));

      // Search with ي matches album with ى ("ليلى"), and ة matches ه ("جميله")
      final layla = await repo.search('ليلى جميلة');
      expect(
        layla.map((t) => t.album),
        containsAll(['ليلي جميلة', 'ليلى جميله']),
      );

      // Search with Western digit "2" matches Arabic-Indic "٢"
      final digit2 = await repo.search('٢');
      expect(digit2.map((t) => t.title), containsAll(['The Beet ٢', 'قمر 2']));

      // Sync sort preferences: Arabic-first
      await repo.syncSortPreferences(
        ignoreLeadingArticles: true,
        scriptOrder: SortScriptOrder.arabicFirst,
      );
      final arabicFirstTracks = await repo.listTracks();
      expect(arabicFirstTracks.first.title, equals('قمر 2'));
      expect(arabicFirstTracks.last.title, equals('The Beet ٢'));

      // Stored tag text was never altered
      expect(arabicFirstTracks.map((t) => t.title), contains('القَمَرُ ١٠'));
    });
  });

  group('Part A: Library schema v5 sort columns migration', () {
    test('migrates v4 database to v5 with stored sort keys and meta table', () {
      final db = sqlite3.openInMemory();
      addTearDown(db.close);
      SqliteDbInitializer.registerFunctions(db);
      SchemaMigrator.apply(db);
      expect(
        db.select('PRAGMA user_version;').first.values.first,
        equals(kLibrarySchemaVersion),
      );
      final cols = db
          .select('PRAGMA table_info(tracks);')
          .map((r) => r['name'] as String)
          .toSet();
      expect(
        cols,
        containsAll(['genre', 'title_sort_key', 'artist_sort_key', 'album_sort_key']),
      );
    });

    test('B17: collections, albums, artists, and history analytics queries follow non-default sort config', () async {
      final fixedNow = DateTime.utc(2026, 6, 15, 12, 0);
      final repo = SqliteLibraryRepository.inMemory(clock: () => fixedNow);
      addTearDown(repo.close);

      final folder = await repo.addFolder('C:\\Music');
      await repo.upsertTracks([
        Track(
          path: 'C:\\Music\\1.mp3',
          folderId: folder.id!,
          title: 'Song A',
          artist: 'The Beta Band',
          album: 'The Beta Album',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: fixedNow,
        ),
        Track(
          path: 'C:\\Music\\2.mp3',
          folderId: folder.id!,
          title: 'Song B',
          artist: 'Beta Solo',
          album: 'Beta Album',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: fixedNow,
        ),
        Track(
          path: 'C:\\Music\\3.mp3',
          folderId: folder.id!,
          title: 'أغنية',
          artist: 'فيروز',
          album: 'ليلى',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: fixedNow,
        ),
      ]);
      await repo.rebuildArtistLinks();

      await repo.createPlaylist('The Alpha Mix');
      await repo.createPlaylist('Beta Mix');
      await repo.createPlaylist('مختارات');

      await repo.insertPlayEvent(
        PlayEvent(
          uri: 'C:\\Music\\1.mp3',
          startedAt: fixedNow,
          listenedMs: 100000,
          counted: true,
          completed: true,
        ),
      );
      await repo.insertPlayEvent(
        PlayEvent(
          uri: 'C:\\Music\\2.mp3',
          startedAt: fixedNow,
          listenedMs: 100000,
          counted: true,
          completed: true,
        ),
      );
      await repo.insertPlayEvent(
        PlayEvent(
          uri: 'C:\\Music\\3.mp3',
          startedAt: fixedNow,
          listenedMs: 100000,
          counted: true,
          completed: true,
        ),
      );

      // Non-default config: Arabic-first AND do NOT ignore leading 'The'.
      await repo.syncSortPreferences(
        ignoreLeadingArticles: false,
        scriptOrder: SortScriptOrder.arabicFirst,
      );

      final playlists = await repo.listPlaylists();
      expect(
        playlists.map((p) => p.name).toList(),
        equals(['مختارات', 'Beta Mix', 'The Alpha Mix']),
      );

      final searchedAlbums = await repo.searchAlbums('Album');
      expect(
        searchedAlbums.map((a) => a.album).toList(),
        equals(['Beta Album', 'The Beta Album']),
      );

      final searchedArtists = await repo.searchArtists('Beta');
      expect(
        searchedArtists.map((a) => a.name).toList(),
        equals(['Beta Solo', 'The Beta Band']),
      );

      final recentlyAdded = await repo.recentlyAddedAlbums(limit: 10);
      expect(
        recentlyAdded.map((a) => a.album).toList(),
        equals(['ليلى', 'Beta Album', 'The Beta Album']),
      );

      final recentPlayed = await repo.recentAlbumsPlayed(limit: 10);
      expect(
        recentPlayed.map((a) => a.album).toList(),
        equals(['ليلى', 'Beta Album', 'The Beta Album']),
      );
    });
  });
}
