import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

AudioSource _src(String name) => AudioSource('file:///music/$name.flac');

/// Reproduces the exact `MpvAudioEngine` event order for gapless advances:
/// `playlist` listener emits `PlaybackState.completed` while mpv has already
/// moved internally to the preloaded next track, and `open(continuingGapless: true)`
/// confirms the transition and emits `PlaybackState.playing`.
class _MpvOrderGaplessFakeEngine extends FakeAudioEngine {
  final List<String?> preloadCalls = [];
  AudioSource? _internalPreloaded;
  AudioSource? _internalOpened;
  PlaybackState _internalState = PlaybackState.idle;
  int _internalOpenCount = 0;

  final _stateCtrl = StreamController<PlaybackState>.broadcast();
  final _posCtrl = StreamController<Duration>.broadcast();

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
        exclusiveMode: false,
        gapless: true,
        equalizer: true,
        replayGain: true,
      );

  @override
  int get openCallCount => _internalOpenCount;

  @override
  AudioSource? get openedSource => _internalOpened;

  @override
  AudioSource? get preloadedNext => _internalPreloaded;

  @override
  PlaybackState get state => _internalState;

  @override
  Stream<PlaybackState> get playbackStateStream => _stateCtrl.stream;

  @override
  Stream<Duration> get positionStream => _posCtrl.stream;

  @override
  Future<void> open(
    AudioSource source, {
    bool autoPlay = false,
    bool continuingGapless = false,
  }) async {
    if (continuingGapless &&
        _internalState == PlaybackState.playing &&
        _internalOpened?.uri == source.uri) {
      // Exact A1 fix contract: emit `playing` in continuingGapless early-return.
      _stateCtrl.add(PlaybackState.playing);
      return;
    }
    _internalOpenCount++;
    _internalOpened = source;
    _internalState = autoPlay ? PlaybackState.playing : PlaybackState.paused;
    _posCtrl.add(Duration.zero);
    _stateCtrl.add(_internalState);
  }

  @override
  Future<void> play() async {
    _internalState = PlaybackState.playing;
    _stateCtrl.add(_internalState);
  }

  @override
  Future<void> pause() async {
    _internalState = PlaybackState.paused;
    _stateCtrl.add(_internalState);
  }

  @override
  Future<void> stop() async {
    _internalState = PlaybackState.idle;
    _internalOpened = null;
    _internalPreloaded = null;
    _stateCtrl.add(_internalState);
    _posCtrl.add(Duration.zero);
  }

  @override
  Future<void> preloadNext(AudioSource? next) async {
    preloadCalls.add(next?.uri);
    _internalPreloaded = next;
  }

  /// Emits ONLY `PlaybackState.completed` (mpv playlist-index advance)
  /// without emitting `playing` until `open(continuingGapless: true)` confirms.
  void triggerMpvGaplessPlaylistAdvance() {
    final next = _internalPreloaded;
    if (next == null) return;
    _internalOpened = next;
    _internalPreloaded = null;
    _internalState = PlaybackState.playing;
    _posCtrl.add(Duration.zero);
    _stateCtrl.add(PlaybackState.completed);
  }

  void triggerNaturalTrackCompletion() {
    _internalState = PlaybackState.completed;
    _stateCtrl.add(PlaybackState.completed);
  }

  @override
  Future<void> dispose() async {
    await _stateCtrl.close();
    await _posCtrl.close();
    await super.dispose();
  }
}

/// Fake engine that can throw on `open()` or emit stream errors during `open()`,
/// and optionally throws on `seek()` when idle.
class _FaultyFakeEngine extends FakeAudioEngine {
  final Set<String> throwOnOpenUris;
  final Map<String, AudioError> emitErrorOnOpenUris;
  final Map<String, Completer<void>> openGates;
  bool throwOnSeekWhenIdle = false;
  int seekCallCount = 0;

  _FaultyFakeEngine({
    this.throwOnOpenUris = const {},
    this.emitErrorOnOpenUris = const {},
    this.openGates = const {},
  });

