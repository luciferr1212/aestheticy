import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/app/aestheticy_app.dart';
import 'package:aestheticy/app/open_files_coalescer.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/integration/file_drop_handler.dart';
import 'package:aestheticy/features/integration/open_files_handler.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_offset_store.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/tag_reader.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/mini_player/mini_player_controller.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _NoopTagReader implements TagReader {
  @override
  FutureOr<RawTags> readTags(String filePath, {bool readCover = true}) =>
      const RawTags(durationMs: 10000);
}

class _SpyOpenFilesHandler extends OpenFilesHandler {
  final List<List<String>> openCalls = [];

  _SpyOpenFilesHandler({
    required super.repository,
    required super.controller,
    required super.settingsStore,
  }) : super(tagReader: _NoopTagReader());

  @override
  Future<int> openPaths(
    List<String> rawPaths, {
    Directory? workingDirectory,
  }) async {
    openCalls.add(List<String>.from(rawPaths));
    return super.openPaths(rawPaths, workingDirectory: workingDirectory);
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('aestheticy_file_drop_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  group('DropClassification & FileDropHandler', () {
    test(
        'classifies mixed files/folders, ignores non-audio & missing, deduplicates, and caps audio files at 500',
        () {
      final folderA = Directory(p.join(tempDir.path, 'FolderA'))..createSync();
      final folderB = Directory(p.join(tempDir.path, 'FolderB'))..createSync();
      final nonAudio = File(p.join(tempDir.path, 'notes.txt'))
        ..writeAsStringSync('keep');
      final missingPath = p.join(tempDir.path, 'missing_track.mp3');

      final rawPaths = <String>[
        nonAudio.path,
        missingPath,
        folderA.path,
        folderA.path, // duplicate folder
        folderB.path,
      ];

      // Add 505 valid audio files plus duplicates.
      final firstAudio = File(p.join(tempDir.path, 'track_000.mp3'))
        ..writeAsBytesSync(const []);
      rawPaths.add(firstAudio.path);
      rawPaths.add(firstAudio.path.toUpperCase()); // duplicate canonical key
      for (var i = 1; i < 505; i++) {
        final f = File(p.join(tempDir.path, 'track_$i.flac'))
          ..writeAsBytesSync(const []);
        rawPaths.add(f.path);
      }

      final result = DropClassification.classify(rawPaths);
      expect(result.hasUsableItems, isTrue);
      expect(result.audioFiles, hasLength(500));
      expect(result.folderPaths, equals([folderA.path, folderB.path]));
      // Nothing written/deleted on non-audio or audio files.
      expect(nonAudio.existsSync(), isTrue);
      expect(nonAudio.readAsStringSync(), equals('keep'));
    });

    test('handles mixed files + sequential folder Add/Cancel without auto-adding',
        () async {
      final repo = SqliteLibraryRepository.inMemory();
      final scanService = ScanService(repository: repo);
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      final settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();

      final spyHandler = _SpyOpenFilesHandler(
        repository: repo,
        controller: playback,
        settingsStore: settingsStore,
      );

      final folderOne = Directory(p.join(tempDir.path, 'AlbumsOne'))
        ..createSync();
      final folderTwo = Directory(p.join(tempDir.path, 'AlbumsTwo'))
        ..createSync();
      final audioOne = File(p.join(tempDir.path, 'drop1.mp3'))
        ..writeAsBytesSync(const []);
      final audioInFolderTwo = File(p.join(folderTwo.path, 'inside.mp3'))
        ..writeAsBytesSync(const []);
      expect(audioInFolderTwo.existsSync(), isTrue);

      final prompted = <String>[];
      var nothingUsableCount = 0;

      late final OpenFilesCoalescer coalescer;
      coalescer = OpenFilesCoalescer(
        quietWindow: const Duration(milliseconds: 10),
        onFlush: (paths, {required bringToFront}) async {
          await spyHandler.openPaths(paths);
        },
      );

      final dropHandler = FileDropHandler(
        onOpenAudioFiles: coalescer.addDroppedPaths,
        scanService: scanService,
        confirmAddFolder: (folderName, folderPath) async {
          prompted.add(folderName);
          // Cancel first folder, Add second folder.
          return folderName == 'AlbumsTwo';
        },
        onNothingUsable: () => nothingUsableCount++,
      );

      // Nothing auto-added before drop.
      expect(await repo.listFolders(), isEmpty);

      await dropHandler.handleDroppedPaths([
        audioOne.path,
        folderOne.path,
        folderTwo.path,
        p.join(tempDir.path, 'readme.md'),
        p.join(tempDir.path, 'missing.wav'),
      ]);

      // Wait for coalescer flush.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await coalescer.pendingFlush;

      expect(nothingUsableCount, equals(0));
      expect(prompted, equals(['AlbumsOne', 'AlbumsTwo']));
      // One drop -> one openPaths call.
      expect(spyHandler.openCalls, hasLength(1));
      expect(spyHandler.openCalls.single, equals([audioOne.path]));
      expect(playback.queue.length, equals(1));

      // Only AlbumsTwo was added.
      final folders = await repo.listFolders();
      expect(folders.map((f) => f.path).toList(), equals([folderTwo.path]));

      dropHandler.dispose();
      coalescer.dispose();
      scanService.dispose();
      await playback.dispose();
      await engine.dispose();
      settingsStore.dispose();
      await repo.close();
    });

    test('triggers onNothingUsable when only non-audio or missing paths are dropped',
        () async {
      final repo = SqliteLibraryRepository.inMemory();
      final scanService = ScanService(repository: repo);
      final txt = File(p.join(tempDir.path, 'notes.txt'))
        ..writeAsStringSync('hi');

      var opened = false;
      var prompted = false;
      var nothingUsableCount = 0;

      final dropHandler = FileDropHandler(
        onOpenAudioFiles: (_) => opened = true,
        scanService: scanService,
        confirmAddFolder: (_, _) async {
          prompted = true;
          return false;
        },
        onNothingUsable: () => nothingUsableCount++,
      );

      await dropHandler.handleDroppedPaths([
        txt.path,
        p.join(tempDir.path, 'does_not_exist.mp3'),
      ]);

      expect(opened, isFalse);
      expect(prompted, isFalse);
      expect(nothingUsableCount, equals(1));
      expect(await repo.listFolders(), isEmpty);

      dropHandler.dispose();
      scanService.dispose();
      await repo.close();
    });
  });

