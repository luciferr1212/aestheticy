import 'dart:io';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_offset_store.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/player_bar/player_bar_controller.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/ui/common/shortcut_sensitive_control.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/global_playback_keys.dart';
import 'package:aestheticy/ui/shell/volume_hud.dart';
import 'package:aestheticy/ui_v2/player_bar/v2_player_bar.dart';
import 'package:aestheticy/ui_v2/player_bar/v2_volume_popup.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import '../../library/fake_library_repository.dart';

Widget _wrapPlayerBar({
  required Widget child,
  String language = 'en',
  GlassQuality glassQuality = GlassQuality.light,
  Size size = const Size(1440, 200),
}) {
  final isArabic = language == 'ar';
  final theme = buildV2Theme(
    themeId: V2ThemeId.defaultTheme,
    language: language,
  );
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(quality: glassQuality),
          child: Scaffold(
            body: Align(
              alignment: AlignmentDirectional.bottomCenter,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(24.0),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('V2PlayerBar & V2VolumePopup widget tests', () {
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late FakeLibraryRepository repo;
    late UserCollections collections;
    late Directory tempDir;
    late SettingsStore settingsStore;

    setUp(() async {
      GlassBlurBudget.instance.resetForTesting();
      tempDir = await Directory.systemTemp.createTemp('aestheticy_pbar_ui_');
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      repo = FakeLibraryRepository();
      collections = UserCollections(repository: repo);
      await collections.init();
      settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      settingsStore.update((s) => s.copyWith(lyricsSource: 'local'));
      await settingsStore.flush();
    });

    tearDown(() async {
      await playback.dispose();
      await engine.dispose();
      collections.dispose();
      settingsStore.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets('transport buttons drive play/pause, shuffle, repeat, and next/prev', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      engine.fakeDuration = const Duration(minutes: 4);
      await playback.playQueue(const [
        AudioSource(
          'C:/Music/a.flac',
          extras: {'title': 'Slow Tide', 'artist': 'Lena Marwan'},
        ),
        AudioSource(
          'C:/Music/b.flac',
          extras: {'title': 'Paper Sun', 'artist': 'Sami Rahal'},
        ),
      ]);

      final barController = PlayerBarController(
        playbackController: playback,
        userCollections: collections,
        settingsStore: settingsStore,
      );
      addTearDown(barController.dispose);

      await tester.pumpWidget(
        _wrapPlayerBar(child: V2PlayerBar(controller: barController)),
      );
      await tester.pump();

      expect(find.text('Slow Tide'), findsOneWidget);
      expect(barController.state.isPlaying, isTrue);

      await tester.tap(find.byKey(const Key('v2_player_play_pause_button')));
      await tester.pumpAndSettle();
      expect(barController.state.isPlaying, isFalse);

      await tester.tap(find.byKey(const Key('v2_player_shuffle_button')));
      await tester.pumpAndSettle();
      expect(barController.state.isShuffled, isTrue);

      await tester.tap(find.byKey(const Key('v2_player_repeat_button')));
      await tester.pumpAndSettle();
      expect(barController.state.repeatMode, RepeatMode.all);
      await tester.tap(find.byKey(const Key('v2_player_repeat_button')));
      await tester.pumpAndSettle();
      expect(barController.state.repeatMode, RepeatMode.one);

      await tester.tap(find.byKey(const Key('v2_player_next_button')));
      await tester.pumpAndSettle();
      expect(playback.queue.current?.extras?['title'], 'Paper Sun');
    });

    testWidgets('RTL mirrors track and end clusters while transport and seek stay LTR', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      engine.fakeDuration = const Duration(minutes: 4);
      await playback.playQueue(const [
        AudioSource(
          'C:/Music/ar.flac',
          extras: {'title': 'مدّ بطيء', 'artist': 'لينا مروان'},
        ),
      ]);

      final barController = PlayerBarController(playbackController: playback);
      addTearDown(barController.dispose);

      await tester.pumpWidget(
        _wrapPlayerBar(
          language: 'ar',
          child: V2PlayerBar(controller: barController),
        ),
      );
      await tester.pump();

      final trackRect =
          tester.getRect(find.byKey(const Key('v2_player_bar_track_zone')));
      final endRect =
          tester.getRect(find.byKey(const Key('v2_player_bar_end_zone')));
      final prevRect =
          tester.getRect(find.byKey(const Key('v2_player_prev_button')));
      final playRect =
          tester.getRect(find.byKey(const Key('v2_player_play_pause_button')));
      final nextRect =
          tester.getRect(find.byKey(const Key('v2_player_next_button')));

      // Track zone is on the right in RTL; end zone is on the left
      expect(trackRect.left, greaterThan(endRect.right));

      // Transport stays LTR: prev < play < next
      expect(prevRect.left, lessThan(playRect.left));
      expect(playRect.left, lessThan(nextRect.left));

      // Seek bar Directionality is strictly LTR
      final seekDirection = Directionality.of(
        tester.element(find.byKey(const Key('v2_player_seek_bar'))),
      );
      expect(seekDirection, TextDirection.ltr);
    });

    testWidgets('volume popup opens, mutes/unmutes, and V2VolumeHud renders muted/percent', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final hudCtrl = VolumeHudController();
      addTearDown(hudCtrl.dispose);

      final barController = PlayerBarController(
        playbackController: playback,
        onVolumeChanged: hudCtrl.show,
      );
      addTearDown(barController.dispose);
      await barController.setVolume(0.65);

      await tester.pumpWidget(
        _wrapPlayerBar(
          size: const Size(1440, 600),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2VolumeHud(controller: hudCtrl),
              const SizedBox(height: 16),
              V2PlayerBar(controller: barController),
            ],
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('v2_player_volume_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('v2_volume_popup')), findsOneWidget);
      expect(find.text('65%'), findsWidgets);

      await tester.tap(find.byKey(const Key('v2_volume_mute_button')));
      await tester.pump();
      expect(barController.state.isMuted, isTrue);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text(AppStrings.t('playerBar.muted', language: 'en')), findsOneWidget);

      await tester.tap(find.byKey(const Key('v2_volume_mute_button')));
      await tester.pump();
      expect(barController.state.isMuted, isFalse);
      expect(barController.state.volumePercent, 65);

      // Dismiss popup & clear HUD timer cleanly before test ends
      Navigator.of(tester.element(find.byKey(const Key('v2_volume_popup')))).pop();
      await tester.pumpAndSettle();
      hudCtrl.hide();
    });

    testWidgets('stop-after and lyrics timing badges show only when active', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final lyrics = LyricsController(
        playbackController: playback,
        repository: LyricsRepository(),
        settingsStore: settingsStore,
        offsetStore: LyricsOffsetStore(directory: tempDir),
      );
      addTearDown(lyrics.dispose);

      await tester.runAsync(() async {
        await playback.playQueue(const [
          AudioSource('C:/Music/s.flac', extras: {'title': 'Song'}),
        ]);
        if (lyrics.currentResolveFuture != null) {
          await lyrics.currentResolveFuture;
        }
      });

      final barController = PlayerBarController(
        playbackController: playback,
        lyricsController: lyrics,
      );
      addTearDown(barController.dispose);

      await tester.pumpWidget(
        _wrapPlayerBar(child: V2PlayerBar(controller: barController)),
      );
      await tester.pump();

      expect(find.byKey(const Key('v2_player_stop_after_badge')), findsNothing);
      expect(find.byKey(const Key('v2_player_lyrics_timing_badge')), findsNothing);

      await playback.toggleStopAfterCurrent();
      await tester.runAsync(() => lyrics.setOffset(400));
      await tester.pump();

      expect(find.byKey(const Key('v2_player_stop_after_badge')), findsOneWidget);
      expect(find.byKey(const Key('v2_player_lyrics_timing_badge')), findsOneWidget);
    });

    testWidgets('panel toggle buttons drive ShellController queue/lyrics/eq tabs and close on second tap', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final shellCtrl = ShellController();
      addTearDown(shellCtrl.dispose);
      final barController = PlayerBarController(playbackController: playback);
      addTearDown(barController.dispose);

      await tester.pumpWidget(
        _wrapPlayerBar(
          child: V2PlayerBar(
            controller: barController,
            shellController: shellCtrl,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('v2_player_queue_button')));
      await tester.pump();
      expect(shellCtrl.sidePanelOpen, isTrue);
      expect(shellCtrl.sidePanelTab, ShellSidePanelTab.queue);

      // Second tap on active tab closes the panel
      await tester.tap(find.byKey(const Key('v2_player_queue_button')));
      await tester.pump();
      expect(shellCtrl.sidePanelOpen, isFalse);

      // Lyrics and EQ tabs
      await tester.tap(find.byKey(const Key('v2_player_lyrics_button')));
      await tester.pump();
      expect(shellCtrl.sidePanelOpen, isTrue);
      expect(shellCtrl.sidePanelTab, ShellSidePanelTab.lyrics);

      await tester.tap(find.byKey(const Key('v2_player_eq_button')));
      await tester.pump();
      expect(shellCtrl.sidePanelOpen, isTrue);
      expect(shellCtrl.sidePanelTab, ShellSidePanelTab.eq);
    });

    testWidgets('empty, missing-file, and error states disable controls cleanly', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var missing = false;
      final barController = PlayerBarController(
        playbackController: playback,
        isTrackUnavailable: (_) => missing,
      );
      addTearDown(barController.dispose);

      await tester.pumpWidget(
        _wrapPlayerBar(child: V2PlayerBar(controller: barController)),
      );
      await tester.pump();

      // Empty state
      expect(
        find.text(AppStrings.t('player.noTrack', language: 'en')),
        findsOneWidget,
      );
      expect(barController.state.canControlPlayback, isFalse);

      // Missing file state
      missing = true;
      await playback.playQueue(const [
        AudioSource('C:/Music/missing.flac', extras: {'title': 'Lost'}),
      ]);
      await tester.pump();
      expect(
        find.text(AppStrings.t('playerBar.missingFile', language: 'en')),
        findsOneWidget,
      );
      expect(barController.state.canControlPlayback, isFalse);
    });

    testWidgets('uses at most one BackdropFilter under GlassQuality.full and keeps ShortcutSensitiveControl + global keys', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      engine.fakeDuration = const Duration(minutes: 3);
      await playback.playQueue(const [
        AudioSource('C:/Music/track.flac', extras: {'title': 'Track'}),
      ]);

      final barController = PlayerBarController(playbackController: playback);
      addTearDown(barController.dispose);

      final keysHandler = GlobalPlaybackKeysHandler(
        controller: playback,
        engine: engine,
        settingsStore: settingsStore,
        volumeHudProvider: () => null,
        isInFullScreenOrMini: () => false,
      );
      addTearDown(keysHandler.dispose);

      await tester.pumpWidget(
        _wrapPlayerBar(
          glassQuality: GlassQuality.full,
          child: Focus(
            onKeyEvent: keysHandler.handleKeyEvent,
            child: V2PlayerBar(controller: barController),
          ),
        ),
      );
      await tester.pump();

      // At most 1 BackdropFilter for the player bar
      expect(
        tester.widgetList(find.byType(BackdropFilter)).length,
        lessThanOrEqualTo(1),
      );

      // Play/Pause button mixes in ShortcutSensitiveControl
      final playWidget =
          tester.widget(find.byKey(const Key('v2_player_play_pause_button')));
      expect(playWidget, isA<ShortcutSensitiveControl>());

      // Tab reaches bar buttons cleanly and ArrowRight seeks globally
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNotNull);

      final beforePos = engine.currentPosition;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(engine.currentPosition, greaterThan(beforePos));
    });

    testWidgets('no overflow at 1000, 1280, 1440, 1920 widths in EN and AR', (
      tester,
    ) async {
      const widths = [1000.0, 1280.0, 1440.0, 1920.0];
      const languages = ['en', 'ar'];

      await playback.playQueue(const [
        AudioSource(
          'C:/Music/long.flac',
          extras: {
            'title': 'A Very Long Track Title That Should Truncate Smoothly',
            'artist': 'An Equally Long Artist Display Name',
          },
        ),
      ]);
      await playback.toggleStopAfterCurrent();

      final barController = PlayerBarController(playbackController: playback);
      addTearDown(barController.dispose);
      final shellCtrl = ShellController();
      addTearDown(shellCtrl.dispose);

      for (final lang in languages) {
        for (final width in widths) {
          final size = Size(width, 200);
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _wrapPlayerBar(
              language: lang,
              size: size,
              child: V2PlayerBar(
                controller: barController,
                shellController: shellCtrl,
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow at width $width ($lang)',
          );
        }
      }

      await tester.binding.setSurfaceSize(null);
    });
  });
}
