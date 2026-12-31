import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui_v2/tokens/oklch.dart';

void _expectWithinOnePerChannel(Color actual, Color expected, String label) {
  int ch(double v) => (v * 255.0).round();
  expect(
    (ch(actual.r) - ch(expected.r)).abs(),
    lessThanOrEqualTo(1),
    reason:
        '$label red mismatch: got ${colorToHex(actual)}, expected ${colorToHex(expected)}',
  );
  expect(
    (ch(actual.g) - ch(expected.g)).abs(),
    lessThanOrEqualTo(1),
    reason:
        '$label green mismatch: got ${colorToHex(actual)}, expected ${colorToHex(expected)}',
  );
  expect(
    (ch(actual.b) - ch(expected.b)).abs(),
    lessThanOrEqualTo(1),
    reason:
        '$label blue mismatch: got ${colorToHex(actual)}, expected ${colorToHex(expected)}',
  );
}

void main() {
  group('OKLCH to sRGB conversion', () {
    test('matches sand-500 and 6 more JSON primitives within 1 unit per channel', () {
      const cases = <(String, String, Color)>[
        ('sand-500', 'oklch(0.86 0.065 85)', Color(0xFFE5CEA1)),
        ('neutral.n1', 'oklch(0.2 0.009 62)', Color(0xFF191512)),
        ('neutral.n10', 'oklch(0.955 0.008 62)', Color(0xFFF4EFEB)),
        ('accent.ink', 'oklch(0.2 0.02 70)', Color(0xFF1C140C)),
        ('status.danger', 'oklch(0.7 0.13 25)', Color(0xFFE47C75)),
        ('status.success', 'oklch(0.78 0.1 150)', Color(0xFF88CA95)),
        ('status.warning', 'oklch(0.82 0.11 70)', Color(0xFFF2B772)),
      ];

      for (final (label, literal, expected) in cases) {
        final parsed = OklchColor.parse(literal);
        _expectWithinOnePerChannel(parsed.toColor(), expected, label);
      }
    });

    test('gamut-clamps extreme chroma safely into valid sRGB channels', () {
      final vivid = oklchToColor(0.75, 0.45, 145);
      expect(vivid.a, equals(1.0));
      expect(vivid.r, inInclusiveRange(0.0, 1.0));
      expect(vivid.g, inInclusiveRange(0.0, 1.0));
      expect(vivid.b, inInclusiveRange(0.0, 1.0));
      expect(oklchToHex(0.75, 0.45, 145), matches(RegExp(r'^#[0-9A-F]{6}$')));
    });

    test('srgbToOklch round-trips back to original sRGB colour', () {
      const sample = Color(0xFFE5CEA1);
      final oklch = srgbToOklch(sample);
      _expectWithinOnePerChannel(oklch.toColor(), sample, 'round-trip sand-500');
    });

    test('OklchColor.parse throws FormatException on invalid input', () {
      expect(() => OklchColor.parse('rgb(1, 2, 3)'), throwsFormatException);
    });
  });
}
