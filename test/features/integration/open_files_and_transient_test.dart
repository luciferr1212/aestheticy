import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/features/integration/app_shutdown.dart';
import 'package:aestheticy/features/integration/open_files_handler.dart';
import 'package:aestheticy/features/integration/startup_settings_controller.dart';
import 'package:aestheticy/features/integration/tray_window_controller.dart';
import 'package:aestheticy/features/session/saved_session.dart';
import 'package:aestheticy/features/session/session_restorer.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/tag_reader.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/now_playing/widgets/now_playing_metadata_area.dart';
import 'package:aestheticy/ui/queue/widgets/queue_row.dart';
import 'package:aestheticy/ui/queue/widgets/queue_row_menu.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import 'package:aestheticy/ui/shell/widgets/bottom_bar_end_controls.dart';
import '../../library/fake_library_repository.dart';

class _FakeTagReader implements TagReader {
  @override
  FutureOr<RawTags> readTags(String filePath, {bool readCover = true}) {
    return const RawTags(
      title: 'Transient Title',
      artist: 'Transient Artist',
      album: 'Transient Album',
      durationMs: 120000,
    );
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('aestheticy_open_files_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('OpenFilesHandler & Transient Tracks', () {
    test('uses library track on match, creates transient source otherwise without writing library.db, and honors openFilesBehavior', () async {
      final libFile = File(p.join(tempDir.path, 'in_lib.mp3'))
        ..writeAsBytesSync(const []);
      final extFile = File(p.join(tempDir.path, 'outside.mp3'))
        ..writeAsBytesSync(const []);

      final repo = SqliteLibraryRepository.inMemory();
      final folder = await repo.addFolder(tempDir.path);
      await repo.upsertTracks([
        Track(
          folderId: folder.id!,
          path: libFile.path,
          title: 'Library Track',
          artist: 'Lib Artist',
          album: 'Lib Album',
          durationMs: 200000,
          mtimeMs: 1,
          sizeBytes: 1,
          addedAt: DateTime.now().toUtc(),
        ),
      ]);

      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();

      final handler = OpenFilesHandler(
        repository: repo,
        controller: controller,
        settingsStore: settingsStore,
        tagReader: _FakeTagReader(),
      );

      // Default: replaceQueueAndPlay
      final count1 = await handler.openPaths([libFile.path, extFile.path]);
      expect(count1, equals(2));
      expect(controller.queue.length, equals(2));
      expect(controller.queue.items[0].isTransient, isFalse);
      expect(controller.queue.items[0].extras?['title'], equals('Library Track'));
      expect(controller.queue.items[1].isTransient, isTrue);
      expect(controller.queue.items[1].extras?['title'], equals('Transient Title'));
      expect(await repo.trackCount(), equals(1));

      // addToQueue appends without replacing
      settingsStore.update((s) => s.copyWith(openFilesBehavior: 'addToQueue'));
      final extFile2 = File(p.join(tempDir.path, 'outside2.flac'))
        ..writeAsBytesSync(const []);
      final count2 = await handler.openPaths([extFile2.path]);
      expect(count2, equals(1));
      expect(controller.queue.length, equals(3));
      expect(controller.queue.items[2].isTransient, isTrue);
      expect(await repo.trackCount(), equals(1));

      await settingsStore.flush();
      settingsStore.dispose();
      await controller.dispose();
      await engine.dispose();
      await repo.close();
    });

    test('PlayRecorder records no play_events for transient tracks and SessionSaver/Restorer drops them', () async {
      final libFile = File(p.join(tempDir.path, 'lib.mp3'))
        ..writeAsBytesSync(const []);
      final extFile = File(p.join(tempDir.path, 'ext.mp3'))
        ..writeAsBytesSync(const []);

      final repo = SqliteLibraryRepository.inMemory();
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      final sessionStore = SessionStore(directory: tempDir);
      await sessionStore.init();

      var now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: () => now,
        heartbeatInterval: Duration.zero,
      );
      final saver = SessionSaver(
        controller: controller,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
        clock: () => now,
      );

      final transient = AudioSource(
        extFile.path,
        extras: const {
          'title': 'Outside',
          'durationMs': '120000',
          AudioSource.kTransientExtraKey: 'true',
        },
      );
      final librarySrc = AudioSource(
        libFile.path,
        extras: const {'title': 'Inside', 'durationMs': '120000'},
      );

      await controller.playQueue([transient, librarySrc], startIndex: 0);
      now = now.add(const Duration(seconds: 70));
      recorder.checkThreshold();
      await recorder.sendHeartbeat();
      await controller.stop();
      expect(await repo.playEventCount(), equals(0));

      // Saving session keeps only the non-transient library item
      saver.saveSnapshotSync();
      expect(sessionStore.session.queue.length, equals(1));
      expect(sessionStore.session.queue.single.uri, equals(libFile.path));

      // Defense-in-depth: restoreSession also drops any transient SavedSessionItem
      sessionStore.saveSync(
        SavedSession(
          queue: [
            SavedSessionItem(
              entryId: 1,
              uri: extFile.path,
              extras: const {AudioSource.kTransientExtraKey: 'true'},
            ),
            SavedSessionItem(entryId: 2, uri: libFile.path),
          ],
          currentIndex: 0,
          currentEntryId: 1,
          currentUri: extFile.path,
          positionMs: 1000,
          shuffle: false,
          repeatMode: 'off',
          savedAt: now,
        ),
      );

      final controller2 = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller2.init();
      final restored = await restoreSession(
        controller: controller2,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
      );
      expect(restored.restoredCount, equals(1));
      expect(restored.droppedCount, equals(1));
      expect(controller2.queue.items.single.uri, equals(libFile.path));

      await controller2.dispose();
      await saver.dispose();
      await recorder.dispose();
      await sessionStore.flush();
      await settingsStore.flush();
      sessionStore.dispose();
      settingsStore.dispose();
      await controller.dispose();
      await engine.dispose();
      await repo.close();
    });

    testWidgets('UI disables favorite, rating, and add-to-playlist for transient tracks with Not in your library tooltip', (tester) async {
      final repo = FakeLibraryRepository();
      final collections = UserCollections(repository: repo);
      final engine = FakeAudioEngine();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      final navigator = AppNavigator();
      final menuController = MenuController();

      addTearDown(() async {
        await controller.dispose();
        await engine.dispose();
        collections.dispose();
        await repo.close();
      });

      const transientSource = AudioSource(
        r'C:\temp\outside.mp3',
        extras: {
          'title': 'Outside',
          'artist': 'Guest',
          'album': 'Single',
          AudioSource.kTransientExtraKey: 'true',
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UserCollectionsScope(
              collections: collections,
              child: Column(
                children: [
                  NowPlayingMetadataArea(
                    title: 'Outside',
                    artist: 'Guest',
                    album: 'Single',
                    rawArtist: 'Guest',
                    navigator: navigator,
                    trackPath: transientSource.uri,
                    isTransient: true,
                  ),
                  PlayerFavoriteButton(
                    path: transientSource.uri,
                    isTransient: true,
                  ),
                  QueueFavoriteButton(
                    path: transientSource.uri,
                    isTransient: true,
                  ),
                  QueueRowMenu(
                    menuController: menuController,
                    isHovered: false,
                    compact: false,
                    index: 0,
                    entryId: 1,
                    source: transientSource,
                    controller: controller,
                    navigator: navigator,
                    userCollections: collections,
                    totalCount: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final favBtn = tester.widget<IconButton>(
        find.byKey(const Key('now_playing_favorite_button')),
      );
      expect(favBtn.onPressed, isNull);
      expect(favBtn.tooltip, equals('Not in your library'));

      final star1 = tester.widget<IconButton>(
        find.byKey(const Key('rating_star_1')),
      );
      expect(star1.onPressed, isNull);
      expect(star1.tooltip, equals('Not in your library'));

      await tester.tap(find.byKey(const Key('queue_row_menu_0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final addToPl = tester.widget<MenuItemButton>(
        find.byKey(const Key('queue_menu_add_to_playlist')),
      );
      expect(addToPl.onPressed, isNull);
      expect(find.byKey(const Key('queue_menu_go_to_album')), findsNothing);
      expect(find.byKey(const Key('queue_menu_go_to_artist')), findsNothing);
    });
  });

  group('Settings v2 migration, Settings UI & TrayWindowController startup', () {
    test('SettingsStore migrates schema v1 -> v2 with openFilesBehavior and startMinimized defaults', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      file.writeAsStringSync(jsonEncode({
        'schemaVersion': 1,
        'language': 'ar',
        'volume': 0.7,
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();
      expect(store.settings.language, equals('ar'));
      expect(store.settings.openFilesBehavior, equals('replaceQueueAndPlay'));
      expect(store.settings.startMinimized, isFalse);

      store.update((s) => s.copyWith(
        openFilesBehavior: 'addToQueue',
        startMinimized: true,
      ));
      await store.flush();
      store.dispose();

      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      expect(raw['schemaVersion'], equals(SettingsStore.currentSchemaVersion));
      expect(raw['openFilesBehavior'], equals('addToQueue'));
      expect(raw['startMinimized'], isTrue);
    });

    testWidgets('SettingsView renders General and Playback controls in EN/AR and disables Start with Windows in debug mode', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final engine = FakeAudioEngine();
      final repo = FakeLibraryRepository();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(language: 'en'),
      );
      final startupController = StartupSettingsController(
        startupService: FakeStartupService(
          supported: false,
          blockedInDebugMode: true,
          enabledState: false,
        ),
      );
      addTearDown(() async {
        settingsStore.dispose();
        startupController.dispose();
        await engine.dispose();
        await repo.close();
      });

      await tester.pumpWidget(
        SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            home: Scaffold(
              body: SettingsView(
                engine: engine,
                repository: repo,
                settingsStore: settingsStore,
                navigator: AppNavigator(),
                isWindowsOverride: true,
                startupController: startupController,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final scrollFinder = find
          .descendant(
            of: find.byType(SettingsView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_start_with_windows_switch')),
        300,
        scrollable: scrollFinder,
      );

      final startWithWinSwitch = tester.widget<Switch>(
        find.byKey(const Key('settings_start_with_windows_switch')),
      );
      expect(startWithWinSwitch.onChanged, isNull);
      expect(find.text(AppStrings.en['settings.startWithWindowsDebugHint']!), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('settings_start_minimized_switch')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings_start_minimized_switch')));
      await tester.pump();
      expect(settingsStore.settings.startMinimized, isTrue);

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_open_files_behavior_segmented')),
        300,
        scrollable: scrollFinder,
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings_open_files_behavior_segmented')),
      );
      await tester.pump();
      await tester.tap(find.text(AppStrings.en['settings.openFilesAddToQueue']!));
      await tester.pump();
      expect(settingsStore.settings.openFilesBehavior, equals('addToQueue'));

      // Verify Arabic labels render cleanly
      settingsStore.update((s) => s.copyWith(language: 'ar'));
      await tester.pump();
      expect(find.text(AppStrings.ar['settings.openFilesAddToQueue']!), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
    });

    test('TrayWindowController applyStartMinimized hides to tray when enabled and minimizes otherwise; showAndBringToFront restores and focuses', () async {
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(closeBehavior: 'quit'),
      );
      await settingsStore.init();
      final fakeWindow = FakeWindowService();
      final fakeTray = FakeTrayService();
      final trayCtrl = TrayWindowController(
        windowService: fakeWindow,
        trayService: fakeTray,
        playbackController: controller,
        settingsStore: settingsStore,
        shutdownCoordinator: AppShutdownCoordinator(),
      );
      await trayCtrl.init();

      // Tray disabled -> minimize to taskbar
      await trayCtrl.applyStartMinimized();
      expect(fakeWindow.isMinimizedState, isTrue);
      expect(fakeWindow.isVisible, isTrue);

      await trayCtrl.showAndBringToFront();
      expect(fakeWindow.isMinimizedState, isFalse);
      expect(fakeWindow.isVisible, isTrue);
      expect(fakeWindow.isFocused, isTrue);

      // Tray enabled -> hide to tray
      settingsStore.update((s) => s.copyWith(closeBehavior: 'tray'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fakeTray.isVisible, isTrue);

      await trayCtrl.applyStartMinimized();
      expect(fakeWindow.isVisible, isFalse);
      expect(trayCtrl.isWindowVisible, isFalse);

      await trayCtrl.showAndBringToFront();
      expect(fakeWindow.isVisible, isTrue);
      expect(fakeWindow.isFocused, isTrue);
      expect(trayCtrl.isWindowVisible, isTrue);

      await trayCtrl.dispose();
      settingsStore.dispose();
      await controller.dispose();
      await engine.dispose();
      await fakeTray.dispose();
      await fakeWindow.dispose();
    });
  });
}
