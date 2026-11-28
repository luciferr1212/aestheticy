import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/intro/hershey_script_font.dart';
import 'package:aestheticy/ui/intro/hershey_text_layout.dart';

void main() {
  group('HersheyTextLayout', () {
    test('advance of "Aestheticy" is exactly 117 font units', () {
      expect(HersheyTextLayout.layout('Aestheticy').advance, 117);
    });

    test('empty string has no strokes and zero advance', () {
      final layout = HersheyTextLayout.layout('');
      expect(layout.strokes, isEmpty);
      expect(layout.advance, 0);
      expect(HersheyTextLayout.estimateAdvance(''), 0);
    });

    test('space uses the table advance and draws nothing', () {
      final space = kHersheyScriptSimplex[32]!;
      final layout = HersheyTextLayout.layout(' ');
      expect(layout.advance, space.advance.toDouble());
      expect(layout.strokes, isEmpty);

      final a = kHersheyScriptSimplex[97]!.advance;
      final b = kHersheyScriptSimplex[98]!.advance;
      expect(
        HersheyTextLayout.layout('a b').advance,
        (a + space.advance + b).toDouble(),
      );
    });

    test('isDrawable accepts every ASCII 32-126 character', () {
      for (var c = 32; c <= 126; c++) {
        expect(
          HersheyTextLayout.isDrawable(String.fromCharCode(c)),
          isTrue,
          reason: 'character $c',
        );
      }
      expect(HersheyTextLayout.isDrawable('Welcome to'), isTrue);
      expect(HersheyTextLayout.isDrawable('by mido'), isTrue);
    });

    test('isDrawable rejects unsupported characters', () {
      expect(HersheyTextLayout.isDrawable('أهلاً بك في'), isFalse);
      expect(HersheyTextLayout.isDrawable('Mido 😀'), isFalse);
      expect(HersheyTextLayout.isDrawable('é'), isFalse);
      expect(HersheyTextLayout.isDrawable('line\nbreak'), isFalse);
      expect(HersheyTextLayout.isDrawable('tab\there'), isFalse);
      expect(HersheyTextLayout.isDrawable('e\u0301'), isFalse);
    });

    test('unsupported characters never throw and use the fallback advance', () {
      final a = kHersheyScriptSimplex[97]!.advance.toDouble();
      final layout = HersheyTextLayout.layout('a€');
      expect(layout.advance, a + HersheyTextLayout.fallbackAdvance);
      expect(
        HersheyTextLayout.estimateAdvance('a€'),
        a + HersheyTextLayout.fallbackAdvance,
      );
      expect(() => HersheyTextLayout.layout('😀\u0301محمد'), returnsNormally);
    });

    test('strokes are ordered character by character and stable', () {
      final a = HersheyTextLayout.layout('a');
      final ab = HersheyTextLayout.layout('ab');
      final b = HersheyTextLayout.layout('b');
      expect(ab.strokes.length, a.strokes.length + b.strokes.length);
      expect(ab.strokes.sublist(0, a.strokes.length), equals(a.strokes));

      final shift = kHersheyScriptSimplex[97]!.advance.toDouble();
      final shiftedB = [
        for (final s in b.strokes)
          [for (final p in s) PenPoint(p.x + shift, p.y)],
      ];
      expect(ab.strokes.sublist(a.strokes.length), equals(shiftedB));

      expect(
        HersheyTextLayout.layout('Aestheticy').strokes,
        equals(HersheyTextLayout.layout('Aestheticy').strokes),
      );
    });

    test('points keep font units: baseline y and cap/bottom lines bound them',
        () {
      final layout = HersheyTextLayout.layout('Aestheticy');
      for (final stroke in layout.strokes) {
        for (final p in stroke) {
          expect(p.y, greaterThanOrEqualTo(kHersheyCapLine - 4));
          expect(p.y, lessThanOrEqualTo(kHersheyBottomLine));
        }
      }
      expect(HersheyTextLayout.boxTop, kHersheyCapLine);
      expect(HersheyTextLayout.boxBottom, kHersheyBottomLine);
      expect(HersheyTextLayout.boxHeight, 33);
      expect(kHersheyBaseLine, 9);
    });
  });

  group('HersheyTextLayout.smooth', () {
    test('keeps the exact first and last point of every stroke', () {
      final layout = HersheyTextLayout.layout('Aestheticy by mido');
      for (final stroke in layout.strokes) {
        final cubics = HersheyTextLayout.smooth(stroke);
        expect(cubics, isNotEmpty);
        expect(cubics.first.p0, stroke.first);
        expect(cubics.last.p3, stroke.last);
        for (var i = 0; i < cubics.length - 1; i++) {
          expect(cubics[i].p3, cubics[i + 1].p0);
        }
      }
    });

    test('uses uniform Catmull-Rom control points with duplicated ends', () {
      const pts = [
        PenPoint(0, 0),
        PenPoint(6, 0),
        PenPoint(12, 6),
        PenPoint(18, 6),
      ];
      final c = HersheyTextLayout.smooth(pts);
      expect(c.length, 3);
      // First segment: p0 duplicated -> (p2 - p0) / 6 with p0 = p1.
      expect(c[0].c1, const PenPoint(1, 0));
      expect(c[0].c2, const PenPoint(6 - (12 - 0) / 6, 0 - (6 - 0) / 6));
      // Middle segment: both neighbours exist.
      expect(c[1].c1, const PenPoint(6 + (12 - 0) / 6, 0 + (6 - 0) / 6));
      expect(c[1].c2, const PenPoint(12 - (18 - 6) / 6, 6 - (6 - 0) / 6));
      // Last segment: p3 duplicated.
      expect(c[2].c2, const PenPoint(18 - (18 - 12) / 6, 6 - (6 - 6) / 6));
    });

    test('strokes with fewer than 3 points are not smoothed', () {
      expect(HersheyTextLayout.smooth(const []), isEmpty);

      final one = HersheyTextLayout.smooth(const [PenPoint(3, 4)]);
      expect(one.length, 1);
      expect(one.first.p0, const PenPoint(3, 4));
      expect(one.first.p3, const PenPoint(3, 4));

      final two = HersheyTextLayout.smooth(
        const [PenPoint(0, 0), PenPoint(9, 3)],
      );
      expect(two.length, 1);
      expect(two.first.p0, const PenPoint(0, 0));
      expect(two.first.c1, const PenPoint(0, 0));
      expect(two.first.c2, const PenPoint(9, 3));
      expect(two.first.p3, const PenPoint(9, 3));
    });
  });
}
