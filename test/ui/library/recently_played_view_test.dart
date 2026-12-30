import 'dart:io';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/library/recently_played_view.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../library/fake_library_repository.dart';

void main() {
  late Directory tempDir;
  late FakeLibraryRepository repo;
  late UserCollections collections;
  late FakeAudioEngine engine;
  late PlaybackQueue queue;
  late PlaybackController controller;
  late SettingsStore settingsStore;

  final track1 = Track(
    id: 1,
    folderId: 1,
    path: 'C:/Music/recent1.mp3',
    durationMs: 180000,
    title: 'Recent Song 1',
    artist: 'Recent Artist',
    album: 'Recent Album',
    mtimeMs: 0,
    sizeBytes: 1000,
    addedAt: DateTime.fromMillisecondsSinceEpoch(0),
  );

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('recently_played_view_test_');
    repo = FakeLibraryRepository();
    await repo.addFolder('C:/Music');
    await repo.upsertTracks([track1]);
    await repo.insertPlayEvent(PlayEvent(
      uri: track1.path,
      startedAt: DateTime.now(),
      listenedMs: 180000,
      completed: true,
      counted: true,
    ));

    collections = UserCollections(repository: repo);
    await collections.init();

    engine = FakeAudioEngine();
    queue = PlaybackQueue();
    controller = PlaybackController(engine: engine, queue: queue);
    settingsStore = SettingsStore(directory: tempDir);
    await settingsStore.init();
  });

  tearDown(() {
    controller.dispose();
    collections.dispose();
    settingsStore.dispose();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Widget buildTestWidget({
    TextDirection textDirection = TextDirection.ltr,
    double textScaleFactor = 1.0,
  }) {
    return MaterialApp(
      theme: buildAppTheme(),
      home: Directionality(
        textDirection: textDirection,
        child: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(textScaleFactor),
          ),
          child: Scaffold(
            body: UserCollectionsScope(
              collections: collections,
              child: RecentlyPlayedView(
                repository: repo,
                controller: controller,
                settingsStore: settingsStore,
                collections: collections,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'RecentlyPlayedView shows recent tracks and plays',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Recent Song 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recent_play_button')));
      await tester.pumpAndSettle();

      expect(controller.queue.current?.uri, track1.path);
    },
  );

  testWidgets(
    'RecentlyPlayedView plays tracks in the active sorted order',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      final trackZ = Track(
        id: 2,
        folderId: 1,
        path: 'C:/Music/z_song.mp3',
        durationMs: 120000,
        title: 'Zebra Song',
        artist: 'Artist Z',
        album: 'Album Z',
        mtimeMs: 0,
        sizeBytes: 1000,
        addedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
      final trackA = Track(
        id: 3,
        folderId: 1,
        path: 'C:/Music/a_song.mp3',
        durationMs: 240000,
        title: 'Alpha Song',
        artist: 'Artist A',
        album: 'Album A',
        mtimeMs: 0,
        sizeBytes: 1000,
        addedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
      final trackM = Track(
        id: 4,
        folderId: 1,
        path: 'C:/Music/m_song.mp3',
        durationMs: 180000,
        title: 'Middle Song',
        artist: 'Artist M',
        album: 'Album M',
        mtimeMs: 0,
        sizeBytes: 1000,
        addedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

      final localRepo = FakeLibraryRepository();
      await localRepo.addFolder('C:/Music');
      await localRepo.upsertTracks([trackZ, trackA, trackM]);
      // Played order (most recent first): Zebra -> Middle -> Alpha
      final baseTime = DateTime.utc(2026, 6, 15, 12, 0, 0);
      await localRepo.insertPlayEvent(PlayEvent(
        uri: trackA.path,
        startedAt: baseTime,
        listenedMs: 180000,
        completed: true,
        counted: true,
      ));
      await localRepo.insertPlayEvent(PlayEvent(
        uri: trackM.path,
        startedAt: baseTime.add(const Duration(minutes: 5)),
        listenedMs: 180000,
        completed: true,
        counted: true,
      ));
      await localRepo.insertPlayEvent(PlayEvent(
        uri: trackZ.path,
        startedAt: baseTime.add(const Duration(minutes: 10)),
        listenedMs: 120000,
        completed: true,
        counted: true,
      ));

      final localCollections = UserCollections(repository: localRepo);
      await localCollections.init();
      final localEngine = FakeAudioEngine();
      final localQueue = PlaybackQueue();
      final localController =
          PlaybackController(engine: localEngine, queue: localQueue);
      final localSettings = SettingsStore(
        initialSettings: const AppSettings(
          recentlyPlayedSort: 'title',
          recentlyPlayedSortReversed: false,
        ),
      );

      addTearDown(() {
        localController.dispose();
        localCollections.dispose();
        localSettings.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: UserCollectionsScope(
              collections: localCollections,
              child: RecentlyPlayedView(
                repository: localRepo,
                controller: localController,
                settingsStore: localSettings,
                collections: localCollections,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('recent_play_button')));
      await tester.pumpAndSettle();

      expect(
        localController.queue.entries.map((e) => e.source.uri).toList(),
        [trackA.path, trackM.path, trackZ.path],
      );
    },
  );

  testWidgets(
    'RecentlyPlayedView renders in LTR and RTL without overflow at 1000x700 and 1280x800',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      for (final size in [const Size(1280, 800), const Size(1000, 700)]) {
        for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(buildTestWidget(
            textDirection: dir,
            textScaleFactor: 1.3,
          ));
          await tester.pumpAndSettle();

          expect(find.text('Recent Song 1'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
