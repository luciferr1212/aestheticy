import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/intro/intro_timeline.dart';

void main() {
  const timeline = IntroTimeline();
  const reduced = IntroTimeline(reduceMotion: true);

  group('IntroTimeline (normal)', () {
    test('total length is 3.8 s', () {
      expect(timeline.totalSeconds, 3.8);
      expect(timeline.totalDuration, const Duration(milliseconds: 3800));
    });

    test('background fades in over 0.0-0.35 s', () {
      expect(timeline.backgroundOpacity(-1), 0);
      expect(timeline.backgroundOpacity(0), 0);
      expect(timeline.backgroundOpacity(0.175), closeTo(0.5, 1e-9));
      expect(timeline.backgroundOpacity(0.35), 1);
      expect(timeline.backgroundOpacity(3.0), 1);
    });

    test('each text writes in its own window with easeInOutSine', () {
      // Welcome 0.35-1.15
      expect(timeline.writeProgress(IntroText.welcome, 0.35), 0);
      expect(timeline.writeProgress(IntroText.welcome, 0.75), closeTo(0.5, 1e-9));
      expect(timeline.writeProgress(IntroText.welcome, 1.15), 1);
      // Hero 1.0-2.5
      expect(timeline.writeProgress(IntroText.hero, 1.0), 0);
      expect(timeline.writeProgress(IntroText.hero, 1.75), closeTo(0.5, 1e-9));
      expect(timeline.writeProgress(IntroText.hero, 2.5), 1);
      // User 2.3-3.1
      expect(timeline.writeProgress(IntroText.user, 2.3), 0);
      expect(timeline.writeProgress(IntroText.user, 2.7), closeTo(0.5, 1e-9));
      expect(timeline.writeProgress(IntroText.user, 3.1), 1);
      // Eased, not linear: a quarter into the window is below 0.25.
      expect(timeline.writeProgress(IntroText.hero, 1.375), lessThan(0.25));
    });

    test('hero starts slightly before Welcome ends (overlap)', () {
      expect(IntroTimeline.heroStart, lessThan(IntroTimeline.welcomeEnd));
      expect(timeline.writeProgress(IntroText.welcome, 1.05), lessThan(1));
      expect(timeline.writeProgress(IntroText.hero, 1.05), greaterThan(0));
    });

    test('values before 0 and after the end are clamped', () {
      for (final which in IntroText.values) {
        expect(timeline.writeProgress(which, -5), 0);
        expect(timeline.writeProgress(which, 99), 1);
        expect(timeline.textOpacity(which, -1), 1);
        expect(timeline.textOpacity(which, 99), 1);
      }
      expect(timeline.overlayOpacity(-1), 1);
      expect(timeline.overlayOpacity(99), 0);
      expect(timeline.overlayScale(-1), 1.0);
      expect(timeline.overlayScale(99), closeTo(1.02, 1e-12));
      expect(timeline.isFinished(-1), isFalse);
      expect(timeline.isFinished(99), isTrue);
    });

    test('everything is fully written and held until 3.4 s', () {
      for (final which in IntroText.values) {
        expect(timeline.writeProgress(which, 3.4), 1);
      }
      expect(timeline.overlayOpacity(3.0), 1);
      expect(timeline.overlayOpacity(3.4), 1);
      expect(timeline.overlayScale(3.4), 1.0);
    });

    test('overlay fades out and scales 1.0 -> 1.02 over 3.4-3.8 s', () {
      expect(timeline.overlayOpacity(3.6), closeTo(0.5, 1e-9));
      expect(timeline.overlayOpacity(3.8), 0);
      expect(timeline.overlayScale(3.6), closeTo(1.01, 1e-9));
      expect(timeline.overlayScale(3.8), closeTo(1.02, 1e-12));
    });

    test('isFinished flips exactly at the end', () {
      expect(timeline.isFinished(3.79), isFalse);
      expect(timeline.isFinished(3.8), isTrue);
    });

    test('all curves are monotonic over the whole timeline', () {
      var prevBg = -1.0;
      var prevOverlay = 2.0;
      var prevScale = 0.0;
      final prevWrite = {for (final w in IntroText.values) w: -1.0};
      for (var i = -50; i <= 450; i++) {
        final t = i / 100;
        final bg = timeline.backgroundOpacity(t);
        final overlay = timeline.overlayOpacity(t);
        final scale = timeline.overlayScale(t);
        expect(bg, greaterThanOrEqualTo(prevBg));
        expect(overlay, lessThanOrEqualTo(prevOverlay));
        expect(scale, greaterThanOrEqualTo(prevScale));
        prevBg = bg;
        prevOverlay = overlay;
        prevScale = scale;
        for (final w in IntroText.values) {
          final p = timeline.writeProgress(w, t);
          expect(p, greaterThanOrEqualTo(prevWrite[w]!));
          expect(p, inInclusiveRange(0, 1));
          prevWrite[w] = p;
        }
      }
    });

    test('easeInOutSine endpoints and clamping', () {
      expect(IntroTimeline.easeInOutSine(0), 0);
      expect(IntroTimeline.easeInOutSine(0.5), closeTo(0.5, 1e-12));
      expect(IntroTimeline.easeInOutSine(1), closeTo(1, 1e-12));
      expect(IntroTimeline.easeInOutSine(-3), 0);
      expect(IntroTimeline.easeInOutSine(3), closeTo(1, 1e-12));
    });
  });

  group('IntroTimeline (reduceMotion)', () {
    test('total length is 400 ms in + 900 ms hold + 300 ms out', () {
      expect(reduced.totalSeconds, closeTo(1.6, 1e-12));
      expect(reduced.totalDuration, const Duration(milliseconds: 1600));
    });

    test('no writing: every text is fully drawn from the start', () {
      for (final which in IntroText.values) {
        for (final t in [-1.0, 0.0, 0.2, 1.0, 5.0]) {
          expect(reduced.writeProgress(which, t), 1);
        }
      }
    });

    test('the three texts fade in together over 400 ms', () {
      for (final which in IntroText.values) {
        expect(reduced.textOpacity(which, 0), 0);
        expect(reduced.textOpacity(which, 0.2), closeTo(0.5, 1e-9));
        expect(reduced.textOpacity(which, 0.4), 1);
        expect(reduced.textOpacity(which, 1.0), 1);
      }
      expect(reduced.backgroundOpacity(0.2), closeTo(0.5, 1e-9));
      expect(reduced.backgroundOpacity(0.4), 1);
    });

    test('holds 900 ms then fades out over 300 ms without scaling', () {
      expect(reduced.overlayOpacity(0.4), 1);
      expect(reduced.overlayOpacity(1.3), 1);
      expect(reduced.overlayOpacity(1.45), closeTo(0.5, 1e-9));
      expect(reduced.overlayOpacity(1.6), 0);
      for (final t in [0.0, 0.8, 1.45, 1.6, 3.0]) {
        expect(reduced.overlayScale(t), 1.0);
      }
      expect(reduced.isFinished(1.59), isFalse);
      expect(reduced.isFinished(1.6), isTrue);
    });
  });
}