  group('Main-window DropOverlay & AestheticyApp integration', () {
    Future<void> pumpApp(
      WidgetTester tester, {
      required FakeFileDropService fakeDrop,
      required SqliteLibraryRepository repo,
      required ScanService scanService,
      required SettingsStore settingsStore,
      required PlaybackController playback,
      required FakeAudioEngine engine,
      required MiniPlayerController miniController,
      required OpenFilesHandler openFilesHandler,
    }) async {
      final artistStore = ArtistNameStore(directory: tempDir);
      final eqStore = EqStore(directory: tempDir);
      final eqController = EqController(engine: engine, store: eqStore);
      final sessionStore = SessionStore(directory: tempDir);
      final offsetStore = LyricsOffsetStore(directory: tempDir);
      final lyricsController = LyricsController(
        playbackController: playback,
        repository: LyricsRepository(),
        settingsStore: settingsStore,
        offsetStore: offsetStore,
      );
      final userCollections = UserCollections(repository: repo);
      await userCollections.init();

      addTearDown(() async {
        userCollections.dispose();
        lyricsController.dispose();
        offsetStore.dispose();
        sessionStore.dispose();
        eqController.dispose();
        eqStore.dispose();
        artistStore.dispose();
      });

      await tester.pumpWidget(
        AestheticyApp(
          engine: engine,
          controller: playback,
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
          glassController: GlassController(),
          artistNameStore: artistStore,
          eqController: eqController,
          userCollections: userCollections,
          sessionStore: sessionStore,
          lyricsController: lyricsController,
          miniPlayerController: miniController,
          openFilesHandler: openFilesHandler,
          fileDropService: fakeDrop,
          introEnabled: false,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        'shows Drop to play overlay without BackdropFilter, debounces exit 100ms, respects reduceMotion, and disables in mini player',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = SqliteLibraryRepository.inMemory();
      final scanService = ScanService(repository: repo);
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(language: 'en', reduceMotion: false),
      );
      await settingsStore.init();
      final windowService = FakeWindowService();
      final miniController = MiniPlayerController(
        windowService: windowService,
        settingsStore: settingsStore,
      );
      final fakeDrop = FakeFileDropService();
      final openHandler = _SpyOpenFilesHandler(
        repository: repo,
        controller: playback,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        await fakeDrop.dispose();
        miniController.dispose();
        await windowService.dispose();
        scanService.dispose();
        await playback.dispose();
        await engine.dispose();
        await repo.close();
      });

      await pumpApp(
        tester,
        fakeDrop: fakeDrop,
        repo: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        playback: playback,
        engine: engine,
        miniController: miniController,
        openFilesHandler: openHandler,
      );

      expect(fakeDrop.isInitialized, isTrue);
      expect(fakeDrop.isEnabled, isTrue);
      expect(find.text('Drop to play'), findsNothing);

      // Drag enter shows calm overlay without adding any BackdropFilter.
      fakeDrop.emitEntered();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expect(find.text('Drop to play'), findsOneWidget);
      final overlayFinder = find.byKey(const Key('drop_overlay'));
      expect(overlayFinder, findsOneWidget);
      expect(
        find.descendant(
          of: overlayFinder,
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // Exit followed quickly by re-enter within 100 ms does NOT flicker off.
      fakeDrop.emitExited();
      await tester.pump(const Duration(milliseconds: 60));
      fakeDrop.emitEntered();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('Drop to play'), findsOneWidget);

      // Exit without re-enter hides after 100 ms + animation.
      fakeDrop.emitExited();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('Drop to play'), findsNothing);

      // reduceMotion uses zero animation duration and Arabic RTL label.
      settingsStore.update((s) => s.copyWith(language: 'ar', reduceMotion: true));
      await tester.pump();
      fakeDrop.emitEntered();
      await tester.pump();
      expect(find.text('أفلت للتشغيل'), findsOneWidget);
      final animatedOpacity =
          tester.widget<AnimatedOpacity>(find.byKey(const Key('drop_overlay')));
      expect(animatedOpacity.duration, Duration.zero);

      // Switching to mini player disables FileDropService and hides overlay.
      await miniController.enter();
      await tester.pumpAndSettle();
      expect(fakeDrop.isEnabled, isFalse);
      expect(find.text('أفلت للتشغيل'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      settingsStore.dispose();
    });

    testWidgets(
        'folder confirm dialog Add/Cancel, file drop openPaths coalescing, and nothing-usable SnackBar work end-to-end',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = SqliteLibraryRepository.inMemory();
      final scanService = ScanService(repository: repo);
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          language: 'en',
          openFilesBehavior: 'addToQueue',
        ),
      );
      await settingsStore.init();
      final windowService = FakeWindowService();
      final miniController = MiniPlayerController(
        windowService: windowService,
        settingsStore: settingsStore,
      );
      final fakeDrop = FakeFileDropService();
      final spyHandler = _SpyOpenFilesHandler(
        repository: repo,
        controller: playback,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        await fakeDrop.dispose();
        miniController.dispose();
        await windowService.dispose();
        scanService.dispose();
        await playback.dispose();
        await engine.dispose();
        await repo.close();
      });

      await pumpApp(
        tester,
        fakeDrop: fakeDrop,
        repo: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        playback: playback,
        engine: engine,
        miniController: miniController,
        openFilesHandler: spyHandler,
      );

      // 1. Nothing usable -> calm non-blocking SnackBar.
      final txtFile = File(p.join(tempDir.path, 'ignore.txt'))
        ..writeAsStringSync('x');
      fakeDrop.emitDropped([txtFile.path]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('drop_nothing_usable_snackbar')), findsOneWidget);

