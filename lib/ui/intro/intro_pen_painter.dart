import 'package:flutter/widgets.dart';

import 'intro_pen_path.dart';
import 'intro_timeline.dart';

/// Paints one pen-written text progressively from a cached [IntroPenPath].
///
/// Strokes use round caps and joins; a tiny pen tip (filled circle plus a
/// larger 12% alpha circle, no blur) follows the leading point.
class IntroPenTextPainter extends CustomPainter {
  /// Creates an [IntroPenTextPainter] repainting on every [controller] tick.
  IntroPenTextPainter({
    required this.text,
    required this.path,
    required this.controller,
    required this.timeline,
    required this.which,
    required this.durationSeconds,
    required this.color,
    required this.strokeWidth,
  }) : super(repaint: controller) {
    _stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;
    _tip
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
  }

  /// The text being written (exposed for tests and semantics).
  final String text;

  /// Cached pen paths.
  final IntroPenPath path;

  /// The single intro animation controller.
  final AnimationController controller;

  /// Timeline driving progress and opacity.
  final IntroTimeline timeline;

  /// Which text this painter writes.
  final IntroText which;

  /// Controller duration in seconds (controller value 1.0).
  final double durationSeconds;

  /// Ink color.
  final Color color;

  /// Stroke width in logical px.
  final double strokeWidth;

  final Paint _stroke = Paint();
  final Paint _tip = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final t = controller.value * durationSeconds;
    final opacity = timeline.textOpacity(which, t);
    if (opacity <= 0) return;
    final progress = timeline.writeProgress(which, t);
    final ink = color.withValues(alpha: color.a * opacity);
    _stroke.color = ink;
    final tip = path.paintProgress(canvas, progress, _stroke);
    if (tip != null && !timeline.reduceMotion) {
      _tip.color = color.withValues(alpha: 0.12 * color.a * opacity);
      canvas.drawCircle(tip, strokeWidth * 1.8, _tip);
      _tip.color = ink;
      canvas.drawCircle(tip, strokeWidth * 0.5, _tip);
    }
  }

  @override
  bool shouldRepaint(covariant IntroPenTextPainter oldDelegate) {
    return oldDelegate.path != path ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.timeline.reduceMotion != timeline.reduceMotion ||
        oldDelegate.controller != controller;
  }
}
