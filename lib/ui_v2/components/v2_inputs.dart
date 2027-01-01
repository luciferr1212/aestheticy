import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_button.dart';
import 'v2_surface.dart';

export 'v2_inputs_range_and_select.dart';
export 'v2_vertical_slider.dart';

/// Inline validation state for [V2TextField] (`PatternValidation.dc.html`).
enum V2FieldValidationState {
  /// Default neutral well (no validation ring or state icon).
  none,

  /// Valid input (`1.5 px` success ring + tick icon).
  valid,

  /// Non-blocking warning (`1.5 px` warning ring + warning icon + message).
  warning,

  /// Invalid input (`1.5 px` danger ring + warning icon + error message).
  error,
}

/// Recessed-well text input with inline validation state and message slot.
///
/// Follows `PatternValidation.dc.html`: height 36, radius 10, recessed well
/// fill, optional counter & state icon at the trailing end, and a helper /
/// warning / error message slot 6 px below the field.
class V2TextField extends StatefulWidget {
  /// Optional text controller.
  final TextEditingController? controller;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Localized placeholder text.
  final String? hintText;

  /// Optional helper message rendered below the field in secondary text.
  final String? helperText;

  /// Optional warning message rendered below the field in warning colour.
  final String? warningText;

  /// Optional error message rendered below the field in danger colour.
  /// Takes precedence over [warningText] and [helperText].
  final String? errorText;

  /// Explicit validation state; if [errorText] or [warningText] is non-empty,
  /// the effective state automatically promotes to error/warning.
  final V2FieldValidationState validationState;

  /// Optional counter string displayed in the trailing slot (e.g. `4 / 40`).
  final String? counterText;

  /// Optional leading widget (e.g. 16 px search icon).
  final Widget? leading;

  /// Whether the input is enabled (disabled renders at 40% opacity).
  final bool enabled;

  /// Optional maximum input length.
  final int? maxLength;

  /// Field height (defaults to 36 from `PatternValidation.dc.html`).
  final double height;

  /// Value change callback.
  final ValueChanged<String>? onChanged;

  /// Submit (Enter) callback.
  final ValueChanged<String>? onSubmitted;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2TextField].
  const V2TextField({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.helperText,
    this.warningText,
    this.errorText,
    this.validationState = V2FieldValidationState.none,
    this.counterText,
    this.leading,
    this.enabled = true,
    this.maxLength,
    this.height = 36.0,
    this.onChanged,
    this.onSubmitted,
    this.semanticLabel,
  });

  @override
  State<V2TextField> createState() => _V2TextFieldState();
}

class _V2TextFieldState extends State<V2TextField> {
  FocusNode? _ownedFocusNode;
  bool _focused = false;

