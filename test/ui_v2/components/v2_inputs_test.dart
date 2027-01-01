import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_inputs.dart';
import 'package:aestheticy/ui_v2/components/v2_surface.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  Widget wrap(
    Widget child, {
    TextDirection direction = TextDirection.ltr,
    String language = 'en',
  }) {
    return MaterialApp(
      theme: buildV2Theme(language: language),
      home: Directionality(
        textDirection: direction,
        child: GlassScope(
          controller: GlassController(quality: GlassQuality.light),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
  }

  group('V2TextField', () {
    testWidgets('renders recessed well, inline validation error slot, and counter in LTR and RTL', (
      tester,
    ) async {
      final controller = TextEditingController(text: 'Mido');
      addTearDown(controller.dispose);
      late V2ThemeTokens tokens;

      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return SizedBox(
                width: 320,
                child: V2TextField(
                  controller: controller,
                  counterText: '4 / 40',
                  errorText: 'Give the playlist a name.',
                  helperText: 'Hidden when error shows',
                ),
              );
            },
          ),
        ),
      );

      expect(find.byType(V2Surface), findsOneWidget);
      expect(find.text('Give the playlist a name.'), findsOneWidget);
      expect(find.text('Hidden when error shows'), findsNothing);
      expect(find.text('4 / 40'), findsOneWidget);

      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is V2WellPainter,
        ),
      );
      final wellPainter = paint.painter! as V2WellPainter;
      expect(wellPainter.ringColor, equals(tokens.danger));
      expect(wellPainter.ringWidth, equals(1.5));

      // Verify RTL rendering without overflow
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 320,
            child: V2TextField(
              controller: controller,
              hintText: 'اسم القائمة',
              errorText: 'أدخل اسم القائمة.',
            ),
          ),
          direction: TextDirection.rtl,
          language: 'ar',
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('أدخل اسم القائمة.'), findsOneWidget);
    });
  });

  group('V2SegmentedControl', () {
    testWidgets('keyboard arrows step selection in LTR and mirror in RTL', (
      tester,
    ) async {
      var selected = 'a';
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      Widget buildControl(TextDirection dir) => wrap(
            StatefulBuilder(
              builder: (context, setState) {
                return V2SegmentedControl<String>(
                  focusNode: focusNode,
                  value: selected,
                  options: const [
                    V2SegmentedOption(value: 'a', label: 'First'),
                    V2SegmentedOption(value: 'b', label: 'Second'),
                    V2SegmentedOption(value: 'c', label: 'Third'),
                  ],
                  onChanged: (v) => setState(() => selected = v),
                );
              },
            ),
            direction: dir,
          );

      // LTR: ArrowRight advances a -> b
      await tester.pumpWidget(buildControl(TextDirection.ltr));
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected, equals('b'));

      // RTL: ArrowLeft advances b -> c, ArrowRight goes back c -> b
      await tester.pumpWidget(buildControl(TextDirection.rtl));
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(selected, equals('c'));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected, equals('b'));
    });
  });

  group('V2Switch and V2Checkbox', () {
    testWidgets('V2Switch toggles via Space keyboard activation and respects RTL alignment', (
      tester,
    ) async {
      var value = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => V2Switch(
              value: value,
              focusNode: focusNode,
              semanticLabel: 'Gapless playback',
              onChanged: (v) => setState(() => value = v),
            ),
          ),
          direction: TextDirection.rtl,
          language: 'ar',
        ),
      );

      final alignBefore = tester.widget<AnimatedAlign>(
        find.byType(AnimatedAlign),
      );
      expect(alignBefore.alignment, equals(AlignmentDirectional.centerStart));

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(value, isTrue);

      final alignAfter = tester.widget<AnimatedAlign>(
        find.byType(AnimatedAlign),
      );
      expect(alignAfter.alignment, equals(AlignmentDirectional.centerEnd));
    });

    testWidgets('V2Checkbox is 18x18, radius 5, sand when on, and toggles on Space', (
      tester,
    ) async {
      var checked = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      late V2ThemeTokens tokens;

      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return StatefulBuilder(
                builder: (context, setState) => V2Checkbox(
                  value: checked,
                  focusNode: focusNode,
                  label: 'Prevent clipping',
                  onChanged: (v) => setState(() => checked = v),
                ),
              );
            },
          ),
        ),
      );

      final boxOff = tester.widget<Container>(find.byType(Container).first);
      expect(boxOff.constraints?.maxWidth, equals(18.0));
      expect(boxOff.constraints?.maxHeight, equals(18.0));
      final decOff = boxOff.decoration! as BoxDecoration;
      expect(decOff.borderRadius, equals(BorderRadius.circular(5.0)));

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(checked, isTrue);

      final boxOn = tester.widget<Container>(find.byType(Container).first);
      final decOn = boxOn.decoration! as BoxDecoration;
      expect(decOn.color, equals(tokens.accent));
    });
  });

  group('V2Slider', () {
    testWidgets('keyboard arrows step in LTR and mirror in RTL unless forceLtr is true', (
      tester,
    ) async {
      var val = 0.5;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      Widget buildSlider({required TextDirection dir, bool forceLtr = false}) {
        return wrap(
          SizedBox(
            width: 240,
            child: StatefulBuilder(
              builder: (context, setState) => V2Slider(
                value: val,
                divisions: 10,
                forceLtr: forceLtr,
                focusNode: focusNode,
                semanticLabel: 'Volume',
                onChanged: (v) => setState(() => val = v),
              ),
            ),
          ),
          direction: dir,
        );
      }

      // LTR: ArrowRight increases 0.5 -> 0.6
      await tester.pumpWidget(buildSlider(dir: TextDirection.ltr));
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(val, closeTo(0.6, 0.001));

      // RTL (default mirrored): ArrowLeft increases 0.6 -> 0.7
      await tester.pumpWidget(buildSlider(dir: TextDirection.rtl));
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(val, closeTo(0.7, 0.001));

      // RTL with forceLtr (seek bar): ArrowRight increases 0.7 -> 0.8
      await tester.pumpWidget(
        buildSlider(dir: TextDirection.rtl, forceLtr: true),
      );
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(val, closeTo(0.8, 0.001));
    });
  });

  group('V2Dropdown', () {
    testWidgets('opens with keyboard, navigates with arrows, selects on Enter, and works in RTL', (
      tester,
    ) async {
      var selected = 'auto';
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => V2Dropdown<String>(
              width: 240,
              value: selected,
              focusNode: focusNode,
              semanticLabel: 'Output device',
              items: const [
                V2DropdownItem(value: 'auto', label: 'Default device'),
                V2DropdownItem(value: 'dac', label: 'USB DAC'),
                V2DropdownItem(value: 'hp', label: 'Headphones'),
              ],
              onChanged: (v) => setState(() => selected = v),
            ),
          ),
          direction: TextDirection.rtl,
          language: 'ar',
        ),
      );

      focusNode.requestFocus();
      await tester.pump();

      // Open with Space
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('USB DAC'), findsOneWidget);

      // Navigate down to USB DAC and press Enter
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(selected, equals('dac'));
      expect(find.text('Headphones'), findsNothing);

      // Re-open and cancel with Escape
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Headphones'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Headphones'), findsNothing);
      expect(selected, equals('dac'));
    });

    test('source files stay under 1000 lines with no raw Color literals or LogicalKeyboardKey', () {
      for (final path in const [
        'lib/ui_v2/components/v2_inputs.dart',
        'lib/ui_v2/components/v2_toggles.dart',
        'lib/ui_v2/components/v2_inputs_range_and_select.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src.split('\n').length, lessThan(1000), reason: path);
        expect(RegExp(r'\bColor\s*\(').hasMatch(src), isFalse, reason: path);
        expect(RegExp(r'\bColor\.from').hasMatch(src), isFalse, reason: path);
        expect(src.contains('LogicalKeyboardKey'), isFalse, reason: path);
        expect(src.contains('AnimatedContainer'), isFalse, reason: path);
      }
    });
  });
}
