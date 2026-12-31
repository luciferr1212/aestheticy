import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

import 'generated/v2_tokens.g.dart';

/// Named critically damped spring presets from `motion.spring`.
enum V2SpringKind {
  /// Responsive structural motion (stiffness 400, damping 40, mass 1).
  structural,

  /// Softer gesture/panel settling (stiffness 220, damping 29.7, mass 1).
  gentle,
}

/// Effective motion parameters resolved for the current motion preference.
class V2ResolvedMotion {
  /// Effective transition duration.
  final Duration duration;

  /// Effective easing curve for timed transitions.
  final Curve curve;

  /// Whether motion should animate opacity only (no transforms or slides).
  final bool opacityOnly;

  /// Whether spring physics are enabled for this transition.
  final bool useSpring;

  /// Active [SpringDescription] when [useSpring] is `true`, otherwise `null`.
  final SpringDescription? spring;

  /// Whether atmospheric/ambient animations must remain static.
  final bool atmosphericStatic;

  /// Creates a [V2ResolvedMotion].
  const V2ResolvedMotion({
    required this.duration,
    required this.curve,
    required this.opacityOnly,
    required this.useSpring,
    required this.spring,
    required this.atmosphericStatic,
  });
}

/// UI v2 motion durations, curves, critically damped springs, and reduced-motion helpers.
abstract final class V2Motion {
  static const Duration micro = V2MotionTokens.microDuration;
  static const Duration structural = V2MotionTokens.structuralDuration;
  static const Duration atmospheric = V2MotionTokens.atmosphericDuration;
  static const Duration colorCrossfade = V2MotionTokens.colorCrossfadeDuration;
  static const Duration coverTransition =
      V2MotionTokens.coverTransitionDuration;
  static const Duration press = V2MotionTokens.pressDuration;
  static const Duration hover = V2MotionTokens.hoverDuration;
  static const Duration reduced = V2MotionTokens.reducedDuration;

  static const Cubic standard = V2MotionTokens.standardCurve;
  static const Cubic accelerate = V2MotionTokens.accelerateCurve;
  static const Cubic decelerate = V2MotionTokens.decelerateCurve;
  static const Cubic inOut = V2MotionTokens.inOutCurve;

  static const double pressScale = V2MotionTokens.pressScale;
  static const double focusScale = V2MotionTokens.focusScale;
  static const double hoverCoverLiftY = V2MotionTokens.hoverCoverLiftY;

  /// Returns the raw [V2SpringSpec] from generated tokens for [kind].
  static V2SpringSpec springSpec(V2SpringKind kind) {
    return switch (kind) {
      V2SpringKind.structural => V2MotionTokens.structuralSpring,
      V2SpringKind.gentle => V2MotionTokens.gentleSpring,
    };
  }

  /// Computes the damping ratio $\zeta = c / (2 \sqrt{k m})$ for [spec].
  /// Values `>= 1.0` are critically damped or overdamped (no overshoot).
  static double dampingRatio(V2SpringSpec spec) {
    return spec.damping / (2.0 * math.sqrt(spec.stiffness * spec.mass));
  }

  /// Builds a Flutter [SpringDescription] from the token values for [kind].
  static SpringDescription springDescription(V2SpringKind kind) {
    final spec = springSpec(kind);
    return SpringDescription(
      mass: spec.mass,
      stiffness: spec.stiffness,
      damping: spec.damping,
    );
  }

  /// Creates a critically damped [SpringSimulation] from [start] to [end].
  static SpringSimulation createSpringSimulation(
    V2SpringKind kind, {
    required double start,
    required double end,
    double velocity = 0.0,
    Tolerance tolerance = Tolerance.defaultTolerance,
  }) {
    return SpringSimulation(
      springDescription(kind),
      start,
      end,
      velocity,
      tolerance: tolerance,
    );
  }

  /// Resolves effective motion rules for the active motion preference.
  ///
  /// * When [motionOff] is `true`: instant (`Duration.zero`), opacity only, springs off.
  /// * When [reduceMotion] is `true`: opacity only, `140 ms`, springs off,
  ///   atmospheric static.
  /// * Otherwise: uses [normalDuration], [normalCurve], and optional [spring].
  static V2ResolvedMotion resolve({
    required bool reduceMotion,
    bool motionOff = false,
    Duration normalDuration = structural,
    Curve normalCurve = standard,
    V2SpringKind? spring,
  }) {
    if (motionOff) {
      return const V2ResolvedMotion(
        duration: Duration.zero,
        curve: Curves.linear,
        opacityOnly: true,
        useSpring: false,
        spring: null,
        atmosphericStatic: true,
      );
    }
    if (reduceMotion) {
      return const V2ResolvedMotion(
        duration: V2MotionTokens.reducedDuration,
        curve: V2MotionTokens.standardCurve,
        opacityOnly: true,
        useSpring: V2MotionTokens.reducedSpringsEnabled,
        spring: null,
        atmosphericStatic: V2MotionTokens.reducedAtmosphericStatic,
      );
    }
    return V2ResolvedMotion(
      duration: normalDuration,
      curve: normalCurve,
      opacityOnly: false,
      useSpring: spring != null,
      spring: spring == null ? null : springDescription(spring),
      atmosphericStatic: false,
    );
  }

  /// Convenience helper returning the effective duration for timed transitions.
  static Duration effectiveDuration(
    Duration normal, {
    required bool reduceMotion,
    bool motionOff = false,
  }) {
    if (motionOff) return Duration.zero;
    if (reduceMotion) return reduced;
    return normal;
  }
}
