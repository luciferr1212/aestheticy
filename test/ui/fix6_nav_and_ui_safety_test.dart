import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/app/init_error_apps.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/folder_management_sheet.dart';
import 'package:aestheticy/features/persistence/versioned_json_store.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/album_identity.dart';
import 'package:aestheticy/library/cover_cache.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/common/persistence_error_presenter.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/library/album_detail_view.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/library/smart_playlist_editor_sheet.dart';
import 'package:aestheticy/ui/library/track_actions_menu.dart';
import 'package:aestheticy/ui/library/tracks_view.dart';
import 'package:aestheticy/ui/now_playing/metadata_link.dart';
import 'package:aestheticy/ui/quick_search/quick_search_overlay.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/widgets/settings_shortcuts_section.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

import '../library/fake_library_repository.dart';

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

class _SlowSearchRepo extends FakeLibraryRepository {
  Completer<List<Track>>? searchGate;
  int createPlaylistCalls = 0;
  Completer<PlaylistSummary>? createPlaylistGate;
  Object? createPlaylistError;
  final List<Completer<List<Track>>> listTracksGates = [];
  final List<Completer<int>> countSmartGates = [];

  @override
  Future<List<Track>> search(String query) {
    if (searchGate != null) return searchGate!.future;
    return super.search(query);
  }

  @override
  Future<PlaylistSummary> createPlaylist(String name) async {
    createPlaylistCalls++;
    if (createPlaylistError != null) {
      throw createPlaylistError!;
    }
    if (createPlaylistGate != null) {
      return createPlaylistGate!.future;
    }
    return super.createPlaylist(name);
  }

  @override
  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
    bool? ignoreLeadingArticles,
    dynamic scriptOrder,
  }) {
    if (listTracksGates.isNotEmpty) {
      return listTracksGates.removeAt(0).future;
    }
    return super.listTracks(sort: sort, limit: limit, offset: offset);
  }

  @override
  Future<int> countSmartPlaylistRules(SmartPlaylistRules rules) {
    if (countSmartGates.isNotEmpty) {
      return countSmartGates.removeAt(0).future;
    }
    return super.countSmartPlaylistRules(rules);
  }
}

