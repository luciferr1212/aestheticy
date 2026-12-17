import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/app/app_bootstrap.dart';
import 'package:aestheticy/app/window_lifecycle.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/features/integration/app_shutdown.dart';
import 'package:aestheticy/features/integration/tray_window_controller.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/main.dart' as app_main;
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/platform/single_instance_service.dart';
import 'package:aestheticy/platform/tray_service.dart';
import 'package:aestheticy/platform/window_service.dart';
import 'package:aestheticy/ui/gallery/design_gallery_screen.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/mini_player/mini_player_controller.dart';
import 'package:aestheticy/ui/mini_player/mini_player_view.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

import '../library/fake_library_repository.dart';

class _RecordingSingleInstance implements SingleInstanceService {
  final List<String>? log;
  final StreamController<List<String>> _ctrl =
      StreamController<List<String>>.broadcast();
  bool disposed = false;

  _RecordingSingleInstance({this.log});

  bool get isPrimary => !disposed;

  @override
  Stream<List<String>> get incomingArgs => _ctrl.stream;

  @override
  Future<SingleInstanceAcquireResult> acquireOrForward(List<String> args) async {
    log?.add('singleInstance.acquire');
    return const SingleInstancePrimary(port: 12345);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    log?.add('singleInstance.dispose');
    if (!_ctrl.isClosed) {
      await _ctrl.close();
    }
  }
}

class _OrderedAudioEngine extends FakeAudioEngine {
  final List<String> log;
  final Completer<void>? hangOnDispose;

  _OrderedAudioEngine(
    this.log, {
    this.hangOnDispose,
  });

  @override
  Future<void> pause() async {
    log.add('engine.pause');
    await super.pause();
  }

  @override
  Future<void> dispose() async {
    log.add('engine.dispose');
    if (hangOnDispose != null) {
      await hangOnDispose!.future;
    }
    await super.dispose();
  }
}

class _OrderedPlaybackController extends PlaybackController {
  final List<String> log;

  _OrderedPlaybackController(
    this.log, {
    required super.engine,
    required super.queue,
  });

  @override
  Future<void> pause() async {
    log.add('controller.pause');
    await super.pause();
  }

  @override
  Future<void> dispose() async {
    log.add('controller.dispose');
    await super.dispose();
  }
}

class _OrderedPlayRecorder extends PlayRecorder {
  final List<String> log;

  _OrderedPlayRecorder(
    this.log, {
    required super.controller,
    required super.repository,
  });

  @override
  Future<void> dispose() async {
    log.add('playRecorder.dispose');
    await super.dispose();
  }
}

class _OrderedSessionSaver extends SessionSaver {
  final List<String> log;

  _OrderedSessionSaver(
    this.log, {
    required super.controller,
    required super.sessionStore,
    required super.settingsStore,
  });

  @override
  void saveSnapshotSync() {
    log.add('sessionSaver.saveSnapshotSync');
    super.saveSnapshotSync();
  }

  @override
  Future<void> dispose() async {
    log.add('sessionSaver.dispose');
    await super.dispose();
  }
}

class _OrderedRepository extends FakeLibraryRepository {
  final List<String> log;
  final bool throwOnClose;

  _OrderedRepository(this.log, {this.throwOnClose = false});

  @override
  Future<void> close() async {
    log.add('repository.close');
    if (throwOnClose) {
      throw StateError('Simulated repo close failure');
    }
    await super.close();
  }
}

class _OrderedLogger extends AppLogger {
  final List<String> log;

  _OrderedLogger(this.log) : super(customSink: StringBuffer());

  @override
  Future<void> flush() async {
    log.add('logger.flush');
    await super.flush();
  }
}

class _ReadOnlyFakeRepo extends FakeLibraryRepository {
  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.safeReadOnly;

  @override
  Future<void> setFavorite(String path, bool value) async {
    throw const UserDataReadOnlyException('setFavorite');
  }
}

class _SpyScanService extends ScanService {
  int rescanAllCount = 0;

  _SpyScanService({required super.repository});

