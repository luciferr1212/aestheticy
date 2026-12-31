import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_menu.dart';
import 'package:aestheticy/ui_v2/components/v2_tooltip.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

Widget _wrap(Widget child, {TextDirection textDirection = TextDirection.ltr}) {
  return MaterialApp(
    theme: buildV2Theme(themeId: V2ThemeId.defaultTheme, language: 'en'),
    home: Directionality(
      textDirection: textDirection,
      child: GlassScope(
        controller: GlassController(quality: GlassQuality.full),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  testWidgets('V2Menu renders items, separator, disabled, danger, and keyboard nav',
      (tester) async {
    var playNext = 0;
    var disabledTapped = 0;
    var deleted = 0;
    var closed = 0;

    await tester.pumpWidget(
      _wrap(
        V2Menu(
          onClose: () => closed++,
          entries: [
            V2MenuItem(
              label: 'Play next',
              icon: Icons.play_arrow_rounded,
              shortcut: 'Ctrl+N',
              onSelected: () => playNext++,
            ),
            V2MenuItem(
              label: 'Unavailable',
              enabled: false,
              onSelected: () => disabledTapped++,
            ),
            const V2MenuSeparator(),
            V2MenuItem(
              label: 'Delete',
              icon: Icons.delete_outline_rounded,
              isDanger: true,
              onSelected: () => deleted++,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(V2Menu)).width,
      greaterThanOrEqualTo(V2SystemUi.contextMenuMinWidth),
    );
    expect(find.text('Ctrl+N'), findsOneWidget);

    await tester.tap(find.text('Unavailable'));
    await tester.pump();
    expect(disabledTapped, equals(0));

    // Down twice skips disabled item -> highlights 'Delete', Enter activates it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(deleted, equals(1));
    expect(closed, equals(1));

    await tester.tap(find.text('Play next'));
    await tester.pump();
    expect(playNext, equals(1));
  });

  testWidgets('V2Tooltip appears after 600 ms delay with height 28 and hides on exit',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        const V2Tooltip(
          message: 'Shuffle',
          shortcut: 'S',
          child: SizedBox(width: 40, height: 40, child: Text('Target')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.text('Target')));
    await tester.pump(const Duration(milliseconds: 599));
    expect(find.text('Shuffle'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Shuffle'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);

    final tooltipRect = tester.getRect(find.text('Shuffle'));
    expect(tooltipRect.height, lessThanOrEqualTo(V2SystemUi.tooltipHeight));

    await gesture.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('Shuffle'), findsNothing);
  });
}
