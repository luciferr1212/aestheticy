import 'dart:math' as math;

/// The three texts written by the intro.
enum IntroText {
  /// "Welcome to".
  welcome,

  /// The brand word "Aestheticy".
  hero,

  /// The user name (or the credit).
  user,
}

/// Pure timeline of the welcome intro (seconds in, normalized values out).
class IntroTimeline {
  /// Creates a timeline; [reduceMotion] selects the no-writing variant.
  const IntroTimeline({this.reduceMotion = false});

  /// Whether this is the reduce-motion timeline (fade only, no writing).
  final bool reduceMotion;

  /// Background fade-in ends here.
  static const double backgroundFadeInEnd = 0.35;

  /// "Welcome to" writing window.
  static const double welcomeStart = 0.35;
  static const double welcomeEnd = 1.15;

  /// Hero writing window (slightly overlapping "Welcome to").
  static const double heroStart = 1.0;
  static const double heroEnd = 2.5;

  /// User line writing window.
  static const double userStart = 2.3;
  static const double userEnd = 3.1;

  /// Everything is held fully written until here.
  static const double holdEnd = 3.4;

  /// Overlay fade-out / scale end.
  static const double fadeOutEnd = 3.8;

  /// Final overlay scale at the end of the fade-out.
  static const double endScale = 1.02;

  /// Reduce-motion: texts fade in over this long.
  static const double reduceFadeIn = 0.4;

  /// Reduce-motion: hold duration.
  static const double reduceHold = 0.9;

  /// Reduce-motion: fade-out duration.
  static const double reduceFadeOut = 0.3;

  /// Total length in seconds.
  double get totalSeconds =>
      reduceMotion ? reduceFadeIn + reduceHold + reduceFadeOut : fadeOutEnd;

  /// Total length as a [Duration].
  Duration get totalDuration =>
      Duration(microseconds: (totalSeconds * 1000000).round());

  /// Whether the timeline has ended at [t] seconds.
  bool isFinished(double t) => t >= totalSeconds;

  static double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  /// easeInOutSine on [x] (clamped to 0..1).
  static double easeInOutSine(double x) =>
      -(math.cos(math.pi * _clamp01(x)) - 1) / 2;

  /// Background opacity (fade-in only; the fade-out is [overlayOpacity]).
  double backgroundOpacity(double t) {
    final fadeIn = reduceMotion ? reduceFadeIn : backgroundFadeInEnd;
    return _clamp01(t / fadeIn);
  }

  /// Opacity multiplier for the whole overlay (fade-out at the end).
  double overlayOpacity(double t) {
    final fadeStart = reduceMotion ? reduceFadeIn + reduceHold : holdEnd;
    final end = totalSeconds;
    if (t <= fadeStart) return 1.0;
    return 1.0 - _clamp01((t - fadeStart) / (end - fadeStart));
  }

  /// Overlay scale (1.0 -> 1.02 during the fade-out; constant when reduced).
  double overlayScale(double t) {
    if (reduceMotion) return 1.0;
    final p = _clamp01((t - holdEnd) / (fadeOutEnd - holdEnd));
    return 1.0 + (endScale - 1.0) * p;
  }

  /// Start of the writing window of [which].
  static double startOf(IntroText which) => switch (which) {
        IntroText.welcome => welcomeStart,
        IntroText.hero => heroStart,
        IntroText.user => userStart,
      };

  /// End of the writing window of [which].
  static double endOf(IntroText which) => switch (which) {
        IntroText.welcome => welcomeEnd,
        IntroText.hero => heroEnd,
        IntroText.user => userEnd,
      };

  /// Eased written fraction (0..1) of [which] at [t]; always 1 when reduced.
  double writeProgress(IntroText which, double t) {
    if (reduceMotion) return 1.0;
    final start = startOf(which);
    final end = endOf(which);
    return easeInOutSine((t - start) / (end - start));
  }

  /// Opacity of [which] (reduce-motion: shared fade-in; otherwise 1).
  double textOpacity(IntroText which, double t) {
    if (!reduceMotion) return 1.0;
    return _clamp01(t / reduceFadeIn);
  }
}
