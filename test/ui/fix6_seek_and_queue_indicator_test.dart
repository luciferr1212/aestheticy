import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/now_playing/seek_bar_helper.dart';
import 'package:aestheticy/ui/queue/widgets/queue_row.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/global_playback_keys.dart';
import 'package:aestheticy/ui/shell/widgets/bottom_bar_transport.dart';

class _RecordingEngine extends FakeAudioEngine {
  final List<Duration> seekHistory = [];

  @override
  Future<void> seek(Duration position) async {
    seekHistory.add(position);
    await super.seek(position);
  }
}

AudioSource _track(String id, {int durationMs = 180000}) => AudioSource(
      'file:///music/$id.mp3',
      extras: {
        'title': 'Track $id',
        'artist': 'Artist $id',
        'durationMs': '$durationMs',
      },
    );

void main() {
  group('FIX-6 S1 Seek Cascade Prevention', () {
    test('clampSeekTarget enforces 500ms end guard when duration > 1s and leaves short tracks unaffected', () {
      const total = Duration(seconds: 180);
      expect(
        clampSeekTarget(total, total, endGuard: kSeekEndGuard),
        equals(const Duration(milliseconds: 179500)),
      );
      expect(
        clampSeekTarget(
          const Duration(milliseconds: 179800),
          total,
          endGuard: kSeekEndGuard,
        ),
        equals(const Duration(milliseconds: 179500)),
      );

      // Short track (<= 1s) is unaffected by endGuard.
      const shortTrack = Duration(milliseconds: 800);
      expect(
        clampSeekTarget(shortTrack, shortTrack, endGuard: kSeekEndGuard),
        equals(shortTrack),
      );
    });

    testWidgets('BottomBarSeekBarLeaf: 30 onChanged drag updates cause 0 seeks during drag and 1 clamped seek on release', (tester) async {
      final engine = _RecordingEngine();
      await engine.init();
      final queue = PlaybackQueue();
      final controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      addTearDown(() async {
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([_track('1'), _track('2')]);
      engine.fakeDuration = const Duration(seconds: 180);
      engine.seekHistory.clear();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BottomBarSeekBarLeaf(
              engine: engine,
              hasTrack: true,
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pump();

      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChangeStart?.call(0.0);
      for (var i = 1; i <= 30; i++) {
        slider.onChanged?.call(i * 6000.0);
      }
      await tester.pump();
      expect(engine.seekHistory, isEmpty);

      // Release at the very end (180,000 ms) -> exactly 1 seek clamped to 179,500 ms.
      slider.onChangeEnd?.call(180000.0);
      await tester.pump();

      expect(engine.seekHistory.length, equals(1));
      expect(
        engine.seekHistory.single,
        equals(const Duration(milliseconds: 179500)),
      );
      expect(queue.currentIndex, equals(0));
    });

    testWidgets('BottomBarSeekBarLeaf: track change mid-drag abandons drag with zero seeks on release', (tester) async {
      final engine = _RecordingEngine();
      await engine.init();
      final queue = PlaybackQueue();
      final controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      addTearDown(() async {
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([_track('1'), _track('2')]);
      engine.fakeDuration = const Duration(seconds: 180);
      engine.seekHistory.clear();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BottomBarSeekBarLeaf(
              engine: engine,
              hasTrack: true,
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pump();

      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChangeStart?.call(10000.0);
      slider.onChanged?.call(175000.0);
      await tester.pump();

      // Track advances mid-drag.
      await controller.skipNext();
      await tester.pump();
      engine.seekHistory.clear();

      // Releasing the stale drag must NOT seek the new track.
      slider.onChangeEnd?.call(175000.0);
      await tester.pump();

      expect(queue.currentIndex, equals(1));
      expect(engine.seekHistory, isEmpty);
    });

    test('Held Right-arrow key near end of track clamps to duration - 500ms and does not flip tracks', () async {
      final engine = _RecordingEngine();
      await engine.init();
      final queue = PlaybackQueue();
      final controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(seekStepSeconds: 5),
      );
      final handler = GlobalPlaybackKeysHandler(
        controller: controller,
        engine: engine,
        settingsStore: settingsStore,
        volumeHudProvider: () => null,
        isInFullScreenOrMini: () => true,
      );
      addTearDown(() async {
        handler.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([_track('1'), _track('2')]);
      engine.fakeDuration = const Duration(seconds: 180);
      await controller.seek(const Duration(seconds: 178));
      engine.seekHistory.clear();

      final node = FocusNode();
      addTearDown(node.dispose);
      handler.handleKeyEvent(
        node,
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.arrowRight,
          logicalKey: LogicalKeyboardKey.arrowRight,
          timeStamp: Duration.zero,
        ),
      );

      expect(engine.seekHistory.length, equals(1));
      expect(
        engine.seekHistory.single,
        equals(const Duration(milliseconds: 179500)),
      );
      expect(queue.currentIndex, equals(0));
    });
  });

  group('FIX-6 S2 Queue Play-State Indicator', () {
    testWidgets('shows equalizer when playing, pause icon when paused, updates on state change, and respects reduceMotion/GlassQuality + EN/AR semantics', (tester) async {
      final engine = FakeAudioEngine();
      await engine.init();
      final queue = PlaybackQueue();
      final controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(
          reduceMotion: true,
          glassQuality: GlassQuality.full,
        ),
      );
      final glassController = GlassController(
        quality: GlassQuality.full,
        reduceMotion: true,
      );
      addTearDown(() async {
        glassController.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([_track('1')]);

      Widget buildApp({Locale locale = const Locale('en')}) {
        return SettingsScope(
          store: settingsStore,
          child: GlassScope(
            controller: glassController,
            child: MaterialApp(
              locale: locale,
              home: Scaffold(
                body: QueuePlayingIndicator(controller: controller),
              ),
            ),
          ),
        );
      }

      // Playing with reduceMotion=true -> equalizer present, NO running ticker (pumpAndSettle succeeds).
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queue_playing_indicator')), findsOneWidget);
      expect(find.byKey(const Key('queue_playing_equalizer')), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      expect(
        find.bySemanticsLabel(AppStrings.t('player.statusPlaying', language: 'en')),
        findsOneWidget,
      );

      // Pause -> updates to static pause icon + Paused semantics.
      await controller.pause();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queue_playing_equalizer')), findsNothing);
      expect(find.byIcon(Icons.pause), findsOneWidget);
      expect(
        find.bySemanticsLabel(AppStrings.t('player.statusPaused', language: 'en')),
        findsOneWidget,
      );

      // Arabic locale semantics.
      settingsStore.update((s) => s.copyWith(language: 'ar'));
      await tester.pumpWidget(buildApp(locale: const Locale('ar')));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(AppStrings.t('player.statusPaused', language: 'ar')),
        findsOneWidget,
      );

      // Resume with battery reduction enabled -> equalizer present, static (pumpAndSettle succeeds).
      glassController.reduceMotion = false;
      glassController.reduceEffectsForBattery = true;
      await controller.play();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queue_playing_equalizer')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
