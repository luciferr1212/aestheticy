import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../ui/glass/glass_blur_budget.dart';
import '../../ui/glass/glass_quality.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Material surface family for UI v2 containers.
enum V2SurfaceKind {
  /// Opaque matte surface for content cards, rows, and panels.
  matte,

  /// Recessed well surface for inputs, search fields, and inset lists.
  well,

  /// Floating translucent glass surface for player bar, dialogs, menus,
  /// tooltips, toasts, and overlay docked panels only.
  glass,
}

/// Static elevation tier matching `elevation.e0`..`elevation.e4` tokens.
enum V2SurfaceElevation {
  /// Ground, flat content (no shadow).
  e0,

  /// Matte cards and rows.
  e1,

  /// Hero cards, popovers at rest, cover art containers.
  e2,

  /// Floating glass: sidebar (Song/Vivid), player bar.
  e3,

  /// Floating glass overlays: menus, dialogs, tooltips, toasts.
  e4,
}

/// Floating glass opacity & rim tier from `glass.tiers`.
enum V2GlassTier {
  /// Default full glass (`glass.full` / `glass.lightTheme` — player bar, overlay panel).
  full,

  /// Soft overlay tier (`0.66` — menu, tooltip, dropdown, volume popup/HUD).
  soft,

  /// Floating overlay tier (`0.78` — dialog, toast, search).
  floating,

  /// Modal sheet tier (`0.82` — modal sheet, smart detail).
  sheet,
}

/// Core UI v2 surface widget supporting `matte`, `well`, and `glass` kinds.
///
/// Shadows are strictly static from [V2ThemeTokens] and are never animated.
/// Recessed wells paint their inset shadow and bottom edge light via
/// [V2WellPainter]. Floating glass honours [GlassScope] quality (`full` /
/// `light` / `off`) and the app-wide [GlassBlurBudget] (6 concurrent blurs).
class V2Surface extends StatefulWidget {
  /// Content rendered inside the surface.
  final Widget child;

  /// Surface material kind.
  final V2SurfaceKind kind;

  /// Static elevation tier. Defaults to [V2SurfaceElevation.e1] for `matte`,
  /// [V2SurfaceElevation.e0] for `well`, and [V2SurfaceElevation.e3] for `glass`.
  final V2SurfaceElevation? elevation;

  /// Corner radius in logical pixels. Defaults to token radii per kind
  /// (`14` matte, `10` well, `20` glass).
  final double? borderRadius;

  /// Optional inner padding around [child].
  final EdgeInsetsGeometry? padding;

  /// Optional outer margin around the surface.
  final EdgeInsetsGeometry? margin;

  /// Optional fixed width.
  final double? width;

  /// Optional fixed height.
  final double? height;

  /// Optional background colour override from [V2ThemeTokens].
  final Color? backgroundColor;

  /// Optional fill alpha override for floating glass layers. Prefer
  /// [glassTier] for tokenised overlay tiers.
  final double? glassFillAlpha;

  /// Tokenised glass tier controlling fill alpha, border, and top specular rim.
  final V2GlassTier glassTier;

  /// Optional explicit perimeter border colour (e.g. validation/focus ring).
  final Color? borderColor;

  /// Explicit perimeter border width (defaults to `0.0`, disabled).
  final double borderWidth;

  /// Whether to clip [child] to [borderRadius].
  final bool clipContent;

  /// Whether a [V2SurfaceKind.well] paints the 1 px outer bottom edge light.
  ///
  /// Set to `false` for inset control wells without a specular bottom edge
  /// (e.g. `RightPanel.dc.html` panel-tab well).
  final bool showWellEdgeLight;

  /// Creates a [V2Surface].
  const V2Surface({
    super.key,
    required this.child,
    this.kind = V2SurfaceKind.matte,
    this.elevation,
    this.borderRadius,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.backgroundColor,
    this.glassFillAlpha,
    this.glassTier = V2GlassTier.full,
    this.borderColor,
    this.borderWidth = 0.0,
    this.clipContent = true,
    this.showWellEdgeLight = true,
  });

  @override
  State<V2Surface> createState() => _V2SurfaceState();
}

