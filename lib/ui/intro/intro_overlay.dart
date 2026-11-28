import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../settings/app_shortcuts.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'hershey_text_layout.dart';
import 'intro_layout.dart';
import 'intro_pen_painter.dart';
import 'intro_pen_path.dart';
import 'intro_texts.dart';
import 'intro_timeline.dart';

/// Luxurious once-per-launch welcome intro: "Welcome to Aestheticy" written by
/// a pen, then the user name (or the credit). Only paint progress, opacity and
/// transform are animated; no blur of any kind.
class IntroOverlay extends StatefulWidget {
  /// Creates the overlay; [onFinished] is called once when it is done or
  /// skipped (the owner must then remove it).
  const IntroOverlay({
    super.key,
    required this.onFinished,
    this.userName = '',
    this.reduceMotion = false,
    this.timeline,
  });

  /// Saved user name (trimmed and limited to 24 characters when shown).
  final String userName;

  /// Whether to use the fade-only reduce-motion timeline.
  final bool reduceMotion;

  /// Optional injected timeline (defaults from [reduceMotion]).
  final IntroTimeline? timeline;

  /// Called once when the intro ends (finished or skipped).
  final VoidCallback onFinished;

  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay>
    with SingleTickerProviderStateMixin {
  static const double _skipFadeSeconds = 0.2;

  late final IntroTimeline _timeline;
  late final AnimationController _controller;
  late final double _durationSeconds;
  final Map<String, IntroPenPath> _pathCache = <String, IntroPenPath>{};
  double? _skipFrom;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _timeline =
        widget.timeline ?? IntroTimeline(reduceMotion: widget.reduceMotion);
    _durationSeconds = _timeline.totalSeconds;
    _controller = AnimationController(
      vsync: this,
      duration: _timeline.totalDuration,
    )..addListener(_onTick);
    HardwareKeyboard.instance.addHandler(_onKey);
    _controller.forward();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _controller.dispose();
    super.dispose();
  }

  double get _elapsed => _controller.value * _durationSeconds;

