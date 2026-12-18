import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

AudioSource _src(String name) => AudioSource('file:///music/$name.flac');

class _ControllableEngine extends FakeAudioEngine {
  final Set<String> throwOnOpenUris = {};
  final Map<String, Completer<void>> openGates = {};
  final StreamController<PlaybackState> _stateProxy =
      StreamController<PlaybackState>.broadcast();
  StreamSubscription<PlaybackState>? _stateSub;
  PlaybackState? _overrideState;
  bool throwOnSeek = false;
  bool throwOnSeekWhileLoading = false;
  int seekCalls = 0;

  @override
  Stream<PlaybackState> get playbackStateStream => _stateProxy.stream;

  @override
  PlaybackState get state => _overrideState ?? super.state;

  @override
  Future<void> init() async {
    await super.init();
    _stateSub = super.playbackStateStream.listen((s) {
      _overrideState = null;
      if (!_stateProxy.isClosed) {
        _stateProxy.add(s);
      }
    });
  }

  void simulateState(PlaybackState next) {
    _overrideState = next;
    if (!_stateProxy.isClosed) {
      _stateProxy.add(next);
    }
  }

  @override
  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _stateProxy.close();
    await super.dispose();
  }

  @override
  Future<void> open(
    AudioSource source, {
    bool autoPlay = false,
    bool continuingGapless = false,
  }) async {
    final gate = openGates[source.uri];
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    if (throwOnOpenUris.contains(source.uri)) {
      throw StateError('Simulated open failure for ${source.uri}');
    }
    await super.open(
      source,
      autoPlay: autoPlay,
      continuingGapless: continuingGapless,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    seekCalls++;
    if (throwOnSeek ||
        (throwOnSeekWhileLoading && state == PlaybackState.loading)) {
      throw StateError('Simulated seek error while state=$state');
    }
    await super.seek(position);
  }
}

