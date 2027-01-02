import 'package:flutter/material.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_surface.dart';

/// Visual variant for [V2Button].
enum V2ButtonVariant {
  /// Sand accent fill with ink text. Reserved for the primary action.
  primary,

  /// Raised matte surface (`surface2`) with static `e1` shadow.
  secondary,

  /// Transparent at rest with `state.hover` / `state.pressed` overlays.
  ghost,

  /// Muted danger tint (12% fill, 30% ring, danger text).
  danger,
}

/// Control height tiers sourced from `layout.controlHeight`.
enum V2ButtonSize {
  /// 28 px (`layout.controlHeight.sm`), radius `radius.control` (8).
  sm(V2Layout.controlHeightSm, V2Radius.control, V2Space.s3, 14.0),

  /// 32 px (`layout.controlHeight.md`), radius `radius.control` (8).
  md(V2Layout.controlHeightMd, V2Radius.control, 14.0, 16.0),

  /// 40 px (`layout.controlHeight.lg`), radius `radius.controlLarge` (10).
  lg(V2Layout.controlHeightLg, V2Radius.controlLarge, V2Space.s5, 16.0),

  /// 48 px (`layout.controlHeight.xl`), radius `radius.controlLarge` (10).
  xl(V2Layout.controlHeightXl, V2Radius.controlLarge, V2Space.s6, 20.0);

  /// Visual height in logical pixels.
  final double height;

  /// Corner radius in logical pixels.
  final double radius;

  /// Horizontal padding for labelled buttons.
  final double horizontalPadding;

  /// Leading icon size for labelled buttons.
  final double leadingIconSize;

  const V2ButtonSize(
    this.height,
    this.radius,
    this.horizontalPadding,
    this.leadingIconSize,
  );
}

/// Non-token shadow numbers sourced verbatim from `Components.dc.html` &
/// `Home.dc.html` for primary and Play 44 buttons.
const double _kPrimaryInsetHighlightAlpha = 0.35;
const double _kPrimaryDropShadowAlpha = 0.40;
const double _kPrimaryDropShadowBlur = 2.0;
const double _kPrimaryDropShadowOffsetY = 1.0;
const double _kPlayAmbientShadowAlpha = 0.30;
const double _kPlayAmbientShadowBlur = 16.0;
const double _kPlayAmbientShadowOffsetY = 6.0;

/// Resolves theme-appropriate soft inner-shadow colours for keyboard focus
/// (`Components.dc.html` rules: hover fill + 1.5% sink + soft inner shadow,
/// no halo or ring).
///
/// Dark themes use `V2MotionTokens.focusInnerShadow` verbatim. Because
/// `aestheticy-tokens.json` does not define a light-theme `motion.focus`
/// inner shadow (`NOT FOUND`), the light theme derives the inner drop shadow
/// from `tokens.elevation1.shadows.first.color` scaled by
/// `V2StaticThemes.lightTheme.shadowAlphaMultiplier` and uses
/// `tokens.borderDefault` (warm ink 12%) for the 1 px inner hairline so no
/// white glow appears on light surfaces.
(Color shadowColor, Color rimColor) resolveV2FocusInnerColors(
  V2ThemeTokens tokens,
) {
  if (tokens.brightness != Brightness.light) {
    return (
      V2MotionTokens.focusInnerShadow[0].color,
      V2MotionTokens.focusInnerShadow[1].color,
    );
  }
  final shadowBase = tokens.elevation1.shadows.isNotEmpty
      ? tokens.elevation1.shadows.first.color
      : tokens.borderInsetDark;
  final shadowAlpha = V2MotionTokens.focusInnerShadow[0].color.a *
      V2StaticThemes.lightTheme.shadowAlphaMultiplier;
  return (
    shadowBase.withValues(alpha: shadowAlpha),
    tokens.borderDefault,
  );
}

