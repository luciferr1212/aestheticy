import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/intro/hershey_script_font.dart';
import 'package:aestheticy/ui/intro/hershey_text_layout.dart';
import 'package:aestheticy/ui/intro/intro_layout.dart';
import 'package:aestheticy/ui/intro/intro_texts.dart';

double _adv(String text) => HersheyTextLayout.layout(text).advance;

IntroLayoutResult _compute(
  double w,
  double h, {
  bool rtl = false,
  String user = 'Mido',
}) {
  return IntroLayoutMath.compute(
    windowWidth: w,
    windowHeight: h,
    welcomeAdvance: _adv('Welcome to'),
    userAdvance: _adv(user),
    rtl: rtl,
  );
}

void main() {
  group('IntroLayoutMath hero sizing', () {
    test('hero advance is 117 font units', () {
      expect(IntroLayoutMath.heroAdvance, 117);
    });

    test('hero width = clamp(window width * 0.62, 520, 1200)', () {
      expect(IntroLayoutMath.heroWidthFor(800), 520);
      expect(IntroLayoutMath.heroWidthFor(838), 520);
      expect(IntroLayoutMath.heroWidthFor(1000), closeTo(620, 1e-9));
      expect(IntroLayoutMath.heroWidthFor(1920), closeTo(1190.4, 1e-9));
      expect(IntroLayoutMath.heroWidthFor(3840), 1200);
    });

    test('font scale and the secondary scales follow the hero scale', () {
      final r = _compute(1920, 1080);
      expect(r.heroBox.width, closeTo(1190.4, 1e-9));
      expect(r.heroScale, closeTo(1190.4 / 117, 1e-9));
      expect(r.welcomeScale, closeTo(r.heroScale * 0.39, 1e-9));
      expect(r.userScale, closeTo(r.heroScale * 0.51, 1e-9));
    });
  });

  group('IntroLayoutMath LTR placement', () {
    test('welcome left/bottom and user right/top follow the 1% / 2.5% rules',
        () {
      final r = _compute(1920, 1080);
      final w = r.heroBox.width;
      expect(r.welcomeBox.left, closeTo(r.heroBox.left + 0.01 * w, 1e-6));
      expect(r.welcomeBox.bottom, closeTo(r.heroBox.top - 0.025 * w, 1e-6));
      expect(r.userBox.right, closeTo(r.heroBox.right - 0.01 * w, 1e-6));
      expect(r.userBox.top, closeTo(r.heroBox.bottom + 0.025 * w, 1e-6));
      expect(r.rtl, isFalse);
    });

    test('hero box includes the descender of the "y"', () {
      final r = _compute(1920, 1080);
      final expectedBottom =
          r.heroBox.top + (kHersheyBottomLine - kHersheyCapLine) * r.heroScale;
      expect(r.heroBox.bottom, closeTo(expectedBottom, 1e-6));
      // The user line starts clear of the descender plus the 2.5% gap.
      expect(
        r.userBox.top,
        greaterThanOrEqualTo(r.heroBox.bottom + 0.025 * r.heroBox.width - 1e-6),
      );
    });

    test('the whole block (union) is centered, not only the hero', () {
      for (final size in const [(1920.0, 1080.0), (1280.0, 720.0)]) {
        final r = _compute(size.$1, size.$2);
        final u = r.unionBox;
        expect(u.left + u.right, closeTo(size.$1, 1e-6));
        expect(u.top + u.bottom, closeTo(size.$2, 1e-6));
        // The hero alone is NOT vertically centered (welcome/user differ).
        final heroCenterY = (r.heroBox.top + r.heroBox.bottom) / 2;
        expect((heroCenterY - size.$2 / 2).abs(), greaterThan(0.1));
      }
    });
  });

  group('IntroLayoutMath RTL placement', () {
    test('composition is mirrored: welcome top-right, name bottom-left', () {
      final r = _compute(1920, 1080, rtl: true);
      final w = r.heroBox.width;
      expect(r.rtl, isTrue);
      expect(r.welcomeBox.right, closeTo(r.heroBox.right - 0.01 * w, 1e-6));
      expect(r.userBox.left, closeTo(r.heroBox.left + 0.01 * w, 1e-6));
      expect(r.welcomeBox.bottom, closeTo(r.heroBox.top - 0.025 * w, 1e-6));
      expect(r.userBox.top, closeTo(r.heroBox.bottom + 0.025 * w, 1e-6));
    });

    test('RTL is the exact horizontal mirror of LTR around the hero', () {
      final ltr = _compute(1920, 1080);
      final rtl = _compute(1920, 1080, rtl: true);
      expect(rtl.heroBox.width, ltr.heroBox.width);
      final cx = (ltr.heroBox.left + ltr.heroBox.right) / 2;
      final cxRtl = (rtl.heroBox.left + rtl.heroBox.right) / 2;
      double mirror(double x, double c) => 2 * c - x;
      expect(
        rtl.welcomeBox.left - cxRtl,
        closeTo(mirror(ltr.welcomeBox.right, cx) - cx, 1e-6),
      );
      expect(
        rtl.userBox.left - cxRtl,
        closeTo(mirror(ltr.userBox.right, cx) - cx, 1e-6),
      );
      expect(rtl.welcomeBox.top - rtl.heroBox.top,
          closeTo(ltr.welcomeBox.top - ltr.heroBox.top, 1e-6));
    });

    test('the union is centered in RTL too', () {
      final r = _compute(1600, 900, rtl: true);
      final u = r.unionBox;
      expect(u.left + u.right, closeTo(1600, 1e-6));
      expect(u.top + u.bottom, closeTo(900, 1e-6));
    });
  });

  group('IntroLayoutMath stays inside the window', () {
    final longName = resolveIntroUserLine(
      userName: 'W' * 40,
      credit: 'by mido',
    );

    for (final size in const [
      (800.0, 600.0),
      (3840.0, 2160.0),
      (1280.0, 720.0),
      (320.0, 240.0),
      (600.0, 1000.0),
    ]) {
      for (final rtl in [false, true]) {
        test('${size.$1.toInt()}x${size.$2.toInt()} rtl=$rtl', () {
          for (final user in ['Mido', 'by mido', longName]) {
            final r = _compute(size.$1, size.$2, rtl: rtl, user: user);
            for (final box in [r.heroBox, r.welcomeBox, r.userBox]) {
              expect(box.left, greaterThanOrEqualTo(-1e-6));
              expect(box.top, greaterThanOrEqualTo(-1e-6));
              expect(box.right, lessThanOrEqualTo(size.$1 + 1e-6));
              expect(box.bottom, lessThanOrEqualTo(size.$2 + 1e-6));
            }
          }
        });
      }
    }

    test('long names never become wider than the hero', () {
      final r = _compute(1920, 1080, user: longName);
      expect(r.userBox.width, lessThanOrEqualTo(r.heroBox.width + 1e-6));
      expect(r.welcomeBox.width, lessThanOrEqualTo(r.heroBox.width + 1e-6));
    });

    test('800x600 keeps the nominal hero width of 520 px', () {
      final r = _compute(800, 600);
      expect(r.heroBox.width, closeTo(520, 1e-6));
    });
  });

  group('IntroBox', () {
    test('union, shifted, equality', () {
      const a = IntroBox(0, 0, 10, 10);
      const b = IntroBox(5, -5, 10, 10);
      final u = IntroBox.union([a, b]);
      expect(u, const IntroBox(0, -5, 15, 15));
      expect(a.shifted(2, 3), const IntroBox(2, 3, 10, 10));
      expect(a.hashCode, const IntroBox(0, 0, 10, 10).hashCode);
    });
  });
}
