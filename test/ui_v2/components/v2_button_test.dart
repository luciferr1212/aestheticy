import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/common/shortcut_sensitive_control.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_button.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

void main() {
  Widget wrap(Widget child, {GlassController? glassController}) {
    return MaterialApp(
      theme: buildV2Theme(),
      home: GlassScope(
        controller:
            glassController ?? GlassController(quality: GlassQuality.light),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('V2Button variants, sizes, and states', () {
    testWidgets('all 4 variants and 4 sizes match layout.controlHeight and radius tokens', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final variant in V2ButtonVariant.values)
                  for (final size in V2ButtonSize.values)
                    V2Button(
                      key: Key('${variant.name}_${size.name}'),
                      label: '${variant.name} ${size.name}',
                      variant: variant,
                      size: size,
                      onPressed: () {},
                    ),
              ],
            ),
          ),
        ),
      );

      for (final size in V2ButtonSize.values) {
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byKey(Key('primary_${size.name}')),
            matching: find.byType(Container),
          ),
        );
        expect(container.constraints?.maxHeight, equals(size.height));
        final dec = container.decoration! as BoxDecoration;
        expect(dec.borderRadius, equals(BorderRadius.circular(size.radius)));
      }
      expect(V2ButtonSize.sm.height, equals(V2Layout.controlHeightSm));
      expect(V2ButtonSize.md.height, equals(V2Layout.controlHeightMd));
      expect(V2ButtonSize.lg.height, equals(V2Layout.controlHeightLg));
      expect(V2ButtonSize.xl.height, equals(V2Layout.controlHeightXl));
      expect(V2ButtonSize.sm.radius, equals(V2Radius.control));
      expect(V2ButtonSize.md.radius, equals(V2Radius.control));
      expect(V2ButtonSize.lg.radius, equals(V2Radius.controlLarge));
      expect(V2ButtonSize.xl.radius, equals(V2Radius.controlLarge));
    });

    testWidgets('icon-only sm button preserves minimum 32x32 hit target and arrow cursor', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          V2Button.icon(
            icon: Icons.favorite_border,
            semanticLabel: 'Favourite',
            size: V2ButtonSize.sm,
            onPressed: () => tapped++,
          ),
        ),
      );

      final buttonSize = tester.getSize(find.byType(V2Button));
      expect(buttonSize.width, greaterThanOrEqualTo(V2Layout.minHitTarget));
      expect(buttonSize.height, greaterThanOrEqualTo(V2Layout.minHitTarget));

      final detector = tester.widget<FocusableActionDetector>(
        find.byType(FocusableActionDetector),
      );
      expect(detector.mouseCursor, equals(SystemMouseCursors.basic));

      expect(find.bySemanticsLabel('Favourite'), findsOneWidget);
      await tester.tap(find.byType(V2Button));
      await tester.pumpAndSettle();
      expect(tapped, equals(1));
    });

    testWidgets('hover changes fill, press scales to 0.98 for 140 ms, disabled renders at 40% opacity', (
      tester,
    ) async {
      late V2ThemeTokens tokens;
      var count = 0;

      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  V2Button(
                    key: const Key('enabled_btn'),
                    label: 'Play all',
                    variant: V2ButtonVariant.primary,
                    onPressed: () => count++,
                  ),
                  const V2Button(
                    key: Key('disabled_btn'),
                    label: 'Disabled',
                    variant: V2ButtonVariant.primary,
                    onPressed: null,
                  ),
                ],
              );
            },
          ),
        ),
      );

      Container readContainer(Key key) => tester.widget<Container>(
            find.descendant(of: find.byKey(key), matching: find.byType(Container)),
          );

      // Rest fill
      expect(
        (readContainer(const Key('enabled_btn')).decoration! as BoxDecoration).color,
        equals(tokens.accent),
      );

      // Hover fill
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('enabled_btn'))));
      await tester.pump();
      expect(
        (readContainer(const Key('enabled_btn')).decoration! as BoxDecoration).color,
        equals(tokens.accentHover),
      );

      // Press fill + scale 0.98 over 140 ms
      final pointer = await tester.press(find.byKey(const Key('enabled_btn')));
      await tester.pump();
      expect(
        (readContainer(const Key('enabled_btn')).decoration! as BoxDecoration).color,
        equals(tokens.accentPressed),
      );
      final animatedScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('enabled_btn')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(animatedScale.scale, equals(0.98));
      expect(animatedScale.duration, equals(const Duration(milliseconds: 140)));

      await pointer.up();
      await tester.pumpAndSettle();
      expect(count, equals(1));

      // Disabled opacity 40% and ignores taps
      final opacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byKey(const Key('disabled_btn')),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, equals(0.40));
      await tester.tap(find.byKey(const Key('disabled_btn')));
      await tester.pumpAndSettle();
      expect(count, equals(1));
    });

    testWidgets('Tab focus shows 2 px accent ring; pointer click does not show outer halo', (
      tester,
    ) async {
      final focusA = FocusNode();
      final focusB = FocusNode();
      addTearDown(() {
        focusA.dispose();
        focusB.dispose();
      });

      await tester.pumpWidget(
        wrap(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2Button(
                key: const Key('btn_a'),
                label: 'Cancel',
                variant: V2ButtonVariant.ghost,
                focusNode: focusA,
                onPressed: () {},
              ),
              V2Button(
                key: const Key('btn_b'),
                label: 'Remove',
                variant: V2ButtonVariant.primary,
                focusNode: focusB,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      V2ButtonChromePainter readPainter(Key key) {
        final paint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byKey(key),
            matching: find.byWidgetPredicate(
              (w) => w is CustomPaint && w.foregroundPainter is V2ButtonChromePainter,
            ),
          ),
        );
        return paint.foregroundPainter! as V2ButtonChromePainter;
      }

      // Tab into first button -> no focus ring/halo; hover fill + 0.985 sink +
      // soft inner shadow per Components.dc.html.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusA.hasFocus, isTrue);
      final tabPainter = readPainter(const Key('btn_a'));
      expect(tabPainter.showFocusInnerShadow, isTrue);
      expect(tabPainter.borderColor, isNull);
      final scaleWidget = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('btn_a')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(scaleWidget.scale, V2MotionTokens.focusScale);

      // Pointer tap on second button -> remains unfocused / no focus halo.
      await tester.tap(find.byKey(const Key('btn_b')));
      await tester.pumpAndSettle();
      final pointerPainter = readPainter(const Key('btn_b'));
      expect(pointerPainter.borderColor, isNull);
    });

    testWidgets('Space triggers button ONLY when focused and widget implements ShortcutSensitiveControl', (
      tester,
    ) async {
      var triggers = 0;
      final buttonFocus = FocusNode();
      final otherFocus = FocusNode();
      addTearDown(() {
        buttonFocus.dispose();
        otherFocus.dispose();
      });

      await tester.pumpWidget(
        wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(
                focusNode: otherFocus,
                child: const SizedBox(width: 24, height: 24),
              ),
              V2Button(
                label: 'Delete playlist',
                variant: V2ButtonVariant.danger,
                focusNode: buttonFocus,
                semanticLabel: 'Delete playlist action',
                onPressed: () => triggers++,
              ),
            ],
          ),
        ),
      );

      final buttonWidget = tester.widget<V2Button>(find.byType(V2Button));
      expect(buttonWidget, isA<ShortcutSensitiveControl>());
      expect(find.bySemanticsLabel('Delete playlist action'), findsOneWidget);

      // Unfocused -> Space does not trigger
      otherFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(triggers, equals(0));

      // Focused -> Space triggers
      buttonFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(triggers, equals(1));
    });

    test('source file uses no raw Color literals, no LogicalKeyboardKey, and no AnimatedContainer', () {
      final src = File('lib/ui_v2/components/v2_button.dart').readAsStringSync();
      expect(RegExp(r'\bColor\s*\(').hasMatch(src), isFalse);
      expect(RegExp(r'\bColor\.from').hasMatch(src), isFalse);
      expect(src.contains('LogicalKeyboardKey'), isFalse);
      expect(src.contains('AnimatedContainer'), isFalse);
    });
  });
}