/// Core UI v2 desktop button supporting `primary`, `secondary`, `ghost`,
/// `danger`, active-toggle ghost, and icon-only layouts.
///
/// * Enforces arrow cursor (`SystemMouseCursors.basic`) everywhere.
/// * Animates press scale (`0.98`, `140 ms`, standard curve) via transform
///   only and honours `GlassScope.reduceMotion`.
/// * Keyboard focus has no halo or ring: the control takes its hover fill,
///   sinks 1.5% (`0.985`), and gains a soft inner shadow (`Components.dc.html`).
/// * Mixes in [ShortcutSensitiveControl] so bare Space/Enter does not
///   double-fire global playback shortcuts while focused.
class V2Button extends StatefulWidget with ShortcutSensitiveControl {
  /// Optional button label (null for icon-only buttons).
  final String? label;

  /// Optional leading icon (or sole icon for [V2Button.icon]).
  final IconData? icon;

  /// Optional trailing widget for labelled buttons.
  final Widget? trailing;

  /// Visual variant.
  final V2ButtonVariant variant;

  /// Height & radius tier from `layout.controlHeight`.
  final V2ButtonSize size;

  /// Activation callback; `null` renders the disabled state (40% opacity).
  final VoidCallback? onPressed;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Optional tooltip message.
  final String? tooltip;

  /// Optional external [FocusNode].
  final FocusNode? focusNode;

  /// Whether to auto-focus on mount.
  final bool autofocus;

  /// Whether to mirror [icon] in right-to-left layouts.
  final bool matchTextDirection;

  /// Whether this button renders as a square/circular icon-only control.
  final bool isIconOnly;

  /// Whether an icon-only button renders circular (e.g. Play transport button).
  final bool circular;

  /// Whether a toggle control (e.g. shuffle, repeat, lyrics, queue, EQ) is
  /// active: uses `tokens.accentSubtle` fill with `tokens.accent` foreground
  /// and no raised shadow in both dark and light themes.
  final bool active;

  /// Optional explicit square/circle diameter for icon-only buttons (e.g.
  /// `44.0` for the transport Play circle).
  final double? customSize;

  /// Optional explicit icon size override (e.g. `22.0` for Play 44).
  final double? customIconSize;

  /// Whether to apply the Play 44 two-layer drop shadow from `Home.dc.html` /
  /// `Components.dc.html` (`0 1px 2px .4`, `0 6px 16px .3`, inset `.35`).
  final bool usePlayShadow;

  /// Creates a labelled [V2Button].
  const V2Button({
    super.key,
    required String this.label,
    this.icon,
    this.trailing,
    this.variant = V2ButtonVariant.secondary,
    this.size = V2ButtonSize.md,
    this.onPressed,
    this.semanticLabel,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
    this.matchTextDirection = false,
    this.active = false,
  })  : isIconOnly = false,
        circular = false,
        customSize = null,
        customIconSize = null,
        usePlayShadow = false;

  /// Creates an icon-only [V2Button] enforcing a minimum 32×32 hit target.
  const V2Button.icon({
    super.key,
    required IconData this.icon,
    required String this.semanticLabel,
    this.variant = V2ButtonVariant.ghost,
    this.size = V2ButtonSize.md,
    this.onPressed,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
    this.matchTextDirection = false,
    this.circular = false,
    this.active = false,
    this.customSize,
    this.customIconSize,
    this.usePlayShadow = false,
  })  : label = null,
        trailing = null,
        isIconOnly = true;

  @override
  State<V2Button> createState() => _V2ButtonState();
}

