import 'package:flutter/material.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_button.dart';

/// Desktop toggle switch (`36 × 20`, radius `10`, sand fill when on).
class V2Switch extends StatefulWidget with ShortcutSensitiveControl {
  /// Current toggle state.
  final bool value;

  /// Toggle callback; `null` renders disabled at 40% opacity.
  final ValueChanged<bool>? onChanged;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2Switch].
  const V2Switch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.focusNode,
  });

  @override
  State<V2Switch> createState() => _V2SwitchState();
}

class _V2SwitchState extends State<V2Switch> {
  bool _pressed = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onChanged != null;

  void _toggle() {
    if (!_isEnabled) return;
    widget.onChanged?.call(!widget.value);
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
    final trackColor = widget.value ? tokens.accent : tokens.surface3;
    final thumbColor =
        widget.value ? tokens.textOnAccent : tokens.switchOffThumb;
    final thumbWidth = (_pressed && isEnabled && !motion.opacityOnly)
        ? V2ComponentTokens.switchPressedThumbWidth
        : V2ComponentTokens.switchThumbSize;

    final Widget track = SizedBox(
      width: V2ComponentTokens.switchWidth,
      height: V2ComponentTokens.switchHeight,
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: V2ComponentTokens.switchRadius,
          borderColor: tokens.switchOffRing,
          borderWidth: 1.0,
          showFocusInnerShadow: isEnabled && _focused,
          showKeyboardFocusRing: isEnabled && _focused && _showKeyboardRing,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(V2ComponentTokens.switchRadius),
          ),
          child: Padding(
            padding: const EdgeInsets.all(V2ComponentTokens.switchThumbInset),
            child: AnimatedAlign(
              alignment: widget.value
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              duration: motion.opacityOnly ? Duration.zero : motion.duration,
              curve: motion.curve,
              child: Container(
                width: thumbWidth,
                height: V2ComponentTokens.switchThumbSize,
                decoration: BoxDecoration(
                  color: thumbColor,
                  borderRadius: BorderRadius.circular(V2Radius.control),
                  boxShadow: tokens.elevation1.shadows.isNotEmpty
                      ? [tokens.elevation1.shadows.first]
                      : const [],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final Widget hitTarget = SizedBox(
      height: V2Layout.minHitTarget,
      child: Center(widthFactor: 1.0, child: track),
    );

    Widget interactive = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        _pointerDown = true;
        if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
      },
      onPointerUp: (_) => _pointerDown = false,
      onPointerCancel: (_) => _pointerDown = false,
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
              _toggle();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              _toggle();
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
          onTap: isEnabled ? _toggle : null,
          child: hitTarget,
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
      toggled: widget.value,
      enabled: isEnabled,
      label: widget.semanticLabel,
      child: interactive,
    );
  }
}

/// Desktop checkbox (`18 × 18`, radius `5`, sand fill + ink tick when on).
class V2Checkbox extends StatefulWidget with ShortcutSensitiveControl {
  /// Whether the checkbox is checked.
  final bool value;

  /// Change callback; `null` renders disabled at 40% opacity.
  final ValueChanged<bool>? onChanged;

  /// Optional localized label displayed beside the checkbox.
  final String? label;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2Checkbox].
  const V2Checkbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.semanticLabel,
    this.focusNode,
  });

  @override
  State<V2Checkbox> createState() => _V2CheckboxState();
}

class _V2CheckboxState extends State<V2Checkbox> {
  static const double _boxSize = V2ComponentTokens.checkboxSize;
  static const double _boxRadius = V2ComponentTokens.checkboxRadius;

  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onChanged != null;

  void _toggle() {
    if (!_isEnabled) return;
    widget.onChanged?.call(!widget.value);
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
    final Color fill = widget.value
        ? (_hovered && isEnabled ? tokens.accentHover : tokens.accent)
        : (_hovered && isEnabled ? tokens.stateHover : Colors.transparent);

    Widget box = Container(
      width: _boxSize,
      height: _boxSize,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(_boxRadius),
      ),
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: _boxRadius,
          borderColor: widget.value ? null : tokens.checkboxUncheckedRing,
          borderWidth: widget.value
              ? 0.0
              : V2ComponentTokens.checkboxUncheckedStrokeWidth,
          showFocusInnerShadow: isEnabled && _focused,
          showKeyboardFocusRing: isEnabled && _focused && _showKeyboardRing,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: widget.value
            ? Center(
                child: Icon(
                  Icons.check_rounded,
                  size: 14.0,
                  color: tokens.textOnAccent,
                ),
              )
            : null,
      ),
    );

    box = AnimatedScale(
      scale: (_pressed && isEnabled && !motion.opacityOnly)
          ? tokens.pressScale
          : 1.0,
      duration: motion.duration,
      curve: motion.curve,
      child: box,
    );

    Widget content = SizedBox(
      width: V2Layout.minHitTarget,
      height: V2Layout.minHitTarget,
      child: Center(child: box),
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
              style: tokens.typography.body.copyWith(
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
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
                _toggle();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                _toggle();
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
            onTap: isEnabled ? _toggle : null,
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
      checked: widget.value,
      enabled: isEnabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: widget.semanticLabel != null,
      child: interactive,
    );
  }
}
