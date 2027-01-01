import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_models.dart';
import 'package:aestheticy/features/lyrics/lyrics_offset_store.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/side_panel/eq_panel_controller.dart';
import 'package:aestheticy/features/side_panel/lyrics_panel_controller.dart';
import 'package:aestheticy/features/side_panel/queue_panel_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _FakeTimer implements Timer {
  final Duration duration;
  final VoidCallback _callback;
  bool _active = true;

  _FakeTimer(this.duration, this._callback);

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() {
    _active = false;
  }

  void fire() {
    if (!_active) return;
    _active = false;
    _callback();
  }
}

class _FakeLyricsRepository extends LyricsRepository {
  LyricsDocument? nextDocument;
  bool throwError = false;

  @override
  Future<LyricsResult> resolve({
    required String filePath,
    required String title,
    required String artist,
    String? album,
    required int durationMs,
    required String mode,
  }) async {
    if (throwError) {
      return const LyricsResultError(LyricsErrorReason.offline);
    }
    final doc = nextDocument;
    if (doc == null) return const LyricsResultNotFound();
    return LyricsResultFound(doc);
  }
}

class _UnsupportedEqEngine extends FakeAudioEngine {
  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
        exclusiveMode: false,
        gapless: false,
        equalizer: false,
        replayGain: true,
      );
}

