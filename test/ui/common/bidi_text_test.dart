import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/common/bidi_text.dart';

void main() {
  group('Part A: detectTextDirection', () {
    test('detects first strong character ignoring digits, spaces, and punctuation', () {
      expect(detectTextDirection(''), equals(TextDirection.ltr));
      expect(detectTextDirection('12345 — !!!'), equals(TextDirection.ltr));
      expect(detectTextDirection('١٢٣٤٥ مرحبا'), equals(TextDirection.rtl));
      expect(detectTextDirection('۲۰۲۴ سلام'), equals(TextDirection.rtl));
      expect(detectTextDirection('01 - القمر'), equals(TextDirection.rtl));
      expect(detectTextDirection('01 - Moonlight'), equals(TextDirection.ltr));
      expect(detectTextDirection('"\u200Fمرحبا Hello"'), equals(TextDirection.rtl));
      expect(detectTextDirection('"\u200EHello مرحبا"'), equals(TextDirection.ltr));
      expect(detectTextDirection('قَمَرُ Hello'), equals(TextDirection.rtl));
      expect(detectTextDirection('Hello قمر'), equals(TextDirection.ltr));
    });
  });

  group('Part A: BidiText widget', () {
    for (final appDir in [TextDirection.ltr, TextDirection.rtl]) {
      testWidgets('renders independent per-item direction in ${appDir.name} app locale', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: appDir,
              child: const Scaffold(
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BidiText('يا مسهرني - أم كلثوم'),
                    BidiText('Track 02 - Moonlight'),
                    BidiText('03 - قمر Hello'),
                  ],
                ),
              ),
            ),
          ),
        );

        final arabicWidget =
            tester.widget<Text>(find.text('يا مسهرني - أم كلثوم'));
        expect(arabicWidget.textDirection, equals(TextDirection.rtl));
        expect(arabicWidget.textAlign, equals(TextAlign.start));

        final latinWidget =
            tester.widget<Text>(find.text('Track 02 - Moonlight'));
        expect(latinWidget.textDirection, equals(TextDirection.ltr));
        expect(latinWidget.textAlign, equals(TextAlign.start));

        final mixedWidget = tester.widget<Text>(find.text('03 - قمر Hello'));
        expect(mixedWidget.textDirection, equals(TextDirection.rtl));
        expect(mixedWidget.textAlign, equals(TextAlign.start));
      });
    }
  });
}
