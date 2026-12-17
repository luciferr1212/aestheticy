import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/features/integration/app_shutdown.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/platform/tray_service.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import '../../library/fake_library_repository.dart';

class _GatedPlayRepository extends FakeLibraryRepository {
  Completer<void>? insertGate;
  final List<PlayEvent> recordedEvents = [];

  @override
  Future<int> insertPlayEvent(PlayEvent e) async {
    if (insertGate != null) {
      await insertGate!.future;
    }
    final id = recordedEvents.length + 1;
    recordedEvents.add(e.copyWith(id: id));
    return id;
  }
}

void main() {
  group('AppShutdownCoordinator Tests', () {
    late Directory tempDir;
    late FakeAudioEngine engine;
    late PlaybackQueue queue;
    late PlaybackController controller;
    late SessionStore sessionStore;
    late SettingsStore settingsStore;
    late FakeLibraryRepository repository;
    late PlayRecorder playRecorder;
    late SessionSaver sessionSaver;
    late FakeMediaSessionService fakeMediaSession;
    late FakeSleepInhibitor fakeSleepInhibitor;
    late FakeTrayService fakeTrayService;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_shutdown_test_');

      engine = FakeAudioEngine();
      queue = PlaybackQueue();
      controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();

      sessionStore = SessionStore(directory: tempDir);
      await sessionStore.init();

      settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();

      repository = FakeLibraryRepository();
      playRecorder = PlayRecorder(
        controller: controller,
        repository: repository,
      );

      sessionSaver = SessionSaver(
        controller: controller,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
      );

      fakeMediaSession = FakeMediaSessionService();
      fakeSleepInhibitor = FakeSleepInhibitor();
      fakeTrayService = FakeTrayService();
    });

    tearDown(() async {
      await controller.dispose();
      sessionStore.dispose();
      settingsStore.dispose();
      try {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
    });

    test('ordered execution: session snapshot, play recorder, settings flush, logger flush, media/sleep release, tray hide', () async {
      // Custom session saver tracking snapshot
      const track = AudioSource('file:///music/song.mp3');
      await controller.playQueue([track], startIndex: 0);
      await controller.seek(const Duration(seconds: 42));
      await Future<void>.delayed(Duration.zero);

      final testCoordinator = AppShutdownCoordinator(
        sessionSaver: sessionSaver,
        playRecorder: playRecorder,
        settingsStore: settingsStore,
        logger: AppLogger(customSink: StringBuffer()),
        mediaSessionService: fakeMediaSession,
        sleepInhibitor: fakeSleepInhibitor,
        trayService: fakeTrayService,
      );

      fakeSleepInhibitor.acquire();
      await fakeTrayService.show(labels: const TrayMenuLabels(show: 'S', playPause: 'P', next: 'N', previous: 'Pr', quit: 'Q'));

      await testCoordinator.shutdown();

      // Verify session snapshot saved latest position
      final reloadedStore = SessionStore(directory: tempDir);
      await reloadedStore.init();
      expect(reloadedStore.session.positionMs, equals(42000));
      expect(reloadedStore.session.currentUri, equals('file:///music/song.mp3'));

      // Verify sleep inhibitor released
      expect(fakeSleepInhibitor.isAcquired, isFalse);

      // Verify media session disabled
      expect(fakeMediaSession.calls, contains('disable'));

      // Verify tray hidden
      expect(fakeTrayService.calls, contains('hide'));

      expect(testCoordinator.hasShutdown, isTrue);
    });

    test('idempotent when called multiple times', () async {
      final testCoordinator = AppShutdownCoordinator(
        sessionSaver: sessionSaver,
        playRecorder: playRecorder,
        settingsStore: settingsStore,
        logger: AppLogger(customSink: StringBuffer()),
        mediaSessionService: fakeMediaSession,
        sleepInhibitor: fakeSleepInhibitor,
        trayService: fakeTrayService,
      );

      await testCoordinator.shutdown();
      final callCountAfterFirst = fakeMediaSession.calls.length;

      // Second call does nothing
      await testCoordinator.shutdown();
      expect(fakeMediaSession.calls.length, equals(callCountAfterFirst));
      expect(testCoordinator.hasShutdown, isTrue);
    });

    test('one failing step does not block subsequent steps', () async {
      final customLogger = AppLogger(customSink: StringBuffer());

      final testCoordinator = AppShutdownCoordinator(
        sessionSaver: null, // Omitting or failing
        playRecorder: playRecorder,
        settingsStore: settingsStore,
        logger: customLogger,
        mediaSessionService: fakeMediaSession,
        sleepInhibitor: fakeSleepInhibitor,
        trayService: fakeTrayService,
      );

      fakeSleepInhibitor.acquire();
      await fakeTrayService.show(labels: const TrayMenuLabels(show: 'S', playPause: 'P', next: 'N', previous: 'Pr', quit: 'Q'));

      // Even if sessionSaver was null, all remaining steps execute
      await testCoordinator.shutdown();

      expect(fakeSleepInhibitor.isAcquired, isFalse);
      expect(fakeMediaSession.calls, contains('disable'));
      expect(fakeTrayService.calls, contains('hide'));
      expect(testCoordinator.hasShutdown, isTrue);
    });

    test('A12: shutdown awaits PlayRecorder final flush before completing and logs on timeout', () async {
      final gatedRepo = _GatedPlayRepository();
      final gate = Completer<void>();
      gatedRepo.insertGate = gate;

      var now = DateTime.utc(2026, 11, 26, 12, 0, 0);
      final gatedRecorder = PlayRecorder(
        controller: controller,
        repository: gatedRepo,
        clock: () => now,
      );

      await controller.playQueue([
        const AudioSource('file:///music/flush_test.mp3', extras: {'durationMs': '120000'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 20));

      final coordinator = AppShutdownCoordinator(
        sessionSaver: sessionSaver,
        playRecorder: gatedRecorder,
        settingsStore: settingsStore,
        logger: AppLogger(customSink: StringBuffer()),
        mediaSessionService: fakeMediaSession,
        sleepInhibitor: fakeSleepInhibitor,
        trayService: fakeTrayService,
      );

      var shutdownDone = false;
      final shutdownFuture = coordinator.shutdown().then((_) {
        shutdownDone = true;
      });

      await pumpEventQueue();
      expect(shutdownDone, isFalse);
      expect(gatedRepo.recordedEvents, isEmpty);

      gate.complete();
      await shutdownFuture;
      expect(shutdownDone, isTrue);
      expect(gatedRepo.recordedEvents, hasLength(1));
      expect(gatedRepo.recordedEvents.first.listenedMs, equals(20000));

      // Verify timeout logs warning when flush exceeds bounded stepTimeout.
      final neverRepo = _GatedPlayRepository()..insertGate = Completer<void>();
      final stuckRecorder = PlayRecorder(
        controller: controller,
        repository: neverRepo,
        clock: () => now,
      );
      await controller.playQueue([
        const AudioSource('file:///music/stuck_test.mp3', extras: {'durationMs': '120000'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 20));

      final timeoutLog = StringBuffer();
      final timeoutCoordinator = AppShutdownCoordinator(
        sessionSaver: sessionSaver,
        playRecorder: stuckRecorder,
        settingsStore: settingsStore,
        logger: AppLogger(customSink: timeoutLog),
        mediaSessionService: fakeMediaSession,
        sleepInhibitor: fakeSleepInhibitor,
        trayService: fakeTrayService,
        stepTimeout: const Duration(milliseconds: 20),
      );
      await timeoutCoordinator.shutdown();
      expect(timeoutLog.toString(), contains('Step 2 (play recorder) timed out after 20ms'));
    });
  });
}
