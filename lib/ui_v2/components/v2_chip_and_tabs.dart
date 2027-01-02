import 'package:flutter/material.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/number_format.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_button.dart';
import 'v2_inputs.dart';

export 'v2_inputs.dart' show V2SegmentedControl, V2SegmentedOption;

/// Presentational filter chip (`28 px` visual height, `32 px` min hit target,
/// `radius 14`, `padding 0 12`, `12/600`) from `Components.dc.html` & `stage6-03`.
///
/// Supports selected, unselected, optional count pill, optional leading/trailing
/// icons, press scale (`0.98`), keyboard focus ring, RTL mirroring, and
/// reduced-motion.
class V2Chip extends StatefulWidget with ShortcutSensitiveControl {
  /// Caller-supplied localized label text.
  final String label;

  /// Whether this chip is currently selected.
  final bool selected;

  /// Tap / activation callback; `null` renders disabled at 40% opacity.
  final VoidCallback? onPressed;

  /// Optional numeric count displayed beside [label] using
  /// [LocalizedNumberContext].
  final int? count;

  /// Optional pre-formatted count string (takes precedence over [count]).
  final String? countText;

  /// Optional leading icon (14 px).
  final IconData? leadingIcon;

  /// Shows a 14 px check icon before [label] when [selected] is true and
  /// [leadingIcon] is null (artist multi-select chips in `stage6-03`).
  final bool showCheckWhenSelected;

  /// Optional trailing icon (e.g. 14 px dropdown chevron).
  final IconData? trailingIcon;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Creates a [V2Chip].
  const V2Chip({
    super.key,
    required this.label,
    this.selected = false,
    this.onPressed,
    this.count,
    this.countText,
    this.leadingIcon,
    this.showCheckWhenSelected = false,
    this.trailingIcon,
    this.focusNode,
    this.semanticLabel,
  });

  static const double _visualHeight = V2Layout.controlHeightSm;
  static const double _radius = V2Radius.md;
  static const double _iconSize = 14.0;

  @override
  State<V2Chip> createState() => _V2ChipState();
}

class _V2ChipState extends State<V2Chip> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _isEnabled => widget.onPressed != null;

  void _activate() {
    if (!_isEnabled) return;
    widget.onPressed?.call();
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

    final enabled = _isEnabled;
    final activeFocusHover = _hovered || _focused;

    final Color bg;
    final Color border;
    final Color fg;

    if (widget.selected) {
      if (!enabled) {
        bg = tokens.tintChipSelectedFill;
        border = tokens.tintChipSelectedRing;
      } else if (_pressed) {
        bg = tokens.tintChipPressedFill;
        border = tokens.tintChipPressedRing;
      } else if (activeFocusHover) {
        bg = Color.alphaBlend(tokens.stateHover, tokens.tintChipSelectedFill);
        border = tokens.tintChipSelectedRing;
      } else {
        bg = tokens.tintChipSelectedFill;
        border = tokens.tintChipSelectedRing;
      }
      fg = tokens.accentText;
    } else {
      if (!enabled) {
        bg = tokens.surface1;
      } else if (_pressed) {
        bg = tokens.surface3;
      } else if (activeFocusHover) {
        bg = tokens.surface2;
      } else {
        bg = tokens.surface1;
      }
      border = tokens.borderDefault;
      fg = (!enabled || activeFocusHover || _pressed)
          ? tokens.textPrimary
          : tokens.textSecondary;
    }

    final resolvedCount = widget.countText ??
        (widget.count != null
            ? context.formatCountLocalized(widget.count!)
            : null);

    final IconData? effectiveLeading = widget.leadingIcon ??
        (widget.selected && widget.showCheckWhenSelected
            ? Icons.check_rounded
            : null);

    final double targetScale;
    if (!enabled || motion.opacityOnly) {
      targetScale = 1.0;
    } else if (_pressed) {
      targetScale = tokens.pressScale;
    } else if (_focused) {
      targetScale = tokens.focusScale;
    } else {
      targetScale = 1.0;
    }

    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);

    Widget chip = Container(
      height: V2Chip._visualHeight,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(V2Chip._radius),
      ),
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: V2Chip._radius,
          borderColor: border,
          borderWidth: 1.0,
          showFocusInnerShadow: enabled && _focused,
          focusShadowColor: focusShadowColor,
          focusInnerBorderColor: focusRimColor,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (effectiveLeading != null) ...[
                Icon(effectiveLeading, size: V2Chip._iconSize, color: fg),
                const SizedBox(width: 6.0),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.bodyS.copyWith(
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
              if (resolvedCount != null && resolvedCount.isNotEmpty) ...[
                const SizedBox(width: 6.0),
                Text(
                  resolvedCount,
                  maxLines: 1,
                  softWrap: false,
                  style: tokens.typography.caption.copyWith(
                    color: widget.selected
                        ? tokens.accentText
                        : tokens.textTertiary,
                  ),
                ),
              ],
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: 6.0),
                Icon(widget.trailingIcon, size: V2Chip._iconSize, color: fg),
              ],
            ],
          ),
        ),
      ),
    );

    chip = AnimatedScale(
      scale: targetScale,
      duration: motion.duration,
      curve: motion.curve,
      child: chip,
    );

    // Enforce minimum 32 px hit target height.
    chip = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: V2Layout.minHitTarget),
      child: Center(widthFactor: 1.0, child: chip),
    );

    Widget interactive = MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: enabled
          ? (_) {
              if (!_hovered) setState(() => _hovered = true);
            }
          : null,
      onExit: enabled
          ? (_) {
              if (_hovered) setState(() => _hovered = false);
            }
          : null,
      child: FocusableActionDetector(
        enabled: enabled,
        focusNode: widget.focusNode,
        mouseCursor: SystemMouseCursors.basic,
        onFocusChange: (hasFocus) {
          setState(() {
            _focused = hasFocus;
            if (!hasFocus) _pressed = false;
          });
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel:
              enabled ? () => setState(() => _pressed = false) : null,
          onTap: enabled ? _activate : null,
          child: chip,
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
      button: true,
      selected: widget.selected,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: widget.semanticLabel != null,
      child: interactive,
    );
  }
}

/// Tab entry for [V2Tabs].
class V2TabItem<T> {
  /// Value represented by this tab.
  final T value;

  /// Caller-supplied localized tab label.
  final String label;

  /// Optional leading icon.
  final IconData? icon;

  /// Optional numeric count displayed beside [label].
  final int? count;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Creates a [V2TabItem].
  const V2TabItem({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.semanticLabel,
  });
}

/// RTL-aware panel-tab switcher built on [V2SegmentedControl] (`RightPanel.dc.html`:
/// recessed well + raised selected segment, no glass, no specular edge, no focus halo).
class V2Tabs<T> extends StatelessWidget with ShortcutSensitiveControl {
  /// Ordered tab items.
  final List<V2TabItem<T>> items;

  /// Currently active tab value.
  final T value;

  /// Selection callback; `null` disables the tab strip.
  final ValueChanged<T>? onChanged;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Optional accessibility label for the tab strip.
  final String? semanticLabel;

  /// Creates a [V2Tabs].
  const V2Tabs({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    return V2SegmentedControl<T>(
      value: value,
      onChanged: onChanged,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      options: [
        for (final item in items)
          V2SegmentedOption<T>(
            value: item.value,
            label: item.label,
            icon: item.icon,
            countText: item.count != null
                ? context.formatCountLocalized(item.count!)
                : null,
            semanticLabel: item.semanticLabel,
          ),
      ],
    );
  }
}