  FocusNode get _focusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocusNode = FocusNode();
    }
    _focusNode.addListener(_onFocusChanged);
    _focused = _focusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant V2TextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)?.removeListener(_onFocusChanged);
      if (widget.focusNode == null) {
        _ownedFocusNode ??= FocusNode();
      } else {
        _ownedFocusNode?.dispose();
        _ownedFocusNode = null;
      }
      _focusNode.addListener(_onFocusChanged);
      _focused = _focusNode.hasFocus;
    }
  }

  void _onFocusChanged() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  V2FieldValidationState get _effectiveState {
    if (widget.errorText != null && widget.errorText!.isNotEmpty) {
      return V2FieldValidationState.error;
    }
    if (widget.warningText != null && widget.warningText!.isNotEmpty) {
      return V2FieldValidationState.warning;
    }
    return widget.validationState;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final state = _effectiveState;

    Color? ringColor;
    double ringWidth = 0.0;
    if (widget.enabled) {
      switch (state) {
        case V2FieldValidationState.error:
          ringColor = tokens.danger;
          ringWidth = 1.5;
        case V2FieldValidationState.warning:
          ringColor = tokens.warning;
          ringWidth = 1.5;
        case V2FieldValidationState.valid:
          ringColor = tokens.success;
          ringWidth = 1.5;
        case V2FieldValidationState.none:
          if (_focused) {
            ringColor = tokens.stateFocusRing;
            ringWidth = 2.0;
          }
      }
    }

    IconData? stateIcon;
    Color? stateIconColor;
    switch (state) {
      case V2FieldValidationState.valid:
        stateIcon = Icons.check_rounded;
        stateIconColor = tokens.success;
      case V2FieldValidationState.warning:
        stateIcon = Icons.warning_amber_rounded;
        stateIconColor = tokens.warning;
      case V2FieldValidationState.error:
        stateIcon = Icons.warning_amber_rounded;
        stateIconColor = tokens.danger;
      case V2FieldValidationState.none:
        break;
    }

    final textStyle = tokens.typography.bodyL.copyWith(
      fontWeight: FontWeight.w600,
      color: tokens.textPrimary,
    );
    final hintStyle = textStyle.copyWith(color: tokens.textTertiary);

    Widget fieldSurface = V2Surface(
      kind: V2SurfaceKind.well,
      borderRadius: V2Radius.controlLarge,
      height: widget.height,
      borderColor: ringColor,
      borderWidth: ringWidth,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
      child: Row(
        children: [
          if (widget.leading != null) ...[
            IconTheme(
              data: IconThemeData(size: 16.0, color: tokens.textSecondary),
              child: widget.leading!,
            ),
            const SizedBox(width: V2Space.s2),
          ],
          Expanded(
            child: MouseRegion(
              cursor: widget.enabled
                  ? SystemMouseCursors.text
                  : SystemMouseCursors.basic,
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                maxLines: 1,
                maxLength: widget.maxLength,
                textAlign: TextAlign.start,
                style: textStyle,
                cursorColor: tokens.accent,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                decoration: InputDecoration(
                  isDense: true,
                  isCollapsed: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  counterText: '',
                  hintText: widget.hintText,
                  hintStyle: hintStyle,
                ),
              ),
            ),
          ),
          if (widget.counterText != null && widget.counterText!.isNotEmpty) ...[
            const SizedBox(width: V2Space.s2),
            Text(
              widget.counterText!,
              style: tokens.typography.caption.copyWith(
                color: tokens.textTertiary,
              ),
            ),
          ],
          if (stateIcon != null) ...[
            const SizedBox(width: V2Space.s2),
            Icon(stateIcon, size: 18.0, color: stateIconColor),
          ],
        ],
      ),
    );

    if (!widget.enabled) {
      fieldSurface = Opacity(opacity: 0.40, child: fieldSurface);
    }

    String? message;
    Color messageColor = tokens.textSecondary;
    if (widget.errorText != null && widget.errorText!.isNotEmpty) {
      message = widget.errorText;
      messageColor = tokens.danger;
    } else if (widget.warningText != null && widget.warningText!.isNotEmpty) {
      message = widget.warningText;
      messageColor = tokens.warning;
    } else if (widget.helperText != null && widget.helperText!.isNotEmpty) {
      message = widget.helperText;
      messageColor = tokens.textSecondary;
    }

    return Semantics(
      textField: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fieldSurface,
          if (message != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6.0),
              child: Text(
                message,
                textAlign: TextAlign.start,
                style: tokens.typography.bodyS.copyWith(
                  color: messageColor,
                  height: 18.0 / 12.0,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Option entry for [V2SegmentedControl].
class V2SegmentedOption<T> {
  /// Value represented by this segment.
  final T value;

  /// Optional localized label text.
  final String? label;

  /// Optional icon for icon-only or icon+label segments.
  final IconData? icon;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Creates a [V2SegmentedOption].
  const V2SegmentedOption({
    required this.value,
    this.label,
    this.icon,
    this.semanticLabel,
  }) : assert(label != null || icon != null);
}

/// Recessed-well segmented control supporting keyboard arrow navigation & RTL.
class V2SegmentedControl<T> extends StatefulWidget
    with ShortcutSensitiveControl {
  /// Ordered segment options.
  final List<V2SegmentedOption<T>> options;

  /// Currently selected value.
  final T value;

  /// Selection callback; `null` disables the control.
  final ValueChanged<T>? onChanged;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Optional accessibility label for the group.
  final String? semanticLabel;

  /// Creates a [V2SegmentedControl].
  const V2SegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.semanticLabel,
  });

  @override
  State<V2SegmentedControl<T>> createState() => _V2SegmentedControlState<T>();
}

class _V2SegmentedControlState<T> extends State<V2SegmentedControl<T>> {
  int? _hoveredIndex;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onChanged != null && widget.options.isNotEmpty;

  int get _selectedIndex {
    final idx = widget.options.indexWhere((o) => o.value == widget.value);
    return idx >= 0 ? idx : 0;
  }

  void _stepSelection(int delta) {
    if (!_isEnabled || widget.options.length <= 1) return;
    final next = (_selectedIndex + delta).clamp(0, widget.options.length - 1);
    if (next != _selectedIndex) {
      widget.onChanged?.call(widget.options[next].value);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!_isEnabled || event is! KeyDownEvent) return KeyEventResult.ignored;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    if (isArrowRightKey(event)) {
      _stepSelection(isRtl ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (isArrowLeftKey(event)) {
      _stepSelection(isRtl ? 1 : -1);
      return KeyEventResult.handled;
    }
    if (isSpaceKey(event) || isEnterKey(event)) {
      if (widget.options.length > 1) {
        final next = (_selectedIndex + 1) % widget.options.length;
        widget.onChanged?.call(widget.options[next].value);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isEnabled = _isEnabled;

    Widget well = V2Surface(
      kind: V2SurfaceKind.well,
      borderRadius: V2Radius.controlLarge,
      padding: const EdgeInsets.all(2.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < widget.options.length; i++) ...[
            if (i > 0) const SizedBox(width: 2.0),
            _buildSegment(tokens, widget.options[i], i, isEnabled),
          ],
        ],
      ),
    );

    if (_focused && _showKeyboardRing && isEnabled) {
      well = CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: V2Radius.controlLarge,
          showFocusInnerShadow: false,
          showKeyboardFocusRing: true,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: well,
      );
    }

    Widget interactive = Listener(
      onPointerDown: (_) {
        _pointerDown = true;
        if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
      },
      onPointerUp: (_) => _pointerDown = false,
      onPointerCancel: (_) => _pointerDown = false,
      child: Focus(
        focusNode: widget.focusNode,
        canRequestFocus: isEnabled,
        onKeyEvent: _handleKeyEvent,
        onFocusChange: (hasFocus) {
          final isTrad = FocusManager.instance.highlightMode ==
              FocusHighlightMode.traditional;
          setState(() {
            _focused = hasFocus;
            _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
          });
        },
        child: well,
      ),
    );

    if (!isEnabled) {
      interactive = Opacity(opacity: 0.40, child: interactive);
    }

    return Semantics(
      container: true,
      label: widget.semanticLabel,
      enabled: isEnabled,
      child: interactive,
    );
  }

  Widget _buildSegment(
    V2ThemeTokens tokens,
    V2SegmentedOption<T> option,
    int index,
    bool isEnabled,
  ) {
    final isSelected = option.value == widget.value;
    final isHovered = _hoveredIndex == index;
    final isIconOnly = option.label == null && option.icon != null;
    final radius = BorderRadius.circular(V2Radius.control);

    final Color bg = isSelected
        ? tokens.surface3
        : (isHovered && isEnabled ? tokens.stateHover : Colors.transparent);
    final Color fg = isSelected || (isHovered && isEnabled)
        ? tokens.textPrimary
        : tokens.textSecondary;

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (option.icon != null) Icon(option.icon, size: 16.0, color: fg),
        if (option.icon != null && option.label != null)
          const SizedBox(width: 6.0),
        if (option.label != null)
          Text(
            option.label!,
            style: tokens.typography.bodyS.copyWith(
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
      ],
    );

    final Widget pill = Container(
      width: isIconOnly ? V2Layout.minHitTarget : null,
      height: V2Layout.controlHeightSm,
      padding: isIconOnly
          ? EdgeInsets.zero
          : const EdgeInsetsDirectional.symmetric(horizontal: 14.0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        boxShadow: isSelected ? tokens.elevation1.shadows : const [],
      ),
      child: isSelected
          ? CustomPaint(
              foregroundPainter: V2EdgeLightPainter(
                radius: V2Radius.control,
                topHighlight: tokens.elevation1.insetTop,
                bottomShade: tokens.elevation1.insetBottom,
              ),
              child: content,
            )
          : content,
    );

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: isEnabled,
      label: option.semanticLabel ?? option.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: isEnabled ? (_) => setState(() => _hoveredIndex = index) : null,
        onExit: isEnabled
            ? (_) {
                if (_hoveredIndex == index) {
                  setState(() => _hoveredIndex = null);
                }
              }
            : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isEnabled ? () => widget.onChanged?.call(option.value) : null,
          child: pill,
        ),
      ),
    );
  }
}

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
    final thumbColor = widget.value
        ? tokens.textOnAccent
        : tokens.textPrimary.withValues(alpha: 0.90);
    final thumbWidth =
        (_pressed && isEnabled && !motion.opacityOnly) ? 18.0 : 16.0;

    final Widget track = SizedBox(
      width: 36.0,
      height: 20.0,
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: V2Radius.controlLarge,
          borderColor: tokens.borderSubtle,
          borderWidth: 1.0,
          showFocusInnerShadow: isEnabled && _focused,
          showKeyboardFocusRing: isEnabled && _focused && _showKeyboardRing,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(V2Radius.controlLarge),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2.0),
            child: AnimatedAlign(
              alignment: widget.value
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              duration: motion.opacityOnly ? Duration.zero : motion.duration,
              curve: motion.curve,
              child: Container(
                width: thumbWidth,
                height: 16.0,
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
      interactive = Opacity(opacity: 0.40, child: interactive);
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
  static const double _boxSize = 18.0;
  static const double _boxRadius = 5.0;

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
          borderColor: widget.value ? null : tokens.borderStrong,
          borderWidth: widget.value ? 0.0 : 1.5,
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
      interactive = Opacity(opacity: 0.40, child: interactive);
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
