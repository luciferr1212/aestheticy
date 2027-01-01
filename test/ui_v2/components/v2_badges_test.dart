import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui_v2/components/v2_badges.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';

void main() {
  Widget wrap(
    Widget child, {
    String language = 'en',
    TextDirection direction = TextDirection.ltr,
  }) {
    return MaterialApp(
      theme: buildV2Theme(language: language),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('V2Badge', () {
    testWidgets('neutral badge renders 20 high, radius 5, neutral fill and border with caller text', (
      tester,
    ) async {
      late V2ThemeTokens tokens;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  V2Badge.neutral(key: Key('q'), label: 'FLAC', forceLtr: true),
                  V2Badge.neutral(key: Key('m'), label: 'MERGED'),
                ],
              );
            },
          ),
        ),
      );

      expect(find.text('FLAC'), findsOneWidget);
      expect(find.text('MERGED'), findsOneWidget);

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('q')),
          matching: find.byType(Container),
        ),
      );
      expect(container.constraints?.maxHeight, equals(20.0));
      final dec = container.decoration! as BoxDecoration;
      expect(dec.color, equals(tokens.badgeNeutralFill));
      expect(dec.borderRadius, equals(BorderRadius.circular(5.0)));
      final text = tester.widget<Text>(find.text('FLAC'));
      expect(text.style!.color, equals(tokens.badgeNeutralText));
    });

    testWidgets('stopAfter badge renders sand text on sand 14% fill and 30% sand ring', (
      tester,
    ) async {
      late V2ThemeTokens tokens;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return const V2Badge.stopAfter(label: 'STOP AFTER');
            },
          ),
        ),
      );

      expect(find.text('STOP AFTER'), findsOneWidget);

      final container = tester.widget<Container>(find.byType(Container));
      final dec = container.decoration! as BoxDecoration;
      expect(dec.color, equals(tokens.tintStopAfterFill));
      expect(dec.color!.a, closeTo(0.14, 0.01));
      expect(dec.borderRadius, equals(BorderRadius.circular(5.0)));
      final border = dec.border! as Border;
      expect(border.top.color, equals(tokens.tintStopAfterRing));

      final text = tester.widget<Text>(find.text('STOP AFTER'));
      expect(text.style!.color, equals(tokens.accentText));
    });

    testWidgets('supports Arabic RTL and LTR isolation for technical quality labels', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2Badge.neutral(
                key: Key('tech'),
                label: '24-bit / 96 kHz',
                forceLtr: true,
              ),
              V2Badge.stopAfter(key: Key('ar_stop'), label: 'توقّف بعد هذا'),
            ],
          ),
          language: 'ar',
          direction: TextDirection.rtl,
        ),
      );

      expect(tester.takeException(), isNull);
      final techDir = tester.widget<Directionality>(
        find.descendant(
          of: find.byKey(const Key('tech')),
          matching: find.byType(Directionality),
        ),
      );
      expect(techDir.textDirection, equals(TextDirection.ltr));

      final arText = tester.widget<Text>(find.text('توقّف بعد هذا'));
      expect(arText.style!.letterSpacing, equals(0.0));
    });

    test('source file uses no raw Color literals', () {
      final src = File('lib/ui_v2/components/v2_badges.dart').readAsStringSync();
      expect(RegExp(r'\bColor\s*\(').hasMatch(src), isFalse);
      expect(RegExp(r'\bColor\.from').hasMatch(src), isFalse);
    });
  });
}
