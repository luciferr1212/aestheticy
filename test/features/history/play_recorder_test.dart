import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';

class _FakeHistoryRepository extends Fake implements LibraryRepository {
  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;
  final List<PlayEvent> events = [];
  bool shouldThrow = false;
  int insertCalls = 0;
  int updateCalls = 0;
  int heartbeatUpdateCalls = 0;
  int failNextInserts = 0;
  int returnInvalidIdCount = 0;
  Completer<void>? insertGate;
  Completer<void>? updateGate;

  @override
  Future<int> insertPlayEvent(PlayEvent e) async {
    insertCalls++;
    if (insertGate != null) {
      await insertGate!.future;
    }
    if (shouldThrow) throw Exception('Simulated DB failure');
    if (failNextInserts > 0) {
      failNextInserts--;
      throw Exception('Transient insert failure');
    }
    if (returnInvalidIdCount > 0) {
      returnInvalidIdCount--;
      return -1;
    }
    final id = events.length + 1;
    events.add(e.copyWith(id: id));
    return id;
  }

  @override
  Future<void> updatePlayEvent(
    int id, {
    required int listenedMs,
    required bool counted,
    required bool completed,
    String? endedReason,
  }) async {
    updateCalls++;
    if (updateGate != null) {
      await updateGate!.future;
    }
    if (shouldThrow) throw Exception('Simulated DB failure');
    final index = events.indexWhere((e) => e.id == id);
    if (index != -1) {
      events[index] = events[index].copyWith(
        listenedMs: listenedMs,
        counted: counted,
        completed: completed,
        endedReason: endedReason ?? events[index].endedReason,
      );
    }
  }

  @override
  Future<void> updatePlayEventHeartbeat(int id, int listenedMs) async {
    heartbeatUpdateCalls++;
    if (shouldThrow) throw Exception('Simulated DB failure');
    final index = events.indexWhere((e) => e.id == id);
    if (index != -1) {
      events[index] = events[index].copyWith(listenedMs: listenedMs);
    }
  }

  @override
  Future<String?> resolveTrackUid(String path) async => null;

  @override
  Future<int> playEventCount({bool countedOnly = false}) async {
    if (countedOnly) {
      return events.where((e) => e.counted).length;
    }
    return events.length;
  }

  @override
  Future<List<PlayEvent>> recentPlayEvents({int limit = 50}) async {
    return List.from(events.reversed.take(limit));
  }
}