  @override
  Future<void> open(
    AudioSource source, {
    bool autoPlay = false,
    bool continuingGapless = false,
  }) async {
    final gate = openGates[source.uri];
    if (gate != null) {
      await gate.future;
    }
    if (throwOnOpenUris.contains(source.uri)) {
      throw StateError('Simulated open failure for ${source.uri}');
    }
    final streamErr = emitErrorOnOpenUris[source.uri];
    if (streamErr != null) {
      simulateError(streamErr);
      return;
    }
    await super.open(
      source,
      autoPlay: autoPlay,
      continuingGapless: continuingGapless,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    seekCallCount++;
    if (throwOnSeekWhenIdle &&
        (state == PlaybackState.idle || openedSource == null)) {
      throw StateError('Simulated MpvCommandException: seek while idle');
    }
    await super.seek(position);
  }
}

void main() {
  group('FIX-1 Playback Core Correctness', () {
    test(
      'A1: gapless transition emits playing after completed, updates togglePlayPause, and advances 3-track album without skipping',
      () async {
        final engine = _MpvOrderGaplessFakeEngine();
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        final emittedCurrent = <String?>[];
        final emittedStates = <PlaybackState>[];
        final cSub = controller.currentStream.listen((s) => emittedCurrent.add(s?.uri));
        final sSub = controller.stateStream.listen(emittedStates.add);

        await controller.playQueue([_src('t1'), _src('t2'), _src('t3')]);
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.playing);
        expect(queue.currentIndex, 0);
        expect(engine.openCallCount, 1);
        expect(engine.preloadedNext?.uri, 'file:///music/t2.flac');

        // Track 1 -> Track 2 gapless advance
        engine.triggerMpvGaplessPlaylistAdvance();
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.playing);
        expect(queue.currentIndex, 1);
        expect(queue.currentEntry?.id, queue.entries[1].id);
        expect(queue.current?.uri, 'file:///music/t2.flac');
        expect(engine.openCallCount, 1);
        expect(engine.preloadedNext?.uri, 'file:///music/t3.flac');

        // togglePlayPause() must pause (not restart because of stuck completed)
        await controller.togglePlayPause();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.paused);
        expect(engine.state, PlaybackState.paused);

        await controller.togglePlayPause();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.playing);

        // Track 2 -> Track 3 gapless advance
        engine.triggerMpvGaplessPlaylistAdvance();
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.playing);
        expect(queue.currentIndex, 2);
        expect(queue.current?.uri, 'file:///music/t3.flac');
        expect(engine.openCallCount, 1);

