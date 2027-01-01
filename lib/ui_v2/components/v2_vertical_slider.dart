import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_button.dart';

/// Vertical desktop slider matching `EQ.dc.html` & `PanelStates.dc.html`:
/// `4 px` recessed track, center-anchored (or bottom-anchored) accent fill,
/// `14 px` circular thumb, vertical drag/tap, optional double-click reset,
/// keyboard ArrowUp/ArrowDown stepping (`Shift` for coarse step), and
/// `ShortcutSensitiveControl`.
class V2VerticalSlider extends StatefulWidget with ShortcutSensitiveControl {
  /// Current slider value within `[min, max]`.
  final double value;

  /// Lower bound (bottom of the track).
  final double min;

  /// Upper bound (top of the track).
  final double max;

  /// Optional discrete step count.
  final int? divisions;

  /// Continuous change callback; `null` disables the slider (40% opacity).
  final ValueChanged<double>? onChanged;

  /// Optional double-tap reset callback (e.g. reset EQ band to `0.0 dB`).
  final VoidCallback? onReset;

  /// When `true`, the active accent fill originates from [anchorValue]
  /// (e.g. `0.0 dB` center line for EQ bands) instead of [min].
  final bool centerAnchored;

  /// Value from which the active fill originates when [centerAnchored] is true.
  final double anchorValue;

  /// Hit-target width in logical pixels (`28.0` in compact EQ panel).
  final double width;

  /// Track height in logical pixels (`150.0` in compact EQ panel, `240.0` full).
  final double height;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2VerticalSlider].
  const V2VerticalSlider({
    super.key,
    required this.value,
    this.min = -12.0,
    this.max = 12.0,
    this.divisions = 48,
    required this.onChanged,
    this.onReset,
    this.centerAnchored = true,
    this.anchorValue = 0.0,
    this.width = 28.0,
    this.height = 150.0,
    this.focusNode,
    this.semanticLabel,
  }) : assert(max > min);

  static const double _trackWidth = V2ComponentTokens.sliderVerticalTrack;
  static const double _thumbDiameter = V2ComponentTokens.sliderVerticalThumb;

  @override
  State<V2VerticalSlider> createState() => _V2VerticalSliderState();
}

class _V2VerticalSliderState extends State<V2VerticalSlider> {
  bool _hovered = false;
  bool _dragging = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onChanged != null;

  double _normalize(double v) {
    final span = widget.max - widget.min;
    if (span <= 0) return 0.5;
    return ((v - widget.min) / span).clamp(0.0, 1.0);
  }

  double _quantize(double raw) {
    final clamped = raw.clamp(widget.min, widget.max);
    final div = widget.divisions;
    if (div == null || div <= 0) return clamped;
    final step = (widget.max - widget.min) / div;
    final snapped = widget.min + ((clamped - widget.min) / step).round() * step;
    return snapped.clamp(widget.min, widget.max);
  }

  double get _fineStep {
    final div = widget.divisions;
    if (div != null && div > 0) {
      return (widget.max - widget.min) / div;
    }
    return (widget.max - widget.min) / 24.0;
  }

  void _stepBy(double delta) {
    if (!_isEnabled) return;
    final next = _quantize(widget.value + delta);
    if (next != widget.value) {
      widget.onChanged?.call(next);
    }
  }

