import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/common/app_notifier.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui_v2/components/toast_app_notifier.dart';
import 'package:aestheticy/ui_v2/components/v2_toast.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

class _ScheduledTimer implements V2ToastTimer {
  final Duration fireAt;
  final VoidCallback callback;
  bool cancelled = false;

  _ScheduledTimer(this.fireAt, this.callback);

  @override
  void cancel() {
    cancelled = true;
  }
}

class _FakeToastClock {
  DateTime _now = DateTime(2026, 12, 31, 12, 0, 0);
  Duration _elapsed = Duration.zero;
  final List<_ScheduledTimer> _timers = [];

  DateTime now() => _now;

  V2ToastTimer createTimer(Duration duration, VoidCallback onTick) {
    final timer = _ScheduledTimer(_elapsed + duration, onTick);
    _timers.add(timer);
    return timer;
  }

  void advance(Duration delta) {
    _elapsed += delta;
    _now = _now.add(delta);
    while (true) {
      final due = _timers
          .where((t) => !t.cancelled && t.fireAt <= _elapsed)
          .toList()
        ..sort((a, b) => a.fireAt.compareTo(b.fireAt));
      if (due.isEmpty) break;
      final next = due.first;
      next.cancelled = true;
      next.callback();
    }
  }
}

Widget _wrapOverlay(
  ToastController controller, {
  bool reduceMotion = false,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    theme: buildV2Theme(themeId: V2ThemeId.defaultTheme, language: 'en'),
    home: Directionality(
      textDirection: textDirection,
      child: GlassScope(
        controller: GlassController(
          quality: GlassQuality.full,
          reduceMotion: reduceMotion,
        ),
        child: Scaffold(
          body: Stack(
            children: [
              const SizedBox.expand(),
              ToastOverlay(controller: controller),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  test('stacking order puts newest toast at bottom and queues overflow', () {
    final clock = _FakeToastClock();
    final controller = ToastController(
      maxVisible: 2,
      timerFactory: clock.createTimer,
      now: clock.now,
    );

    controller.show(kind: V2ToastKind.info, title: 'First');
    controller.show(kind: V2ToastKind.success, title: 'Second');
    controller.show(kind: V2ToastKind.info, title: 'Third');

    expect(
      controller.visibleToasts.map((t) => t.title).toList(),
      equals(['First', 'Second']),
    );
    expect(
      controller.queuedToasts.map((t) => t.title).toList(),
      equals(['Third']),
    );

    controller.dismiss(controller.visibleToasts.first.id);
    expect(
      controller.visibleToasts.map((t) => t.title).toList(),
      equals(['Second', 'Third']),
    );
    expect(controller.queuedToasts, isEmpty);

    controller.dispose();
  });

  test('auto-dismiss fires per token duration and hover pauses timer', () {
    final clock = _FakeToastClock();
    final controller = ToastController(
      timerFactory: clock.createTimer,
      now: clock.now,
    );

    final infoId = controller.show(kind: V2ToastKind.info, title: 'Info');
    final undoId = controller.show(
      kind: V2ToastKind.success,
      title: 'Removed',
      undoAction: V2ToastAction(
        label: AppStrings.t('common.undo', language: 'en'),
        onPressed: () {},
      ),
    );

    clock.advance(const Duration(seconds: 2));
    controller.pause(infoId);

    // Info is paused; Undo still has 6s left.
    clock.advance(const Duration(seconds: 4));
    expect(controller.visibleToasts.map((t) => t.id), containsAll([infoId, undoId]));

    // Undo dismisses at 8s total.
    clock.advance(const Duration(seconds: 2));
    expect(controller.visibleToasts.map((t) => t.id), equals([infoId]));

    // Resuming info finishes its remaining 3s.
    controller.resume(infoId);
    clock.advance(const Duration(seconds: 2));
    expect(controller.visibleToasts, isNotEmpty);
    clock.advance(const Duration(seconds: 1));
    expect(controller.visibleToasts, isEmpty);

    controller.dispose();
  });

  test('danger and warning toasts stay until explicitly closed', () {
    final clock = _FakeToastClock();
    final controller = ToastController(
      timerFactory: clock.createTimer,
      now: clock.now,
    );

    final warnId = controller.show(kind: V2ToastKind.warning, title: 'Warn');
    final dangerId =
        controller.show(kind: V2ToastKind.danger, title: 'Danger');

    clock.advance(const Duration(hours: 1));
    expect(
      controller.visibleToasts.map((t) => t.id).toList(),
      equals([warnId, dangerId]),
    );

    controller.dismiss(dangerId);
    expect(controller.visibleToasts.map((t) => t.id).toList(), equals([warnId]));

    controller.dispose();
  });

  testWidgets('ToastOverlay positions at bottom 112 and renders newest below',
      (tester) async {
    final clock = _FakeToastClock();
    final controller = ToastController(
      timerFactory: clock.createTimer,
      now: clock.now,
    );

    await tester.pumpWidget(_wrapOverlay(controller));
    controller.show(kind: V2ToastKind.info, title: 'Older');
    controller.show(kind: V2ToastKind.success, title: 'Newer');
    await tester.pumpAndSettle();

    final olderRect = tester.getRect(find.text('Older'));
    final newerRect = tester.getRect(find.text('Newer'));
    expect(newerRect.top, greaterThan(olderRect.bottom));

    final overlaySize = tester.getSize(find.byType(Scaffold));
    final newestCardRect = tester.getRect(find.byType(V2ToastCard).last);
    expect(
      overlaySize.height - newestCardRect.bottom,
      closeTo(V2SystemUi.toastBottom, 1.0),
    );
    expect(newestCardRect.width, closeTo(V2SystemUi.toastWidth, 1.0));
    expect(
      newestCardRect.center.dx,
      closeTo(overlaySize.width / 2, 1.0),
    );

    controller.dispose();
  });

  testWidgets('Undo callback fires and dismisses the toast', (tester) async {
    final clock = _FakeToastClock();
    final controller = ToastController(
      timerFactory: clock.createTimer,
      now: clock.now,
    );
    var undoCount = 0;

    await tester.pumpWidget(_wrapOverlay(controller));
    controller.show(
      kind: V2ToastKind.success,
      title: 'Removed from Favourites',
      undoAction: V2ToastAction(
        label: AppStrings.t('common.undo', language: 'en'),
        onPressed: () => undoCount++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(undoCount, equals(1));
    expect(controller.visibleToasts, isEmpty);

    controller.dispose();
  });

  testWidgets('reduceMotion uses FadeTransition only with no slide Transform',
      (tester) async {
    final clock = _FakeToastClock();
    final controller = ToastController(
      timerFactory: clock.createTimer,
      now: clock.now,
    );

    await tester.pumpWidget(_wrapOverlay(controller, reduceMotion: true));
    controller.show(kind: V2ToastKind.info, title: 'Calm toast');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final overlayFinder = find.byType(ToastOverlay);
    final cardFinder = find.byType(V2ToastCard);
    expect(
      find.descendant(
        of: overlayFinder,
        matching: find.byType(FadeTransition),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: overlayFinder,
        matching: find.ancestor(
          of: cardFinder,
          matching: find.byType(Transform),
        ),
      ),
      findsNothing,
    );

    await tester.pumpAndSettle();
    controller.dispose();
  });

  test('ToastAppNotifier forwards AppNotice kinds and action to ToastController',
      () {
    final clock = _FakeToastClock();
    final controller = ToastController(
      timerFactory: clock.createTimer,
      now: clock.now,
    );
    final notifier = ToastAppNotifier(controller);
    var pressed = false;

    notifier.show(
      AppNotice(
        kind: AppNoticeKind.danger,
        message: 'Could not open device',
        action: AppNoticeAction(
          label: 'Retry',
          onPressed: () => pressed = true,
        ),
      ),
    );

    expect(controller.visibleToasts, hasLength(1));
    final toast = controller.visibleToasts.single;
    expect(toast.kind, equals(V2ToastKind.danger));
    expect(toast.title, equals('Could not open device'));
    expect(toast.autoDismissDuration, isNull);
    toast.undoAction!.onPressed();
    expect(pressed, isTrue);

    controller.dispose();
  });
}