  @override
  Future<void> rescanAll({bool forceReindex = false}) async {
    rescanAllCount++;
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('aestheticy_fix5_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('C1 — Startup Failure & Fatal Screen', () {
    test('unexpected StateError in bootstrap shows StartupFatalErrorApp and releases single-instance lock', () async {
      final singleInstance = _RecordingSingleInstance();
      Widget? launchedWidget;
      int? exitCode;

      await app_main.runAestheticyEntry(
        const [],
        ensureBinding: false,
        initLogger: false,
        createSingleInstance: () => singleInstance,
        bootstrap: ({required launchArgs, required singleInstanceService}) async {
          throw StateError('Simulated fatal settings failure');
        },
        appRunner: (w) => launchedWidget = w,
        exitProcess: (code) => exitCode = code,
      );

      expect(singleInstance.disposed, isTrue);
      expect(launchedWidget, isA<app_main.StartupFatalErrorApp>());
      final fatalApp = launchedWidget! as app_main.StartupFatalErrorApp;
      expect(fatalApp.error, contains('Simulated fatal settings failure'));
      expect(exitCode, isNull);

      // Invoking Close callback exits with code 1.
      fatalApp.onClose!();
      expect(exitCode, equals(1));
    });

    test('existing Audio and Library bootstrap failure screens remain unchanged', () async {
      final singleAudio = _RecordingSingleInstance();
      Widget? audioWidget;
      await app_main.runAestheticyEntry(
        const [],
        ensureBinding: false,
        initLogger: false,
        createSingleInstance: () => singleAudio,
        bootstrap: ({required launchArgs, required singleInstanceService}) async =>
            AppBootstrapAudioFailure(StateError('audio'), StackTrace.current),
        appRunner: (w) => audioWidget = w,
        exitProcess: (_) {},
      );
      expect(singleAudio.disposed, isTrue);
      expect(audioWidget, isA<app_main.AudioInitErrorApp>());

      final singleLib = _RecordingSingleInstance();
      Widget? libWidget;
      await app_main.runAestheticyEntry(
        const [],
        ensureBinding: false,
        initLogger: false,
        createSingleInstance: () => singleLib,
        bootstrap: ({required launchArgs, required singleInstanceService}) async =>
            AppBootstrapLibraryFailure(StateError('lib'), StackTrace.current),
        appRunner: (w) => libWidget = w,
        exitProcess: (_) {},
      );
      expect(singleLib.disposed, isTrue);
      expect(libWidget, isA<app_main.LibraryInitErrorApp>());
    });

    testWidgets('StartupFatalErrorApp localizes EN, AR, and bilingual fallback with Copy & Close buttons', (tester) async {
      var closed = false;
      await tester.pumpWidget(
        app_main.StartupFatalErrorApp(
          error: 'Fatal boom',
          languageCode: 'ar',
          onClose: () => closed = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.t('startup.fatalTitle', language: 'ar')), findsOneWidget);
      expect(find.byKey(const Key('startup_fatal_copy_button')), findsOneWidget);
      expect(find.byKey(const Key('startup_fatal_close_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('startup_fatal_close_button')));
      await tester.pump();
      expect(closed, isTrue);

      // Unknown locale falls back to bilingual EN — AR text.
      await tester.pumpWidget(
        const app_main.StartupFatalErrorApp(
          error: 'Fatal boom',
          languageCode: 'xx',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          '${AppStrings.t('startup.fatalTitle', language: 'en')} — ${AppStrings.t('startup.fatalTitle', language: 'ar')}',
        ),
        findsOneWidget,
      );
    });
  });

  group('C2 — Complete Ordered Shutdown', () {
    test('executes final teardown steps in exact documented order and is idempotent', () async {
      final log = <String>[];
      final engine = _OrderedAudioEngine(log);
      await engine.init();
      final controller = _OrderedPlaybackController(
        log,
        engine: engine,
        queue: PlaybackQueue(),
      );
      await controller.init();
      final repo = _OrderedRepository(log);
      final settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      final sessionStore = SessionStore(directory: tempDir);
      await sessionStore.init();
      final playRecorder = _OrderedPlayRecorder(
        log,
        controller: controller,
        repository: repo,
      );
      final sessionSaver = _OrderedSessionSaver(
        log,
        controller: controller,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
      );
      final singleInstance = _RecordingSingleInstance(log: log);
      final logger = _OrderedLogger(log);

      final coordinator = AppShutdownCoordinator(
        playbackController: controller,
        playRecorder: playRecorder,
        sessionSaver: sessionSaver,
        audioEngine: engine,
        repository: repo,
        singleInstanceService: singleInstance,
        settingsStore: settingsStore,
        logger: logger,
      );

      await coordinator.shutdown();
      final afterFirst = List<String>.from(log);

      // Verify exact strict ordering of final teardown steps.
      final idxControllerDispose = afterFirst.indexOf('controller.dispose');
      final idxPlayRecorder = afterFirst.indexOf('playRecorder.dispose');
      final idxSessionSaver = afterFirst.indexOf('sessionSaver.dispose');
      final idxEngineDispose = afterFirst.indexOf('engine.dispose');
      final idxRepoClose = afterFirst.indexOf('repository.close');
      final idxSingleInstance = afterFirst.indexOf('singleInstance.dispose');
      final idxLoggerFlush = afterFirst.indexOf('logger.flush');

      expect(idxControllerDispose, greaterThanOrEqualTo(0));
      expect(idxPlayRecorder, greaterThan(idxControllerDispose));
      expect(idxSessionSaver, greaterThan(idxPlayRecorder));
      expect(idxEngineDispose, greaterThan(idxSessionSaver));
      expect(idxRepoClose, greaterThan(idxEngineDispose));
      expect(idxSingleInstance, greaterThan(idxRepoClose));
      expect(idxLoggerFlush, greaterThan(idxSingleInstance));

      // Second shutdown() call is idempotent (no steps re-run).
      await coordinator.shutdown();
      expect(log, equals(afterFirst));

      sessionStore.dispose();
      settingsStore.dispose();
    });

    test('a throwing or hanging step does not block later shutdown steps', () async {
      final log = <String>[];
      final hangCompleter = Completer<void>();
      final engine = _OrderedAudioEngine(log, hangOnDispose: hangCompleter);
      await engine.init();
      final controller = _OrderedPlaybackController(
        log,
        engine: engine,
        queue: PlaybackQueue(),
      );
      await controller.init();
      final repo = _OrderedRepository(log, throwOnClose: true);
      final singleInstance = _RecordingSingleInstance(log: log);
      final logger = _OrderedLogger(log);

      final coordinator = AppShutdownCoordinator(
        playbackController: controller,
        audioEngine: engine,
        repository: repo,
        singleInstanceService: singleInstance,
        logger: logger,
        stepTimeout: const Duration(milliseconds: 25),
      );

      await coordinator.shutdown();

      // Even though engine.dispose hung and repository.close threw,
      // singleInstance.dispose and logger.flush MUST still run.
      expect(log, contains('controller.dispose'));
      expect(log, contains('engine.dispose'));
      expect(log, contains('repository.close'));
      expect(log, contains('singleInstance.dispose'));
      expect(log, contains('logger.flush'));
      expect(coordinator.hasShutdown, isTrue);

      hangCompleter.complete();
    });
  });

  group('C4 — Tray Click Restores Minimized Window', () {
    test('tray icon click when window is visible and minimized restores and focuses instead of hiding', () async {
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(closeBehavior: 'tray'),
      );
      await settingsStore.init();
      final windowService = FakeWindowService();
      final trayService = FakeTrayService();
      final shutdown = AppShutdownCoordinator(settingsStore: settingsStore);

      final trayController = TrayWindowController(
        windowService: windowService,
        trayService: trayService,
        playbackController: controller,
        settingsStore: settingsStore,
        shutdownCoordinator: shutdown,
      );
      await trayController.init();

      // Simulate user minimizing the visible window via taskbar button.
      await windowService.minimize();
      expect(trayController.isWindowVisible, isTrue);
      expect(await windowService.isMinimized(), isTrue);
      windowService.calls.clear();

      // Tray click must restore + show + focus, NOT hide.
      await trayController.handleTrayEvent(
        const TrayEvent.iconClicked(),
      );
      expect(windowService.calls, containsAllInOrder(['restore', 'show', 'focus']));
      expect(windowService.calls, isNot(contains('hide')));
      expect(windowService.isVisible, isTrue);
      expect(await windowService.isMinimized(), isFalse);

      // Clicking tray again while visible and NOT minimized hides the window.
      windowService.calls.clear();
      await trayController.handleTrayEvent(
        const TrayEvent.iconClicked(),
      );
      expect(windowService.calls, contains('hide'));
      expect(windowService.calls, isNot(contains('restore')));
      expect(windowService.isVisible, isFalse);

      await trayController.dispose();
      settingsStore.dispose();
      await controller.dispose();
      await engine.dispose();
      await trayService.dispose();
      await windowService.dispose();
    });
  });

  group('C3 — Mini-Mode Close Order (Hide Before Restore)', () {
    test('closing from mini mode hides window BEFORE restoring normal frame and restores exactly once', () async {
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(closeBehavior: 'tray'),
      );
      await settingsStore.init();
      final windowService = FakeWindowService()
        ..currentGeometry = const WindowGeometry(
          position: Offset(100, 100),
          size: Size(1280, 800),
          isMaximized: true,
          isFullScreen: false,
        );
      final trayService = FakeTrayService();
      final shutdown = AppShutdownCoordinator(settingsStore: settingsStore);
      final trayController = TrayWindowController(
        windowService: windowService,
        trayService: trayService,
        playbackController: controller,
        settingsStore: settingsStore,
        shutdownCoordinator: shutdown,
      );
      await trayController.init();
      final miniController = MiniPlayerController(
        windowService: windowService,
        settingsStore: settingsStore,
      );
      final lifecycle = WindowLifecycleCoordinator(
        miniPlayerController: miniController,
        playbackController: controller,
        settingsStore: settingsStore,
        shutdownCoordinator: shutdown,
        trayWindowController: trayController,
        trayService: trayService,
        isMounted: () => true,
      );
      lifecycle.attach();

      await miniController.enter();
      expect(miniController.isMini, isTrue);
      windowService.calls.clear();

      // Close from mini mode via handleExitRequested.
      final response = await lifecycle.handleExitRequested();
      expect(response, equals(AppExitResponse.cancel));
      expect(miniController.isMini, isFalse);

      // Hide must happen BEFORE setFrameless(false), applyGeometry, and maximize.
      final idxHide = windowService.calls.indexOf('hide');
      final idxFramelessFalse = windowService.calls.indexOf('setFrameless(false)');
      final idxApplyGeo = windowService.calls.indexWhere(
        (c) => c.startsWith('applyGeometry('),
      );
      final idxMaximize = windowService.calls.indexOf('maximize');

      expect(idxHide, greaterThanOrEqualTo(0));
      expect(idxFramelessFalse, greaterThan(idxHide));
      expect(idxApplyGeo, greaterThan(idxHide));
      expect(idxMaximize, greaterThan(idxHide));

      // Exactly one restore (calling restoreFrameForClose again is a no-op).
      expect(
        windowService.calls.where((c) => c == 'setFrameless(false)').length,
        equals(1),
      );
      await miniController.restoreFrameForClose();
      expect(
        windowService.calls.where((c) => c == 'setFrameless(false)').length,
        equals(1),
      );

      lifecycle.dispose();
      miniController.dispose();
      await trayController.dispose();
      settingsStore.dispose();
      await controller.dispose();
      await engine.dispose();
      await trayService.dispose();
      await windowService.dispose();
    });
  });

  group('C6 — Mini Mode Round-Trip Shell Lifecycle', () {
    testWidgets('round-trip normal -> mini -> normal preserves read-only notices and runs startup report only once', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final engine = FakeAudioEngine();
      await engine.init();
      final repo = _ReadOnlyFakeRepo();
      final scanService = _SpyScanService(repository: repo);
      final userCollections = UserCollections(repository: repo);
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(showIntro: false),
      );
      await settingsStore.init();
      final windowService = FakeWindowService();
      final miniController = MiniPlayerController(
        windowService: windowService,
        settingsStore: settingsStore,
      );
      const startupReport = DatabaseStartupReport(
        accessMode: UserDataAccessMode.safeReadOnly,
        libraryRecreatedAfterCorruption: true,
      );

      await tester.pumpWidget(
        app_main.AestheticyApp(
          engine: engine,
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
          userCollections: userCollections,
          windowService: windowService,
          miniPlayerController: miniController,
          startupReport: startupReport,
          introEnabled: false,
        ),
      );
      await tester.pumpAndSettle();

      // Startup report triggered rescanAll exactly once on initial mount.
      expect(scanService.rescanAllCount, equals(1));
      // Let initial startup SnackBar expire before round-tripping.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Enter mini mode -> AppShell unmounts and clears its callback.
      await miniController.enter();
      await tester.pumpAndSettle();
      expect(find.byType(MiniPlayerView), findsOneWidget);

      // Return to normal mode -> AppShell remounts.
      await miniController.exit();
      await tester.pumpAndSettle();

      // Startup report MUST NOT re-run rescanAll on return from mini mode.
      expect(scanService.rescanAllCount, equals(1));

      // Safe read-only notice callback MUST still be live after round-trip.
      await userCollections.toggleFavorite(r'D:\Music\song.mp3');
      await tester.pumpAndSettle();
      final expectedKey =
          const UserDataReadOnlyException('setFavorite').messageKey;
      expect(
        find.text(AppStrings.t(expectedKey, language: 'en')),
        findsOneWidget,
      );

      miniController.dispose();
      settingsStore.dispose();
      scanService.dispose();
      await engine.dispose();
      await windowService.dispose();
    });
  });

  group('C12 — Mini-Player & Modal Shortcut Guards', () {
    testWidgets('Ctrl+M exits mini mode, Ctrl+Shift+G is ignored in mini mode, and modal dialog blocks Ctrl+M/F11/Ctrl+Shift+G', (tester) async {
      final engine = FakeAudioEngine();
      await engine.init();
      final repo = FakeLibraryRepository();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(showIntro: false),
      );
      await settingsStore.init();
      final windowService = FakeWindowService();
      final miniController = MiniPlayerController(
        windowService: windowService,
        settingsStore: settingsStore,
      );

      await tester.pumpWidget(
        app_main.AestheticyApp(
          engine: engine,
          repository: repo,
          settingsStore: settingsStore,
          windowService: windowService,
          miniPlayerController: miniController,
          introEnabled: false,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open a modal dialog -> Ctrl+M, F11, and Ctrl+Shift+G must all be ignored.
      final appCtx = tester.element(find.byType(Scaffold).first);
      unawaited(
        showDialog<void>(
          context: appCtx,
          builder: (_) => const AlertDialog(content: Text('Modal Open')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Modal Open'), findsOneWidget);

      // Try Ctrl+M while modal is open -> must NOT enter mini mode.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(miniController.isMini, isFalse);

      // Try F11 while modal is open -> must NOT enter full screen.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.f11);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.f11);
      await tester.pumpAndSettle();
      expect(windowService.currentGeometry.isFullScreen, isFalse);

      // Try Ctrl+Shift+G while modal is open -> must NOT open DesignGalleryScreen.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(DesignGalleryScreen), findsNothing);

      // Close modal dialog.
      Navigator.of(appCtx).pop();
      await tester.pumpAndSettle();

      // 2. Enter mini mode.
      await miniController.enter();
      await tester.pumpAndSettle();
      expect(miniController.isMini, isTrue);

      // Ctrl+Shift+G in mini mode -> must be ignored.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(DesignGalleryScreen), findsNothing);

      // 3. Ctrl+M in mini mode -> must exit mini mode (toggle).
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(miniController.isMini, isFalse);

      miniController.dispose();
      settingsStore.dispose();
      await engine.dispose();
      await windowService.dispose();
    });
  });
}
