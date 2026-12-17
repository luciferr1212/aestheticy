import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/folder_management_sheet.dart';
import 'package:aestheticy/library/file_path_utils.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _NoOpScanner extends LibraryScanner {
  _NoOpScanner({required super.repository});

  @override
  Stream<ScanProgress> scan(
    dynamic folder, {
    bool repairLegacyTagEncoding = true,
    bool forceReindex = false,
  }) async* {
    yield const ScanProgress(found: 0, processed: 0, done: true);
  }
}

void main() {
  group('FIX-4 B8 Folder Path Normalization & Overlap Rejection', () {
    test('FilePathUtils.canonicalKey normalizes case, trailing separators, and \\\\?\\ prefix', () {
      expect(
        FilePathUtils.canonicalKey(r'D:\Music'),
        equals(FilePathUtils.canonicalKey(r'D:\Music\')),
      );
      expect(
        FilePathUtils.canonicalKey(r'D:\Music'),
        equals(FilePathUtils.canonicalKey(r'd:\music')),
      );
      expect(
        FilePathUtils.canonicalKey(r'D:\Music'),
        equals(FilePathUtils.canonicalKey(r'\\?\D:\Music')),
      );
      expect(
        FilePathUtils.canonicalKey(r'D:\Music'),
        equals(FilePathUtils.canonicalKey(r'\\?\D:\Music\')),
      );
      expect(
        FilePathUtils.canonicalKey(r'\\?\UNC\Server\Share\Music\'),
        equals(FilePathUtils.canonicalKey(r'\\server\share\music')),
      );
    });

    test('addFolderResult rejects duplicates, nested subfolders, and parent roots, while allowing siblings', () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final scanService = ScanService(
        repository: repo,
        scanner: _NoOpScanner(repository: repo),
      );
      addTearDown(scanService.dispose);

      // Register initial root D:\Music.
      final initial = await scanService.addFolderResult(r'D:\Music');
      expect(initial.isOk, isTrue);
      expect(initial.valueOrNull!.path, equals(r'D:\Music'));

      // Duplicate with trailing separator -> rejected.
      final dupTrailing = await scanService.addFolderResult(r'D:\Music\');
      expect(dupTrailing.isErr, isTrue);
      expect(dupTrailing.errorOrNull, isA<ValidationFailure>());
      expect(dupTrailing.errorOrNull!.messageKey, equals('error.folderAlreadyAdded'));

      // Duplicate with different case -> rejected.
      final dupCase = await scanService.addFolderResult(r'd:\music');
      expect(dupCase.isErr, isTrue);
      expect(dupCase.errorOrNull, isA<ValidationFailure>());
      expect(dupCase.errorOrNull!.messageKey, equals('error.folderAlreadyAdded'));

      // Duplicate with \\?\ prefix -> rejected.
      final dupExtended = await scanService.addFolderResult(r'\\?\D:\Music');
      expect(dupExtended.isErr, isTrue);
      expect(dupExtended.errorOrNull, isA<ValidationFailure>());
      expect(dupExtended.errorOrNull!.messageKey, equals('error.folderAlreadyAdded'));

      // Nested folder D:\Music\Rock -> rejected (inside existing).
      final nested = await scanService.addFolderResult(r'D:\Music\Rock');
      expect(nested.isErr, isTrue);
      expect(nested.errorOrNull, isA<ValidationFailure>());
      expect(nested.errorOrNull!.messageKey, equals('error.folderInsideExisting'));

      // Parent folder D:\ -> rejected (contains existing); existing folder NOT removed.
      final parent = await scanService.addFolderResult(r'D:\');
      expect(parent.isErr, isTrue);
      expect(parent.errorOrNull, isA<ValidationFailure>());
      expect(parent.errorOrNull!.messageKey, equals('error.folderContainsExisting'));

      // Sibling folder D:\Music2 -> ALLOWED (no prefix-without-separator trap).
      final sibling = await scanService.addFolderResult(r'D:\Music2');
      expect(sibling.isOk, isTrue);
      expect(sibling.valueOrNull!.path, equals(r'D:\Music2'));

      // Stored paths are preserved verbatim and untouched.
      final folders = await repo.listFolders();
      expect(
        folders.map((f) => f.path).toList(),
        equals([r'D:\Music', r'D:\Music2']),
      );
    });

    test('SqliteTracksStore.addFolder rejects overlapping roots directly and preserves existing stored path', () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final root = await repo.addFolder(r'D:\Music');
      // Normalized duplicate returns existing record without rewriting path.
      final dup = await repo.addFolder(r'd:\music\');
      expect(dup.id, equals(root.id));
      expect(dup.path, equals(r'D:\Music'));

      await expectLater(
        repo.addFolder(r'D:\Music\Rock'),
        throwsA(isA<ValidationFailure>()),
      );
      await expectLater(
        repo.addFolder(r'D:\'),
        throwsA(isA<ValidationFailure>()),
      );

      final sibling = await repo.addFolder(r'D:\Music2');
      expect(sibling.id, isNot(equals(root.id)));
      expect((await repo.listFolders()).length, equals(2));
    });

    testWidgets('FolderManagementSheet shows localized overlap error via ErrorPresenter in EN and AR', (tester) async {
      for (final lang in ['en', 'ar']) {
        final repo = SqliteLibraryRepository.inMemory();
        addTearDown(repo.close);
        await repo.addFolder(r'D:\Music');

        final scanService = ScanService(
          repository: repo,
          scanner: _NoOpScanner(repository: repo),
        );
        addTearDown(scanService.dispose);

        final settingsStore = SettingsStore(
          initialSettings: AppSettings(language: lang),
        );
        addTearDown(settingsStore.dispose);

        await tester.pumpWidget(
          SettingsScope(
            store: settingsStore,
            child: MaterialApp(
              key: ValueKey('folder_sheet_$lang'),
              home: Directionality(
                textDirection:
                    lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                child: Scaffold(
                  body: FolderManagementSheet(
                    repository: repo,
                    scanService: scanService,
                    directoryPicker: () async => r'D:\Music\Rock',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('add_folder_button')));
        await tester.pumpAndSettle();

        final expectedText =
            AppStrings.t('error.folderInsideExisting', language: lang);
        expect(find.text(expectedText), findsOneWidget);

        // Existing folder must still be intact.
        expect((await repo.listFolders()).map((f) => f.path), equals([r'D:\Music']));
      }
    });
  });

  group('FIX-4 B6/B7 path_key Consistency Across Store & UserCollections', () {
    test('favorite saved via D:\\Music\\A.mp3 is found and removed via d:\\music\\a.mp3 with no duplicates', () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final folder = await repo.addFolder(r'D:\Music');
      await repo.upsertTracks([
        Track(
          path: r'D:\Music\A.mp3',
          folderId: folder.id!,
          title: 'Track A',
          artist: 'Artist A',
          durationMs: 180000,
          mtimeMs: 100,
          sizeBytes: 4096,
          addedAt: DateTime.utc(2026, 1, 1),
        ),
      ]);

      final collections = UserCollections(repository: repo);
      await collections.init();

      // Save via uppercase Windows path.
      await collections.toggleFavorite(r'D:\Music\A.mp3');
      expect(collections.isFavorite(r'D:\Music\A.mp3'), isTrue);
      expect(collections.isFavorite(r'd:\music\a.mp3'), isTrue);
      expect(collections.isFavorite('D:/Music/A.mp3'), isTrue);
      expect((await repo.favoriteTracks()).length, equals(1));

      // Remove via lowercase path variant.
      await collections.toggleFavorite(r'd:\music\a.mp3');
      expect(collections.isFavorite(r'D:\Music\A.mp3'), isFalse);
      expect(collections.isFavorite(r'd:\music\a.mp3'), isFalse);
      expect(await repo.favoritePaths(), isEmpty);
      expect(await repo.favoriteTracks(), isEmpty);

      // Re-add via lowercase then call setFavorite(true) again via uppercase:
      // must leave exactly 1 row (no duplicates).
      await repo.setFavorite(r'd:\music\a.mp3', true);
      await repo.setFavorite(r'D:\Music\A.mp3', true);
      final favRows = repo.rawDatabase.select('SELECT path, path_key FROM userdata.favorites;');
      expect(favRows.length, equals(1));
      expect(
        favRows.single['path_key'],
        equals(FilePathUtils.canonicalKey(r'D:\Music\A.mp3')),
      );
      expect((await repo.favoriteTracks()).single.path, equals(r'D:\Music\A.mp3'));
    });

    test('rating saved via D:\\Music\\A.mp3 is read, updated, and cleared via d:\\music\\a.mp3 without duplicates', () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final collections = UserCollections(repository: repo);
      await collections.init();

      await collections.setRating(r'D:\Music\A.mp3', 4);
      expect(collections.ratingOf(r'd:\music\a.mp3'), equals(4));

      await collections.setRating(r'd:\music\a.mp3', 5);
      expect(collections.ratingOf(r'D:\Music\A.mp3'), equals(5));
      final rowsAfterUpdate = repo.rawDatabase.select('SELECT * FROM userdata.ratings;');
      expect(rowsAfterUpdate.length, equals(1));

      await collections.setRating(r'D:/Music/A.mp3', 0);
      expect(collections.ratingOf(r'D:\Music\A.mp3'), equals(0));
      expect(await repo.allRatings(), isEmpty);
    });

    test('legacy rows with NULL path_key still match reads, joins, and deletes', () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final folder = await repo.addFolder(r'D:\Music');
      await repo.upsertTracks([
        Track(
          path: r'D:\Music\Legacy.mp3',
          folderId: folder.id!,
          title: 'Legacy Track',
          artist: 'Artist',
          durationMs: 200000,
          mtimeMs: 100,
          sizeBytes: 2048,
          coverKey: 'cov_legacy',
          addedAt: DateTime.utc(2026, 1, 1),
        ),
      ]);

      // Insert legacy rows with NULL path_key directly.
      repo.rawDatabase.execute(
        'INSERT INTO userdata.favorites (path, added_at_ms, path_key) VALUES (?, ?, NULL);',
        [r'd:\music\legacy.mp3', 1000],
      );
      repo.rawDatabase.execute(
        'INSERT INTO userdata.ratings (path, stars, rated_at_ms, path_key) VALUES (?, ?, ?, NULL);',
        [r'd:\music\legacy.mp3', 3, 1000],
      );
      final pl = await repo.createPlaylist('Legacy PL');
      repo.rawDatabase.execute(
        'INSERT INTO userdata.playlist_items (playlist_id, position, path, added_at_ms, path_key) VALUES (?, ?, ?, ?, NULL);',
        [pl.id, 0, r'd:\music\legacy.mp3', 1000],
      );

      // Reads & joins must find the track.
      final favTracks = await repo.favoriteTracks();
      expect(favTracks.length, equals(1));
      expect(favTracks.single.path, equals(r'D:\Music\Legacy.mp3'));

      final summaries = await repo.listPlaylists();
      expect(summaries.single.trackCount, equals(1));
      expect(summaries.single.totalDurationMs, equals(200000));
      expect(summaries.single.coverKey, equals('cov_legacy'));

      final entries = await repo.playlistEntries(pl.id);
      expect(entries.single.track, isNotNull);
      expect(entries.single.track!.path, equals(r'D:\Music\Legacy.mp3'));

      // Deleting via canonical-equivalent path must remove legacy NULL path_key rows.
      await repo.setFavorite(r'D:\Music\Legacy.mp3', false);
      expect(await repo.favoritePaths(), isEmpty);

      await repo.setRating(r'D:\Music\Legacy.mp3', 0);
      expect(await repo.allRatings(), isEmpty);
    });

    test('playlist listPlaylists and playlistEntries join returns track across case/separator variants', () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final folder = await repo.addFolder(r'D:\Music');
      await repo.upsertTracks([
        Track(
          path: r'D:\Music\Album\Song.mp3',
          folderId: folder.id!,
          title: 'Song',
          artist: 'Artist',
          durationMs: 150000,
          mtimeMs: 100,
          sizeBytes: 3000,
          coverKey: 'cov_song',
          addedAt: DateTime.utc(2026, 1, 1),
        ),
      ]);

      final pl = await repo.createPlaylist('Case Test');
      await repo.addToPlaylist(pl.id, [r'd:\music\album\song.mp3']);

      final summaries = await repo.listPlaylists();
      expect(summaries.single.trackCount, equals(1));
      expect(summaries.single.totalDurationMs, equals(150000));
      expect(summaries.single.coverKey, equals('cov_song'));

      final entries = await repo.playlistEntries(pl.id);
      expect(entries.length, equals(1));
      expect(entries.single.track, isNotNull);
      expect(entries.single.track!.path, equals(r'D:\Music\Album\Song.mp3'));
    });
  });
}