void main() {
  group('FIX-6 S3 Album Navigation & Hydration', () {
    testWidgets('two albums named Greatest Hits by different artists open only their own summary, and sparse AlbumDetailView hydrates metadata', (tester) async {
      final coverDir = Directory.systemTemp.createTempSync('aestheticy_s3_covers_');
      CoverCache.setCustomDirectory(coverDir.path);
      addTearDown(() {
        CoverCache.setCustomDirectory(null);
        if (coverDir.existsSync()) coverDir.deleteSync(recursive: true);
      });
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);
      final folder = await repo.addFolder(r'D:\Music');
      final trackA = Track(
        path: r'D:\Music\A\1.mp3',
        folderId: folder.id!,
        title: 'Hit A',
        artist: 'Artist A',
        albumArtist: 'Artist A',
        album: 'Greatest Hits',
        year: 2001,
        coverKey: 'cover_a',
        durationMs: 180000,
        mtimeMs: 1,
        sizeBytes: 100,
        addedAt: DateTime.utc(2026, 1, 1),
      );
      final trackB = Track(
        path: r'D:\Music\B\1.mp3',
        folderId: folder.id!,
        title: 'Hit B',
        artist: 'Artist B',
        albumArtist: 'Artist B',
        album: 'Greatest Hits',
        year: 2010,
        coverKey: 'cover_b',
        durationMs: 200000,
        mtimeMs: 1,
        sizeBytes: 100,
        addedAt: DateTime.utc(2026, 1, 1),
      );
      await repo.upsertTracks([trackA, trackB]);

      final cache = LibraryDataCache(repository: repo);
      await cache.refresh();
      final nav = AppNavigator();

      await MetadataNavHelper.openAlbum(
        navigator: nav,
        albumTitle: 'Greatest Hits',
        albumArtist: 'Artist A',
        artist: 'Artist A',
        dataCache: cache,
      );
      expect(nav.selectedAlbum?.albumArtist, equals('Artist A'));
      expect(nav.selectedAlbum?.coverKey, equals('cover_a'));
      expect(
        nav.selectedAlbum?.identityKey,
        equals(AlbumIdentity.key(album: 'Greatest Hits', albumArtist: 'Artist A')),
      );

      await MetadataNavHelper.openAlbum(
        navigator: nav,
        albumTitle: 'Greatest Hits',
        albumArtist: 'Artist B',
        artist: 'Artist B',
        dataCache: cache,
      );
      expect(nav.selectedAlbum?.albumArtist, equals('Artist B'));
      expect(nav.selectedAlbum?.coverKey, equals('cover_b'));

      // Sparse AlbumDetailView hydrates artist/year from loaded tracks.
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(reduceMotion: true),
      );
      addTearDown(() async {
        settingsStore.dispose();
        cache.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await tester.pumpWidget(
        SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            home: Scaffold(
              body: AlbumDetailView(
                album: AlbumSummary(
                  identityKey: AlbumIdentity.key(
                    album: 'Greatest Hits',
                    albumArtist: 'Artist B',
                  ),
                  album: 'Greatest Hits',
                  albumArtist: 'Artist B',
                  trackCount: 0,
                ),
                repository: repo,
                controller: controller,
                settingsStore: settingsStore,
                navigator: nav,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hit B'), findsOneWidget);
      expect(find.text('Hit A'), findsNothing);
      expect(find.textContaining('2010'), findsOneWidget);
    });
  });

  group('FIX-6 S4 Persistence Error Presenter', () {
    testWidgets('shows localized snackbar, rate-limits per key with injectable clock, and ignores read-only errors', (tester) async {
      var now = DateTime.utc(2026, 6, 15, 12, 0, 0);
      final presenter = PersistenceErrorPresenter(
        clock: () => now,
        languageProvider: () => 'en',
      );

      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: presenter.scaffoldMessengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      // 1. Read-only error is skipped (Safe Read-Only has its own dedicated notice).
      presenter.report(
        const DatabaseFailure(
          code: 'userdata_read_only',
          messageKey: 'safeReadOnly.actionBlocked',
          cause: UserDataReadOnlyException('setFavorite'),
        ),
      );
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);

      // 2. First persistence error shows 1 SnackBar.
      const err = IoFailure(
        code: 'io_error',
        messageKey: 'error.settingsSaveFailed',
      );
      presenter.report(err);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text(AppStrings.t('error.settingsSaveFailed', language: 'en')),
        findsOneWidget,
      );

      // Dismiss and immediately fire again within 5s -> rate-limited!
      presenter.scaffoldMessengerKey.currentState!.clearSnackBars();
      await tester.pump();
      now = now.add(const Duration(seconds: 2));
      presenter.report(err);
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);

      // After 5s window elapses -> allowed again!
      now = now.add(const Duration(seconds: 4));
      presenter.report(err);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  group('FIX-6 S5 Confirmations & S10 RTL Paths', () {
    testWidgets('FolderManagementSheet confirms before removing folder (cancel keeps, confirm removes) and renders path LTR under RTL', (tester) async {
      final repo = FakeLibraryRepository();
      await repo.addFolder(r'D:\Music\Arabic');
      final scanService = ScanService(
        repository: repo,
        scanner: _NoOpScanner(repository: repo),
      );
      addTearDown(scanService.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: FolderManagementSheet(
                repository: repo,
                scanService: scanService,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // S10: folder path text is wrapped in LTR Directionality even under RTL.
      final pathFinder = find.text(r'D:\Music\Arabic');
      expect(pathFinder, findsOneWidget);
      final dir = Directionality.of(tester.element(pathFinder));
      expect(dir, equals(TextDirection.ltr));

      // S5: tap remove -> confirm dialog appears; Cancel keeps folder.
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('remove_folder_confirm_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('remove_folder_cancel_button')));
      await tester.pumpAndSettle();
      expect((await repo.listFolders()).length, equals(1));

      // Tap remove again -> Confirm removes folder.
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove_folder_confirm_button')));
      await tester.pumpAndSettle();
      expect(await repo.listFolders(), isEmpty);
    });

    testWidgets('SettingsShortcutsSection Reset all asks confirmation (cancel keeps overrides, confirm clears)', (tester) async {
      final settingsStore = SettingsStore();
      addTearDown(settingsStore.dispose);
      final nextOverrides =
          settingsStore.shortcutRegistry.withBinding('playback.togglePause', null);
      settingsStore.update((s) => s.copyWith(shortcutOverrides: nextOverrides));
      expect(settingsStore.shortcutRegistry.hasAnyOverride, isTrue);

      await tester.pumpWidget(
        SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SettingsShortcutsSection(settingsStore: settingsStore),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_shortcuts_reset_all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shortcut_reset_all_confirm_dialog')), findsOneWidget);

      await tester.tap(find.byKey(const Key('shortcut_reset_all_cancel_button')));
      await tester.pumpAndSettle();
      expect(settingsStore.settings.shortcutOverrides, isNotEmpty);

      await tester.tap(find.byKey(const Key('settings_shortcuts_reset_all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shortcut_reset_all_confirm_button')));
      await tester.pumpAndSettle();
      expect(settingsStore.settings.shortcutOverrides, isEmpty);
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  group('FIX-6 S6 Playlist Dialogs', () {
    testWidgets('blocks double submission and shows localized error instead of raw exception text', (tester) async {
      final repo = _SlowSearchRepo();
      final collections = UserCollections(repository: repo);
      await collections.init();
      addTearDown(collections.dispose);

      final gate = Completer<PlaylistSummary>();
      repo.createPlaylistGate = gate;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showCreatePlaylistDialog(
                  ctx,
                  collections: collections,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('create_playlist_text_field')),
        'My Mix',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      // Second Enter while in-flight must be ignored.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(repo.createPlaylistCalls, equals(1));

      gate.complete(
        PlaylistSummary(
          id: 1,
          name: 'My Mix',
          trackCount: 0,
          totalDurationMs: 0,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      await tester.pumpAndSettle();

      // Now test error path: must show localized key, NEVER raw exception text.
      repo.createPlaylistGate = null;
      repo.createPlaylistError = StateError('SecretDbInternalError');
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('create_playlist_text_field')),
        'Broken Mix',
      );
      await tester.tap(find.byKey(const Key('create_playlist_submit_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('SecretDbInternalError'), findsNothing);
      expect(
        find.text(AppStrings.t('error.userDataActionFailed', language: 'en')),
        findsOneWidget,
      );
    });
  });

  group('FIX-6 S7 Quick Search Clearing Guard', () {
    testWidgets('clearing query while search is in-flight prevents stale results from appearing', (tester) async {
      final repo = _SlowSearchRepo();
      final folder = await repo.addFolder(r'D:\Music');
      final slowTrack = Track(
        path: r'D:\Music\slow.mp3',
        folderId: folder.id!,
        title: 'Slow Result Track',
        artist: 'Slow Artist',
        durationMs: 180000,
        mtimeMs: 1,
        sizeBytes: 100,
        addedAt: DateTime.utc(2026, 1, 1),
      );
      final gate = Completer<List<Track>>();
      repo.searchGate = gate;

      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore();
      final artistNameStore = ArtistNameStore();
      final nav = AppNavigator();
      addTearDown(() async {
        settingsStore.dispose();
        artistNameStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await tester.pumpWidget(
        SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            home: Scaffold(
              body: QuickSearchOverlay(
                repository: repo,
                controller: controller,
                navigator: nav,
                settingsStore: settingsStore,
                artistNameStore: artistNameStore,
                onClose: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Slow');
      await tester.pump(const Duration(milliseconds: 150));

      // Clear query before slow search finishes.
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();

      // Complete the stale in-flight search.
      gate.complete([slowTrack]);
      await tester.pumpAndSettle();

      expect(find.text('Slow Result Track'), findsNothing);
    });
  });

  group('FIX-6 S8 Artist Navigation No-Split', () {
    testWidgets('A & B in no-split list opens ONE artist directly; otherwise shows picker', (tester) async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);
      final nav = AppNavigator();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  ElevatedButton(
                    key: const Key('open_artist_btn'),
                    onPressed: () => MetadataNavHelper.openArtist(
                      context: ctx,
                      navigator: nav,
                      rawArtist: 'Artist A feat. Artist B',
                      repository: repo,
                    ),
                    child: const Text('Open Artist'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Without no-split: shows multi-artist picker menu.
      await tester.tap(find.byKey(const Key('open_artist_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Artist A'), findsOneWidget);
      expect(find.text('Artist B'), findsOneWidget);
      expect(nav.selectedArtist, isNull);

      // Dismiss menu, add to no-split, tap again -> navigates directly to ONE artist.
      Navigator.of(tester.element(find.text('Artist A'))).pop();
      await tester.pumpAndSettle();
      await repo.addNoSplit('Artist A feat. Artist B');

      await tester.tap(find.byKey(const Key('open_artist_btn')));
      await tester.pumpAndSettle();
      expect(nav.selectedArtist?.name, equals('Artist A feat. Artist B'));
    });
  });

  group('FIX-6 S9 Localized Init Error Apps', () {
    testWidgets('AudioInitErrorApp and LibraryInitErrorApp render EN, AR, and bilingual fallback keeping Aestheticy / by mido', (tester) async {
      await tester.pumpWidget(
        const AudioInitErrorApp(error: 'mpv failed', languageCode: 'ar'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aestheticy / by mido'), findsOneWidget);
      expect(
        find.text(AppStrings.t('startup.audioTitle', language: 'ar')),
        findsOneWidget,
      );

      // Unknown locale -> bilingual EN + AR lines.
      await tester.pumpWidget(
        const LibraryInitErrorApp(error: 'db failed', languageCode: 'fr'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aestheticy / by mido'), findsOneWidget);
      expect(
        find.textContaining(AppStrings.t('startup.libraryTitle', language: 'en')),
        findsOneWidget,
      );
      expect(
        find.textContaining(AppStrings.t('startup.libraryTitle', language: 'ar')),
        findsOneWidget,
      );
    });
  });

  group('FIX-6 S11 Settings Load Hardening', () {
    test('transient FileSystemException retries 3 times and leaves disk file untouched; corrupt JSON is quarantined', () async {
      final tempDir = await Directory.systemTemp.createTemp('aestheticy_s11_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final file = File(p.join(tempDir.path, 'settings.json'));
      const validContent = '{"schemaVersion":1,"theme":"dark"}';
      file.writeAsStringSync(validContent);

      var attempts = 0;
      final retryDelays = <Duration>[];
      final ioFailHelper = VersionedJsonStoreHelper(
        storeName: 'TestStore',
        fileName: 'settings.json',
        knownKeys: const {'theme'},
        clock: () => DateTime.utc(2026, 6, 15, 12, 0),
        readFileString: (_) async {
          attempts++;
          throw const FileSystemException('Sharing violation');
        },
        retryDelay: (d) async => retryDelays.add(d),
      );

      final ioResult = await ioFailHelper.load(tempDir);
      expect(attempts, equals(4)); // 1 initial + 3 retries
      expect(retryDelays.length, equals(3));
      expect(ioResult.wasTransientIoError, isTrue);
      expect(ioResult.wasQuarantined, isFalse);
      expect(ioResult.data, isNull);
      // Original file on disk must be completely untouched and not renamed.
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), equals(validContent));

      // Corrupt JSON is quarantined as before.
      file.writeAsStringSync('{not valid json');
      final corruptHelper = VersionedJsonStoreHelper(
        storeName: 'TestStore',
        fileName: 'settings.json',
        knownKeys: const {'theme'},
        clock: () => DateTime.utc(2026, 6, 15, 12, 0),
      );
      final corruptResult = await corruptHelper.load(tempDir);
      expect(corruptResult.wasQuarantined, isTrue);
      expect(corruptResult.wasTransientIoError, isFalse);
      expect(file.existsSync(), isFalse);
    });
  });

  group('FIX-6 S12 Async Request Guards', () {
    testWidgets('TracksView ignores stale out-of-order listTracks response', (tester) async {
      final repo = _SlowSearchRepo();
      final gate1 = Completer<List<Track>>();
      final gate2 = Completer<List<Track>>();
      repo.listTracksGates.addAll([gate1, gate2]);

      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(reduceMotion: true),
      );
      final dataCache = LibraryDataCache(repository: repo);
      addTearDown(() async {
        dataCache.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await tester.pumpWidget(
        SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            home: Scaffold(
              body: TracksView(
                repository: repo,
                controller: controller,
                settingsStore: settingsStore,
                dataCache: dataCache,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Trigger a second _loadTracks() via dataCache notification before gate1 completes.
      dataCache.notifyListeners();
      await tester.pump();

      // Complete gate2 (newer) first, then gate1 (stale).
      gate2.complete([
        Track(
          path: r'D:\Music\fresh.mp3',
          folderId: 1,
          title: 'Fresh Track',
          artist: 'Artist',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: DateTime.utc(2026, 1, 1),
        ),
      ]);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Fresh Track'), findsOneWidget);

      gate1.complete([
        Track(
          path: r'D:\Music\stale.mp3',
          folderId: 1,
          title: 'Stale Track',
          artist: 'Artist',
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: DateTime.utc(2026, 1, 1),
        ),
      ]);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Fresh Track'), findsOneWidget);
      expect(find.text('Stale Track'), findsNothing);
    });

    testWidgets('SmartPlaylistEditorSheet ignores stale out-of-order preview count', (tester) async {
      final repo = _SlowSearchRepo();
      final collections = UserCollections(repository: repo);
      await collections.init();
      addTearDown(collections.dispose);

      // Attach gates AFTER init() so built-in seeding doesn't consume them.
      final gate1 = Completer<int>();
      final gate2 = Completer<int>();
      repo.countSmartGates.addAll([gate1, gate2]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SmartPlaylistEditorSheet(
              collections: collections,
              initialRules: SmartPlaylistRules(
                rules: const [
                  SmartRule(
                    field: SmartField.artist,
                    op: SmartOp.contains,
                    value: 'a',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      // Let initial 120ms debounce fire so gate1 is in-flight.
      await tester.pump(const Duration(milliseconds: 150));

      // Trigger second preview by changing match mode before gate1 finishes.
      await tester.tap(
        find.text(AppStrings.t('smartPlaylists.matchAny', language: 'en')),
      );
      await tester.pump(const Duration(milliseconds: 150));

      gate2.complete(7);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('7'), findsOneWidget);

      // Stale first response must be ignored.
      gate1.complete(99);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('7'), findsOneWidget);
      expect(find.textContaining('99'), findsNothing);
    });
  });
}