class _V2SurfaceState extends State<V2Surface> {
  bool _hasBlurSlot = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBlurSlot();
  }

  @override
  void didUpdateWidget(covariant V2Surface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) {
      _syncBlurSlot();
    }
  }

  void _syncBlurSlot() {
    final quality = GlassScope.qualityOf(context);
    final wantsBlur =
        widget.kind == V2SurfaceKind.glass && quality == GlassQuality.full;
    if (wantsBlur) {
      if (!_hasBlurSlot) {
        _hasBlurSlot = GlassBlurBudget.instance.tryAcquire(this);
      }
    } else if (_hasBlurSlot) {
      GlassBlurBudget.instance.release(this);
      _hasBlurSlot = false;
    }
  }

  @override
  void dispose() {
    if (_hasBlurSlot) {
      GlassBlurBudget.instance.release(this);
      _hasBlurSlot = false;
    }
    super.dispose();
  }

  V2SurfaceElevation get _effectiveElevation {
    if (widget.elevation != null) return widget.elevation!;
    return switch (widget.kind) {
      V2SurfaceKind.matte => V2SurfaceElevation.e1,
      V2SurfaceKind.well => V2SurfaceElevation.e0,
      V2SurfaceKind.glass => V2SurfaceElevation.e3,
    };
  }

  double get _effectiveRadius {
    if (widget.borderRadius != null) return widget.borderRadius!;
    return switch (widget.kind) {
      V2SurfaceKind.matte => V2Radius.md,
      V2SurfaceKind.well => V2Radius.controlLarge,
      V2SurfaceKind.glass => V2Radius.lg,
    };
  }

  V2ElevationLevel _resolveElevationLevel(V2ThemeTokens tokens) {
    return switch (_effectiveElevation) {
      V2SurfaceElevation.e0 => tokens.elevation0,
      V2SurfaceElevation.e1 => tokens.elevation1,
      V2SurfaceElevation.e2 => tokens.elevation2,
      V2SurfaceElevation.e3 => tokens.elevation3,
      V2SurfaceElevation.e4 => tokens.elevation4,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final radius = _effectiveRadius;
    final borderRadius = BorderRadius.circular(radius);

    final Widget inner = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    final Widget built = switch (widget.kind) {
      V2SurfaceKind.matte => _buildMatte(tokens, radius, borderRadius, inner),
      V2SurfaceKind.well => _buildWell(tokens, radius, borderRadius, inner),
      V2SurfaceKind.glass => _buildGlass(tokens, radius, borderRadius, inner),
    };

    if (widget.margin != null) {
      return Padding(padding: widget.margin!, child: built);
    }
    return built;
  }

  Widget _buildMatte(
    V2ThemeTokens tokens,
    double radius,
    BorderRadius borderRadius,
    Widget content,
  ) {
    final level = _resolveElevationLevel(tokens);
    final fill = widget.backgroundColor ??
        switch (_effectiveElevation) {
          V2SurfaceElevation.e0 => tokens.ground,
          V2SurfaceElevation.e2 => tokens.surface2,
          _ => tokens.surface1,
        };

    Widget body = content;
    if (widget.clipContent) {
      body = ClipRRect(borderRadius: borderRadius, child: body);
    }

    final hasEdge = level.insetTop != null ||
        level.insetBottom != null ||
        (widget.borderColor != null && widget.borderWidth > 0);
    if (hasEdge) {
      body = CustomPaint(
        foregroundPainter: V2EdgeLightPainter(
          radius: radius,
          topHighlight: level.insetTop,
          bottomShade: level.insetBottom,
          borderColor: widget.borderColor,
          borderWidth: widget.borderWidth,
        ),
        child: body,
      );
    }

    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        boxShadow: level.shadows,
      ),
      child: body,
    );
  }

  Widget _buildWell(
    V2ThemeTokens tokens,
    double radius,
    BorderRadius borderRadius,
    Widget content,
  ) {
    final wellSpec = tokens.wellElevation;
    final fill = widget.backgroundColor ?? wellSpec.fill;

    Widget body = content;
    if (widget.clipContent) {
      body = ClipRRect(borderRadius: borderRadius, child: body);
    }

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: CustomPaint(
        painter: V2WellPainter(
          radius: radius,
          fillColor: fill,
          innerShadows: wellSpec.innerShadows,
          insetBorderColor: tokens.borderInsetDark,
          edgeLightOffset: wellSpec.edgeLightOffset,
          edgeLightColor: widget.showWellEdgeLight
              ? wellSpec.edgeLightColor
              : wellSpec.edgeLightColor.withValues(alpha: 0.0),
          ringColor: widget.borderColor,
          ringWidth: widget.borderWidth,
        ),
        child: body,
      ),
    );
  }

  Widget _buildGlass(
    V2ThemeTokens tokens,
    double radius,
    BorderRadius borderRadius,
    Widget content,
  ) {
    final quality = GlassScope.qualityOf(context);
    final effectiveTier = quality == GlassQuality.off
        ? GlassQuality.off
        : (quality == GlassQuality.full && _hasBlurSlot
            ? GlassQuality.full
            : GlassQuality.light);

    final level = _resolveElevationLevel(tokens);
    final fullSpec = tokens.glassFull;
    final V2GlassTierSpec? tierSpec = switch (widget.glassTier) {
      V2GlassTier.full => null,
      V2GlassTier.soft => tokens.glassTierSoft,
      V2GlassTier.floating => tokens.glassTierFloating,
      V2GlassTier.sheet => tokens.glassTierSheet,
    };
    final topSpecular =
        tierSpec?.specularTop ?? fullSpec.specularTop ?? tokens.borderInsetLight;
    final bottomInset = fullSpec.insetBottom ?? tokens.borderInsetDark;
    final perimeterBorder = widget.borderColor ??
        tierSpec?.border ??
        fullSpec.border ??
        tokens.borderSubtle;
    final perimeterWidth = widget.borderWidth > 0 ? widget.borderWidth : 1.0;
    final double? requestedAlpha = widget.glassFillAlpha ?? tierSpec?.alpha;

    final Color fillColor;
    switch (effectiveTier) {
      case GlassQuality.full:
        final baseFill = widget.backgroundColor ?? fullSpec.fill;
        fillColor = requestedAlpha != null
            ? baseFill.withValues(alpha: requestedAlpha.clamp(0.0, 1.0))
            : baseFill;
      case GlassQuality.light:
        final qualityLightSpec = tokens.glassQualityLight;
        final lightAlpha = math.max(
          qualityLightSpec.fill.a,
          requestedAlpha ?? 0.0,
        );
        final base = widget.backgroundColor ?? qualityLightSpec.fill;
        fillColor = base.withValues(alpha: lightAlpha.clamp(0.0, 1.0));
      case GlassQuality.off:
        final offSpec = tokens.glassOff;
        fillColor = widget.backgroundColor != null
            ? widget.backgroundColor!.withValues(alpha: offSpec.fill.a)
            : offSpec.fill;
    }

    Widget surfaceFill = DecoratedBox(
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: borderRadius,
      ),
      child: content,
    );

    if (effectiveTier == GlassQuality.full) {
      surfaceFill = BackdropFilter(
        filter: _buildGlassImageFilter(fullSpec),
        child: surfaceFill,
      );
    }

    final Widget clipped = ClipRRect(
      borderRadius: borderRadius,
      child: CustomPaint(
        foregroundPainter: V2EdgeLightPainter(
          radius: radius,
          topHighlight: topSpecular,
          bottomShade: bottomInset,
          borderColor: perimeterBorder,
          borderWidth: perimeterWidth,
        ),
        child: surfaceFill,
      ),
    );

    return RepaintBoundary(
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: level.shadows,
        ),
        child: clipped,
      ),
    );
  }
}