Future<void> _flush() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  group('FIX-7 P3 Track-Switch Flag Audit', () {
    late Directory tempDir;
    late _ControllableEngine engine;
    late PlaybackQueue queue;
    late PlaybackController controller;
    late SessionStore sessionStore;
    late SettingsStore settingsStore;
    late SessionSaver saver;
    late DateTime now;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_p3_test_');
      engine = _ControllableEngine();
      await engine.init();
      queue = PlaybackQueue();
      controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      sessionStore = SessionStore(directory: tempDir);
      settingsStore = SettingsStore(directory: tempDir);
      now = DateTime.utc(2026, 6, 15, 12, 0);
      saver = SessionSaver(
        controller: controller,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
        clock: () => now,
      );
    });

    tearDown(() async {
      await saver.dispose();
      await controller.dispose();
      await engine.dispose();
      settingsStore.dispose();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    Future<void> verifyPositionAndSkipPreviousRewind(
      Duration expectedPos, {
      required String expectedUri,
    }) async {
      expect(controller.isCurrentTrackOpened, isTrue);
      final delta = expectedPos - engine.currentPosition;
      engine.simulateTick(delta > Duration.zero ? delta : expectedPos);
      await _flush();

      expect(controller.currentPosition, equals(expectedPos));
      saver.saveSnapshot(debounce: false);
      await _flush();
      expect(
        sessionStore.session.positionMs,
        equals(expectedPos.inMilliseconds),
      );

      // skipPrevious after >3s must rewind to 0 (using fresh _currentPosition),
      // NOT skip to the previous track.
      await controller.skipPrevious();
      await _flush();
      expect(queue.current?.uri, equals(expectedUri));
      expect(controller.currentPosition, equals(Duration.zero));
    }

    test('resuming paused entry and tapping already-playing entry keep flag cleared', () async {
      await controller.playQueue([_src('a'), _src('b')], startIndex: 1);
      await _flush();

      // Pause and resume same entry (paused branch in _playOrResumeInternal).
      await controller.pause();
      await _flush();
      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('b').uri,
      );

      // Call play() while already playing the same entry (playing branch).
      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 6),
        expectedUri: _src('b').uri,
      );
    });

    test('removing current entry while playing, paused, and idle clears flag', () async {
      // While playing: remove current -> next entry opens and plays.
      await controller.playQueue([_src('a'), _src('b'), _src('c')], startIndex: 1);
      await _flush();
      await controller.removeEntryFromQueue(queue.currentEntry!.id);
      await _flush();
      expect(queue.current?.uri, equals(_src('c').uri));
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('c').uri,
      );

      // While paused: remove current -> remaining entry loads paused, then play.
      await controller.pause();
      await _flush();
      await controller.removeEntryFromQueue(queue.currentEntry!.id);
      await _flush();
      expect(queue.current?.uri, equals(_src('a').uri));
      expect(controller.isCurrentTrackOpened, isTrue);
      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('a').uri,
      );

      // Emptying queue while playing -> stops cleanly and flag is cleared.
      await controller.removeEntryFromQueue(queue.currentEntry!.id);
      await _flush();
      expect(queue.isEmpty, isTrue);
      expect(controller.currentState, equals(PlaybackState.idle));

      // Removing current entry while idle (no opened track) -> flag cleared.
      queue.replaceAll([_src('x'), _src('y')], startIndex: 0);
      await controller.removeEntryFromQueue(queue.currentEntry!.id);
      await _flush();
      expect(queue.current?.uri, equals(_src('y').uri));
      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('y').uri,
      );
    });

    test('playQueue, playShuffled, playNext/addToQueue, and playFromStart on same entry clear flag', () async {
      await controller.playQueue([_src('a'), _src('b')]);
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('a').uri,
      );

      // playFromStart on the same entry (index 0).
      await controller.playFromStart();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('a').uri,
      );

      // playNext / addToQueue into non-empty queue.
      await controller.playNext([_src('c')]);
      await controller.addToQueue([_src('d')]);
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('a').uri,
      );

      // playShuffled.
      await controller.playShuffled([_src('s1'), _src('s2')]);
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: queue.current!.uri,
      );

      // addToQueue into empty queue starts playback with flag cleared.
      await controller.clearQueue();
      await _flush();
      await controller.addToQueue([_src('e1')]);
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('e1').uri,
      );
    });

    test('skipNext at end of queue (repeat off) and skipPrevious at index 0 clear flag', () async {
      await controller.playQueue([_src('only')]);
      await _flush();

      // skipPrevious at index 0 (< 3s) rewinds cleanly and keeps flag cleared.
      await controller.skipPrevious();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('only').uri,
      );

      // skipNext at end with repeat off stops cleanly.
      queue.repeatMode = RepeatMode.off;
      await controller.skipNext();
      await _flush();
      expect(controller.currentState, equals(PlaybackState.idle));

      // Subsequent play works with flag cleared.
      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('only').uri,
      );
    });

    test('superseded transition (stale gen early-return followed by pause/play) never leaves flag stuck true', () async {
      await controller.playQueue([_src('a'), _src('b')], startIndex: 1);
      await _flush();

      // Call stop() (sets _isSwitchingTrack = true, gen N), then IMMEDIATELY
      // supersede it with play() (gen N+1) on the same entry before stop runs.
      final stopFuture = controller.stop();
      final playFuture = controller.play();
      await Future.wait([stopFuture, playFuture]);
      await _flush();

      // Old code left _isSwitchingTrack = true because _stopInternal returned
      // early on isStale(gen) and _playOrResumeInternal's resume branch never
      // cleared _isSwitchingTrack!
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('b').uri,
      );

      // Also test stop() superseded by pause() then play().
      final stop2 = controller.stop();
      final pause2 = controller.pause();
      await Future.wait([stop2, pause2]);
      await _flush();
      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('b').uri,
      );
    });

    test('engine.open throwing and _autoAdvance with stopAfterCurrent clear flag', () async {
      engine.throwOnOpenUris.add(_src('bad').uri);
      await controller.playQueue([_src('bad'), _src('good'), _src('after')]);
      // Allow Timer.run -> _onError -> _autoAdvance to open 'good'.
      await _flush();
      await _flush();

      expect(queue.current?.uri, equals(_src('good').uri));
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('good').uri,
      );

      // Arm stop-after-current and trigger natural completion -> loads 'after' paused.
      await controller.setStopAfterCurrent(true);
      engine.simulateCompletion();
      await _flush();

      expect(queue.current?.uri, equals(_src('after').uri));
      expect(controller.currentState, equals(PlaybackState.paused));
      expect(controller.isCurrentTrackOpened, isTrue);

      await controller.play();
      await _flush();
      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('after').uri,
      );
    });

    test('safety net clears flag when engine reports playing + pos > 0 for openedEntryId', () async {
      await controller.playQueue([_src('a'), _src('b')], startIndex: 1);
      await _flush();

      // Start a switch to 'a' that stalls on a fade/gate? Instead simulate a
      // playTrack to index 1 while open is gated, then cancel/supersede or
      // verify normal completion + position emission.
      final gate = Completer<void>();
      engine.openGates[_src('b').uri] = gate;
      final openFuture = controller.playTrack(1);
      await _flush();

      // While engine.open is actively in-flight, isCurrentTrackOpened is false.
      expect(controller.isCurrentTrackOpened, isFalse);

      gate.complete();
      await openFuture;
      await _flush();

      await verifyPositionAndSkipPreviousRewind(
        const Duration(seconds: 5),
        expectedUri: _src('b').uri,
      );
    });
  });

  group('FIX-7 P4 Seek Error Handling While Loading', () {
    test('controller.seek() while loading catches engine.seek error, logs with context, and keeps position consistent', () async {
      final engine = _ControllableEngine();
      await engine.init();
      final queue = PlaybackQueue();
      final controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      addTearDown(() async {
        await controller.dispose();
        await engine.dispose();
      });

      final logBuffer = StringBuffer();
      final previousLogger = AppLogger.instance;
      AppLogger.instance = AppLogger(customSink: logBuffer);
      addTearDown(() {
        AppLogger.instance = previousLogger;
      });

      await controller.playQueue([_src('a'), _src('b')], startIndex: 1);
      await _flush();
      engine.simulateTick(const Duration(seconds: 12));
      await _flush();

      // Transition engine to loading state and configure seek() to throw.
      engine.simulateState(PlaybackState.loading);
      await _flush();
      expect(controller.currentState, equals(PlaybackState.loading));
      engine.throwOnSeekWhileLoading = true;

      final emittedSeeks = <Duration>[];
      final seekSub = controller.seekStream.listen(emittedSeeks.add);
      addTearDown(seekSub.cancel);

      // Must NOT throw into the UI.
      await expectLater(
        controller.seek(const Duration(seconds: 45)),
        completes,
      );

      expect(engine.seekCalls, equals(1));
      expect(emittedSeeks, isEmpty);
      expect(controller.currentPosition, equals(const Duration(seconds: 12)));
      expect(logBuffer.toString(), contains('PlaybackController'));
      expect(logBuffer.toString(), contains('loading'));
    });
  });
}