class _V2ButtonState extends State<V2Button> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _isEnabled => widget.onPressed != null;

  void _handleFocusChange(bool hasFocus) {
    if (!_isEnabled && hasFocus) return;
    if (_focused != hasFocus) {
      setState(() {
        _focused = hasFocus;
        if (!hasFocus) {
          _pressed = false;
        }
      });
    }
  }

  void _handleActivate() {
    if (!_isEnabled) return;
    widget.onPressed?.call();
  }

  Color _resolveFill(V2ThemeTokens tokens) {
    final activeFocusHover = _hovered || _focused;
    if (widget.variant == V2ButtonVariant.ghost && widget.active) {
      if (!_isEnabled) return tokens.accentSubtle;
      if (_pressed) {
        return Color.alphaBlend(tokens.statePressed, tokens.accentSubtle);
      }
      if (activeFocusHover) {
        return Color.alphaBlend(tokens.stateHover, tokens.accentSubtle);
      }
      return tokens.accentSubtle;
    }
    return switch (widget.variant) {
      V2ButtonVariant.primary => !_isEnabled
          ? tokens.accent
          : _pressed
              ? tokens.accentPressed
              : activeFocusHover
                  ? tokens.accentHover
                  : tokens.accent,
      V2ButtonVariant.secondary => !_isEnabled
          ? tokens.surface2
          : _pressed
              ? tokens.surface1
              : activeFocusHover
                  ? tokens.surface3
                  : tokens.surface2,
      V2ButtonVariant.ghost => !_isEnabled
          ? Colors.transparent
          : _pressed
              ? tokens.statePressed
              : activeFocusHover
                  ? tokens.stateHover
                  : Colors.transparent,
      V2ButtonVariant.danger => !_isEnabled
          ? tokens.dangerSubtleFill
          : _pressed
              ? Color.alphaBlend(tokens.statePressed, tokens.dangerSubtleFill)
              : activeFocusHover
                  ? Color.alphaBlend(tokens.stateHover, tokens.dangerSubtleFill)
                  : tokens.dangerSubtleFill,
    };
  }

  Color _resolveForeground(V2ThemeTokens tokens) {
    if (widget.variant == V2ButtonVariant.ghost && widget.active) {
      return tokens.accent;
    }
    return switch (widget.variant) {
      V2ButtonVariant.primary => tokens.textOnAccent,
      V2ButtonVariant.secondary => tokens.textPrimary,
      V2ButtonVariant.ghost =>
        (!_isEnabled || _hovered || _pressed || _focused)
            ? tokens.textPrimary
            : (widget.isIconOnly ? tokens.iconInactive : tokens.textSecondary),
      V2ButtonVariant.danger => tokens.danger,
    };
  }

  List<BoxShadow> _resolveStaticShadows(V2ThemeTokens tokens) {
    final isLight = tokens.brightness == Brightness.light;
    final alphaScale =
        isLight ? V2StaticThemes.lightTheme.shadowAlphaMultiplier : 1.0;
    final shadowBase = tokens.elevation1.shadows.isNotEmpty
        ? tokens.elevation1.shadows.first.color
        : tokens.borderInsetDark;

    if (widget.variant == V2ButtonVariant.primary) {
      return [
        BoxShadow(
          offset: const Offset(0.0, _kPrimaryDropShadowOffsetY),
          blurRadius: _kPrimaryDropShadowBlur,
          spreadRadius: 0.0,
          color: shadowBase.withValues(
            alpha: _kPrimaryDropShadowAlpha * alphaScale,
          ),
        ),
        if (widget.usePlayShadow)
          BoxShadow(
            offset: const Offset(0.0, _kPlayAmbientShadowOffsetY),
            blurRadius: _kPlayAmbientShadowBlur,
            spreadRadius: 0.0,
            color: shadowBase.withValues(
              alpha: _kPlayAmbientShadowAlpha * alphaScale,
            ),
          ),
      ];
    }

    return switch (widget.variant) {
      V2ButtonVariant.secondary => tokens.elevation1.shadows,
      V2ButtonVariant.primary ||
      V2ButtonVariant.ghost ||
      V2ButtonVariant.danger =>
        const [],
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isLight = tokens.brightness == Brightness.light;
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );

    final isEnabled = _isEnabled;
    final fill = _resolveFill(tokens);
    final fg = _resolveForeground(tokens);
    final shadows = _resolveStaticShadows(tokens);
    final visualHeight = widget.customSize ?? widget.size.height;
    final radius = widget.circular ? visualHeight * 0.5 : widget.size.radius;
    final borderRadius = BorderRadius.circular(radius);

    final double targetScale;
    if (!isEnabled || motion.opacityOnly) {
      targetScale = 1.0;
    } else if (_pressed) {
      targetScale = tokens.pressScale;
    } else if (_focused) {
      targetScale = tokens.focusScale;
    } else {
      targetScale = 1.0;
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final shouldFlipIcon = widget.matchTextDirection && isRtl;

    Widget? iconWidget;
    if (widget.icon != null) {
      final double iconSize = widget.customIconSize ??
          (widget.isIconOnly
              ? (widget.size == V2ButtonSize.sm ? 16.0 : 20.0)
              : widget.size.leadingIconSize);
      iconWidget = Icon(widget.icon, size: iconSize, color: fg);
      if (shouldFlipIcon) {
        iconWidget = Transform.flip(flipX: true, child: iconWidget);
      }
    }

    final TextStyle labelStyle = switch (widget.size) {
      V2ButtonSize.sm =>
        tokens.typography.bodyS.copyWith(fontWeight: FontWeight.w700, color: fg),
      V2ButtonSize.md =>
        tokens.typography.body.copyWith(fontWeight: FontWeight.w700, color: fg),
      V2ButtonSize.lg || V2ButtonSize.xl =>
        tokens.typography.titleS.copyWith(color: fg),
    };

    Widget innerContent;
    if (widget.isIconOnly) {
      innerContent = Center(child: iconWidget);
    } else {
      innerContent = Padding(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: widget.size.horizontalPadding,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (iconWidget != null) ...[
              iconWidget,
              const SizedBox(width: V2Space.s2),
            ],
            Flexible(
              child: Text(
                widget.label!,
                style: labelStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.trailing != null) ...[
              const SizedBox(width: V2Space.s2),
              widget.trailing!,
            ],
          ],
        ),
      );
    }

    final Color? topEdge = switch (widget.variant) {
      V2ButtonVariant.primary => tokens.borderInsetLight.withValues(
          alpha: _kPrimaryInsetHighlightAlpha,
        ),
      V2ButtonVariant.secondary =>
        isLight ? null : tokens.elevation1.insetTop,
      V2ButtonVariant.ghost || V2ButtonVariant.danger => null,
    };
    final Color? bottomEdge = switch (widget.variant) {
      V2ButtonVariant.secondary => tokens.elevation1.insetBottom,
      _ => null,
    };
    final Color? perimeterBorder = widget.variant == V2ButtonVariant.danger
        ? tokens.dangerBorder
        : (widget.variant == V2ButtonVariant.secondary && isLight
            ? tokens.borderSubtle
            : null);

    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);

    Widget visualBox = Container(
      width: widget.isIconOnly ? visualHeight : null,
      height: visualHeight,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: radius,
          topHighlight: topEdge,
          bottomShade: bottomEdge,
          borderColor: perimeterBorder,
          borderWidth: perimeterBorder != null ? 1.0 : 0.0,
          showFocusInnerShadow: isEnabled && _focused,
          focusShadowColor: focusShadowColor,
          focusInnerBorderColor: focusRimColor,
        ),
        child: innerContent,
      ),
    );

    visualBox = AnimatedScale(
      scale: targetScale,
      duration: motion.duration,
      curve: motion.curve,
      child: visualBox,
    );

    if (widget.isIconOnly && visualHeight < V2Layout.minHitTarget) {
      visualBox = SizedBox(
        width: V2Layout.minHitTarget,
        height: V2Layout.minHitTarget,
        child: Center(child: visualBox),
      );
    } else if (!widget.isIconOnly && visualHeight < V2Layout.minHitTarget) {
      visualBox = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: V2Layout.minHitTarget),
        child: Center(widthFactor: 1.0, child: visualBox),
      );
    }

    Widget interactive = MouseRegion(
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
        autofocus: widget.autofocus,
        mouseCursor: SystemMouseCursors.basic,
        onFocusChange: _handleFocusChange,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _handleActivate();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              _handleActivate();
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
          onTap: isEnabled ? _handleActivate : null,
          child: visualBox,
        ),
      ),
    );

    if (!isEnabled) {
      interactive = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: interactive,
      );
    }

    final effectiveLabel = widget.semanticLabel ?? widget.label;
    interactive = Semantics(
      button: true,
      enabled: isEnabled,
      selected: widget.active,
      label: effectiveLabel,
      excludeSemantics: widget.semanticLabel != null,
      child: interactive,
    );

    if (widget.tooltip != null) {
      interactive = Tooltip(
        message: widget.tooltip!,
        child: interactive,
      );
    }

    return interactive;
  }
}

