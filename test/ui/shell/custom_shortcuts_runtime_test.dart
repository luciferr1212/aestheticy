import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/mini_player/mini_player_controller.dart';
import 'package:aestheticy/ui/mini_player/mini_player_view.dart';
import 'package:aestheticy/ui/now_playing/full_screen_view.dart';
import 'package:aestheticy/ui/queue/queue_content.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import 'package:aestheticy/ui/shell/app_shell.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';

void main() {
  group('Custom Shortcuts Runtime & Focus Guard Tests', () {
    late FakeAudioEngine engine;
    late PlaybackQueue queue;
    late PlaybackController controller;
    late SqliteLibraryRepository repository;
    late ScanService scanService;
    late SettingsStore settingsStore;
    late GlassController glassController;
    late AppNavigator navigator;

    setUp(() async {
      engine = FakeAudioEngine();
      await engine.init();
      queue = PlaybackQueue();
      controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      repository = SqliteLibraryRepository.inMemory();
      scanService = ScanService(repository: repository);
      settingsStore = SettingsStore(
        initialSettings: const AppSettings(
          language: 'en',
          userName: 'mido',
          glassQuality: GlassQuality.off,
          reduceMotion: true,
          volume: 0.8,
        ),
      );
      glassController = GlassController();
      settingsStore.bindGlassController(glassController);
      navigator = AppNavigator();
    });

    tearDown(() async {
      settingsStore.dispose();
      scanService.dispose();
      await repository.close();
      await controller.dispose();
      await engine.dispose();
    });

    Widget buildShellApp() {
      return GlassScope(
        controller: glassController,
        child: SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(),
            home: AppShell(
              engine: engine,
              controller: controller,
              repository: repository,
              scanService: scanService,
              settingsStore: settingsStore,
              navigator: navigator,
            ),
          ),
        ),
      );
    }

    testWidgets(
      'single-key rebound shortcuts do not fire in TextField, Ctrl combos preserve today rules, and Glass button Space guard holds',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await repository.addFolder('C:\\Music');
        const t1 = AudioSource('file:///music/1.mp3', extras: {'durationMs': '30000'});
        const t2 = AudioSource('file:///music/2.mp3', extras: {'durationMs': '30000'});
        await controller.playQueue([t1, t2], startIndex: 0);

        // Rebind playPause -> KeyP, mute -> Space (clearing Space from playPause),
        // quickSearch -> KeyF.
        settingsStore.update((s) => s.copyWith(
              shortcutOverrides: {
                'playback.togglePause': 'KeyP',
                'volume.mute': 'Space',
                'search.quick': 'KeyF',
              },
            ));

        navigator.navigateTo(AppDestination.tracks);
        await tester.pumpWidget(buildShellApp());
        await tester.pumpAndSettle();

        // Focus search TextField
        final textField = find.byType(TextField).first;
        await tester.tap(textField);
        await tester.pumpAndSettle();

        expect(controller.currentState, equals(PlaybackState.playing));

        // 1. Single-key rebound shortcuts MUST NOT fire while TextField has focus
        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pump();
        expect(controller.currentState, equals(PlaybackState.playing));

        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
        await tester.pump();
        expect(find.byKey(const Key('quick_search_scrim')), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(settingsStore.settings.volume, closeTo(0.8, 0.001));

        // 2. Ctrl+Up/Down & Ctrl+Right keep working in TextField; Ctrl+/ stays blocked
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(settingsStore.settings.volume, closeTo(0.75, 0.001));

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(controller.queue.current?.uri, equals('file:///music/2.mp3'));

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.slash);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(find.byKey(const Key('shortcuts_cheat_sheet_dialog')), findsNothing);

        // 3. Focus a GlassIconButton -> Space activates the button and does NOT fire volume.mute
        final shuffleFinder = find.byKey(const Key('bottom_bar_shuffle_button'));
        final shuffleDetector = find.descendant(
          of: shuffleFinder,
          matching: find.byType(GestureDetector),
        );
        Focus.of(tester.element(shuffleDetector.first)).requestFocus();
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(controller.queue.isShuffled, isTrue);
        expect(settingsStore.settings.volume, closeTo(0.75, 0.001));

        // 4. Move focus back to AppShell Scaffold -> KeyP toggles play/pause and Space mutes
        final shellScaffold = find.descendant(
          of: find.byType(AppShell),
          matching: find.byType(Scaffold),
        );
        Focus.of(tester.element(shellScaffold.first)).requestFocus();
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pump();
        expect(controller.currentState, equals(PlaybackState.paused));

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(settingsStore.settings.volume, closeTo(0.0, 0.001));

        // Unmute via Space again restores 0.75
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(settingsStore.settings.volume, closeTo(0.75, 0.001));

        await tester.pump(const Duration(milliseconds: 500));
      },
    );

    testWidgets('rebound shortcuts work in MiniPlayerView, FullScreenView, and QueueContent',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const t1 = AudioSource('file:///music/1.mp3', extras: {'title': 'One', 'durationMs': '30000'});
      const t2 = AudioSource('file:///music/2.mp3', extras: {'title': 'Two', 'durationMs': '30000'});
      const t3 = AudioSource('file:///music/3.mp3', extras: {'title': 'Three', 'durationMs': '30000'});
      await controller.playQueue([t1, t2, t3], startIndex: 0);

      settingsStore.update((s) => s.copyWith(
            shortcutOverrides: {
              'playback.togglePause': 'KeyP',
              'volume.overlayUp': 'KeyU',
              'queue.moveUp': 'Ctrl+Alt+ArrowUp',
            },
          ));

      // 1. MiniPlayerView honors rebound playback.togglePause & volume.overlayUp
      final fakeWindow = FakeWindowService();
      final miniCtrl = MiniPlayerController(
        windowService: fakeWindow,
        settingsStore: settingsStore,
      );
      await tester.pumpWidget(
        GlassScope(
          controller: glassController,
          child: SettingsScope(
            store: settingsStore,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: MiniPlayerView(
                controller: miniCtrl,
                playbackController: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.currentState, equals(PlaybackState.playing));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      await tester.pump();
      expect(controller.currentState, equals(PlaybackState.paused));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
      await tester.pump();
      expect(settingsStore.settings.volume, closeTo(0.85, 0.001));
      miniCtrl.dispose();

      // 2. FullScreenView inside AppShell honors rebound volume.overlayUp & Esc exit
      navigator.navigateTo(AppDestination.fullScreen);
      await tester.pumpWidget(buildShellApp());
      await tester.pumpAndSettle();
      expect(find.byType(FullScreenView), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
      await tester.pump();
      expect(settingsStore.settings.volume, closeTo(0.90, 0.001));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(FullScreenView), findsNothing);

      // 3. QueueContent honors rebound queue.moveUp (Ctrl+Alt+Up)
      await tester.pumpWidget(
        GlassScope(
          controller: glassController,
          child: SettingsScope(
            store: settingsStore,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: Scaffold(
                body: QueueContent(
                  controller: controller,
                  navigator: navigator,
                  settingsStore: settingsStore,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Select third track ('Three') via ArrowDown x2 (without playing it) then move up with Ctrl+Alt+ArrowUp
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(controller.queue.entries[1].source.uri, equals('file:///music/3.mp3'));

      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
