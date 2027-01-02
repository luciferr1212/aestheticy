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
export 'v2_toggles.dart';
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
          break;
      }
    }

    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);
    final showNeutralFocus =
        widget.enabled && _focused && state == V2FieldValidationState.none;
    final fieldFill = showNeutralFocus
        ? Color.alphaBlend(tokens.stateHover, tokens.well)
        : null;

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
      backgroundColor: fieldFill,
      borderColor: ringColor,
      borderWidth: ringWidth,
      padding: EdgeInsets.zero,
      child: CustomPaint(
        foregroundPainter: showNeutralFocus
            ? V2ButtonChromePainter(
                radius: V2Radius.controlLarge,
                showFocusInnerShadow: true,
                focusShadowColor: focusShadowColor,
                focusInnerBorderColor: focusRimColor,
              )
            : null,
        child: Padding(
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
              if (widget.counterText != null &&
                  widget.counterText!.isNotEmpty) ...[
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
        ),
      ),
    );

    if (widget.enabled && !motion.opacityOnly) {
      fieldSurface = AnimatedScale(
        scale: _focused ? tokens.focusScale : 1.0,
        duration: motion.duration,
        curve: motion.curve,
        child: fieldSurface,
      );
    }

    if (!widget.enabled) {
      fieldSurface = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: fieldSurface,
      );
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

  /// Optional pre-formatted count string displayed beside [label].
  final String? countText;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Creates a [V2SegmentedOption].
  const V2SegmentedOption({
    required this.value,
    this.label,
    this.icon,
    this.countText,
    this.semanticLabel,
  }) : assert(label != null || icon != null);
}

/// Panel-tab / view-toggle segmented control built from `RightPanel.dc.html` &
/// `AlbumsList.dc.html`: matte recessed well (`padding: 2px`, `gap: 2px`,
/// `radius: 10`, no glass, no specular edge) with a raised selected segment
/// (`height: 28`, `radius: 8`, standard `elevation1` raised shadow) strictly
/// inset `2 px` from the container edge.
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

  /// Inner inset between the recessed well and segments (`RightPanel.dc.html`: `2px`).
  static const double wellInset = 2.0;

  /// Horizontal gap between adjacent segments (`RightPanel.dc.html`: `2px`).
  static const double segmentGap = 2.0;

  /// Horizontal padding inside labelled segments (`RightPanel.dc.html`: `0 14px`).
  static const double segmentPaddingH = 14.0;

  @override
  State<V2SegmentedControl<T>> createState() => _V2SegmentedControlState<T>();
}

class _V2SegmentedControlState<T> extends State<V2SegmentedControl<T>> {
  int? _hoveredIndex;
  int? _pressedIndex;
  bool _focused = false;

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
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);

    Widget well = V2Surface(
      kind: V2SurfaceKind.well,
      borderRadius: V2Radius.controlLarge,
      backgroundColor: isEnabled && _focused
          ? Color.alphaBlend(tokens.stateHover, tokens.well)
          : null,
      showWellEdgeLight: false,
      clipContent: false,
      padding: EdgeInsets.zero,
      child: CustomPaint(
        foregroundPainter: isEnabled && _focused
            ? V2ButtonChromePainter(
                radius: V2Radius.controlLarge,
                showFocusInnerShadow: true,
                focusShadowColor: focusShadowColor,
                focusInnerBorderColor: focusRimColor,
              )
            : null,
        child: Padding(
          padding: const EdgeInsets.all(V2SegmentedControl.wellInset),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.options.length; i++) ...[
                if (i > 0)
                  const SizedBox(width: V2SegmentedControl.segmentGap),
                _buildSegment(tokens, widget.options[i], i, isEnabled),
              ],
            ],
          ),
        ),
      ),
    );

    if (isEnabled && !motion.opacityOnly) {
      well = AnimatedScale(
        scale: _focused ? tokens.focusScale : 1.0,
        duration: motion.duration,
        curve: motion.curve,
        child: well,
      );
    }

    Widget interactive = Focus(
      focusNode: widget.focusNode,
      canRequestFocus: isEnabled,
      onKeyEvent: _handleKeyEvent,
      onFocusChange: (hasFocus) {
        if (_focused != hasFocus) {
          setState(() => _focused = hasFocus);
        }
      },
      child: well,
    );

    if (!isEnabled) {
      interactive = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: interactive,
      );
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
    final isPressed = _pressedIndex == index;
    final isIconOnly = option.label == null && option.icon != null;
    final isLight = tokens.brightness == Brightness.light;
    final radius = BorderRadius.circular(V2Radius.control);

    // Light theme has `surface3 == well` (#ECE9E4), so use `surface2` (#FFFFFF)
    // for the raised selected segment on light wells.
    final Color selectedBg = isLight ? tokens.surface2 : tokens.surface3;
    final Color bg = isSelected
        ? selectedBg
        : (isPressed && isEnabled
            ? tokens.statePressed
            : (isHovered && isEnabled
                ? tokens.stateHover
                : Colors.transparent));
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
            maxLines: 1,
            softWrap: false,
            style: tokens.typography.bodyS.copyWith(
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        if (option.countText != null && option.countText!.isNotEmpty) ...[
          const SizedBox(width: 6.0),
          Text(
            option.countText!,
            maxLines: 1,
            softWrap: false,
            style: tokens.typography.caption.copyWith(
              color: isSelected ? tokens.accentText : tokens.textTertiary,
            ),
          ),
        ],
      ],
    );

    final Widget pill = Container(
      width: isIconOnly ? V2Layout.minHitTarget : null,
      height: V2Layout.controlHeightSm,
      padding: isIconOnly
          ? EdgeInsets.zero
          : const EdgeInsetsDirectional.symmetric(
              horizontal: V2SegmentedControl.segmentPaddingH,
            ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        boxShadow: isSelected ? tokens.elevation1.shadows : const [],
      ),
      child: content,
    );

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: isEnabled,
      label: option.semanticLabel ?? option.label,
      excludeSemantics: option.semanticLabel != null,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: isEnabled ? (_) => setState(() => _hoveredIndex = index) : null,
        onExit: isEnabled
            ? (_) {
                if (_hoveredIndex == index) {
                  setState(() => _hoveredIndex = null);
                }
                if (_pressedIndex == index) {
                  setState(() => _pressedIndex = null);
                }
              }
            : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown:
              isEnabled ? (_) => setState(() => _pressedIndex = index) : null,
          onTapUp: isEnabled
              ? (_) {
                  if (_pressedIndex == index) {
                    setState(() => _pressedIndex = null);
                  }
                }
              : null,
          onTapCancel: isEnabled
              ? () {
                  if (_pressedIndex == index) {
                    setState(() => _pressedIndex = null);
                  }
                }
              : null,
          onTap: isEnabled ? () => widget.onChanged?.call(option.value) : null,
          child: pill,
        ),
      ),
    );
  }
}
