import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';
import 'package:aestheticy/ui_v2/tokens/v2_motion.dart';

void main() {
  group('V2Motion tokens and critically damped springs', () {
    test('exposes exact durations and curves from V2MotionTokens', () {
      expect(V2Motion.micro, equals(const Duration(milliseconds: 140)));
      expect(V2Motion.structural, equals(const Duration(milliseconds: 300)));
      expect(V2Motion.atmospheric, equals(const Duration(milliseconds: 900)));
      expect(
        V2Motion.colorCrossfade,
        equals(const Duration(milliseconds: 1000)),
      );
      expect(
        V2Motion.coverTransition,
        equals(const Duration(milliseconds: 560)),
      );
      expect(V2Motion.reduced, equals(const Duration(milliseconds: 140)));
      expect(V2Motion.standard, equals(V2MotionTokens.standardCurve));
      expect(V2Motion.accelerate, equals(V2MotionTokens.accelerateCurve));
      expect(V2Motion.decelerate, equals(V2MotionTokens.decelerateCurve));
      expect(V2Motion.inOut, equals(V2MotionTokens.inOutCurve));
    });

    test('structural and gentle springs are critically damped with zero overshoot', () {
      for (final kind in V2SpringKind.values) {
        final spec = V2Motion.springSpec(kind);
        expect(
          V2Motion.dampingRatio(spec),
          greaterThanOrEqualTo(1.0),
          reason: '$kind spring must have damping ratio >= 1.0',
        );

        // Forward motion: 0.0 -> 1.0 must never exceed 1.0 or go below 0.0.
        final forward = V2Motion.createSpringSimulation(
          kind,
          start: 0.0,
          end: 1.0,
        );
        var prev = 0.0;
        for (var ms = 0; ms <= 2000; ms++) {
          final t = ms / 1000.0;
          final x = forward.x(t);
          expect(
            x,
            lessThanOrEqualTo(1.0 + 1e-6),
            reason: '$kind spring overshot 1.0 at t=$t (x=$x)',
          );
          expect(
            x,
            greaterThanOrEqualTo(prev - 1e-6),
            reason: '$kind spring moved backward at t=$t ($x < $prev)',
          );
          prev = x;
        }
        expect(forward.x(2.0), closeTo(1.0, 1e-3));
        expect(forward.isDone(2.0), isTrue);

        // Reverse motion: 1.0 -> 0.0 must never drop below 0.0.
        final reverse = V2Motion.createSpringSimulation(
          kind,
          start: 1.0,
          end: 0.0,
        );
        for (var ms = 0; ms <= 2000; ms++) {
          final t = ms / 1000.0;
          final x = reverse.x(t);
          expect(
            x,
            greaterThanOrEqualTo(-1e-6),
            reason: '$kind reverse spring undershot 0.0 at t=$t (x=$x)',
          );
        }
        expect(reverse.x(2.0), closeTo(0.0, 1e-3));
      }
    });
  });

  group('V2Motion reduced-motion helper', () {
    test('normal mode keeps requested duration, curve, and spring', () {
      final resolved = V2Motion.resolve(
        reduceMotion: false,
        normalDuration: V2Motion.structural,
        normalCurve: V2Motion.decelerate,
        spring: V2SpringKind.structural,
      );

      expect(resolved.duration, equals(const Duration(milliseconds: 300)));
      expect(resolved.curve, equals(V2Motion.decelerate));
      expect(resolved.opacityOnly, isFalse);
      expect(resolved.useSpring, isTrue);
      expect(resolved.spring, isNotNull);
      expect(resolved.spring!.stiffness, equals(400.0));
      expect(resolved.spring!.damping, equals(40.0));
      expect(resolved.atmosphericStatic, isFalse);
    });

    test('reduceMotion enforces opacity only, 140 ms, springs off, atmospheric static', () {
      final resolved = V2Motion.resolve(
        reduceMotion: true,
        normalDuration: V2Motion.atmospheric,
        normalCurve: V2Motion.decelerate,
        spring: V2SpringKind.gentle,
      );

      expect(resolved.duration, equals(const Duration(milliseconds: 140)));
      expect(resolved.opacityOnly, isTrue);
      expect(resolved.useSpring, isFalse);
      expect(resolved.spring, isNull);
      expect(resolved.atmosphericStatic, isTrue);
      expect(
        V2Motion.effectiveDuration(V2Motion.structural, reduceMotion: true),
        equals(const Duration(milliseconds: 140)),
      );
    });

    test('motionOff forces instant Duration.zero and springs off', () {
      final resolved = V2Motion.resolve(
        reduceMotion: false,
        motionOff: true,
        spring: V2SpringKind.structural,
      );

      expect(resolved.duration, equals(Duration.zero));
      expect(resolved.curve, equals(Curves.linear));
      expect(resolved.opacityOnly, isTrue);
      expect(resolved.useSpring, isFalse);
      expect(resolved.spring, isNull);
      expect(resolved.atmosphericStatic, isTrue);
      expect(
        V2Motion.effectiveDuration(
          V2Motion.structural,
          reduceMotion: false,
          motionOff: true,
        ),
        equals(Duration.zero),
      );
    });
  });
}