      // 2. Drop audio files -> coalesced single openPaths call.
      final a1 = File(p.join(tempDir.path, 's1.mp3'))..writeAsBytesSync(const []);
      final a2 = File(p.join(tempDir.path, 's2.mp3'))..writeAsBytesSync(const []);
      fakeDrop.emitDropped([a1.path, a2.path, a1.path]);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(spyHandler.openCalls, hasLength(1));
      expect(playback.queue.length, equals(2));

      // 3. Drop two folders -> sequential confirm dialogs (Cancel first, Add second).
      final f1 = Directory(p.join(tempDir.path, 'SkipFolder'))..createSync();
      final f2 = Directory(p.join(tempDir.path, 'KeepFolder'))..createSync();
      fakeDrop.emitDropped([f1.path, f2.path]);
      await tester.pumpAndSettle();

      expect(find.text('Add SkipFolder to your library?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('drop_folder_confirm_cancel')));
      await tester.pumpAndSettle();

      expect(find.text('Add KeepFolder to your library?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('drop_folder_confirm_add')));
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && (scanService.isScanning || (await repo.listFolders()).isEmpty); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();

      final savedFolders = await repo.listFolders();
      expect(savedFolders.map((f) => f.path).toList(), equals([f2.path]));

      await tester.pumpWidget(const SizedBox());
      settingsStore.dispose();
    });
  });
}
