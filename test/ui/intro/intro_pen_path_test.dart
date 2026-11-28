import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/intro/hershey_text_layout.dart';
import 'package:aestheticy/ui/intro/intro_pen_path.dart';
import 'package:aestheticy/ui/intro/intro_texts.dart';

void main() {
  group('IntroPenPath', () {
    test('builds one cached path per stroke with the box size', () {
      final layout = HersheyTextLayout.layout('Aestheticy');
      final path = IntroPenPath.build(layout, scale: 4);
      expect(path.strokeCount, layout.strokes.length);
      expect(path.size.width, closeTo(117 * 4, 1e-9));
      expect(path.size.height, closeTo(33 * 4, 1e-9));
      expect(path.totalLength, greaterThan(0));
    });

    test('stroke windows are ordered, separated by pen lifts, end at 1.0', () {
      final layout = HersheyTextLayout.layout('Aestheticy');
      final path = IntroPenPath.build(layout, scale: 4);
      expect(path.startOf(0), 0);
      expect(path.endOf(path.strokeCount - 1), 1.0);
      for (var i = 0; i < path.strokeCount; i++) {
        expect(path.endOf(i), greaterThanOrEqualTo(path.startOf(i)));
        if (i + 1 < path.strokeCount) {
          expect(
            path.startOf(i + 1) - path.endOf(i),
            closeTo(path.pauseEach, 1e-9),
          );
        }
      }
    });

    test('pen-lift pauses are 3% each and never exceed 25% in total', () {
      final many = IntroPenPath.build(
        HersheyTextLayout.layout('Aestheticy by mido'),
        scale: 3,
      );
      expect(many.strokeCount, greaterThan(9));
      expect(many.pauseEach, lessThanOrEqualTo(0.03 + 1e-12));
      expect(many.totalPause, lessThanOrEqualTo(0.25 + 1e-9));
      expect(many.totalPause, closeTo(0.25, 1e-9));

      final few = IntroPenPath.build(HersheyTextLayout.layout('i'), scale: 3);
      expect(few.strokeCount, greaterThan(1));
      expect(few.strokeCount, lessThan(9));
      expect(few.pauseEach, closeTo(0.03, 1e-12));
    });

    test('text without strokes paints nothing', () {
      final path = IntroPenPath.build(HersheyTextLayout.layout(' '), scale: 3);
      expect(path.strokeCount, 0);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      expect(path.paintProgress(canvas, 0.5, ui.Paint()), isNull);
      recorder.endRecording().dispose();
    });

    test('pen tip exists only while writing and stays inside the box', () {
      final layout = HersheyTextLayout.layout('Aestheticy');
      final path = IntroPenPath.build(layout, scale: 4);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final paint = ui.Paint()..style = ui.PaintingStyle.stroke;
      expect(path.paintProgress(canvas, 0, paint), isNull);
      expect(path.paintProgress(canvas, 1, paint), isNull);
      for (var i = 1; i < 100; i++) {
        final tip = path.paintProgress(canvas, i / 100, paint);
        expect(tip, isNotNull, reason: 'progress ${i / 100}');
        expect(tip!.dx, inInclusiveRange(-8, path.size.width + 8));
        expect(tip.dy, inInclusiveRange(-8, path.size.height + 8));
      }
      recorder.endRecording().dispose();
    });

    test('handles 1 and 2 point strokes without throwing', () {
      const layout = HersheyLayout(
        text: 'x',
        advance: 10,
        strokes: [
          [PenPoint(1, 0)],
          [PenPoint(0, 0), PenPoint(5, 5)],
          [PenPoint(5, 5), PenPoint(6, 0), PenPoint(8, 3)],
        ],
      );
      final path = IntroPenPath.build(layout, scale: 2);
      expect(path.strokeCount, 3);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (var i = 0; i <= 20; i++) {
        expect(
          () => path.paintProgress(canvas, i / 20, ui.Paint()),
          returnsNormally,
        );
      }
      recorder.endRecording().dispose();
    });
  });

  group('resolveIntroUserLine', () {
    test('empty or blank names fall back to the credit', () {
      expect(resolveIntroUserLine(userName: '', credit: 'by mido'), 'by mido');
      expect(
        resolveIntroUserLine(userName: '  \n\t ', credit: 'by mido'),
        'by mido',
      );
    });

    test('names are trimmed and limited to 24 characters', () {
      expect(
        resolveIntroUserLine(userName: '  Mido  ', credit: 'by mido'),
        'Mido',
      );
      final long = resolveIntroUserLine(userName: 'a' * 60, credit: 'by mido');
      expect(long.length, 24);
      expect(
        resolveIntroUserLine(userName: 'b' * 24, credit: 'x'),
        'b' * 24,
      );
    });

    test('control characters become spaces and Unicode is kept', () {
      expect(
        resolveIntroUserLine(userName: 'a\nb\tc', credit: 'x'),
        'a b c',
      );
      expect(resolveIntroUserLine(userName: 'محمد', credit: 'x'), 'محمد');
      expect(
        resolveIntroUserLine(userName: '😀' * 30, credit: 'x').runes.length,
        24,
      );
    });
  });
}
