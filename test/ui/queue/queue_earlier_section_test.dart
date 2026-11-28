import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/ui/queue/queue_content.dart';
import 'package:aestheticy/ui/queue/queue_view.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';
import '../../library/fake_library_repository.dart';

AudioSource _track(
  String title, {
  String album = 'Midnight Tape',
  int durationMs = 180000,
}) {
  return AudioSource(
    'C:\\Music\\$title.flac',
    extras: {
      'title': title,
      'artist': 'Artist $title',
      'album': album,
      'durationMs': durationMs.toString(),
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const timeout = Timeout(Duration(seconds: 30));

  late FakeAudioEngine engine;
  late PlaybackQueue queue;
  late PlaybackController controller;
  late SettingsStore settingsStore;
  late AppNavigator navigator;
  late FakeLibraryRepository repository;
  late UserCollections collections;

  setUp(() async {
    engine = FakeAudioEngine();
    await engine.init();
    queue = PlaybackQueue();
    controller = PlaybackController(engine: engine, queue: queue);
    await controller.init();
    settingsStore = SettingsStore();
    navigator = AppNavigator();
    repository = FakeLibraryRepository();
    collections = UserCollections(repository: repository);
    await collections.init();
  });

  tearDown(() async {
    await controller.dispose();
    await engine.dispose();
    collections.dispose();
    settingsStore.dispose();
  });

  Widget wrap({
    required Widget child,
    String language = 'en',
    double width = 1280,
    double height = 800,
    double textScale = 1.0,
  }) {
    final isRtl = language == 'ar';
    return SettingsScope(
      store: settingsStore,
      child: MaterialApp(
        locale: Locale(language),
        theme: buildAppTheme(),
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: Directionality(
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: inner!,
          ),
        ),
        home: Scaffold(
          body: SizedBox(width: width, height: height, child: child),
        ),
      ),
    );
  }

  group('Queue earlier section (FX2)', () {
    testWidgets(
      'index 1 of 3 shows Now Playing + 1 upcoming + collapsed Earlier (1) in EN & AR, compact & full; expanding shows dimmed row and playing it works',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await controller.playQueue(
          [_track('Track 1'), _track('Track 2'), _track('Track 3')],
          startIndex: 1,
        );

        // 1. Compact EN
        await tester.pumpWidget(
          wrap(
            width: 300,
            child: QueueContent(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
              compact: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 upcoming'), findsOneWidget);
        expect(find.byKey(const Key('side_panel_queue_total_tooltip')), findsNothing);
        expect(find.text('Earlier in the queue (1)'), findsOneWidget);
        expect(find.text('Track 1'), findsNothing);
        expect(find.text('Track 2'), findsOneWidget);
        expect(find.text('Track 3'), findsOneWidget);

        // Expand -> Track 1 appears dimmed (0.50) and total tooltip appears
        await tester.tap(find.byKey(const Key('queue_earlier_toggle')));
        await tester.pumpAndSettle();

        expect(find.text('Track 1'), findsOneWidget);
        expect(
          find.byKey(const Key('side_panel_queue_total_tooltip')),
          findsOneWidget,
        );
        final tooltip = tester.widget<Tooltip>(
          find.byKey(const Key('side_panel_queue_total_tooltip')),
        );
        expect(tooltip.message, 'Total in queue: 3');

        final row0 = find.byKey(ValueKey('queue_row_${queue.entries[0].id}'));
        final dimmedOpacity = tester
            .widgetList<Opacity>(
              find.descendant(of: row0, matching: find.byType(Opacity)),
            )
            .firstWhere((o) => o.opacity < 1.0);
        expect(dimmedOpacity.opacity, 0.50);

        // Session memory: switching to full QueueView keeps expanded state
        await tester.pumpWidget(
          wrap(
            child: QueueView(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Track 1'), findsOneWidget);
        expect(find.text('1 upcoming'), findsOneWidget);

        // Clicking expanded earlier row plays Track 1 (index 0)
        await tester.tap(find.text('Track 1'));
        await tester.pumpAndSettle();
        expect(queue.currentIndex, 0);
        expect(engine.openedSource?.uri, 'C:\\Music\\Track 1.flac');
        // At index 0 there is no earlier row
        expect(find.byKey(const Key('queue_earlier_toggle')), findsNothing);

        // 2. Arabic RTL with arabicNumerals: true (compact)
        await controller.playTrack(1);
        settingsStore.update(
          (s) => s.copyWith(language: 'ar', arabicNumerals: true),
        );

        // Collapse first, then verify Arabic localized counts
        await tester.pumpWidget(
          wrap(
            language: 'ar',
            width: 300,
            child: QueueContent(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
              compact: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Currently expanded from earlier in session; collapse it
        await tester.tap(find.byKey(const Key('queue_earlier_toggle')));
        await tester.pumpAndSettle();

        expect(find.text('القادم: ١'), findsOneWidget);
        expect(find.text('السابق في قائمة الانتظار (١)'), findsOneWidget);
        expect(find.text('Track 1'), findsNothing);
        expect(find.text('Track 2'), findsOneWidget);
        expect(find.text('Track 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'index 0 shows no earlier row; last index shows Now Playing only with empty upcoming state',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await controller.playQueue(
          [_track('A'), _track('B'), _track('C')],
          startIndex: 0,
        );

        // Index 0 in full page
        await tester.pumpWidget(
          wrap(
            child: QueueView(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('queue_earlier_toggle')), findsNothing);
        expect(find.text('2 upcoming'), findsOneWidget);

        // Last index (2) in full page
        await controller.playTrack(2);
        await tester.pumpAndSettle();
        expect(find.text('Earlier in the queue (2)'), findsOneWidget);
        expect(find.text('A'), findsNothing);
        expect(find.text('B'), findsNothing);
        expect(find.text('C'), findsOneWidget);
        expect(find.text('No upcoming tracks'), findsOneWidget);

        // Last index in compact mode hides Clear upcoming button
        await tester.pumpWidget(
          wrap(
            width: 300,
            child: QueueContent(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
              compact: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No upcoming tracks'), findsOneWidget);
        expect(
          find.byKey(const Key('side_panel_queue_clear_upcoming')),
          findsNothing,
        );
        expect(find.text('C'), findsOneWidget);
      },
    );

    testWidgets(
      'user-queued items remain grouped separately from context upcoming while earlier rows are collapsed',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await controller.playQueue(
          [_track('Song 1'), _track('Song 2'), _track('Song 3')],
          startIndex: 1,
        );
        await controller.addToQueue([_track('Queued Song')]);

        await tester.pumpWidget(
          wrap(
            child: QueueView(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Earlier in the queue (1)'), findsOneWidget);
        expect(find.text('Song 1'), findsNothing);
        expect(
          find.byKey(const Key('queue_section_next_in_queue')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('queue_section_next_from_context')),
          findsOneWidget,
        );
        expect(find.text('Queued Song'), findsOneWidget);
        expect(find.text('Song 3'), findsOneWidget);
      },
    );

    testWidgets(
      'keyboard navigation, Ctrl+A, and Shift range selection skip hidden rows while collapsed',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await controller.playQueue(
          [_track('T0'), _track('T1'), _track('T2'), _track('T3')],
          startIndex: 1,
        );

        await tester.pumpWidget(
          wrap(
            child: QueueView(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Selection starts on current (T1). Pressing ArrowUp must NOT move to hidden T0.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();

        // Pressing ArrowDown from T1 moves to T2 (proving ArrowUp stayed on T1, not T0)
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        // Pressing Delete removes T2, leaving T0 untouched!
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T0', 'T1', 'T3'],
        );

        // Shift+ArrowUp from T3 selects [T1, T3] only, never hidden T0
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        // T1 and T3 deleted; hidden T0 was NOT included in Shift selection!
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T0'],
        );

        // Ctrl+A while collapsed selects ONLY visible rows [T1, T2], leaving hidden T0 intact
        await controller.playQueue(
          [_track('T0'), _track('T1'), _track('T2')],
          startIndex: 1,
        );
        await tester.pumpAndSettle();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T0'],
        );
      },
    );

    testWidgets(
      'delete, drag reorder, and Alt+Up/Down map real indices accurately both collapsed and expanded',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        settingsStore.update((s) => s.copyWith(reduceMotion: true));
        await controller.playQueue(
          [_track('T0'), _track('T1'), _track('T2'), _track('T3')],
          startIndex: 1,
        );

        await tester.pumpWidget(
          wrap(
            width: 300,
            child: QueueContent(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
              compact: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Collapsed: drag-reorder visible row 2 (T3, real index 3) above visible row 1 (T2, real index 2)
        final handles = find.byIcon(Icons.drag_indicator);
        expect(handles, findsNWidgets(3)); // T1, T2, T3
        final start = tester.getCenter(handles.at(2));
        final end = tester.getCenter(handles.at(1)) - const Offset(0, 20);
        final drag = await tester.startGesture(start);
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await drag.moveBy(Offset(0, (end.dy - start.dy) / 6));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await drag.up();
        await tester.pumpAndSettle();
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T0', 'T1', 'T3', 'T2'],
        );

        // 2. Collapsed: Alt+Up moves selected T2 (real index 3) to index 2
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // T3
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // T2
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T0', 'T1', 'T2', 'T3'],
        );

        // 3. Collapsed: compact remove button uses real index (remove index 2 = T2)
        await tester.tap(find.byKey(const Key('queue_row_remove_2')));
        await tester.pumpAndSettle();
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T0', 'T1', 'T3'],
        );

        // 4. Expanded: remove index 0 (T0) uses real index 0
        await tester.tap(find.byKey(const Key('queue_earlier_toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('queue_row_remove_0')));
        await tester.pumpAndSettle();
        expect(
          queue.items.map((s) => s.extras?['title']).toList(),
          ['T1', 'T3'],
        );
        expect(queue.currentIndex, 0);
      },
    );

    testWidgets(
      'Previous still reaches the earlier track while collapsed and scroll does not jump on track change',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final many = List.generate(30, (i) => _track('Track $i'));
        await controller.playQueue(many, startIndex: 1);

        await tester.pumpWidget(
          wrap(
            width: 300,
            height: 400,
            child: QueueContent(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
              compact: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll down to offset 200
        final scrollable = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        scrollable.position.jumpTo(200);
        await tester.pump();
        final offsetBefore = scrollable.position.pixels;

        // Advancing current track must not jump scroll back to 0
        await controller.skipNext();
        await tester.pumpAndSettle();
        expect(queue.currentIndex, 2);
        expect(scrollable.position.pixels, closeTo(offsetBefore, 1.0));

        // Previous reaches Track 1 and then Track 0 even while earlier section is collapsed
        await controller.skipPrevious();
        await tester.pumpAndSettle();
        expect(queue.currentIndex, 1);
        await controller.skipPrevious();
        await tester.pumpAndSettle();
        expect(queue.currentIndex, 0);
        expect(engine.openedSource?.uri, 'C:\\Music\\Track 0.flac');
      },
    );

    testWidgets(
      'no play event is recorded for earlier entries that never played',
      timeout: timeout,
      (tester) async {
        var now = DateTime.utc(2026, 11, 28, 20, 0, 0);
        engine.fakeDuration = const Duration(seconds: 200);
        final recorder = PlayRecorder(
          controller: controller,
          repository: repository,
          clock: () => now,
        );
        addTearDown(recorder.dispose);

        await controller.playQueue(
          [
            _track('NeverPlayed0', durationMs: 200000),
            _track('Played1', durationMs: 200000),
            _track('Upcoming2', durationMs: 200000),
          ],
          startIndex: 1,
        );
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));

        await tester.pumpWidget(
          wrap(
            child: QueueView(
              controller: controller,
              navigator: navigator,
              settingsStore: settingsStore,
              userCollections: collections,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Advance playback of Played1 past threshold (110s of 200s) and stop
        now = now.add(const Duration(seconds: 110));
        recorder.checkThreshold();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await controller.stop();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();

        final events = await repository.recentPlayEvents(limit: 20);
        expect(
          events.any((e) => e.uri == 'C:\\Music\\NeverPlayed0.flac'),
          isFalse,
        );
        expect(
          events.any((e) => e.uri == 'C:\\Music\\Upcoming2.flac'),
          isFalse,
        );
        expect(
          events.any((e) => e.uri == 'C:\\Music\\Played1.flac'),
          isTrue,
        );
      },
    );

    testWidgets(
      'no overflow at narrow panel width (280 px) and largest text scale in EN LTR and AR RTL',
      timeout: timeout,
      (tester) async {
        tester.view.physicalSize = const Size(1000, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await controller.playQueue(
          [
            _track('A Very Long Earlier Track Title That Must Ellipsize'),
            _track('A Very Long Current Track Title That Must Ellipsize'),
            _track('A Very Long Upcoming Track Title That Must Ellipsize'),
          ],
          startIndex: 1,
        );

        for (final lang in const ['en', 'ar']) {
          settingsStore.update(
            (s) => s.copyWith(language: lang, arabicNumerals: lang == 'ar'),
          );

          await tester.pumpWidget(
            wrap(
              language: lang,
              width: 280,
              height: 600,
              textScale: 1.35,
              child: QueueContent(
                controller: controller,
                navigator: navigator,
                settingsStore: settingsStore,
                userCollections: collections,
                compact: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'collapsed $lang');

          await tester.tap(find.byKey(const Key('queue_earlier_toggle')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'expanded $lang');

          // Collapse back for next language iteration
          await tester.tap(find.byKey(const Key('queue_earlier_toggle')));
          await tester.pumpAndSettle();
        }
      },
    );
  });
}