/// Static painter for [V2Button] (and shared UI v2 controls) edge highlights
/// and keyboard/pointer focus soft inner shadow (`Components.dc.html`: no
/// focus ring or halo).
class V2ButtonChromePainter extends CustomPainter {
  /// Corner radius of the control.
  final double radius;

  /// Optional 1 px top inset highlight.
  final Color? topHighlight;

  /// Optional 1 px bottom inset shade.
  final Color? bottomShade;

  /// Optional 1 px perimeter border colour (e.g. danger 30% ring, selected row).
  final Color? borderColor;

  /// Border width.
  final double borderWidth;

  /// Whether to paint the soft focus inner shadow (`Components.dc.html`).
  final bool showFocusInnerShadow;

  /// Theme-resolved inner drop-shadow colour for focus state.
  final Color? focusShadowColor;

  /// Theme-resolved 1 px inner rim colour for focus state.
  final Color? focusInnerBorderColor;

  /// Creates a [V2ButtonChromePainter].
  const V2ButtonChromePainter({
    required this.radius,
    this.topHighlight,
    this.bottomShade,
    this.borderColor,
    this.borderWidth = 0.0,
    required this.showFocusInnerShadow,
    this.focusShadowColor,
    this.focusInnerBorderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Edge lights and perimeter border.
    V2EdgeLightPainter(
      radius: radius,
      topHighlight: topHighlight,
      bottomShade: bottomShade,
      borderColor: borderColor,
      borderWidth: borderWidth,
    ).paint(canvas, size);

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // 2. Soft focus inner shadow (`Components.dc.html`, strictly clipped inside bounds).
    if (showFocusInnerShadow) {
      final dropSpec = V2MotionTokens.focusInnerShadow[0];
      final rimSpec = V2MotionTokens.focusInnerShadow[1];
      final resolvedDropColor = focusShadowColor ?? dropSpec.color;
      final resolvedRimColor = focusInnerBorderColor ?? rimSpec.color;

      canvas.save();
      canvas.clipRRect(rrect);

      final pad = dropSpec.blur * 2.0 + dropSpec.y.abs() + 8.0;
      final hole = rrect.shift(Offset(dropSpec.x, dropSpec.y));
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect.inflate(pad))
        ..addRRect(hole);
      canvas.drawPath(
        path,
        Paint()
          ..color = resolvedDropColor
          ..maskFilter = dropSpec.blur > 0
              ? MaskFilter.blur(
                  BlurStyle.normal,
                  Shadow.convertRadiusToSigma(dropSpec.blur),
                )
              : null,
      );

      if (rimSpec.spread > 0.0 && resolvedRimColor.a > 0) {
        canvas.drawRRect(
          rrect.deflate(rimSpec.spread * 0.5),
          Paint()
            ..color = resolvedRimColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = rimSpec.spread,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant V2ButtonChromePainter oldDelegate) {
    return radius != oldDelegate.radius ||
        topHighlight != oldDelegate.topHighlight ||
        bottomShade != oldDelegate.bottomShade ||
        borderColor != oldDelegate.borderColor ||
        borderWidth != oldDelegate.borderWidth ||
        showFocusInnerShadow != oldDelegate.showFocusInnerShadow ||
        focusShadowColor != oldDelegate.focusShadowColor ||
        focusInnerBorderColor != oldDelegate.focusInnerBorderColor;
  }
}