  double _valueFromLocalDy(double dy) {
    final h = widget.height;
    if (h <= 0) return widget.value;
    // Top (dy=0) = max, bottom (dy=h) = min.
    final fraction = (1.0 - (dy / h)).clamp(0.0, 1.0);
    return _quantize(widget.min + fraction * (widget.max - widget.min));
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!_isEnabled ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final multiplier = isShiftModifierPressed() ? 6.0 : 1.0;
    if (isArrowUpKey(event)) {
      _stepBy(_fineStep * multiplier);
      return KeyEventResult.handled;
    }
    if (isArrowDownKey(event)) {
      _stepBy(-_fineStep * multiplier);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final enabled = _isEnabled;
    final norm = _normalize(widget.value);
    final anchorNorm =
        widget.centerAnchored ? _normalize(widget.anchorValue) : 0.0;

    final thumbCenterY = (1.0 - norm) * widget.height;
    final anchorY = (1.0 - anchorNorm) * widget.height;
    final fillTop = thumbCenterY < anchorY ? thumbCenterY : anchorY;
    final fillHeight = (thumbCenterY - anchorY).abs();
    final thumbTop = (thumbCenterY - V2VerticalSlider._thumbDiameter * 0.5)
        .clamp(0.0, widget.height - V2VerticalSlider._thumbDiameter);

    final trackLeft = (widget.width - V2VerticalSlider._trackWidth) * 0.5;
    final thumbLeft = (widget.width - V2VerticalSlider._thumbDiameter) * 0.5;

    Widget slider = SizedBox(
      width: widget.width,
      height: widget.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            start: trackLeft,
            top: 0.0,
            bottom: 0.0,
            width: V2VerticalSlider._trackWidth,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.well,
                borderRadius: BorderRadius.circular(
                  V2VerticalSlider._trackWidth * 0.5,
                ),
              ),
            ),
          ),
          if (fillHeight > 0.0)
            PositionedDirectional(
              start: trackLeft,
              top: fillTop,
              height: fillHeight,
              width: V2VerticalSlider._trackWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: enabled ? tokens.accent : tokens.textTertiary,
                  borderRadius: BorderRadius.circular(
                    V2VerticalSlider._trackWidth * 0.5,
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            start: thumbLeft,
            top: thumbTop,
            width: V2VerticalSlider._thumbDiameter,
            height: V2VerticalSlider._thumbDiameter,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.textPrimary,
                boxShadow: tokens.elevation1.shadows,
              ),
            ),
          ),
        ],
      ),
    );

    if (enabled && (_focused || _hovered)) {
      slider = CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: V2Radius.xs,
          showFocusInnerShadow: false,
          showKeyboardFocusRing: _focused && _showKeyboardRing,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: slider,
      );
    }

    Widget interactive = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        _pointerDown = true;
        if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
      },
      onPointerUp: (_) => _pointerDown = false,
      onPointerCancel: (_) => _pointerDown = false,
      child: Focus(
        focusNode: widget.focusNode,
        canRequestFocus: enabled,
        onKeyEvent: _handleKeyEvent,
        onFocusChange: (hasFocus) {
          final isTrad = FocusManager.instance.highlightMode ==
              FocusHighlightMode.traditional;
          setState(() {
            _focused = hasFocus;
            _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
          });
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.basic,
          onEnter: enabled ? (_) => setState(() => _hovered = true) : null,
          onExit: enabled ? (_) => setState(() => _hovered = false) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: enabled ? widget.onReset : null,
            onTapDown: enabled
                ? (details) {
                    widget.onChanged?.call(
                      _valueFromLocalDy(details.localPosition.dy),
                    );
                  }
                : null,
            onVerticalDragStart: enabled
                ? (details) {
                    setState(() => _dragging = true);
                    widget.onChanged?.call(
                      _valueFromLocalDy(details.localPosition.dy),
                    );
                  }
                : null,
            onVerticalDragUpdate: enabled
                ? (details) {
                    widget.onChanged?.call(
                      _valueFromLocalDy(details.localPosition.dy),
                    );
                  }
                : null,
            onVerticalDragEnd: enabled
                ? (_) {
                    if (_dragging) setState(() => _dragging = false);
                  }
                : null,
            onVerticalDragCancel: enabled
                ? () {
                    if (_dragging) setState(() => _dragging = false);
                  }
                : null,
            child: slider,
          ),
        ),
      ),
    );

    if (!enabled) {
      interactive = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: interactive,
      );
    }

    return Semantics(
      slider: true,
      enabled: enabled,
      label: widget.semanticLabel,
      value: widget.value.toStringAsFixed(1),
      increasedValue: _quantize(widget.value + _fineStep).toStringAsFixed(1),
      decreasedValue: _quantize(widget.value - _fineStep).toStringAsFixed(1),
      onIncrease: enabled ? () => _stepBy(_fineStep) : null,
      onDecrease: enabled ? () => _stepBy(-_fineStep) : null,
      child: interactive,
    );
  }
}
