import 'hershey_script_font.dart';

/// A point in Hershey font units (x grows right, y grows down).
class PenPoint {
  /// Creates a [PenPoint].
  const PenPoint(this.x, this.y);

  /// Horizontal font-unit coordinate.
  final double x;

  /// Vertical font-unit coordinate (baseline is [kHersheyBaseLine]).
  final double y;

  @override
  bool operator ==(Object other) =>
      other is PenPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'PenPoint($x, $y)';
}

/// One cubic Bezier segment of a smoothed pen stroke.
class PenCubic {
  /// Creates a [PenCubic].
  const PenCubic(this.p0, this.c1, this.c2, this.p3);

  /// Start point.
  final PenPoint p0;

  /// First control point.
  final PenPoint c1;

  /// Second control point.
  final PenPoint c2;

  /// End point.
  final PenPoint p3;
}

/// Ordered pen strokes of a laid-out string plus its total pen advance.
class HersheyLayout {
  /// Creates a [HersheyLayout].
  const HersheyLayout({
    required this.text,
    required this.strokes,
    required this.advance,
  });

  /// The string that was laid out.
  final String text;

  /// Strokes in writing order (character by character, stroke by stroke).
  final List<List<PenPoint>> strokes;

  /// Total pen advance in font units.
  final double advance;
}

/// Pure Dart single-stroke text layout using the Hershey Script Simplex table.
abstract final class HersheyTextLayout {
  /// Advance used for characters that are missing from the glyph table when
  /// estimating the width of non-drawable text.
  static const double fallbackAdvance = 18.0;

  /// Font-unit y of the top of the layout box (cap line).
  static const double boxTop = kHersheyCapLine;

  /// Font-unit y of the bottom of the layout box (descender line).
  static const double boxBottom = kHersheyBottomLine;

  /// Font-unit height of the layout box.
  static const double boxHeight = kHersheyBottomLine - kHersheyCapLine;

  /// Whether every character of [text] exists in the glyph table.
  static bool isDrawable(String text) {
    for (final rune in text.runes) {
      if (!kHersheyScriptSimplex.containsKey(rune)) return false;
    }
    return true;
  }

  /// Estimated advance of [text] in font units; characters missing from the
  /// table count as [fallbackAdvance].
  static double estimateAdvance(String text) {
    var total = 0.0;
    for (final rune in text.runes) {
      final glyph = kHersheyScriptSimplex[rune];
      total += glyph == null ? fallbackAdvance : glyph.advance.toDouble();
    }
    return total;
  }

  /// Lays out [text]: the pen advances by each glyph's own advance (including
  /// the space) and strokes are returned in writing order. Characters missing
  /// from the table are skipped with [fallbackAdvance]; callers should check
  /// [isDrawable] first.
  static HersheyLayout layout(String text) {
    var penX = 0.0;
    final strokes = <List<PenPoint>>[];
    for (final rune in text.runes) {
      final glyph = kHersheyScriptSimplex[rune];
      if (glyph == null) {
        penX += fallbackAdvance;
        continue;
      }
      for (final raw in glyph.strokes) {
        final points = <PenPoint>[];
        for (var i = 0; i + 1 < raw.length; i += 2) {
          points.add(PenPoint(penX + raw[i], raw[i + 1].toDouble()));
        }
        if (points.isNotEmpty) strokes.add(points);
      }
      penX += glyph.advance;
    }
    return HersheyLayout(text: text, strokes: strokes, advance: penX);
  }

  /// Converts a stroke polyline to cubic Beziers with uniform Catmull-Rom
  /// (`c1 = p1 + (p2 - p0) / 6`, `c2 = p2 - (p3 - p1) / 6`, end points
  /// duplicated). Strokes with fewer than 3 points are not smoothed (straight
  /// segment, or a single degenerate segment for one point). The first and last
  /// points always stay exactly the original points.
  static List<PenCubic> smooth(List<PenPoint> points) {
    final n = points.length;
    if (n == 0) return const <PenCubic>[];
    if (n == 1) {
      return <PenCubic>[
        PenCubic(points[0], points[0], points[0], points[0]),
      ];
    }
    if (n == 2) {
      return <PenCubic>[
        PenCubic(points[0], points[0], points[1], points[1]),
      ];
    }
    final out = <PenCubic>[];
    for (var i = 0; i < n - 1; i++) {
      final p0 = points[i == 0 ? 0 : i - 1];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = points[i + 2 >= n ? n - 1 : i + 2];
      out.add(
        PenCubic(
          p1,
          PenPoint(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6),
          PenPoint(p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6),
          p2,
        ),
      );
    }
    return out;
  }
}
