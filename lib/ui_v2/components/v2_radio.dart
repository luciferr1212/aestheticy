import 'package:flutter/material.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_button.dart';

/// Desktop radio button (`18 × 18` circle, `32 × 32` min hit target, sand fill
/// + ink center dot when selected) matching [V2Checkbox]'s visual family.
class V2Radio<T> extends StatefulWidget with ShortcutSensitiveControl {
  /// Value represented by this radio option.
  final T value;

  /// Currently selected group value.
  final T? groupValue;

  /// Selection callback; `null` renders disabled at 40% opacity.
  final ValueChanged<T>? onChanged;

  /// Optional localized label displayed beside the radio circle.
  final String? label;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2Radio].
  const V2Radio({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    this.label,
    this.semanticLabel,
    this.focusNode,
  });

  @override
  State<V2Radio<T>> createState() => _V2RadioState<T>();
}

class _V2RadioState<T> extends State<V2Radio<T>> {
  static const double _circleSize = V2ComponentTokens.radioSize;
  static const double _innerDotSize = V2ComponentTokens.radioDotSize;
  static const double _strokeWidth = V2ComponentTokens.radioStrokeWidth;

  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onChanged != null;
  bool get _isSelected => widget.value == widget.groupValue;

  void _select() {
    if (!_isEnabled) return;
    widget.onChanged?.call(widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );

    final isEnabled = _isEnabled;
    final selected = _isSelected;

    final Color? fill = selected
        ? (_hovered && isEnabled ? tokens.accentHover : tokens.accent)
        : (_hovered && isEnabled ? tokens.stateHover : null);

    Widget circle = Container(
      width: _circleSize,
      height: _circleSize,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
      ),
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: _circleSize * 0.5,
          borderColor: selected ? null : tokens.checkboxUncheckedRing,
          borderWidth: selected ? 0.0 : _strokeWidth,
          showFocusInnerShadow: isEnabled && _focused,
          showKeyboardFocusRing: isEnabled && _focused && _showKeyboardRing,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: selected
            ? Center(
                child: Container(
                  width: _innerDotSize,
                  height: _innerDotSize,
                  decoration: BoxDecoration(
                    color: tokens.textOnAccent,
                    shape: BoxShape.circle,
                  ),
                ),
              )
            : null,
      ),
    );

    circle = AnimatedScale(
      scale: (_pressed && isEnabled && !motion.opacityOnly)
          ? tokens.pressScale
          : 1.0,
      duration: motion.duration,
      curve: motion.curve,
      child: circle,
    );

    Widget content = SizedBox(
      width: V2Layout.minHitTarget,
      height: V2Layout.minHitTarget,
      child: Center(child: circle),
    );

    if (widget.label != null) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          const SizedBox(width: V2Space.s2),
          Flexible(
            child: Text(
              widget.label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.typography.body.copyWith(
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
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
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: isEnabled
            ? (_) {
                if (!_hovered) setState(() => _hovered = true);
              }
            : null,
        onExit: isEnabled
            ? (_) {
                if (_hovered) setState(() => _hovered = false);
              }
            : null,
        child: FocusableActionDetector(
          enabled: isEnabled,
          focusNode: widget.focusNode,
          mouseCursor: SystemMouseCursors.basic,
          onFocusChange: (hasFocus) {
            final isTrad = FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional;
            setState(() {
              _focused = hasFocus;
              _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
              if (!hasFocus) _pressed = false;
            });
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _select();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                _select();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: isEnabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: isEnabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel:
                isEnabled ? () => setState(() => _pressed = false) : null,
            onTap: isEnabled ? _select : null,
            child: content,
          ),
        ),
      ),
    );

    if (!isEnabled) {
      interactive = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: interactive,
      );
    }

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: isEnabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: widget.semanticLabel != null,
      child: interactive,
    );
  }
}
