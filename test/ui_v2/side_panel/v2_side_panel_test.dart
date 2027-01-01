import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_models.dart';
import 'package:aestheticy/features/lyrics/lyrics_offset_store.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/features/side_panel/eq_panel_controller.dart';
import 'package:aestheticy/features/side_panel/lyrics_panel_controller.dart';
import 'package:aestheticy/features/side_panel/queue_panel_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/side_panel/v2_side_panel.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';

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

class _FakeTimer implements Timer {
  final VoidCallback _cb;
  bool _active = true;

  _FakeTimer(this._cb);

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
    _cb();
  }
}

Widget _wrapPanel({
  required Widget child,
  String language = 'en',
  GlassQuality glassQuality = GlassQuality.light,
  Size size = const Size(360, 720),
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
            body: SizedBox(
              width: size.width,
              height: size.height,
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('V2SidePanel widget tests', () {
    late Directory tempDir;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late SettingsStore settingsStore;
    late EqStore eqStore;
    late EqController eqController;
    late AudioSettingsApplier applier;
    late _FakeLyricsRepository lyricsRepo;
    late LyricsController lyricsController;
    late ShellController shellController;
    late QueuePanelController queuePanel;
    late LyricsPanelController lyricsPanel;
    late EqPanelController eqPanel;
    late List<_FakeTimer> fakeTimers;

    setUp(() async {
      GlassBlurBudget.instance.resetForTesting();
      fakeTimers = <_FakeTimer>[];
      tempDir = await Directory.systemTemp.createTemp('aestheticy_panel_ui_');
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
      settingsStore.update((s) => s.copyWith(lyricsSource: 'localOnly'));
      await settingsStore.flush();
      eqStore = EqStore(directory: tempDir);
      await eqStore.init();
      eqController = EqController(engine: engine, store: eqStore);
      applier = AudioSettingsApplier(
        engine: engine,
        settingsStore: settingsStore,
      );
      lyricsRepo = _FakeLyricsRepository();
      lyricsController = LyricsController(
        playbackController: playback,
        repository: lyricsRepo,
        settingsStore: settingsStore,
        offsetStore: LyricsOffsetStore(directory: tempDir),
      );
      shellController = ShellController(
        initialSidePanelOpen: true,
        initialSidePanelTab: ShellSidePanelTab.queue,
      );
      queuePanel = QueuePanelController(playbackController: playback);
      lyricsPanel = LyricsPanelController(
        lyricsController: lyricsController,
        playbackController: playback,
        settingsStore: settingsStore,
        timerFactory: (_, cb) {
          final t = _FakeTimer(cb);
          fakeTimers.add(t);
          return t;
        },
      );
      eqPanel = EqPanelController(
        eqController: eqController,
        audioSettingsApplier: applier,
        settingsStore: settingsStore,
      );
    });

    tearDown(() async {
      queuePanel.dispose();
      lyricsPanel.dispose();
      eqPanel.dispose();
      shellController.dispose();
      lyricsController.dispose();
      eqController.dispose();
      eqStore.dispose();
      settingsStore.dispose();
      await playback.dispose();
      await engine.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets('switches tabs through ShellController and fires onExpand per tab', (
      tester,
    ) async {
      final expandedTabs = <ShellSidePanelTab>[];
      await tester.pumpWidget(
        _wrapPanel(
          child: V2SidePanel(
            shellController: shellController,
            queueController: queuePanel,
            lyricsController: lyricsPanel,
            eqController: eqPanel,
            onExpand: expandedTabs.add,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('v2_side_panel_queue_tab')), findsOneWidget);
      await tester.tap(find.byKey(const Key('v2_side_panel_expand_button')));
      await tester.pump();
      expect(expandedTabs, [ShellSidePanelTab.queue]);

      // Switch to Lyrics tab
      await tester.tap(find.text(AppStrings.t('lyrics.title', language: 'en')));
      await tester.pump();
      expect(shellController.sidePanelTab, ShellSidePanelTab.lyrics);
      expect(find.byKey(const ValueKey('v2_side_panel_lyrics_tab')), findsOneWidget);
      await tester.tap(find.byKey(const Key('v2_side_panel_expand_button')));
      await tester.pump();
      expect(expandedTabs, [ShellSidePanelTab.queue, ShellSidePanelTab.lyrics]);

      // Switch to EQ tab
      await tester.tap(find.text(AppStrings.t('sidePanel.eqTab', language: 'en')));
      await tester.pump();
      expect(shellController.sidePanelTab, ShellSidePanelTab.eq);
      expect(find.byKey(const ValueKey('v2_side_panel_eq_tab')), findsOneWidget);
      await tester.tap(find.byKey(const Key('v2_side_panel_expand_button')));
      await tester.pump();
      expect(expandedTabs, [
        ShellSidePanelTab.queue,
        ShellSidePanelTab.lyrics,
        ShellSidePanelTab.eq,
      ]);

      // Close button closes panel via ShellController
      await tester.tap(find.byKey(const Key('v2_side_panel_close_button')));
      await tester.pumpAndSettle();
      expect(shellController.sidePanelOpen, isFalse);
      expect(find.byKey(const Key('v2_side_panel_closed')), findsOneWidget);
    });

    testWidgets('queue tab shows now-playing highlight, remove, clear confirm dialog, and empty state', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapPanel(
          child: V2SidePanel(
            shellController: shellController,
            queueController: queuePanel,
            lyricsController: lyricsPanel,
            eqController: eqPanel,
          ),
        ),
      );
      await tester.pump();

      // Empty state initially
      expect(find.byKey(const Key('v2_queue_panel_empty')), findsOneWidget);

      await playback.playQueue(const [
        AudioSource('C:/Music/1.flac', extras: {'title': 'Slow Tide', 'artist': 'Lena'}),
        AudioSource('C:/Music/2.flac', extras: {'title': 'Paper Sun', 'artist': 'Sami'}),
        AudioSource('C:/Music/3.flac', extras: {'title': 'Amber', 'artist': 'Dahab'}),
      ]);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('v2_queue_now_playing_row')), findsOneWidget);
      expect(find.text('Slow Tide'), findsOneWidget);
      expect(find.text('Paper Sun'), findsOneWidget);

      // Remove a single upcoming track
      final removeId = queuePanel.upcomingEntries.first.id;
      await tester.tap(find.byKey(ValueKey('v2_queue_remove_$removeId')));
      await tester.pumpAndSettle();
      expect(queuePanel.upcomingEntries.length, 1);

      // Clear upcoming opens V2ConfirmDialog (danger) and clears upon confirm
      await tester.tap(find.byKey(const Key('v2_queue_clear_button')));
      await tester.pumpAndSettle();
      expect(
        find.text(AppStrings.t('sidePanel.queueClearUpcomingConfirm', language: 'en')),
        findsOneWidget,
      );
      await tester.tap(
        find.text(AppStrings.t('queue.clearUpcoming', language: 'en')).last,
      );
      await tester.pumpAndSettle();
      expect(queuePanel.upcomingEntries, isEmpty);
      expect(find.text('Slow Tide'), findsOneWidget);
    });

    testWidgets('lyrics tab renders synced (with word highlight & manual scroll Sync chip), unsynced, not-found, instrumental, and error states', (
      tester,
    ) async {
      shellController.setSidePanelTab(ShellSidePanelTab.lyrics);

      lyricsRepo.nextDocument = const LyricsDocument(
        kind: LyricsKind.synced,
        source: LyricsSourceOrigin.local,
        hasWordTiming: true,
        lines: [
          LyricsLine(
            startMs: 0,
            text: 'Salt on glass',
            words: [
              LyricsWord(startMs: 0, endMs: 500, text: 'Salt'),
              LyricsWord(startMs: 500, endMs: 1000, text: 'on'),
              LyricsWord(startMs: 1000, endMs: 1500, text: 'glass'),
            ],
          ),
          LyricsLine(startMs: 5000, text: 'Harbour lights'),
        ],
      );
      await tester.runAsync(() async {
        await playback.playQueue(const [
          AudioSource('C:/Music/s1.flac', extras: {'title': 'Song 1'}),
        ]);
        await Future<void>.delayed(Duration.zero);
        await lyricsController.currentResolveFuture;
      });

      await tester.pumpWidget(
        _wrapPanel(
          child: V2SidePanel(
            shellController: shellController,
            queueController: queuePanel,
            lyricsController: lyricsPanel,
            eqController: eqPanel,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('v2_lyrics_state_synced')), findsOneWidget);
      expect(find.byKey(const Key('v2_lyrics_source_badge')), findsOneWidget);

      // Manual scroll pauses auto-follow and shows Sync resume chip
      lyricsPanel.onUserScroll();
      await tester.pump();
      expect(find.byKey(const Key('v2_lyrics_sync_chip')), findsOneWidget);

      await tester.tap(find.byKey(const Key('v2_lyrics_sync_chip')));
      await tester.pump();
      expect(find.byKey(const Key('v2_lyrics_sync_chip')), findsNothing);

      // Unsynced state
      lyricsRepo.nextDocument = const LyricsDocument(
        kind: LyricsKind.plain,
        source: LyricsSourceOrigin.embedded,
        hasWordTiming: false,
        lines: [LyricsLine(startMs: 0, text: 'Unsynced verse')],
      );
      await tester.runAsync(() async {
        await playback.playQueue(const [
          AudioSource('C:/Music/s2.flac', extras: {'title': 'Song 2'}),
        ]);
        await Future<void>.delayed(Duration.zero);
        await lyricsController.currentResolveFuture;
      });
      await tester.pump();
      expect(find.byKey(const Key('v2_lyrics_state_unsynced')), findsOneWidget);

      // Instrumental state
      lyricsRepo.nextDocument = const LyricsDocument(
        kind: LyricsKind.instrumental,
        source: LyricsSourceOrigin.lrclib,
        hasWordTiming: false,
        lines: [],
      );
      await tester.runAsync(() async {
        await playback.playQueue(const [
          AudioSource('C:/Music/s3.flac', extras: {'title': 'Song 3'}),
        ]);
        await Future<void>.delayed(Duration.zero);
        await lyricsController.currentResolveFuture;
      });
      await tester.pump();
      expect(find.byKey(const Key('v2_lyrics_state_instrumental')), findsOneWidget);

      // Not found state
      lyricsRepo.nextDocument = null;
      await tester.runAsync(() async {
        await playback.playQueue(const [
          AudioSource('C:/Music/s4.flac', extras: {'title': 'Song 4'}),
        ]);
        await Future<void>.delayed(Duration.zero);
        await lyricsController.currentResolveFuture;
      });
      await tester.pump();
      expect(find.byKey(const Key('v2_lyrics_state_not_found')), findsOneWidget);

      // Error state
      lyricsRepo.throwError = true;
      await tester.runAsync(() async {
        await playback.playQueue(const [
          AudioSource('C:/Music/s5.flac', extras: {'title': 'Song 5'}),
        ]);
        await Future<void>.delayed(Duration.zero);
        await lyricsController.currentResolveFuture;
      });
      await tester.pump();
      expect(find.byKey(const Key('v2_lyrics_state_error')), findsOneWidget);
    });

    testWidgets('EQ tab drives enable switch, preset selection, reset, and disable-all', (
      tester,
    ) async {
      shellController.setSidePanelTab(ShellSidePanelTab.eq);

      await tester.pumpWidget(
        _wrapPanel(
          child: V2SidePanel(
            shellController: shellController,
            queueController: queuePanel,
            lyricsController: lyricsPanel,
            eqController: eqPanel,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('v2_eq_panel_body')), findsOneWidget);
      expect(eqPanel.enabled, isFalse);

      // Enable EQ via switch
      await tester.tap(find.byKey(const Key('v2_eq_enable_switch')));
      await tester.pumpAndSettle();
      expect(eqPanel.enabled, isTrue);

      // Apply preset via controller and verify Reset button restores Flat
      await eqPanel.applyPreset('warm');
      await tester.pump();
      expect(eqPanel.presetId, 'warm');

      await tester.tap(find.byKey(const Key('v2_eq_reset_button')));
      await tester.pumpAndSettle();
      expect(eqPanel.presetId, 'flat');

      // Disable all processing button turns EQ off
      await tester.tap(find.byKey(const Key('v2_eq_disable_all_button')));
      await tester.pumpAndSettle();
      expect(eqPanel.enabled, isFalse);
      expect(eqPanel.isAllProcessingDisabled, isTrue);

      // Flush debounced store writes before tearDown
      await tester.runAsync(() async {
        await eqStore.flush();
        await settingsStore.flush();
      });
    });

    testWidgets('docked mode uses 0 BackdropFilters and overlay mode uses at most 1 BackdropFilter', (
      tester,
    ) async {
      // Docked (matte) -> 0 BackdropFilters even under GlassQuality.full
      await tester.pumpWidget(
        _wrapPanel(
          glassQuality: GlassQuality.full,
          child: V2SidePanel(
            shellController: shellController,
            queueController: queuePanel,
            lyricsController: lyricsPanel,
            eqController: eqPanel,
            isOverlay: false,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing);

      // Overlay (glass) -> at most 1 BackdropFilter under GlassQuality.full
      await tester.pumpWidget(
        _wrapPanel(
          glassQuality: GlassQuality.full,
          child: V2SidePanel(
            shellController: shellController,
            queueController: queuePanel,
            lyricsController: lyricsPanel,
            eqController: eqPanel,
            isOverlay: true,
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.widgetList(find.byType(BackdropFilter)).length,
        lessThanOrEqualTo(1),
      );
    });

    testWidgets('no overflow across widths 320..360 and heights 560..1080 in EN and AR across all 3 tabs', (
      tester,
    ) async {
      const sizes = [
        Size(320, 560),
        Size(360, 720),
        Size(360, 1080),
      ];
      for (final lang in ['en', 'ar']) {
        for (final tab in ShellSidePanelTab.values) {
          shellController.setSidePanelTab(tab);
          for (final sz in sizes) {
            await tester.binding.setSurfaceSize(sz);
            await tester.pumpWidget(
              _wrapPanel(
                language: lang,
                size: sz,
                child: V2SidePanel(
                  shellController: shellController,
                  queueController: queuePanel,
                  lyricsController: lyricsPanel,
                  eqController: eqPanel,
                ),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow at $sz lang=$lang tab=$tab',
            );
          }
        }
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}