ImageFilter _buildGlassImageFilter(V2GlassSpec spec) {
  final blur = ImageFilter.blur(sigmaX: spec.blur, sigmaY: spec.blur);
  final s = spec.saturate;
  final b = spec.backdropBrightness;
  if ((s - 1.0).abs() < 1e-4 && (b - 1.0).abs() < 1e-4) {
    return blur;
  }

  // Rec.709 luminance saturation matrix scaled by backdropBrightness.
  const rw = 0.2126;
  const gw = 0.7152;
  const bw = 0.0722;
  final invS = 1.0 - s;

  final r0 = (rw * invS + s) * b;
  final r1 = (gw * invS) * b;
  final r2 = (bw * invS) * b;

  final g0 = (rw * invS) * b;
  final g1 = (gw * invS + s) * b;
  final g2 = (bw * invS) * b;

  final b0 = (rw * invS) * b;
  final b1 = (gw * invS) * b;
  final b2 = (bw * invS + s) * b;

  return ImageFilter.compose(
    outer: ColorFilter.matrix(<double>[
      r0, r1, r2, 0.0, 0.0,
      g0, g1, g2, 0.0, 0.0,
      b0, b1, b2, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ]),
    inner: blur,
  );
}

/// Static painter for recessed [V2SurfaceKind.well] surfaces.
///
/// Renders the well fill, inset shadow(s), 1 px dark inner rim, 1 px bottom
/// edge light, and an optional outer focus/validation ring without animation.
class V2WellPainter extends CustomPainter {
  /// Corner radius of the well.
  final double radius;

  /// Background fill colour of the recessed well.
  final Color fillColor;

  /// Static inner shadow layers from `elevation.well`.
  final List<BoxShadow> innerShadows;

  /// 1 px inner rim colour.
  final Color insetBorderColor;

  /// Offset of the 1 px outer edge light below the well.
  final Offset edgeLightOffset;

  /// Colour of the 1 px outer edge light below the well.
  final Color edgeLightColor;

  /// Optional outer ring colour (focus or validation state).
  final Color? ringColor;

