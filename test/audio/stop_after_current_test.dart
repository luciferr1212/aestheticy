import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/features/session/session_restorer.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/track_audio_source_mapper.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _GaplessFakeAudioEngine extends FakeAudioEngine {
  final List<String?> preloadCalls = [];
  bool delayPreloadCancel = false;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
        exclusiveMode: false,
        gapless: true,
        equalizer: true,
        replayGain: true,
      );

  @override
  Future<void> preloadNext(AudioSource? next) async {
    preloadCalls.add(next?.uri);
    if (delayPreloadCancel && next == null) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await super.preloadNext(next);
  }
}

AudioSource _track(String id) => AudioSource(
      'file:///music/$id.mp3',
      extras: {
        'title': 'Track $id',
        'artist': 'Artist $id',
        'durationMs': '180000',
      },
    );

void main() {
  group('PlaybackController Stop after current track (S1)', () {
    late _GaplessFakeAudioEngine engine;
    late PlaybackQueue queue;
    late PlaybackController controller;

    setUp(() async {
      engine = _GaplessFakeAudioEngine();
      await engine.init();
      queue = PlaybackQueue();
      controller = PlaybackController(
        engine: engine,
        queue: queue,
        fadeProfile: FadeProfile.off,
        fadeTickInterval: const Duration(milliseconds: 5),
      );
      await controller.init();
    });

    tearDown(() async {
      await controller.dispose();
      await engine.dispose();
    });

    test('armed track stops cleanly on natural end and leaves next entry paused/ready',
        () async {
      await controller.playQueue([_track('a'), _track('b'), _track('c')]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.isStopAfterCurrentArmed, isFalse);
      await controller.setStopAfterCurrent(true);
      expect(controller.isStopAfterCurrentArmed, isTrue);
      expect(controller.stopAfterEntryId, equals(queue.currentEntry!.id));

      engine.simulateCompletion();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.isStopAfterCurrentArmed, isFalse);
      expect(controller.stopAfterEntryId, isNull);
      expect(controller.currentState, equals(PlaybackState.paused));
      expect(queue.current?.uri, equals('file:///music/b.mp3'));
      expect(engine.openedSource?.uri, equals('file:///music/b.mp3'));
      expect(engine.state, equals(PlaybackState.paused));

      // Pressing Play starts the ready next entry cleanly.
      await controller.play();
      await Future<void>.delayed(Duration.zero);
      expect(controller.currentState, equals(PlaybackState.playing));
      expect(engine.openedSource?.uri, equals('file:///music/b.mp3'));
    });

    test('armed on last entry behaves like existing end-of-queue and clears flag',
        () async {
      await controller.playQueue([_track('a'), _track('b')]);
      await controller.skipNext();
      await Future<void>.delayed(Duration.zero);

      await controller.setStopAfterCurrent(true);
      expect(controller.isStopAfterCurrentArmed, isTrue);

      engine.simulateCompletion();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.isStopAfterCurrentArmed, isFalse);
      expect(controller.stopAfterEntryId, isNull);
      expect(controller.currentState, equals(PlaybackState.idle));
      expect(engine.state, equals(PlaybackState.idle));
      expect(engine.openedSource, isNull);
    });

    test('arming cancels preloaded next track and disarming re-preloads it',
        () async {
      await controller.playQueue([_track('a'), _track('b')]);
      await Future<void>.delayed(Duration.zero);
      expect(engine.preloadedNext?.uri, equals('file:///music/b.mp3'));

      await controller.setStopAfterCurrent(true);
      expect(engine.preloadedNext, isNull);
      expect(engine.preloadCalls.last, isNull);

      // Queue edits while armed keep preload suppressed.
      await controller.addToQueue([_track('c')]);
      expect(engine.preloadedNext, isNull);
      expect(controller.isStopAfterCurrentArmed, isTrue);

      await controller.setStopAfterCurrent(false);
      // addToQueue inserts user-queued track 'c' before context track 'b'.
      expect(engine.preloadedNext?.uri, equals('file:///music/c.mp3'));
    });

    test('arming in last second handles gapless advance race without playing next',
        () async {
      await controller.playQueue([_track('a'), _track('b')]);
      await Future<void>.delayed(Duration.zero);
      expect(engine.preloadedNext?.uri, equals('file:///music/b.mp3'));

      // Mimic last-millisecond race where gapless advances before cancel completes.
      engine.delayPreloadCancel = true;
      final armFuture = controller.setStopAfterCurrent(true);
      engine.simulateGaplessAdvance();
      await armFuture;
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(controller.isStopAfterCurrentArmed, isFalse);
      expect(controller.currentState, equals(PlaybackState.paused));
      expect(engine.state, equals(PlaybackState.paused));
      expect(queue.current?.uri, equals('file:///music/b.mp3'));
    });

    test('skip, select track, queue replace, remove current, and stop clear flag',
        () async {
      await controller.playQueue([_track('a'), _track('b'), _track('c')]);
      await Future<void>.delayed(Duration.zero);

      // Manual skipNext clears.
      await controller.setStopAfterCurrent(true);
      await controller.skipNext();
      expect(controller.isStopAfterCurrentArmed, isFalse);

      // Rewind >3s on same track preserves, actual skipPrevious clears.
      await controller.setStopAfterCurrent(true);
      engine.simulateTick(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      await controller.skipPrevious();
      expect(controller.isStopAfterCurrentArmed, isTrue);

      await controller.skipPrevious();
      expect(controller.isStopAfterCurrentArmed, isFalse);

      // Selecting another track clears.
      await controller.setStopAfterCurrent(true);
      await controller.playTrack(2);
      expect(controller.isStopAfterCurrentArmed, isFalse);

      // Replacing queue clears.
      await controller.setStopAfterCurrent(true);
      await controller.playQueue([_track('x'), _track('y')]);
      expect(controller.isStopAfterCurrentArmed, isFalse);

      // Removing current entry clears.
      await controller.setStopAfterCurrent(true);
      await controller.removeEntryFromQueue(queue.currentEntry!.id);
      expect(controller.isStopAfterCurrentArmed, isFalse);

      // Manual Stop clears.
      await controller.setStopAfterCurrent(true);
      await controller.stop();
      expect(controller.isStopAfterCurrentArmed, isFalse);
    });

    test('RepeatMode.one overrides single repeat on armed end and stops cleanly',
        () async {
      await controller.playQueue([_track('a'), _track('b')]);
      await controller.cycleRepeatMode(); // off -> all
      await controller.cycleRepeatMode(); // all -> one
      expect(queue.repeatMode, equals(RepeatMode.one));

      await controller.setStopAfterCurrent(true);
      engine.simulateCompletion();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.isStopAfterCurrentArmed, isFalse);
      expect(controller.currentState, equals(PlaybackState.paused));
      expect(queue.current?.uri, equals('file:///music/b.mp3'));
      expect(engine.openedSource?.uri, equals('file:///music/b.mp3'));
      expect(engine.state, equals(PlaybackState.paused));
    });

    test('PlayRecorder records ended_reason completed when armed track ends naturally',
        () async {
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);
      final folder = await repo.addFolder('/music');
      final t1 = Track(
        path: '/music/a.mp3',
        folderId: folder.id!,
        title: 'A',
        artist: 'Artist A',
        durationMs: 180000,
        mtimeMs: 1,
        sizeBytes: 100,
        addedAt: DateTime.utc(2026, 11, 20),
      );
      final t2 = Track(
        path: '/music/b.mp3',
        folderId: folder.id!,
        title: 'B',
        artist: 'Artist B',
        durationMs: 180000,
        mtimeMs: 2,
        sizeBytes: 100,
        addedAt: DateTime.utc(2026, 11, 20),
      );
      await repo.upsertTracks([t1, t2]);
      await repo.reconcileTrackIdentities();

      var now = DateTime.utc(2026, 11, 30, 12, 0, 0);
      final recorder = PlayRecorder(
        controller: controller,
        repository: repo,
        clock: () => now,
      );
      addTearDown(recorder.dispose);

      await controller.playQueue([t1.toAudioSource(), t2.toAudioSource()]);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      now = now.add(const Duration(seconds: 95));
      await controller.setStopAfterCurrent(true);
      engine.simulateCompletion();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final events = await repo.recentPlayEvents();
      expect(events, hasLength(1));
      expect(events.first.uri, equals('/music/a.mp3'));
      expect(events.first.endedReason, equals('completed'));
      expect(events.first.completed, isTrue);
    });

    test('stopAfterCurrent is NOT persisted across session save and restore',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('s1_session_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final sessionStore = SessionStore(directory: tempDir);
      await sessionStore.init();
      final settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      addTearDown(settingsStore.dispose);

      final saver = SessionSaver(
        controller: controller,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
      );
      addTearDown(saver.dispose);

      await controller.playQueue([_track('a'), _track('b')]);
      await controller.setStopAfterCurrent(true);
      expect(controller.isStopAfterCurrentArmed, isTrue);

      saver.saveSnapshotSync();
      await sessionStore.flush();

      final rawJson = sessionStore.session.toJson();
      expect(rawJson.containsKey('stopAfterCurrent'), isFalse);
      expect(rawJson.containsKey('stopAfterEntryId'), isFalse);

      // Restore into a fresh controller and confirm flag is off.
      final engine2 = _GaplessFakeAudioEngine();
      await engine2.init();
      addTearDown(engine2.dispose);
      final controller2 = PlaybackController(
        engine: engine2,
        queue: PlaybackQueue(),
        fadeProfile: FadeProfile.off,
      );
      await controller2.init();
      addTearDown(controller2.dispose);

      final store2 = SessionStore(directory: tempDir);
      await store2.init();
      await restoreSession(
        controller: controller2,
        sessionStore: store2,
        settingsStore: settingsStore,
        fileExistsChecker: (_) async => true,
      );

      expect(controller2.isStopAfterCurrentArmed, isFalse);
      expect(controller2.stopAfterEntryId, isNull);
    });
  });
}
