import 'dart:math' as math;

import 'hershey_text_layout.dart';

/// Axis-aligned box in logical pixels (pure, no Flutter types).
class IntroBox {
  /// Creates an [IntroBox].
  const IntroBox(this.left, this.top, this.width, this.height);

  /// Left edge.
  final double left;

  /// Top edge.
  final double top;

  /// Width.
  final double width;

  /// Height.
  final double height;

  /// Right edge.
  double get right => left + width;

  /// Bottom edge.
  double get bottom => top + height;

  /// A copy moved by ([dx], [dy]).
  IntroBox shifted(double dx, double dy) =>
      IntroBox(left + dx, top + dy, width, height);

  /// Smallest box containing all [boxes].
  static IntroBox union(List<IntroBox> boxes) {
    var l = boxes.first.left;
    var t = boxes.first.top;
    var r = boxes.first.right;
    var b = boxes.first.bottom;
    for (final box in boxes.skip(1)) {
      l = math.min(l, box.left);
      t = math.min(t, box.top);
      r = math.max(r, box.right);
      b = math.max(b, box.bottom);
    }
    return IntroBox(l, t, r - l, b - t);
  }

  @override
  bool operator ==(Object other) =>
      other is IntroBox &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'IntroBox($left, $top, $width, $height)';
}

/// Resolved placement of the three intro texts.
class IntroLayoutResult {
  /// Creates an [IntroLayoutResult].
  const IntroLayoutResult({
    required this.heroBox,
    required this.welcomeBox,
    required this.userBox,
    required this.heroScale,
    required this.welcomeScale,
    required this.userScale,
    required this.rtl,
  });

  /// Hero box (cap line to descender line).
  final IntroBox heroBox;

  /// "Welcome to" box.
  final IntroBox welcomeBox;

  /// User line box.
  final IntroBox userBox;

  /// Logical pixels per font unit for the hero.
  final double heroScale;

  /// Logical pixels per font unit for the welcome text.
  final double welcomeScale;

  /// Logical pixels per font unit for the user line.
  final double userScale;

  /// Whether the composition is mirrored (Arabic UI).
  final bool rtl;

  /// Union of all three boxes.
  IntroBox get unionBox => IntroBox.union([heroBox, welcomeBox, userBox]);

  IntroLayoutResult _shifted(double dx, double dy) => IntroLayoutResult(
        heroBox: heroBox.shifted(dx, dy),
        welcomeBox: welcomeBox.shifted(dx, dy),
        userBox: userBox.shifted(dx, dy),
        heroScale: heroScale,
        welcomeScale: welcomeScale,
        userScale: userScale,
        rtl: rtl,
      );
}

/// Pure layout math of the welcome intro composition.
abstract final class IntroLayoutMath {
  /// Hero width as a fraction of the window width.
  static const double heroWidthFraction = 0.62;

  /// Minimum hero width in logical px.
  static const double minHeroWidth = 520;

  /// Maximum hero width in logical px.
  static const double maxHeroWidth = 1200;

  /// Welcome scale relative to the hero scale.
  static const double welcomeRatio = 0.39;

  /// User scale relative to the hero scale.
  static const double userRatio = 0.51;

  /// Horizontal inset of the secondary texts (fraction of hero width).
  static const double edgeInset = 0.01;

  /// Vertical gap to the hero box (fraction of hero width).
  static const double verticalGap = 0.025;

  /// The block never fills more than this fraction of the window.
  static const double maxWindowFill = 0.92;

  /// Advance of the brand word "Aestheticy" in font units.
  static final double heroAdvance =
      HersheyTextLayout.layout('Aestheticy').advance;

  /// Hero width for a window of [windowWidth] logical px.
  static double heroWidthFor(double windowWidth) =>
      (windowWidth * heroWidthFraction).clamp(minHeroWidth, maxHeroWidth);

  /// Computes the centered composition for a window.
  ///
  /// [welcomeAdvance] / [userAdvance] are the font-unit widths (pen advance for
  /// drawable text, a width budget for text drawn with the normal font).
  static IntroLayoutResult compute({
    required double windowWidth,
    required double windowHeight,
    required double welcomeAdvance,
    required double userAdvance,
    bool rtl = false,
    double? heroAdvanceOverride,
  }) {
    final advance = heroAdvanceOverride ?? heroAdvance;
    final heroWidth = heroWidthFor(windowWidth);
    var result = _build(heroWidth, advance, welcomeAdvance, userAdvance, rtl);
    final union = result.unionBox;
    final fit = math.min(
      1.0,
      math.min(
        maxWindowFill * math.max(windowWidth, 1) / union.width,
        maxWindowFill * math.max(windowHeight, 1) / union.height,
      ),
    );
    if (fit < 1.0) {
      result = _build(heroWidth * fit, advance, welcomeAdvance, userAdvance, rtl);
    }
    final u = result.unionBox;
    final dx = (windowWidth - u.width) / 2 - u.left;
    final dy = (windowHeight - u.height) / 2 - u.top;
    return result._shifted(dx, dy);
  }

  static IntroLayoutResult _build(
    double heroWidth,
    double heroAdvance,
    double welcomeAdvance,
    double userAdvance,
    bool rtl,
  ) {
    final heroScale = heroWidth / heroAdvance;
    var welcomeScale = heroScale * welcomeRatio;
    var userScale = heroScale * userRatio;
    if (welcomeAdvance > 0 && welcomeAdvance * welcomeScale > heroWidth) {
      welcomeScale = heroWidth / welcomeAdvance;
    }
    if (userAdvance > 0 && userAdvance * userScale > heroWidth) {
      userScale = heroWidth / userAdvance;
    }
    const unitsHigh = HersheyTextLayout.boxHeight;
    final heroBox = IntroBox(0, 0, heroWidth, unitsHigh * heroScale);
    final inset = heroWidth * edgeInset;
    final gap = heroWidth * verticalGap;

    final welcomeW = welcomeAdvance * welcomeScale;
    final welcomeH = unitsHigh * welcomeScale;
    final welcomeLeft = rtl ? heroWidth - inset - welcomeW : inset;
    final welcomeBox =
        IntroBox(welcomeLeft, heroBox.top - gap - welcomeH, welcomeW, welcomeH);

    final userW = userAdvance * userScale;
    final userH = unitsHigh * userScale;
    final userLeft = rtl ? inset : heroWidth - inset - userW;
    final userBox = IntroBox(userLeft, heroBox.bottom + gap, userW, userH);

    return IntroLayoutResult(
      heroBox: heroBox,
      welcomeBox: welcomeBox,
      userBox: userBox,
      heroScale: heroScale,
      welcomeScale: welcomeScale,
      userScale: userScale,
      rtl: rtl,
    );
  }
}