void main() {
  group('PlayRecorder Unit Tests', () {
    late FakeAudioEngine engine;
    late PlaybackQueue queue;
    late PlaybackController controller;
    late _FakeHistoryRepository repo;
    late DateTime currentTime;

    DateTime testClock() => currentTime;

    setUp(() async {
      currentTime = DateTime.utc(2026, 11, 5, 20, 0, 0);
      engine = FakeAudioEngine();
      queue = PlaybackQueue();
      controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      repo = _FakeHistoryRepository();
    });

    tearDown(() async {
      await controller.dispose();
      await engine.dispose();
    });

    AudioSource createTrack(String name, int durationSeconds) {
      return AudioSource(
        '/music/$name.mp3',
        extras: {
          'title': name,
          'artist': 'Artist $name',
          'album': 'Album $name',
          'albumArtist': 'Artist $name',
          'durationMs': (durationSeconds * 1000).toString(),
        },
      );
    }

    test('Counted at exactly the threshold, not counted below it', () async {
      // 100s track -> threshold is 50% = 50s (50,000 ms)
      final track = createTrack('track100', 100);
      engine.fakeDuration = const Duration(seconds: 100);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);
      expect(recorder.isCurrentCounted, isFalse);
      expect(repo.events, isEmpty);

      // Advance clock by 49 seconds (below threshold)
      currentTime = currentTime.add(const Duration(seconds: 49));
      recorder.checkThreshold();
      expect(recorder.isCurrentCounted, isFalse);
      expect(repo.events, isEmpty);

      // Advance clock by 1 second (reaching exactly 50s)
      currentTime = currentTime.add(const Duration(seconds: 1));
      recorder.checkThreshold();
      expect(recorder.isCurrentCounted, isTrue);
      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isTrue);
      expect(repo.events.first.completed, isFalse);
      expect(repo.events.first.listenedMs, equals(50000));

      await recorder.dispose();
    });

    test('30 second minimum rule: tracks under 30s are never counted', () async {
      // 28s track -> < 30s minimum -> never counted
      final track = createTrack('track28', 28);
      engine.fakeDuration = const Duration(seconds: 28);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Played for the full 28 seconds
      currentTime = currentTime.add(const Duration(seconds: 28));
      recorder.checkThreshold();
      expect(recorder.isCurrentCounted, isFalse);
      expect(repo.events, isEmpty);

      // Natural track completion
      engine.simulateCompletion();
      await Future<void>.delayed(Duration.zero);

      // Ends session: since 28s >= 5s, creates a row with counted: false, completed: true
      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isFalse);
      expect(repo.events.first.completed, isTrue);
      expect(repo.events.first.listenedMs, equals(28000));

      await recorder.dispose();
    });

    test('240 second cap for long tracks', () async {
      // 600s track (10 mins) -> 50% is 300s, but cap is 240s
      final track = createTrack('longTrack', 600);
      engine.fakeDuration = const Duration(seconds: 600);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // At 239s -> not counted
      currentTime = currentTime.add(const Duration(seconds: 239));
      recorder.checkThreshold();
      expect(recorder.isCurrentCounted, isFalse);

      // At 240s -> counted!
      currentTime = currentTime.add(const Duration(seconds: 1));
      recorder.checkThreshold();
      expect(recorder.isCurrentCounted, isTrue);
      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isTrue);

      await recorder.dispose();
    });

    test('Pause does not add time and seeking does not add time', () async {
      // 100s track (threshold 50s)
      final track = createTrack('pauseTrack', 100);
      engine.fakeDuration = const Duration(seconds: 100);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Play for 20 seconds
      currentTime = currentTime.add(const Duration(seconds: 20));
      await controller.pause();
      await Future<void>.delayed(Duration.zero);
      expect(recorder.currentListenedMs, equals(20000));

      // Advance clock by 300 seconds while paused
      currentTime = currentTime.add(const Duration(seconds: 300));
      recorder.checkThreshold();
      expect(recorder.currentListenedMs, equals(20000));
      expect(recorder.isCurrentCounted, isFalse);

      // Seek forward while paused does NOT add time
      await engine.seek(const Duration(seconds: 80));
      await Future<void>.delayed(Duration.zero);
      expect(recorder.currentListenedMs, equals(20000));

      // Resume playback and play for 10 more seconds
      await controller.play();
      await Future<void>.delayed(Duration.zero);
      currentTime = currentTime.add(const Duration(seconds: 10));
      expect(recorder.currentListenedMs, equals(30000));
      expect(recorder.isCurrentCounted, isFalse);

      await recorder.dispose();
    });

    test('Skipping early creates a counted=0 row only when listened >= 5 s', () async {
      final track1 = createTrack('t1', 100);
      final track2 = createTrack('t2', 100);
      final track3 = createTrack('t3', 100);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track1, track2, track3]);
      await Future<void>.delayed(Duration.zero);

      // Track 1: listened for only 4 seconds (< 5s threshold) -> skipped
      currentTime = currentTime.add(const Duration(seconds: 4));
      await controller.skipNext();
      await Future<void>.delayed(Duration.zero);
      expect(repo.events, isEmpty); // Discarded!

      // Track 2: listened for 7 seconds (>= 5s, but < 50s threshold) -> skipped
      currentTime = currentTime.add(const Duration(seconds: 7));
      await controller.skipNext();
      await Future<void>.delayed(Duration.zero);
      expect(repo.events, hasLength(1));
      expect(repo.events.first.uri, equals(track2.uri));
      expect(repo.events.first.counted, isFalse);
      expect(repo.events.first.completed, isFalse);
      expect(repo.events.first.listenedMs, equals(7000));

      await recorder.dispose();
    });

    test('Completion sets completed = true', () async {
      final track = createTrack('completeTrack', 60);
      engine.fakeDuration = const Duration(seconds: 60);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Play 60 seconds to complete
      currentTime = currentTime.add(const Duration(seconds: 60));
      engine.simulateCompletion();
      await Future<void>.delayed(Duration.zero);

      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isTrue);
      expect(repo.events.first.completed, isTrue);
      expect(repo.events.first.listenedMs, equals(60000));

      await recorder.dispose();
    });

    test('Repeat-one produces separate sessions each time', () async {
      final track = createTrack('loopTrack', 40);
      engine.fakeDuration = const Duration(seconds: 40);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      queue.repeatMode = RepeatMode.one;
      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // 1st play: complete 40s
      currentTime = currentTime.add(const Duration(seconds: 40));
      engine.simulateCompletion();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(repo.events, hasLength(1));
      expect(repo.events.first.completed, isTrue);

      // Repeat-one automatically re-opens the track and starts playing
      // 2nd play: listen for 25s
      currentTime = currentTime.add(const Duration(seconds: 25));
      recorder.checkThreshold();

      expect(repo.events, hasLength(2));
      expect(repo.events[1].counted, isTrue);
      expect(repo.events[1].completed, isFalse);

      await recorder.dispose();
    });

    test('Repository failure does not break playback', () async {
      final track = createTrack('errorTrack', 60);
      engine.fakeDuration = const Duration(seconds: 60);
      repo.shouldThrow = true; // DB throws exceptions

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      // Playback operations should not throw or fail
      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);
      currentTime = currentTime.add(const Duration(seconds: 35));
      recorder.checkThreshold();

      expect(controller.currentState, equals(PlaybackState.playing));
      await controller.skipNext();
      await Future<void>.delayed(Duration.zero);

      await recorder.dispose();
    });

    test('Dispose finalizes open session', () async {
      final track = createTrack('disposeTrack', 80);
      engine.fakeDuration = const Duration(seconds: 80);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);
      currentTime = currentTime.add(const Duration(seconds: 15));

      await recorder.dispose();

      expect(repo.events, hasLength(1));
      expect(repo.events.first.listenedMs, equals(15000));
      expect(repo.events.first.counted, isFalse);
      expect(repo.events.first.completed, isFalse);
    });

    test('A2: non-fatal error mid-play continues session and counts at threshold; fatal error ends session', () async {
      final t1 = createTrack('nonFatalTrack', 100);
      final t2 = createTrack('fatalTrack', 100);
      engine.fakeDuration = const Duration(seconds: 100);

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([t1]);
      await Future<void>.delayed(Duration.zero);

      // Non-fatal error (e.g. missing .lrc sidecar) at 20s must NOT end session.
      currentTime = currentTime.add(const Duration(seconds: 20));
      engine.simulateError(const AudioError(
        code: AudioErrorCode.engineFailure,
        message: 'Failed loading external .lrc file',
        isFatal: false,
      ));
      await Future<void>.delayed(Duration.zero);
      expect(repo.events, isEmpty);

      // Session continues and crosses 50s threshold.
      currentTime = currentTime.add(const Duration(seconds: 30));
      recorder.checkThreshold();
      await Future<void>.delayed(Duration.zero);

      expect(recorder.isCurrentCounted, isTrue);
      expect(repo.events, hasLength(1));
      expect(repo.events.first.uri, equals(t1.uri));
      expect(repo.events.first.counted, isTrue);
      expect(repo.events.first.endedReason, isNull);

      // New track hits a fatal error after 10s -> session ends with 'error'.
      await controller.playQueue([t2]);
      await Future<void>.delayed(Duration.zero);
      currentTime = currentTime.add(const Duration(seconds: 10));
      engine.simulateError(const AudioError(
        code: AudioErrorCode.engineFailure,
        message: 'Decoder crash',
        isFatal: true,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(repo.events, hasLength(2));
      expect(repo.events[1].uri, equals(t2.uri));
      expect(repo.events[1].endedReason, equals('error'));
      expect(repo.events[1].listenedMs, equals(10000));

      await recorder.dispose();
    });

    test('A12: dispose() awaits in-flight final DB writes before completing', () async {
      final track = createTrack('slowFlushTrack', 100);
      engine.fakeDuration = const Duration(seconds: 100);
      final gate = Completer<void>();
      repo.insertGate = gate;

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);
      currentTime = currentTime.add(const Duration(seconds: 12));

      var disposeCompleted = false;
      final disposeFuture = recorder.dispose().then((_) {
        disposeCompleted = true;
      });

      await pumpEventQueue();
      expect(disposeCompleted, isFalse);
      expect(repo.events, isEmpty);

      gate.complete();
      await disposeFuture;

      expect(disposeCompleted, isTrue);
      expect(repo.events, hasLength(1));
      expect(repo.events.first.listenedMs, equals(12000));
      expect(repo.events.first.endedReason, equals('stopped'));
    });

    test('A12: _markCounted UPDATE branch invokes onHistoryRecorded callback', () async {
      final track = createTrack('countedUpdateTrack', 100);
      engine.fakeDuration = const Duration(seconds: 100);
      var callbackCount = 0;

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
        onHistoryRecorded: () => callbackCount++,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Heartbeat inserts the uncounted row first (playEventId != null).
      currentTime = currentTime.add(const Duration(seconds: 30));
      await recorder.sendHeartbeat();
      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isFalse);
      expect(callbackCount, equals(0));

      // Crossing the 50s threshold takes the UPDATE branch of _markCounted.
      currentTime = currentTime.add(const Duration(seconds: 20));
      recorder.checkThreshold();
      await pumpEventQueue();

      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isTrue);
      expect(callbackCount, equals(1));

      await recorder.dispose();
    });

    test('A22: retries failed/-1 play_events insert on next heartbeat with bounded retries and no double-insert', () async {
      final track = createTrack('retryTrack', 200);
      engine.fakeDuration = const Duration(seconds: 200);
      final logSink = StringBuffer();
      final logger = AppLogger(customSink: logSink);
      repo.returnInvalidIdCount = 1; // First attempt returns -1

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
        logger: logger,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Heartbeat 1: insert fails with -1.
      currentTime = currentTime.add(const Duration(seconds: 30));
      await recorder.sendHeartbeat();
      expect(repo.insertCalls, equals(1));
      expect(repo.events, isEmpty);
      expect(logSink.toString(), contains('attempt 1/3'));

      // Heartbeat 2: retries insert and succeeds.
      currentTime = currentTime.add(const Duration(seconds: 30));
      await recorder.sendHeartbeat();
      expect(repo.insertCalls, equals(2));
      expect(repo.events, hasLength(1));
      expect(repo.events.first.listenedMs, equals(60000));

      // Heartbeat 3: updates existing row, does NOT double-insert.
      currentTime = currentTime.add(const Duration(seconds: 30));
      await recorder.sendHeartbeat();
      expect(repo.insertCalls, equals(2));
      expect(repo.heartbeatUpdateCalls, equals(1));
      expect(repo.events, hasLength(1));
      expect(repo.events.first.listenedMs, equals(90000));

      await recorder.dispose();
    });

    test('A22: bounded retries stop after max attempts and log each failure', () async {
      final track = createTrack('boundedRetryTrack', 300);
      engine.fakeDuration = const Duration(seconds: 300);
      final logSink = StringBuffer();
      final logger = AppLogger(customSink: logSink);
      repo.shouldThrow = true;

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
        logger: logger,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      for (var i = 0; i < 5; i++) {
        currentTime = currentTime.add(const Duration(seconds: 30));
        await recorder.sendHeartbeat();
      }

      expect(repo.insertCalls, equals(PlayRecorder.kMaxInsertAttempts));
      expect(logSink.toString(), contains('attempt 1/3'));
      expect(logSink.toString(), contains('attempt 2/3'));
      expect(logSink.toString(), contains('attempt 3/3'));

      await recorder.dispose();
    });

    test('A22: concurrent threshold after slow successful heartbeat insert does not double-insert', () async {
      final track = createTrack('noDoubleInsertTrack', 100);
      engine.fakeDuration = const Duration(seconds: 100);
      final gate = Completer<void>();
      repo.insertGate = gate;

      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: testClock,
      );

      await controller.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Start heartbeat insert at 30s (held open by gate).
      currentTime = currentTime.add(const Duration(seconds: 30));
      final hbFuture = recorder.sendHeartbeat();
      await pumpEventQueue();
      expect(repo.insertCalls, equals(1));

      // Threshold crossed while first insert is still in flight.
      currentTime = currentTime.add(const Duration(seconds: 20));
      recorder.checkThreshold();
      await pumpEventQueue();

      // Release first insert -> succeeds with id=1; threshold must update, not re-insert.
      gate.complete();
      await hbFuture;
      await recorder.flush();

      expect(repo.insertCalls, equals(1));
      expect(repo.updateCalls, equals(1));
      expect(repo.events, hasLength(1));
      expect(repo.events.first.counted, isTrue);

      await recorder.dispose();
    });
  });
}