void main() {
  group('QueuePanelController unit tests', () {
    late FakeAudioEngine engine;
    late PlaybackController playback;

    setUp(() async {
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
    });

    tearDown(() async {
      await playback.dispose();
      await engine.dispose();
    });

    test('exposes current, earlier/history, upcoming, reorder, remove, jump, clear, and scroll signal', () async {
      final ctrl = QueuePanelController(playbackController: playback);
      addTearDown(ctrl.dispose);

      expect(ctrl.isEmpty, isTrue);
      expect(ctrl.currentEntry, isNull);
      expect(ctrl.upcomingEntries, isEmpty);

      const tracks = [
        AudioSource('C:/Music/1.flac', extras: {'title': 'One'}),
        AudioSource('C:/Music/2.flac', extras: {'title': 'Two'}),
        AudioSource('C:/Music/3.flac', extras: {'title': 'Three'}),
        AudioSource('C:/Music/4.flac', extras: {'title': 'Four'}),
      ];
      await playback.playQueue(tracks);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.isEmpty, isFalse);
      expect(ctrl.currentIndex, 0);
      expect(ctrl.upcomingEntries.length, 3);
      expect(ctrl.hasEarlier, isFalse);
      final initialSignal = ctrl.scrollToCurrentSignal.value;

      // Jump to index 1 -> creates 1 earlier entry and increments scroll signal
      await ctrl.jumpToIndex(1);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.currentIndex, 1);
      expect(ctrl.earlierEntries.length, 1);
      expect(ctrl.hasEarlier, isTrue);
      expect(ctrl.upcomingEntries.length, 2);
      expect(ctrl.scrollToCurrentSignal.value, greaterThan(initialSignal));

      // Earlier toggle
      expect(ctrl.showEarlier, isFalse);
      ctrl.toggleEarlier();
      expect(ctrl.showEarlier, isTrue);

      // Reorder upcoming: swap Three (0) and Four (1)
      await ctrl.reorderUpcoming(0, 2);
      expect(ctrl.upcomingEntries.first.source.extras?['title'], 'Four');
      expect(ctrl.upcomingEntries.last.source.extras?['title'], 'Three');

      // Remove a single upcoming entry
      final idToRemove = ctrl.upcomingEntries.first.id;
      await ctrl.removeEntry(idToRemove);
      expect(ctrl.upcomingEntries.length, 1);

      // Clear upcoming preserves currently playing track
      await ctrl.clearUpcoming();
      expect(ctrl.upcomingEntries, isEmpty);
      expect(ctrl.currentEntry?.source.extras?['title'], 'Two');

      // Clear all empties queue completely
      await ctrl.clearAll();
      expect(ctrl.isEmpty, isTrue);
    });
  });

  group('LyricsPanelController unit tests', () {
    late Directory tempDir;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late SettingsStore settingsStore;
    late _FakeLyricsRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_lyr_panel_');
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      settingsStore.update((s) => s.copyWith(lyricsSource: 'localOnly'));
      await settingsStore.flush();
      repo = _FakeLyricsRepository();
    });

    tearDown(() async {
      await playback.dispose();
      await engine.dispose();
      settingsStore.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('maps synced, unsynced, instrumental, not-found, error, pause/resume timer, seek, and offset badge', () async {
      final timers = <_FakeTimer>[];
      final lyrics = LyricsController(
        playbackController: playback,
        repository: repo,
        settingsStore: settingsStore,
        offsetStore: LyricsOffsetStore(directory: tempDir),
      );
      addTearDown(lyrics.dispose);

      final panel = LyricsPanelController(
        lyricsController: lyrics,
        playbackController: playback,
        settingsStore: settingsStore,
        timerFactory: (duration, cb) {
          final t = _FakeTimer(duration, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(panel.dispose);

      // Synced with word timing
      repo.nextDocument = const LyricsDocument(
        kind: LyricsKind.synced,
        source: LyricsSourceOrigin.local,
        hasWordTiming: true,
        lines: [
          LyricsLine(
            startMs: 0,
            text: 'Salt on the glass',
            words: [
              LyricsWord(startMs: 0, endMs: 500, text: 'Salt'),
              LyricsWord(startMs: 500, endMs: 1000, text: 'on'),
            ],
          ),
          LyricsLine(startMs: 5000, text: 'Harbour lights go slow'),
        ],
      );
      engine.fakeDuration = const Duration(minutes: 3);
      await playback.playQueue(const [
        AudioSource('C:/Music/s1.flac', extras: {'title': 'Slow Tide'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.currentResolveFuture;

      expect(panel.status, LyricsPanelStatus.synced);
      expect(panel.source, LyricsSourceOrigin.local);
      expect(panel.shouldRunWordTicker, isTrue);

      // Ticker stops while paused
      await playback.pause();
      await Future<void>.delayed(Duration.zero);
      expect(panel.shouldRunWordTicker, isFalse);

      // Manual scroll pauses auto-follow for 4s, then resumes when fake timer fires
      expect(panel.isActivelyFollowing, isTrue);
      panel.onUserScroll();
      expect(panel.isAutoFollowPaused, isTrue);
      expect(panel.isActivelyFollowing, isFalse);
      expect(timers.last.duration, LyricsPanelController.kManualScrollPauseDuration);

      final signalBefore = panel.scrollToActiveLineSignal.value;
      timers.last.fire();
      expect(panel.isAutoFollowPaused, isFalse);
      expect(panel.isActivelyFollowing, isTrue);
      expect(panel.scrollToActiveLineSignal.value, greaterThan(signalBefore));

      // Click-to-seek forwards to PlaybackController
      await panel.seekToLine(const LyricsLine(startMs: 5000, text: 'Line 2'));
      expect(engine.currentPosition, const Duration(milliseconds: 5000));

      // Timing offset badge shows only when offset != 0
      expect(panel.showTimingOffsetBadge, isFalse);
      await lyrics.setOffset(300);
      expect(panel.showTimingOffsetBadge, isTrue);
      await lyrics.resetOffset();
      expect(panel.showTimingOffsetBadge, isFalse);

      // Unsynced state
      repo.nextDocument = const LyricsDocument(
        kind: LyricsKind.plain,
        source: LyricsSourceOrigin.embedded,
        hasWordTiming: false,
        lines: [LyricsLine(startMs: 0, text: 'Plain line')],
      );
      await playback.playQueue(const [
        AudioSource('C:/Music/s2.flac', extras: {'title': 'Plain'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.currentResolveFuture;
      expect(panel.status, LyricsPanelStatus.unsynced);

      // Instrumental state
      repo.nextDocument = const LyricsDocument(
        kind: LyricsKind.instrumental,
        source: LyricsSourceOrigin.lrclib,
        hasWordTiming: false,
        lines: [],
      );
      await playback.playQueue(const [
        AudioSource('C:/Music/s3.flac', extras: {'title': 'Inst'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.currentResolveFuture;
      expect(panel.status, LyricsPanelStatus.instrumental);

      // Not found state
      repo.nextDocument = null;
      await playback.playQueue(const [
        AudioSource('C:/Music/s4.flac', extras: {'title': 'Missing'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.currentResolveFuture;
      expect(panel.status, LyricsPanelStatus.notFound);

      // Error state
      repo.throwError = true;
      await playback.playQueue(const [
        AudioSource('C:/Music/s5.flac', extras: {'title': 'Err'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.currentResolveFuture;
      expect(panel.status, LyricsPanelStatus.error);
    });
  });

  group('EqPanelController unit tests', () {
    late Directory tempDir;
    late FakeAudioEngine engine;
    late SettingsStore settingsStore;
    late EqStore eqStore;
    late EqController eqController;
    late AudioSettingsApplier applier;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_eq_panel_');
      engine = FakeAudioEngine();
      await engine.init();
      settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      eqStore = EqStore(directory: tempDir);
      await eqStore.init();
      eqController = EqController(engine: engine, store: eqStore);
      applier = AudioSettingsApplier(
        engine: engine,
        settingsStore: settingsStore,
      );
    });

    tearDown(() async {
      eqController.dispose();
      eqStore.dispose();
      settingsStore.dispose();
      await engine.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('drives enabled toggle, preset selection, band gain edit, reset, and disableAllProcessing', () async {
      final ctrl = EqPanelController(
        eqController: eqController,
        audioSettingsApplier: applier,
        settingsStore: settingsStore,
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.isSupported, isTrue);
      expect(ctrl.enabled, isFalse);
      expect(ctrl.presetId, 'flat');

      // Enable & apply preset
      await ctrl.setEnabled(true);
      expect(ctrl.enabled, isTrue);

      await ctrl.applyPreset('warm');
      expect(ctrl.presetId, 'warm');
      expect(ctrl.gains.first, 3.0);
      expect(ctrl.preampDb, -3.0);

      // Edit band -> flips preset to 'custom'
      await ctrl.setBand(0, 6.0);
      expect(ctrl.gains.first, 6.0);
      expect(ctrl.presetId, 'custom');

      // Reset -> returns to flat, keeps enabled true
      await ctrl.reset();
      expect(ctrl.presetId, 'flat');
      expect(ctrl.gains.every((g) => g == 0.0), isTrue);
      expect(ctrl.enabled, isTrue);

      // Disable all processing turns off EQ and ReplayGain
      await applier.setReplayGainMode(ReplayGainMode.track);
      expect(ctrl.isAllProcessingDisabled, isFalse);
      final res = await ctrl.disableAllProcessing();
      expect(res.isOk, isTrue);
      expect(ctrl.enabled, isFalse);
      expect(settingsStore.settings.replayGainMode, 'off');
      expect(ctrl.isAllProcessingDisabled, isTrue);
    });

    test('reports unsupported when engine lacks equalizer capability', () async {
      final unsupportedEngine = _UnsupportedEqEngine();
      await unsupportedEngine.init();
      addTearDown(unsupportedEngine.dispose);

      final unsupportedEq = EqController(
        engine: unsupportedEngine,
        store: eqStore,
      );
      addTearDown(unsupportedEq.dispose);

      final ctrl = EqPanelController(eqController: unsupportedEq);
      addTearDown(ctrl.dispose);

      expect(ctrl.isSupported, isFalse);
      final err = await ctrl.setEnabled(true);
      expect(err, AudioSettingsError.unsupported);
    });
  });
}