  /// Width of the optional outer ring.
  final double ringWidth;

  /// Creates a [V2WellPainter].
  const V2WellPainter({
    required this.radius,
    required this.fillColor,
    required this.innerShadows,
    required this.insetBorderColor,
    required this.edgeLightOffset,
    required this.edgeLightColor,
    this.ringColor,
    this.ringWidth = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // 1. Bottom outer edge light (0 1px 0 edgeLightColor).
    if (edgeLightColor.a > 0) {
      final shifted = rrect.shift(edgeLightOffset);
      final edgePaint = Paint()
        ..color = edgeLightColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(
          rect.left - 1.0,
          rect.bottom - math.max(radius, 2.0),
          rect.right + 1.0,
          rect.bottom + edgeLightOffset.dy.abs() + 2.0,
        ),
      );
      canvas.drawRRect(shifted.deflate(0.5), edgePaint);
      canvas.restore();
    }

    // 2. Recessed well fill.
    canvas.drawRRect(rrect, Paint()..color = fillColor);

    // 3. Clipped inner shadows + 1 px inner rim.
    canvas.save();
    canvas.clipRRect(rrect);

    for (final shadow in innerShadows) {
      final pad = shadow.blurRadius * 2.0 + shadow.offset.distance + 8.0;
      final outerRect = rect.inflate(pad);
      final holeRRect = rrect.shift(shadow.offset);
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(outerRect)
        ..addRRect(holeRRect);
      final shadowPaint = Paint()
        ..color = shadow.color
        ..maskFilter = shadow.blurRadius > 0
            ? MaskFilter.blur(BlurStyle.normal, shadow.blurSigma)
            : null;
      canvas.drawPath(path, shadowPaint);
    }

    if (insetBorderColor.a > 0) {
      canvas.drawRRect(
        rrect.deflate(0.5),
        Paint()
          ..color = insetBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
    canvas.restore();

    // 4. Optional outer focus or validation ring.
    if (ringColor != null && ringWidth > 0 && ringColor!.a > 0) {
      canvas.drawRRect(
        rrect.inflate(ringWidth * 0.5),
        Paint()
          ..color = ringColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant V2WellPainter oldDelegate) {
    return radius != oldDelegate.radius ||
        fillColor != oldDelegate.fillColor ||
        insetBorderColor != oldDelegate.insetBorderColor ||
        edgeLightOffset != oldDelegate.edgeLightOffset ||
        edgeLightColor != oldDelegate.edgeLightColor ||
        ringColor != oldDelegate.ringColor ||
        ringWidth != oldDelegate.ringWidth ||
        innerShadows.length != oldDelegate.innerShadows.length;
  }
}

/// Static foreground painter for 1 px top specular edge light, 1 px bottom
/// inset shade, and optional hairline perimeter border.
class V2EdgeLightPainter extends CustomPainter {
  /// Corner radius matching the surface clip.
  final double radius;

  /// 1 px top specular highlight colour.
  final Color? topHighlight;

  /// 1 px bottom inset shade colour.
  final Color? bottomShade;

  /// Optional hairline perimeter border colour.
  final Color? borderColor;

  /// Perimeter border stroke width.
  final double borderWidth;

  /// Creates a [V2EdgeLightPainter].
  const V2EdgeLightPainter({
    required this.radius,
    this.topHighlight,
    this.bottomShade,
    this.borderColor,
    this.borderWidth = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    if (borderColor != null && borderWidth > 0 && borderColor!.a > 0) {
      canvas.drawRRect(
        rrect.deflate(borderWidth * 0.5),
        Paint()
          ..color = borderColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );
    }

    canvas.save();
    canvas.clipRRect(rrect);

    if (topHighlight != null && topHighlight!.a > 0) {
      final topCrescent = Path.combine(
        PathOperation.difference,
        Path()..addRRect(rrect),
        Path()..addRRect(rrect.shift(const Offset(0.0, 1.0))),
      );
      canvas.drawPath(topCrescent, Paint()..color = topHighlight!);
    }

    if (bottomShade != null && bottomShade!.a > 0) {
      final bottomCrescent = Path.combine(
        PathOperation.difference,
        Path()..addRRect(rrect),
        Path()..addRRect(rrect.shift(const Offset(0.0, -1.0))),
      );
      canvas.drawPath(bottomCrescent, Paint()..color = bottomShade!);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant V2EdgeLightPainter oldDelegate) {
    return radius != oldDelegate.radius ||
        topHighlight != oldDelegate.topHighlight ||
        bottomShade != oldDelegate.bottomShade ||
        borderColor != oldDelegate.borderColor ||
        borderWidth != oldDelegate.borderWidth;
  }
}