  void _onTick() {
    if (_finished) return;
    final t = _elapsed;
    final skipFrom = _skipFrom;
    if (t >= _durationSeconds - 1e-9 ||
        (skipFrom != null && t - skipFrom >= _skipFadeSeconds)) {
      _finish();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _controller.stop();
    HardwareKeyboard.instance.removeHandler(_onKey);
    widget.onFinished();
  }

  void _skip() {
    if (_finished || _skipFrom != null) return;
    _skipFrom = _elapsed;
  }

  bool _onKey(KeyEvent event) {
    if (_finished || event is! KeyDownEvent) return false;
    if (isEnterKey(event) || matchesShortcut(event, AppShortcutId.back)) {
      _skip();
      return true;
    }
    return false;
  }

  IntroPenPath _pathFor(IntroText which, HersheyLayout layout, double scale) {
    final key = '${which.name}|${layout.text}|${scale.toStringAsFixed(3)}';
    return _pathCache.putIfAbsent(
      key,
      () => IntroPenPath.build(layout, scale: scale),
    );
  }

  Widget _layer({
    required IntroText which,
    required String text,
    required IntroBox box,
    required double scale,
    required Color color,
    required double strokeFactor,
    required bool alignEnd,
  }) {
    if (HersheyTextLayout.isDrawable(text)) {
      final layout = HersheyTextLayout.layout(text);
      return RepaintBoundary(
        key: Key('intro_text_${which.name}'),
        child: CustomPaint(
          key: Key('intro_pen_${which.name}'),
          size: Size(box.width, box.height),
          painter: IntroPenTextPainter(
            text: text,
            path: _pathFor(which, layout, scale),
            controller: _controller,
            timeline: _timeline,
            which: which,
            durationSeconds: _durationSeconds,
            color: color,
            strokeWidth: scale * strokeFactor,
          ),
        ),
      );
    }
    return _IntroFallbackText(
      key: Key('intro_text_${which.name}'),
      text: text,
      box: box,
      scale: scale,
      color: color,
      alignEnd: alignEnd,
      controller: _controller,
      timeline: _timeline,
      which: which,
      durationSeconds: _durationSeconds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final welcomeText = context.t('intro.welcomeTo');
    final userLine = resolveIntroUserLine(
      userName: widget.userName,
      credit: context.t('app.credit'),
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final welcomeAdvance = HersheyTextLayout.isDrawable(welcomeText)
        ? HersheyTextLayout.layout(welcomeText).advance
        : HersheyTextLayout.layout(kIntroWelcomeBudgetText).advance;
    final userAdvance = HersheyTextLayout.isDrawable(userLine)
        ? HersheyTextLayout.layout(userLine).advance
        : HersheyTextLayout.estimateAdvance(userLine);
    const heroColor = AppColors.text;
    const welcomeColor = AppColors.textSecondary;
    final userColor =
        Color.lerp(AppColors.text, AppColors.textSecondary, 0.5)!;
    final background = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: [
            Color.alphaBlend(
              AppColors.accentSoft.withValues(alpha: 0.10),
              AppColors.base,
            ),
            AppColors.base,
          ],
        ),
      ),
      child: const SizedBox.expand(),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.sizeOf(context);
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : media.width;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : media.height;
        final layout = IntroLayoutMath.compute(
          windowWidth: width,
          windowHeight: height,
          welcomeAdvance: welcomeAdvance,
          userAdvance: userAdvance,
          rtl: rtl,
        );
        final boxes = <IntroText, IntroBox>{
          IntroText.welcome: layout.welcomeBox,
          IntroText.hero: layout.heroBox,
          IntroText.user: layout.userBox,
        };
        final texts = CustomMultiChildLayout(
          delegate: _IntroLayoutDelegate(boxes),
          children: [
            LayoutId(
              id: IntroText.welcome,
              child: _layer(
                which: IntroText.welcome,
                text: welcomeText,
                box: layout.welcomeBox,
                scale: layout.welcomeScale,
                color: welcomeColor,
                strokeFactor: 0.65,
                alignEnd: rtl,
              ),
            ),
            LayoutId(
              id: IntroText.hero,
              child: _layer(
                which: IntroText.hero,
                text: kIntroHeroText,
                box: layout.heroBox,
                scale: layout.heroScale,
                color: heroColor,
                strokeFactor: 0.8,
                alignEnd: false,
              ),
            ),
            LayoutId(
              id: IntroText.user,
              child: _layer(
                which: IntroText.user,
                text: userLine,
                box: layout.userBox,
                scale: layout.userScale,
                color: userColor,
                strokeFactor: 0.65,
                alignEnd: !rtl,
              ),
            ),
          ],
        );

        return Semantics(
          container: true,
          label: '$welcomeText $kIntroHeroText $userLine',
          child: ExcludeSemantics(
            child: GestureDetector(
              key: const Key('intro_tap_target'),
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: AnimatedBuilder(
                animation: _controller,
                child: texts,
                builder: (context, child) {
                  final t = _elapsed;
                  var opacity = _timeline.overlayOpacity(t);
                  final skipFrom = _skipFrom;
                  if (skipFrom != null) {
                    final k = ((t - skipFrom) / _skipFadeSeconds).clamp(0.0, 1.0);
                    opacity *= 1.0 - k;
                  }
                  return Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: _timeline.overlayScale(t),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Opacity(
                            opacity: _timeline.backgroundOpacity(t),
                            child: RepaintBoundary(child: background),
                          ),
                          child!,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Places the three text boxes at their computed window coordinates.
class _IntroLayoutDelegate extends MultiChildLayoutDelegate {
  _IntroLayoutDelegate(this.boxes);

  final Map<IntroText, IntroBox> boxes;

  @override
  void performLayout(Size size) {
    for (final entry in boxes.entries) {
      if (!hasChild(entry.key)) continue;
      final box = entry.value;
      layoutChild(entry.key, BoxConstraints.tight(Size(box.width, box.height)));
      positionChild(entry.key, Offset(box.left, box.top));
    }
  }

  @override
  bool shouldRelayout(covariant _IntroLayoutDelegate oldDelegate) =>
      !mapEquals(oldDelegate.boxes, boxes);
}

/// Text that the pen font cannot draw (Arabic, emoji, unknown characters):
/// the app's normal font revealed by a soft gradient wipe (no blur), sized to
/// the optical size and width budget of the pen version.
class _IntroFallbackText extends StatelessWidget {
  const _IntroFallbackText({
    super.key,
    required this.text,
    required this.box,
    required this.scale,
    required this.color,
    required this.alignEnd,
    required this.controller,
    required this.timeline,
    required this.which,
    required this.durationSeconds,
  });

  final String text;
  final IntroBox box;
  final double scale;
  final Color color;
  final bool alignEnd;
  final AnimationController controller;
  final IntroTimeline timeline;
  final IntroText which;
  final double durationSeconds;

  static const double _edge = 0.3;

  @override
  Widget build(BuildContext context) {
    final direction = textDirectionFor(text);
    final rtlText = direction == TextDirection.rtl;
    final content = SizedBox(
      width: box.width,
      height: box.height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment(alignEnd ? 1 : -1, 0),
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          textDirection: direction,
          style: AppTypography.display.copyWith(
            fontSize: 24 * scale,
            fontWeight: FontWeight.w300,
            color: color,
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value * durationSeconds;
        if (timeline.reduceMotion) {
          return Opacity(
            opacity: timeline.textOpacity(which, t).clamp(0.0, 1.0),
            child: content,
          );
        }
        final p = timeline.writeProgress(which, t);
        if (p <= 0) return SizedBox(width: box.width, height: box.height);
        if (p >= 1) return content;
        final a = (p * (1 + _edge) - _edge).clamp(0.0, 1.0);
        final b = (p * (1 + _edge)).clamp(0.0, 1.0);
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(rtlText ? 1 : -1, 0),
            end: Alignment(rtlText ? -1 : 1, 0),
            colors: const [
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
              Color(0x00FFFFFF),
              Color(0x00FFFFFF),
            ],
            stops: [0.0, a, b, 1.0],
          ).createShader(rect),
          child: content,
        );
      },
    );
  }
}
