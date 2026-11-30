import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/app/open_files_coalescer.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/integration/open_files_handler.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/tag_reader.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _FakeTimer implements Timer {
  final DateTime fireAt;
  final void Function() callback;
  bool _active = true;
  int _tick = 0;

  _FakeTimer({required this.fireAt, required this.callback});

  @override
  void cancel() {
    _active = false;
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;

  void fire() {
    if (!_active) return;
    _active = false;
    _tick++;
    callback();
  }
}

class _FakeClockAndTimers {
  DateTime now;
  final List<_FakeTimer> _timers = [];

  _FakeClockAndTimers(this.now);

  Timer createTimer(Duration duration, void Function() callback) {
    final timer = _FakeTimer(fireAt: now.add(duration), callback: callback);
    _timers.add(timer);
    return timer;
  }

  void advance(Duration delta) {
    final target = now.add(delta);
    while (true) {
      _timers.removeWhere((t) => !t.isActive);
      _FakeTimer? earliest;
      for (final t in _timers) {
        if (!t.fireAt.isAfter(target) &&
            (earliest == null || t.fireAt.isBefore(earliest.fireAt))) {
          earliest = t;
        }
      }
      if (earliest == null) break;
      now = earliest.fireAt;
      earliest.fire();
    }
    now = target;
  }
}

class _NoopTagReader implements TagReader {
  @override
  FutureOr<RawTags> readTags(String filePath, {bool readCover = true}) =>
      const RawTags(durationMs: 10000);
}

class _SpyOpenFilesHandler extends OpenFilesHandler {
  final List<List<String>> recordedCalls = [];

  _SpyOpenFilesHandler({
    required super.repository,
    required super.controller,
    required super.settingsStore,
    super.tagReader,
  });

  @override
  Future<int> openPaths(
    List<String> rawPaths, {
    Directory? workingDirectory,
  }) async {
    recordedCalls.add(List<String>.unmodifiable(rawPaths));
    return super.openPaths(rawPaths, workingDirectory: workingDirectory);
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('aestheticy_coalescer_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('OpenFilesCoalescer', () {
    test(
      'merges 5 batches over 400 ms into one naturally sorted unique openPaths call and brings window forward once',
      () async {
        final track10 = File(p.join(tempDir.path, 'Track 10.mp3'))
          ..writeAsBytesSync(const []);
        final track2 = File(p.join(tempDir.path, 'Track 2.mp3'))
          ..writeAsBytesSync(const []);
        final track1 = File(p.join(tempDir.path, 'Track 1.mp3'))
          ..writeAsBytesSync(const []);
        final alpha = File(p.join(tempDir.path, 'alpha.flac'))
          ..writeAsBytesSync(const []);
        final zeta = File(p.join(tempDir.path, 'zeta.wav'))
          ..writeAsBytesSync(const []);

        final repo = SqliteLibraryRepository.inMemory();
        final engine = FakeAudioEngine();
        await engine.init();
        final controller =
            PlaybackController(engine: engine, queue: PlaybackQueue());
        await controller.init();
        final settingsStore = SettingsStore(directory: tempDir);
        await settingsStore.init();

        final spyHandler = _SpyOpenFilesHandler(
          repository: repo,
          controller: controller,
          settingsStore: settingsStore,
          tagReader: _NoopTagReader(),
        );

        final clock = _FakeClockAndTimers(DateTime.utc(2026, 1, 1, 12));
        var bringToFrontCount = 0;

        final coalescer = OpenFilesCoalescer(
          clock: () => clock.now,
          timerFactory: clock.createTimer,
          onFlush: (paths, {required bringToFront}) async {
            if (bringToFront) bringToFrontCount++;
            if (paths.isNotEmpty) {
              await spyHandler.openPaths(paths);
            }
          },
        );

        // 5 batches arriving over 400 ms in scrambled order (with a duplicate).
        coalescer.addRawArgs([track10.path]);
        clock.advance(const Duration(milliseconds: 100));
        coalescer.addRawArgs([track2.path]);
        clock.advance(const Duration(milliseconds: 100));
        coalescer.addRawArgs([zeta.path, track2.path]);
        clock.advance(const Duration(milliseconds: 100));
        coalescer.addRawArgs([track1.path]);
        clock.advance(const Duration(milliseconds: 100));
        coalescer.addRawArgs([alpha.path]);

        // Quiet window restarted at t = 400 ms -> must not flush at t = 1099 ms.
        clock.advance(const Duration(milliseconds: 699));
        await coalescer.pendingFlush;
        expect(spyHandler.recordedCalls, isEmpty);
        expect(bringToFrontCount, equals(0));

        // At t = 1100 ms (700 ms after last batch), flushes once.
        clock.advance(const Duration(milliseconds: 1));
        await coalescer.pendingFlush;

        final expectedSorted = [
          alpha.path,
          track1.path,
          track2.path,
          track10.path,
          zeta.path,
        ];
        expect(spyHandler.recordedCalls, equals([expectedSorted]));
        expect(bringToFrontCount, equals(1));
        expect(
          controller.queue.items.map((item) => item.uri).toList(),
          equals(expectedSorted),
        );

        // Verify addToQueue semantics stay intact for a subsequent coalesced batch.
        settingsStore.update((s) => s.copyWith(openFilesBehavior: 'addToQueue'));
        final omega = File(p.join(tempDir.path, 'omega.ogg'))
          ..writeAsBytesSync(const []);
        final beta = File(p.join(tempDir.path, 'beta.m4a'))
          ..writeAsBytesSync(const []);
        coalescer.addRawArgs([omega.path]);
        clock.advance(const Duration(milliseconds: 100));
        coalescer.addRawArgs([beta.path]);
        clock.advance(const Duration(milliseconds: 700));
        await coalescer.pendingFlush;

        expect(spyHandler.recordedCalls.length, equals(2));
        expect(spyHandler.recordedCalls[1], equals([beta.path, omega.path]));
        expect(bringToFrontCount, equals(2));
        expect(
          controller.queue.items.map((item) => item.uri).toList(),
          equals([
            alpha.path,
            beta.path,
            omega.path,
            track1.path,
            track2.path,
            track10.path,
            zeta.path,
          ]),
        );

        coalescer.dispose();
        await settingsStore.flush();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
        await repo.close();
      },
    );

    test(
      'merges cold-start initialOpenFilePaths with forwarded batch into one openPaths call',
      () async {
        final fileA = File(p.join(tempDir.path, '01.mp3'))
          ..writeAsBytesSync(const []);
        final fileB = File(p.join(tempDir.path, '02.mp3'))
          ..writeAsBytesSync(const []);
        final fileC = File(p.join(tempDir.path, '03.mp3'))
          ..writeAsBytesSync(const []);

        final repo = SqliteLibraryRepository.inMemory();
        final engine = FakeAudioEngine();
        await engine.init();
        final controller =
            PlaybackController(engine: engine, queue: PlaybackQueue());
        await controller.init();
        final settingsStore = SettingsStore(directory: tempDir);
        await settingsStore.init();

        final spyHandler = _SpyOpenFilesHandler(
          repository: repo,
          controller: controller,
          settingsStore: settingsStore,
          tagReader: _NoopTagReader(),
        );

        final clock = _FakeClockAndTimers(DateTime.utc(2026, 1, 1, 12));
        var bringToFrontCount = 0;

        final coalescer = OpenFilesCoalescer(
          clock: () => clock.now,
          timerFactory: clock.createTimer,
          onFlush: (paths, {required bringToFront}) async {
            if (bringToFront) bringToFrontCount++;
            if (paths.isNotEmpty) {
              await spyHandler.openPaths(paths);
            }
          },
        );

        coalescer.addInitialPaths([fileC.path, fileA.path]);
        clock.advance(const Duration(milliseconds: 250));
        coalescer.addRawArgs([fileB.path, fileA.path]);
        clock.advance(const Duration(milliseconds: 700));
        await coalescer.pendingFlush;

        expect(
          spyHandler.recordedCalls,
          equals([
            [fileA.path, fileB.path, fileC.path],
          ]),
        );
        expect(bringToFrontCount, equals(1));
        expect(
          controller.queue.items.map((item) => item.uri).toList(),
          equals([fileA.path, fileB.path, fileC.path]),
        );

        coalescer.dispose();
        await settingsStore.flush();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
        await repo.close();
      },
    );

    test(
      'enforces 3 s hard max window and serializes overlapping handler invocations',
      () async {
        final clock = _FakeClockAndTimers(DateTime.utc(2026, 1, 1, 12));
        final flushes = <List<String>>[];
        final firstGate = Completer<void>();
        var activeHandlers = 0;
        var maxConcurrentHandlers = 0;

        final coalescer = OpenFilesCoalescer(
          clock: () => clock.now,
          timerFactory: clock.createTimer,
          parseArgs: (raw) => raw,
          onFlush: (paths, {required bringToFront}) async {
            activeHandlers++;
            if (activeHandlers > maxConcurrentHandlers) {
              maxConcurrentHandlers = activeHandlers;
            }
            flushes.add(paths);
            if (flushes.length == 1) {
              await firstGate.future;
            }
            activeHandlers--;
          },
        );

        // Continuously extend quiet window every 400 ms; must force flush at 3000 ms.
        for (var i = 0; i < 8; i++) {
          coalescer.addRawArgs(['song_$i.mp3']);
          if (i < 7) {
            clock.advance(const Duration(milliseconds: 400));
          }
        }
        expect(flushes, isEmpty);

        // At 2800 ms elapsed, remaining max is 200 ms -> fires at 3000 ms.
        clock.advance(const Duration(milliseconds: 199));
        expect(flushes, isEmpty);
        clock.advance(const Duration(milliseconds: 1));
        await Future<void>.delayed(Duration.zero);
        expect(flushes.length, equals(1));
        expect(flushes.first.length, equals(8));
        expect(activeHandlers, equals(1));

        // Second window fires while first handler is still blocked on firstGate.
        coalescer.addRawArgs(['next.mp3']);
        clock.advance(const Duration(milliseconds: 700));
        await Future<void>.delayed(Duration.zero);
        expect(flushes.length, equals(1));
        expect(maxConcurrentHandlers, equals(1));

        // Release first handler -> second flush proceeds sequentially.
        firstGate.complete();
        await coalescer.pendingFlush;
        expect(flushes.length, equals(2));
        expect(flushes[1], equals(const ['next.mp3']));
        expect(maxConcurrentHandlers, equals(1));

        coalescer.dispose();
      },
    );
  });
}
