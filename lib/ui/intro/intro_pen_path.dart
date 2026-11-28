import 'dart:typed_data';
import 'dart:ui' as ui;

import 'hershey_text_layout.dart';

/// Cached, pre-measured pen paths of one text: built once, drawn many times.
///
/// Every stroke keeps its own [ui.Path] and [ui.PathMetric]; the only object
/// allocated per frame while painting is the extracted partial path of the
/// stroke currently being written.
class IntroPenPath {
  IntroPenPath._(
    this.size,
    this._paths,
    this._metrics,
    this._lengths,
    this._starts,
    this._ends,
    this._tipLut,
    this.pauseEach,
  );

  /// Number of samples per stroke in the pen-tip lookup table.
  static const int tipSamples = 48;

  /// Builds the cached paths for [layout] at [scale] logical px per font unit.
  /// Local coordinates start at the left of the box and the cap line.
  factory IntroPenPath.build(
    HersheyLayout layout, {
    required double scale,
    double pauseFraction = 0.03,
    double maxTotalPauseFraction = 0.25,
  }) {
    final paths = <ui.Path>[];
    final metrics = <ui.PathMetric?>[];
    final lengths = <double>[];
    final lut = <Float64List>[];
    double px(PenPoint p) => p.x * scale;
    double py(PenPoint p) => (p.y - HersheyTextLayout.boxTop) * scale;

    for (final stroke in layout.strokes) {
      final cubics = HersheyTextLayout.smooth(stroke);
      final path = ui.Path();
      if (cubics.isNotEmpty) {
        path.moveTo(px(cubics.first.p0), py(cubics.first.p0));
        for (final c in cubics) {
          path.cubicTo(
            px(c.c1),
            py(c.c1),
            px(c.c2),
            py(c.c2),
            px(c.p3),
            py(c.p3),
          );
        }
      }
      ui.PathMetric? metric;
      final it = path.computeMetrics().iterator;
      if (it.moveNext()) metric = it.current;
      final length = metric?.length ?? 0.0;
      final samples = Float64List((tipSamples + 1) * 2);
      for (var k = 0; k <= tipSamples; k++) {
        ui.Offset pos;
        if (metric != null && length > 0) {
          pos = metric.getTangentForOffset(length * k / tipSamples)?.position ??
              ui.Offset.zero;
        } else if (cubics.isNotEmpty) {
          pos = ui.Offset(px(cubics.first.p0), py(cubics.first.p0));
        } else {
          pos = ui.Offset.zero;
        }
        samples[k * 2] = pos.dx;
        samples[k * 2 + 1] = pos.dy;
      }
      paths.add(path);
      metrics.add(metric);
      lengths.add(length);
      lut.add(samples);
    }

    final n = paths.length;
    final totalLength = lengths.fold<double>(0, (a, b) => a + b);
    final pauseEach = n > 1
        ? (pauseFraction < maxTotalPauseFraction / (n - 1)
            ? pauseFraction
            : maxTotalPauseFraction / (n - 1))
        : 0.0;
    final drawShare = 1.0 - pauseEach * (n > 1 ? n - 1 : 0);
    final starts = <double>[];
    final ends = <double>[];
    var cursor = 0.0;
    for (var i = 0; i < n; i++) {
      final share =
          totalLength > 0 ? drawShare * lengths[i] / totalLength : 0.0;
      starts.add(cursor);
      cursor += share;
      ends.add(cursor);
      cursor += pauseEach;
    }
    if (n > 0) ends[n - 1] = 1.0;

    return IntroPenPath._(
      ui.Size(layout.advance * scale, HersheyTextLayout.boxHeight * scale),
      paths,
      metrics,
      lengths,
      starts,
      ends,
      lut,
      pauseEach,
    );
  }

  /// Pixel size of the box these paths were built for.
  final ui.Size size;

  /// Pen-lift pause between two strokes as a fraction of the text's budget.
  final double pauseEach;

  final List<ui.Path> _paths;
  final List<ui.PathMetric?> _metrics;
  final List<double> _lengths;
  final List<double> _starts;
  final List<double> _ends;
  final List<Float64List> _tipLut;

  /// Number of strokes.
  int get strokeCount => _paths.length;

  /// Sum of all stroke lengths in logical px.
  double get totalLength => _lengths.fold<double>(0, (a, b) => a + b);

  /// Total pen-lift fraction of the text's time budget.
  double get totalPause => strokeCount > 1 ? pauseEach * (strokeCount - 1) : 0.0;

  /// Progress at which stroke [i] starts being drawn.
  double startOf(int i) => _starts[i];

  /// Progress at which stroke [i] is complete.
  double endOf(int i) => _ends[i];

  ui.Offset _lutAt(int stroke, double f) {
    final lut = _tipLut[stroke];
    final x = (f < 0 ? 0.0 : (f > 1 ? 1.0 : f)) * tipSamples;
    var i0 = x.floor();
    if (i0 >= tipSamples) i0 = tipSamples - 1;
    final t = x - i0;
    return ui.Offset(
      lut[i0 * 2] + (lut[(i0 + 1) * 2] - lut[i0 * 2]) * t,
      lut[i0 * 2 + 1] + (lut[(i0 + 1) * 2 + 1] - lut[i0 * 2 + 1]) * t,
    );
  }

  /// Draws everything written at [progress] (0..1) and returns the pen-tip
  /// position while writing (null before the start and once complete).
  ui.Offset? paintProgress(ui.Canvas canvas, double progress, ui.Paint paint) {
    if (progress <= 0 || _paths.isEmpty) return null;
    ui.Offset? tip;
    for (var i = 0; i < _paths.length; i++) {
      final start = _starts[i];
      final end = _ends[i];
      if (progress >= end) {
        canvas.drawPath(_paths[i], paint);
        tip = _lutAt(i, 1.0);
        continue;
      }
      if (progress > start && end > start) {
        final f = (progress - start) / (end - start);
        final metric = _metrics[i];
        if (metric != null) {
          canvas.drawPath(metric.extractPath(0, _lengths[i] * f), paint);
        }
        tip = _lutAt(i, f);
      }
      break;
    }
    if (progress >= 1.0) return null;
    return tip;
  }
}
