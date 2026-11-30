import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/mini_player/mini_player_controller.dart';
import 'package:aestheticy/ui/mini_player/mini_player_view.dart';
import 'package:aestheticy/ui/now_playing/now_playing_view.dart';
import 'package:aestheticy/ui/queue/queue_view.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/app_shortcuts.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/settings/shortcuts_cheat_sheet_dialog.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import 'package:aestheticy/ui/shell/bottom_now_playing_bar.dart';
import 'package:aestheticy/ui/shell/global_playback_keys.dart';
import 'package:aestheticy/ui/shell/volume_hud.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';

import '../library/fake_library_repository.dart';

class _SpyScanService extends ScanService {
  int rescanAllCalls = 0;
  bool? lastForceReindex;

  _SpyScanService({required super.repository});

  @override
  Future<void> rescanAll({bool forceReindex = false}) async {
    rescanAllCalls++;
    lastForceReindex = forceReindex;
  }
}

void main() {
  group('Stop after current track UI & Legacy tag repair Settings UI', () {
    late Directory tempDir;
    late FakeAudioEngine engine;
    late PlaybackQueue queue;
    late PlaybackController controller;
    late SettingsStore settingsStore;
    late AppNavigator navigator;
    late FakeLibraryRepository repository;
    late UserCollections collections;
    late ArtistNameStore artistNameStore;

    const tracks = [
      AudioSource(
        'file:///music/1.mp3',
        extras: {
          'title': 'محمد عبد الوهاب - أغنية',
          'artist': 'محمد عبد الوهاب',
          'album': 'كلاسيك',
          'rawTitle': 'ãÍãÏ ÚÈÏ ÇáæåÇÈ - ÃÛäíÉ',
          'durationMs': '180000',
        },
      ),
      AudioSource(
        'file:///music/2.mp3',
        extras: {
          'title': 'Track Two',
          'artist': 'Artist Two',
          'album': 'Album Two',
          'durationMs': '200000',
        },
      ),
    ];

    setUp(() async {
      GlassBlurBudget.instance.resetForTesting();
      tempDir = Directory.systemTemp.createTempSync('s1_qw2c_ui_');
      engine = FakeAudioEngine();
      await engine.init();
      queue = PlaybackQueue();
      controller = PlaybackController(
        engine: engine,
        queue: queue,
        fadeProfile: FadeProfile.off,
      );
      await controller.init();
      settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          language: 'en',
          glassQuality: GlassQuality.off,
          reduceMotion: true,
          lyricsSource: 'off',
        ),
      );
      await settingsStore.init();
      navigator = AppNavigator();
      repository = FakeLibraryRepository();
      collections = UserCollections(repository: repository);
      await collections.init();
      artistNameStore = ArtistNameStore(directory: tempDir);
      await artistNameStore.init();
    });

    tearDown(() async {
      artistNameStore.dispose();
      collections.dispose();
      await controller.dispose();
      await engine.dispose();
      settingsStore.dispose();
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    Widget wrapShell({
      required String lang,
      required Widget child,
    }) {
      return SettingsScope(
        store: settingsStore,
        child: ArtistNameScope(
          store: artistNameStore,
          child: UserCollectionsScope(
            collections: collections,
            child: GlassScope(
              controller: GlassController(),
              child: MaterialApp(
                locale: Locale(lang),
                theme: buildAppTheme(),
                home: Directionality(
                  textDirection:
                      lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                  child: Scaffold(body: child),
                ),
              ),
            ),
          ),
        ),
      );
    }

    for (final lang in ['en', 'ar']) {
      testWidgets(
        'Queue row menu, badge, Now Playing overflow/indicator, Bottom bar, and Mini player ($lang)',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          settingsStore.update((s) => s.copyWith(language: lang));
          await controller.playQueue(tracks);

          // 1. QueueView: current row menu has toggle & renders badge; non-current row omits toggle.
          await tester.pumpWidget(
            wrapShell(
              lang: lang,
              child: QueueView(
                controller: controller,
                navigator: navigator,
                settingsStore: settingsStore,
                userCollections: collections,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));

          expect(find.byKey(const Key('queue_row_stop_after_badge')), findsNothing);

          // Non-current row (index 1) menu must NOT have stop_after_current.
          await tester.tap(find.byKey(const Key('queue_row_menu_1')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.byKey(const Key('queue_menu_stop_after_current')), findsNothing);
          // Dismiss menu.
          await tester.tapAt(const Offset(10, 10));
          await tester.pump(const Duration(milliseconds: 50));

          // Current row (index 0) menu toggles stop_after_current and shows badge.
          await tester.tap(find.byKey(const Key('queue_row_menu_0')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.byKey(const Key('queue_menu_stop_after_current')), findsOneWidget);
          await tester.tap(find.byKey(const Key('queue_menu_stop_after_current')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();

          expect(controller.isStopAfterCurrentArmed, isTrue);
          expect(find.byKey(const Key('queue_row_stop_after_badge')), findsOneWidget);

          // 2. NowPlayingView shows indicator, overflow toggle, and read-only repaired badge.
          await tester.pumpWidget(
            wrapShell(
              lang: lang,
              child: NowPlayingView(
                controller: controller,
                engine: engine,
                navigator: navigator,
                settingsStore: settingsStore,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));

          expect(find.byKey(const Key('now_playing_stop_after_indicator')), findsOneWidget);
          expect(find.byKey(const Key('now_playing_repaired_tags_badge')), findsOneWidget);
          expect(find.byKey(const Key('now_playing_overflow_button')), findsOneWidget);

          // 3. BottomNowPlayingBar shows indicator when armed.
          await tester.pumpWidget(
            wrapShell(
              lang: lang,
              child: BottomNowPlayingBar(
                controller: controller,
                navigator: navigator,
                settingsStore: settingsStore,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));

          expect(find.byKey(const Key('bottom_bar_stop_after_indicator')), findsOneWidget);

          // 4. MiniPlayerView shows indicator ONLY (no menu/button to toggle) when armed.
          final fakeWindow = FakeWindowService();
          addTearDown(fakeWindow.dispose);
          final miniCtrl = MiniPlayerController(
            windowService: fakeWindow,
            settingsStore: settingsStore,
          );
          addTearDown(miniCtrl.dispose);

          await tester.pumpWidget(
            wrapShell(
              lang: lang,
              child: MiniPlayerView(
                controller: miniCtrl,
                playbackController: controller,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));

          expect(find.byKey(const Key('mini_player_stop_after_indicator')), findsOneWidget);

          // Disarm via NowPlayingView overflow menu and confirm indicators disappear.
          await tester.pumpWidget(
            wrapShell(
              lang: lang,
              child: NowPlayingView(
                controller: controller,
                engine: engine,
                navigator: navigator,
                settingsStore: settingsStore,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.byKey(const Key('now_playing_overflow_button')));
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.byKey(const Key('now_playing_stop_after_menu_item')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();

          expect(controller.isStopAfterCurrentArmed, isFalse);
          expect(find.byKey(const Key('now_playing_stop_after_indicator')), findsNothing);
          await tester.pump(const Duration(milliseconds: 500));
        },
        timeout: const Timeout(Duration(seconds: 20)),
      );
    }

    testWidgets(
      'Ctrl+Shift+S toggles stopAfterCurrent and appears in shortcuts cheat sheet',
      (tester) async {
        await controller.playQueue(tracks);

        final hud = VolumeHudController();
        addTearDown(hud.dispose);
        final handler = GlobalPlaybackKeysHandler(
          controller: controller,
          engine: engine,
          settingsStore: settingsStore,
          volumeHudProvider: () => hud,
          isInFullScreenOrMini: () => false,
        );
        addTearDown(handler.dispose);

        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          wrapShell(
            lang: 'en',
            child: Focus(
              focusNode: focusNode,
              autofocus: true,
              onKeyEvent: handler.handleKeyEvent,
              child: const ShortcutsCheatSheetDialog(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Stop after current track'), findsOneWidget);
        expect(find.text('S'), findsWidgets);
        expect(
          shortcutById(AppShortcutId.stopAfterCurrent).keyCombination,
          equals('Ctrl + Shift + S'),
        );

        // Press Ctrl + Shift + S outside dialog (test handler directly on normal focus).
        await tester.pumpWidget(
          wrapShell(
            lang: 'en',
            child: Focus(
              focusNode: focusNode,
              autofocus: true,
              onKeyEvent: handler.handleKeyEvent,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        expect(controller.isStopAfterCurrentArmed, isTrue);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        expect(controller.isStopAfterCurrentArmed, isFalse);
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );

    test('SettingsStore migrates v4 -> v5 with repairLegacyTagEncoding default ON',
        () async {
      final migDir = Directory.systemTemp.createTempSync('settings_v5_mig_');
      addTearDown(() {
        if (migDir.existsSync()) migDir.deleteSync(recursive: true);
      });

      File(p.join(migDir.path, 'ui_settings.json')).writeAsStringSync(
        jsonEncode({'schemaVersion': 4, 'language': 'ar'}),
      );

      final migratedStore = SettingsStore(directory: migDir);
      addTearDown(migratedStore.dispose);
      await migratedStore.init();

      expect(migratedStore.settings.language, equals('ar'));
      expect(migratedStore.settings.repairLegacyTagEncoding, isTrue);
    });

    testWidgets(
      'Settings Library repair toggle updates setting and offers Rescan library to apply?',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final spyScan = _SpyScanService(repository: repository);
        addTearDown(spyScan.dispose);

        await tester.pumpWidget(
          wrapShell(
            lang: 'en',
            child: SettingsView(
              engine: engine,
              repository: repository,
              settingsStore: settingsStore,
              navigator: navigator,
              audioSettingsApplier: AudioSettingsApplier(
                engine: engine,
                settingsStore: settingsStore,
              ),
              artistNameStore: artistNameStore,
              scanService: spyScan,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        final switchFinder =
            find.byKey(const Key('settings_repair_tag_encoding_switch'));
        await tester.scrollUntilVisible(
          switchFinder,
          200.0,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(switchFinder);
        await tester.pump();
        await tester.tap(switchFinder);
        await tester.pump(const Duration(milliseconds: 100));

        expect(settingsStore.settings.repairLegacyTagEncoding, isFalse);
        expect(find.text('Rescan library to apply?'), findsOneWidget);

        await tester.tap(find.byKey(const Key('repair_tags_rescan_confirm')));
        await tester.pump(const Duration(milliseconds: 50));

        expect(spyScan.rescanAllCalls, equals(1));
        expect(spyScan.lastForceReindex, isTrue);
        await tester.pump(const Duration(milliseconds: 500));
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );
  });
}
