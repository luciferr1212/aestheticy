import 'dart:math' as math;
import 'dart:ui' show Color;

/// Perceptual OKLCH colour representation (`L` in `[0, 1]`, `C >= 0`, `H` in degrees).
class OklchColor {
  /// Lightness in `[0.0, 1.0]`.
  final double l;

  /// Chroma (`>= 0.0`).
  final double c;

  /// Hue angle in degrees (normalized to `[0.0, 360.0)`).
  final double h;

  /// Creates an [OklchColor].
  const OklchColor(this.l, this.c, this.h);

  /// Parses a CSS `oklch(L C H)` literal.
  factory OklchColor.parse(String literal) {
    final match = RegExp(
      r'^\s*oklch\(\s*([+-]?\d*\.?\d+)\s+([+-]?\d*\.?\d+)\s+([+-]?\d*\.?\d+)\s*\)\s*$',
    ).firstMatch(literal);
    if (match == null) {
      throw FormatException('Invalid oklch() literal: $literal');
    }
    return OklchColor(
      double.parse(match.group(1)!),
      double.parse(match.group(2)!),
      double.parse(match.group(3)!),
    );
  }

  /// Converts this OKLCH colour to an sRGB [Color] with gamut clamping.
  Color toColor({double alpha = 1.0}) => oklchToColor(l, c, h, alpha: alpha);

  /// Converts this OKLCH colour to an uppercase `#RRGGBB` hex string.
  String toHex() => colorToHex(toColor());

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OklchColor &&
          runtimeType == other.runtimeType &&
          l == other.l &&
          c == other.c &&
          h == other.h;

  @override
  int get hashCode => Object.hash(l, c, h);

  @override
  String toString() => 'OklchColor($l, $c, $h)';
}

/// Converts OKLCH `(l, c, h)` to a gamut-clamped sRGB [Color].
///
/// Uses Björn Ottosson's Oklab matrices (CSS Color 4). When the target colour
/// lies outside the sRGB gamut, chroma is binary-searched down toward `0` at
/// fixed lightness and hue before final linear-channel clamping.
Color oklchToColor(double l, double c, double h, {double alpha = 1.0}) {
  final clampedL = l.clamp(0.0, 1.0);
  final clampedC = c < 0.0 ? 0.0 : c;
  final normH = ((h % 360.0) + 360.0) % 360.0;
  final hRad = normH * (math.pi / 180.0);
  final cosH = math.cos(hRad);
  final sinH = math.sin(hRad);

  var rgb = _oklabToLinearSrgb(clampedL, clampedC * cosH, clampedC * sinH);
  if (!_inLinearSrgbGamut(rgb.$1, rgb.$2, rgb.$3)) {
    var lo = 0.0;
    var hi = clampedC;
    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) * 0.5;
      final probe = _oklabToLinearSrgb(clampedL, mid * cosH, mid * sinH);
      if (_inLinearSrgbGamut(probe.$1, probe.$2, probe.$3)) {
        lo = mid;
        rgb = probe;
      } else {
        hi = mid;
      }
    }
    rgb = _oklabToLinearSrgb(clampedL, lo * cosH, lo * sinH);
  }

  final r8 = _linearToSrgb8(rgb.$1);
  final g8 = _linearToSrgb8(rgb.$2);
  final b8 = _linearToSrgb8(rgb.$3);
  final a8 = (alpha.clamp(0.0, 1.0) * 255.0).round();
  return Color.fromARGB(a8, r8, g8, b8);
}

/// Converts OKLCH `(l, c, h)` to an uppercase `#RRGGBB` hex string.
String oklchToHex(double l, double c, double h) =>
    colorToHex(oklchToColor(l, c, h));

/// Formats an opaque [Color] as uppercase `#RRGGBB`.
String colorToHex(Color color) {
  final r = (color.r * 255.0).round().clamp(0, 255);
  final g = (color.g * 255.0).round().clamp(0, 255);
  final b = (color.b * 255.0).round().clamp(0, 255);
  String hex2(int v) => v.toRadixString(16).toUpperCase().padLeft(2, '0');
  return '#${hex2(r)}${hex2(g)}${hex2(b)}';
}

/// Converts an sRGB [Color] to [OklchColor].
OklchColor srgbToOklch(Color color) {
  final r = _srgbToLinear(color.r);
  final g = _srgbToLinear(color.g);
  final b = _srgbToLinear(color.b);

  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;

  final l_ = _cbrt(l);
  final m_ = _cbrt(m);
  final s_ = _cbrt(s);

  final L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_;
  final a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
  final bVal = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;

  final c = math.sqrt(a * a + bVal * bVal);
  final h = c < 1e-7
      ? 0.0
      : (((math.atan2(bVal, a) * (180.0 / math.pi)) % 360.0) + 360.0) % 360.0;
  return OklchColor(L, c, h);
}

/// Computes WCAG 2.1 relative luminance for [color].
double wcagRelativeLuminance(Color color) {
  final r = _srgbToLinear(color.r);
  final g = _srgbToLinear(color.g);
  final b = _srgbToLinear(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/// Computes WCAG 2.1 contrast ratio between [foreground] and [background].
double wcagContrastRatio(Color foreground, Color background) {
  final l1 = wcagRelativeLuminance(foreground);
  final l2 = wcagRelativeLuminance(background);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

(double, double, double) _oklabToLinearSrgb(double l, double a, double b) {
  final l_ = l + 0.3963377774 * a + 0.2158037573 * b;
  final m_ = l - 0.1055613458 * a - 0.0638541728 * b;
  final s_ = l - 0.0894841775 * a - 1.2914855480 * b;

  final l3 = l_ * l_ * l_;
  final m3 = m_ * m_ * m_;
  final s3 = s_ * s_ * s_;

  final r = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3;
  final g = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3;
  final bl = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3;
  return (r, g, bl);
}

bool _inLinearSrgbGamut(double r, double g, double b) {
  const eps = 1e-6;
  return r >= -eps &&
      r <= 1.0 + eps &&
      g >= -eps &&
      g <= 1.0 + eps &&
      b >= -eps &&
      b <= 1.0 + eps;
}

int _linearToSrgb8(double linear) {
  final c = linear.clamp(0.0, 1.0);
  final srgb = c <= 0.0031308
      ? 12.92 * c
      : 1.055 * math.pow(c, 1.0 / 2.4).toDouble() - 0.055;
  return (srgb.clamp(0.0, 1.0) * 255.0).round();
}

double _srgbToLinear(double srgb) {
  if (srgb <= 0.04045) return srgb / 12.92;
  return math.pow((srgb + 0.055) / 1.055, 2.4).toDouble();
}

double _cbrt(double x) {
  if (x == 0.0) return 0.0;
  return x < 0.0
      ? -math.pow(-x, 1.0 / 3.0).toDouble()
      : math.pow(x, 1.0 / 3.0).toDouble();
}