        // Track 3 completes naturally -> idle
        engine.triggerNaturalTrackCompletion();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.idle);

        expect(emittedCurrent, [
          'file:///music/t1.flac',
          'file:///music/t2.flac',
          'file:///music/t3.flac',
          null,
        ]);
        expect(emittedStates, containsAllInOrder([
          PlaybackState.playing,
          PlaybackState.completed,
          PlaybackState.playing,
          PlaybackState.paused,
          PlaybackState.playing,
          PlaybackState.completed,
          PlaybackState.playing,
          PlaybackState.completed,
          PlaybackState.idle,
        ]));

        await cSub.cancel();
        await sSub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A8: consecutive duplicate queue entries [X, X] emit distinct current-entry updates and do not alias paused resume',
      () async {
        final engine = FakeAudioEngine();
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        final x = _src('dup_x');
        final emitted = <AudioSource?>[];
        final sub = controller.currentStream.listen(emitted.add);

        await controller.playQueue([x, x]);
        await Future<void>.delayed(Duration.zero);
        expect(queue.currentIndex, 0);
        final firstId = queue.currentEntry!.id;

        await controller.skipNext();
        await Future<void>.delayed(Duration.zero);
        expect(queue.currentIndex, 1);
        final secondId = queue.currentEntry!.id;
        expect(secondId, isNot(equals(firstId)));
        expect(emitted, hasLength(2));

        // Repeat with natural completion from #0 to #1 while paused check
        emitted.clear();
        await controller.playTrack(0);
        await Future<void>.delayed(Duration.zero);
        expect(emitted, hasLength(1));

        engine.simulateCompletion();
        await Future<void>.delayed(Duration.zero);
        expect(queue.currentIndex, 1);
        expect(emitted, hasLength(2));

        await sub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A9: _autoAdvance catches engine.open exceptions, resets _isAdvancing, skips broken tracks, and stops boundedly',
      () async {
        final engine = _FaultyFakeEngine(
          throwOnOpenUris: {'file:///music/bad.flac'},
        );
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        final errors = <AudioError>[];
        final eSub = controller.errorStream.listen(errors.add);

        await controller.playQueue([_src('t1'), _src('bad'), _src('good')]);
        await Future<void>.delayed(Duration.zero);

        // t1 finishes -> bad throws on open -> controller skips to good
        engine.simulateCompletion();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(queue.current?.uri, 'file:///music/good.flac');
        expect(controller.currentState, PlaybackState.playing);
        expect(errors.where((e) => e.isFatal), isNotEmpty);

        // Verify _isAdvancing was reset in finally: good finishing stops cleanly
        engine.simulateCompletion();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.idle);

        await eSub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A9: _autoAdvance stops boundedly after consecutive failures on RepeatMode.all and handles in-flight stream errors',
      () async {
        final engine = _FaultyFakeEngine(
          throwOnOpenUris: {
            'file:///music/bad1.flac',
            'file:///music/bad2.flac',
          },
          emitErrorOnOpenUris: {
            'file:///music/stream_err.flac': const AudioError(
              code: AudioErrorCode.unsupportedFormat,
              message: 'Corrupt stream during open',
              isFatal: true,
            ),
          },
        );
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        final errors = <AudioError>[];
        final eSub = controller.errorStream.listen(errors.add);

        // Case 1: stream error emitted during open inside _autoAdvance is NOT swallowed
        await controller.playQueue([
          _src('ok1'),
          _src('stream_err'),
          _src('ok2'),
        ]);
        await Future<void>.delayed(Duration.zero);

        engine.simulateCompletion();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(queue.current?.uri, 'file:///music/ok2.flac');
        expect(controller.currentState, PlaybackState.playing);

        // Case 2: bounded stop when all remaining tracks throw under RepeatMode.all
        errors.clear();
        await controller.cycleRepeatMode(); // RepeatMode.all
        await controller.playQueue([
          _src('bad1'),
          _src('bad2'),
        ]);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.idle);
        expect(
          errors.any((e) => e.message.contains('consecutive fatal errors')),
          isTrue,
        );

        await eSub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A4: seek() while idle is a safe no-op on empty queue and arms lazy resume without calling engine.seek when track queued',
      () async {
        final engine = _FaultyFakeEngine()..throwOnSeekWhenIdle = true;
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        final seeks = <Duration>[];
        final sSub = controller.seekStream.listen(seeks.add);

        // 1. Empty queue while idle: complete no-op, no throw, no seekStream
        await controller.seek(const Duration(seconds: 15));
        expect(engine.seekCallCount, 0);
        expect(seeks, isEmpty);
        expect(controller.armedResumePosition, isNull);

        // 2. Restored idle session with queued track: arms resume & emits seekStream without calling engine.seek
        controller.restoreQueueSnapshot(
          entries: [QueueEntry(id: 1, source: _src('restored'))],
          currentIndex: 0,
        );
        await controller.seek(const Duration(seconds: 45));
        await Future<void>.delayed(Duration.zero);

        expect(engine.seekCallCount, 0);
        expect(controller.armedResumePosition, const Duration(seconds: 45));
        expect(seeks, [const Duration(seconds: 45)]);

        await sSub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A5: skipPrevious() at index 0 during a fade restores unity fade gain and rewinds to 0 without leaving gain attenuated',
      () async {
        final engine = FakeAudioEngine();
        await engine.init();
        final queue = PlaybackQueue()..add(_src('t1'))..add(_src('t2'));
        final controller = PlaybackController(
          engine: engine,
          queue: queue,
          fadeProfile: FadeProfile.smooth,
          fadeTickInterval: const Duration(hours: 1),
        );
        await controller.init();

        final seeks = <Duration>[];
        final sSub = controller.seekStream.listen(seeks.add);

        await controller.play();
        // Mid start-fade-in: gain is 0.0 (strictly < 1.0)
        expect(engine.fadeGain, lessThan(1.0));

        await controller.skipPrevious();
        await Future<void>.delayed(Duration.zero);

        expect(engine.fadeGain, closeTo(1.0, 1e-6));
        expect(engine.position, Duration.zero);
        expect(queue.currentIndex, 0);
        expect(seeks, [Duration.zero]);

        await sSub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A6: _currentPosition resets synchronously on track switches so rapid skipNext -> skipPrevious returns to previous track',
      () async {
        final gateB = Completer<void>();
        final engine = _FaultyFakeEngine(
          openGates: {'file:///music/b.flac': gateB},
        );
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        await controller.playQueue([_src('a'), _src('b')]);
        await Future<void>.delayed(Duration.zero);

        engine.simulateTick(const Duration(seconds: 10));
        await Future<void>.delayed(Duration.zero);
        expect(engine.position, const Duration(seconds: 10));

        // Start skipNext (engine.open for 'b' is still pending, so positionStream has NOT emitted 0 yet)
        final nextFuture = controller.skipNext();
        expect(queue.current?.uri, 'file:///music/b.flac');

        // Immediately press Previous: must go back to 'a', NOT rewind 'b' because of stale 10s position!
        final prevFuture = controller.skipPrevious();
        gateB.complete();
        await Future.wait([nextFuture, prevFuture]);

        expect(queue.current?.uri, 'file:///music/a.flac');
        expect(engine.openedSource?.uri, 'file:///music/a.flac');

        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A7 & A23: removing current entry preserves paused/idle state, and playQueue([]) notifies queueChangeStream and clears preload',
      () async {
        final engine = _MpvOrderGaplessFakeEngine();
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        // 1. Paused on middle track -> remove current -> next track opens PAUSED (autoPlay=false)
        await controller.playQueue([_src('a'), _src('b'), _src('c')], startIndex: 1);
        await controller.pause();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.paused);

        final entryB = queue.currentEntry!;
        await controller.removeEntryFromQueue(entryB.id);
        await Future<void>.delayed(Duration.zero);

        expect(queue.current?.uri, 'file:///music/c.flac');
        expect(controller.currentState, PlaybackState.paused);
        expect(engine.state, PlaybackState.paused);
        expect(engine.fadeGain, closeTo(1.0, 1e-6));

        // 2. A23: playQueue([]) notifies queueChangeStream and preloads null
        var queueNotified = 0;
        final qSub = controller.queueChangeStream.listen((_) => queueNotified++);
        engine.preloadCalls.clear();

        await controller.playQueue(const []);
        await Future<void>.delayed(Duration.zero);

        expect(queue.isEmpty, isTrue);
        expect(controller.currentState, PlaybackState.idle);
        expect(queueNotified, 1);
        expect(engine.preloadCalls, [null]);

        // 3. Restored idle queue -> remove current -> stays idle, never calls engine.open
        controller.restoreQueueSnapshot(
          entries: [
            QueueEntry(id: 10, source: _src('x')),
            QueueEntry(id: 11, source: _src('y')),
            QueueEntry(id: 12, source: _src('z')),
          ],
          currentIndex: 1,
        );
        final opensBeforeIdleRemove = engine.openCallCount;
        final emitted = <String?>[];
        final cSub = controller.currentStream.listen((s) => emitted.add(s?.uri));

        await controller.removeEntryFromQueue(11);
        await Future<void>.delayed(Duration.zero);

        expect(queue.current?.uri, 'file:///music/z.flac');
        expect(controller.currentState, PlaybackState.idle);
        expect(engine.openCallCount, opensBeforeIdleRemove);
        expect(emitted, ['file:///music/z.flac']);

        await qSub.cancel();
        await cSub.cancel();
        await controller.dispose();
        await engine.dispose();
      },
    );

    test(
      'A14: skipPrevious() rewind > 3s emits Duration.zero on seekStream and updates SessionSaver to 0',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('fix1_a14_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final settingsStore = SettingsStore(directory: tempDir);
        await settingsStore.init();
        final sessionStore = SessionStore(directory: tempDir);
        await sessionStore.init();

        final engine = FakeAudioEngine();
        await engine.init();
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        var now = DateTime.utc(2026, 12, 16, 12, 0, 0);
        final saver = SessionSaver(
          controller: controller,
          sessionStore: sessionStore,
          settingsStore: settingsStore,
          clock: () => now,
        );

        final seeks = <Duration>[];
        final sSub = controller.seekStream.listen(seeks.add);

        await controller.playQueue([_src('track_a')]);
        now = now.add(const Duration(seconds: 90));
        engine.simulateTick(const Duration(seconds: 90));
        await sessionStore.flush();
        expect(sessionStore.session.positionMs, 90000);

        await controller.skipPrevious();
        await sessionStore.flush();

        expect(seeks, contains(Duration.zero));
        expect(engine.position, Duration.zero);
        expect(sessionStore.session.positionMs, 0);

        await sSub.cancel();
        await saver.dispose();
        await controller.dispose();
        await engine.dispose();
        sessionStore.dispose();
        settingsStore.dispose();
      },
    );
  });
}
