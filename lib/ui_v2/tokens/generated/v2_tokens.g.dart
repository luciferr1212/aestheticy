// GENERATED CODE - DO NOT MODIFY BY HAND.
// Source: docs/design/aestheticy-tokens.json
// Generator: tool/gen_tokens.dart

import 'dart:ui' show Brightness;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Raw OKLCH tuple parsed from the token source.
class V2OklchSpec {
  final double l;
  final double c;
  final double h;
  const V2OklchSpec(this.l, this.c, this.h);
}

/// Complete colour role set shared by all UI v2 themes.
class V2ColorRoles {
  final Brightness brightness;
  final Color well;
  final Color ground;
  final Color surface1;
  final Color surface2;
  final Color surface3;
  final Color borderSubtle;
  final Color borderDefault;
  final Color borderStrong;
  final Color borderInsetDark;
  final Color borderInsetLight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color textOnAccent;
  final Color accent;
  final Color accentHover;
  final Color accentPressed;
  final Color accentSubtle;
  final Color accentText;
  final Color stateHover;
  final Color statePressed;
  final Color stateSelected;
  final Color stateFocusRing;
  final Color stateScrim;
  final Color danger;
  final Color success;
  final Color warning;
  final Color shadowColor;
  final double shadowAlphaMultiplier;

  const V2ColorRoles({
    required this.brightness,
    required this.well,
    required this.ground,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.borderSubtle,
    required this.borderDefault,
    required this.borderStrong,
    required this.borderInsetDark,
    required this.borderInsetLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.textOnAccent,
    required this.accent,
    required this.accentHover,
    required this.accentPressed,
    required this.accentSubtle,
    required this.accentText,
    required this.stateHover,
    required this.statePressed,
    required this.stateSelected,
    required this.stateFocusRing,
    required this.stateScrim,
    required this.danger,
    required this.success,
    required this.warning,
    required this.shadowColor,
    required this.shadowAlphaMultiplier,
  });
}

/// Type scale entry from tokens.
class V2TypeSpec {
  final double size;
  final double lineHeight;
  final FontWeight weight;
  final double trackingEm;
  final bool uppercaseEnOnly;
  const V2TypeSpec({
    required this.size,
    required this.lineHeight,
    required this.weight,
    required this.trackingEm,
    this.uppercaseEnOnly = false,
  });
}

/// Elevation level containing static shadows and optional inset edge highlights.
class V2ElevationLevel {
  final List<BoxShadow> shadows;
  final Color? insetTop;
  final Color? insetBottom;
  const V2ElevationLevel({
    required this.shadows,
    this.insetTop,
    this.insetBottom,
  });
}

/// Recessed well elevation specification.
class V2WellSpec {
  final Color fill;
  final List<BoxShadow> innerShadows;
  final Offset edgeLightOffset;
  final Color edgeLightColor;
  const V2WellSpec({
    required this.fill,
    required this.innerShadows,
    required this.edgeLightOffset,
    required this.edgeLightColor,
  });
}

/// Adaptive player-bar glass opacity and brightness bounds.
class V2GlassAdaptiveSpec {
  final double alphaMin;
  final double alphaMax;
  final double backdropBrightnessMax;
  final double backdropBrightnessMin;
  const V2GlassAdaptiveSpec({
    required this.alphaMin,
    required this.alphaMax,
    required this.backdropBrightnessMax,
    required this.backdropBrightnessMin,
  });
}

/// Glass surface specification for a quality tier or light theme.
class V2GlassSpec {
  final Color fill;
  final double blur;
  final double saturate;
  final double backdropBrightness;
  final Color? border;
  final Color? specularTop;
  final Color? insetBottom;
  final V2GlassAdaptiveSpec? adaptive;
  const V2GlassSpec({
    required this.fill,
    required this.blur,
    this.saturate = 1.0,
    this.backdropBrightness = 1.0,
    this.border,
    this.specularTop,
    this.insetBottom,
    this.adaptive,
  });
}

/// Critically damped spring specification from tokens.
class V2SpringSpec {
  final double stiffness;
  final double damping;
  final double mass;
  const V2SpringSpec({
    required this.stiffness,
    required this.damping,
    required this.mass,
  });
}

/// Focus inner-shadow specification.
class V2FocusShadowSpec {
  final double x;
  final double y;
  final double blur;
  final double spread;
  final bool inset;
  final Color color;
  const V2FocusShadowSpec({
    this.x = 0,
    this.y = 0,
    this.blur = 0,
    this.spread = 0,
    this.inset = false,
    required this.color,
  });
}

/// Colour primitives from `color.primitive`.
abstract final class V2ColorPrimitives {
  static const Color n0 = Color(0xFF0F0B09);
  static const Color n1 = Color(0xFF191512);
  static const Color n2 = Color(0xFF221D19);
  static const Color n3 = Color(0xFF2A2521);
  static const Color n4 = Color(0xFF352F2A);
  static const Color n5 = Color(0xFF453E39);
  static const Color n6 = Color(0xFF605954);
  static const Color n7 = Color(0xFFA19A94);
  static const Color n8 = Color(0xFFB7B0A9);
  static const Color n9 = Color(0xFFDCD6D1);
  static const Color n10 = Color(0xFFF4EFEB);
  static const List<double> neutralLightness = [0.155, 0.2, 0.235, 0.27, 0.31, 0.37, 0.47, 0.69, 0.76, 0.88, 0.955];
  static const Color sand300 = Color(0xFFF6E6C7);
  static const Color sand400 = Color(0xFFF0DCB1);
  static const Color sand500 = Color(0xFFE5CEA1);
  static const Color sand600 = Color(0xFFD1BB8E);
  static const Color sand700 = Color(0xFFBAA176);
  static const Color ink = Color(0xFF1C140C);
  static const Color danger = Color(0xFFE47C75);
  static const Color success = Color(0xFF88CA95);
  static const Color warning = Color(0xFFF2B772);
}

/// Static colour role sets for Default, Dark, and Light themes.
abstract final class V2StaticThemes {
  static const V2ColorRoles defaultTheme = V2ColorRoles(
    brightness: Brightness.dark,
    well: Color(0xFF0F0B09),
    ground: Color(0xFF191512),
    surface1: Color(0xFF221D19),
    surface2: Color(0xFF2A2521),
    surface3: Color(0xFF352F2A),
    borderSubtle: Color(0x0FFFFFFF),
    borderDefault: Color(0x1AFFFFFF),
    borderStrong: Color(0x2EFFFFFF),
    borderInsetDark: Color(0x73000000),
    borderInsetLight: Color(0x0FFFFFFF),
    textPrimary: Color(0xFFF4EFEB),
    textSecondary: Color(0xFFB7B0A9),
    textTertiary: Color(0xFFA19A94),
    textDisabled: Color(0xFF605954),
    textOnAccent: Color(0xFF1C140C),
    accent: Color(0xFFE5CEA1),
    accentHover: Color(0xFFF0DCB1),
    accentPressed: Color(0xFFD1BB8E),
    accentSubtle: Color(0x24E5CEA1),
    accentText: Color(0xFFE5CEA1),
    stateHover: Color(0x0FFFFFFF),
    statePressed: Color(0x1AFFFFFF),
    stateSelected: Color(0x17FFFFFF),
    stateFocusRing: Color(0xFFE5CEA1),
    stateScrim: Color(0x8C000000),
    danger: Color(0xFFE47C75),
    success: Color(0xFF88CA95),
    warning: Color(0xFFF2B772),
    shadowColor: Color(0xFF000000),
    shadowAlphaMultiplier: 1.0,
  );
  static const V2ColorRoles darkTheme = V2ColorRoles(
    brightness: Brightness.dark,
    well: Color(0xFF0B0C0D),
    ground: Color(0xFF151617),
    surface1: Color(0xFF1D1E1F),
    surface2: Color(0xFF252627),
    surface3: Color(0xFF303031),
    borderSubtle: Color(0x0FFFFFFF),
    borderDefault: Color(0x1AFFFFFF),
    borderStrong: Color(0x2EFFFFFF),
    borderInsetDark: Color(0x73000000),
    borderInsetLight: Color(0x0FFFFFFF),
    textPrimary: Color(0xFFEFF0F1),
    textSecondary: Color(0xFFB0B1B3),
    textTertiary: Color(0xFF9B9B9D),
    textDisabled: Color(0xFF5A5A5C),
    textOnAccent: Color(0xFF1C140C),
    accent: Color(0xFFE5CEA1),
    accentHover: Color(0xFFF0DCB1),
    accentPressed: Color(0xFFD1BB8E),
    accentSubtle: Color(0x24E5CEA1),
    accentText: Color(0xFFE5CEA1),
    stateHover: Color(0x0FFFFFFF),
    statePressed: Color(0x1AFFFFFF),
    stateSelected: Color(0x17FFFFFF),
    stateFocusRing: Color(0xFFE5CEA1),
    stateScrim: Color(0x8C000000),
    danger: Color(0xFFE47C75),
    success: Color(0xFF88CA95),
    warning: Color(0xFFF2B772),
    shadowColor: Color(0xFF000000),
    shadowAlphaMultiplier: 1.0,
  );
  static const V2ColorRoles lightTheme = V2ColorRoles(
    brightness: Brightness.light,
    well: Color(0xFFECE9E4),
    ground: Color(0xFFF6F3EF),
    surface1: Color(0xFFFCFAF6),
    surface2: Color(0xFFFFFFFF),
    surface3: Color(0xFFECE9E4),
    borderSubtle: Color(0x141E1A16),
    borderDefault: Color(0x1F1E1A16),
    borderStrong: Color(0x331E1A16),
    borderInsetDark: Color(0x141E1A16),
    borderInsetLight: Color(0xB3FFFFFF),
    textPrimary: Color(0xFF1E1A16),
    textSecondary: Color(0xFF524C46),
    textTertiary: Color(0xFF68625C),
    textDisabled: Color(0xFFA8A29A),
    textOnAccent: Color(0xFFFCFAF6),
    accent: Color(0xFF845922),
    accentHover: Color(0xFF6F4916),
    accentPressed: Color(0xFF5E3C10),
    accentSubtle: Color(0x1F845922),
    accentText: Color(0xFF845922),
    stateHover: Color(0x0D1E1A16),
    statePressed: Color(0x171E1A16),
    stateSelected: Color(0x121E1A16),
    stateFocusRing: Color(0xFF845922),
    stateScrim: Color(0x661E1A16),
    danger: Color(0xFFE47C75),
    success: Color(0xFF88CA95),
    warning: Color(0xFFF2B772),
    shadowColor: Color(0xFF3C2814),
    shadowAlphaMultiplier: 0.38,
  );
}

/// Dynamic theme derivation constants from `themes.song` and `themes.vivid`.
abstract final class V2DynamicThemeTokens {
  static const double minCoverChroma = 0.03;
  static const double surfaceChromaFloorFactor = 0.55;
  static const double surfaceChromaRampFactor = 0.45;
  static const int songUpdateMs = 1000;
  static const double songSurfaceChromaBase = 0.012;
  static const double songAccent400L = 0.9;
  static const double songAccent400C = 0.05;
  static const double songAccent500L = 0.86;
  static const double songAccent500C = 0.05;
  static const double songAccent600L = 0.78;
  static const double songAccent600C = 0.046;
  static const double songInkL = 0.2;
  static const double songInkC = 0.03;
  static const double songSampleTealHue = 205.3;
  static const Color songSampleTealN1 = Color(0xFF121717);
  static const Color songSampleTealN2 = Color(0xFF1A1F20);
  static const Color songSampleTealAccent500 = Color(0xFFABDBE1);
  static const double vividSurfaceChromaBase = 0.03;
  static const double vividAccent400L = 0.9;
  static const double vividAccent400C = 0.07;
  static const double vividAccent500L = 0.86;
  static const double vividAccent500C = 0.07;
  static const double vividAccent600L = 0.78;
  static const double vividAccent600C = 0.064;
  static const int vividAmbientBlobs = 3;
  static const List<double> vividAmbientOpacity = [0.2, 0.3];
  static const List<double> vividAmbientBlurPx = [110.0, 120.0];
  static const List<int> vividAmbientLoopSeconds = [60, 74, 88];
  static const List<V2OklchSpec> vividAmbientColorOffsets = [V2OklchSpec(0.62, 0.12, 0.0), V2OklchSpec(0.58, 0.13, 70.0), V2OklchSpec(0.55, 0.11, 140.0)];
  static const Color vividSampleTealN1 = Color(0xFF0B181A);
  static const Color vividSampleTealN2 = Color(0xFF122123);
  static const Color vividSampleTealAccent500 = Color(0xFF9ADFE7);
}

/// Font families and Arabic adjustments from `font`.
abstract final class V2FontTokens {
  static const String familyEn = 'Manrope';
  static const String familyAr = 'IBM Plex Sans Arabic';
  static const String familyMono = 'JetBrains Mono';
  static const double arabicSizeDelta = 1.0;
  static const double arabicLineHeightMultiplier = 1.12;
  static const double arabicTrackingEm = 0.0;
  static const bool arabicUppercase = false;
}

/// Type scale tokens from `font.scale`.
abstract final class V2TypeScale {
  static const V2TypeSpec overline = V2TypeSpec(size: 11.0, lineHeight: 16.0, weight: FontWeight.w700, trackingEm: 0.12, uppercaseEnOnly: true);
  static const V2TypeSpec caption = V2TypeSpec(size: 11.0, lineHeight: 16.0, weight: FontWeight.w600, trackingEm: 0.01);
  static const V2TypeSpec bodyS = V2TypeSpec(size: 12.0, lineHeight: 16.0, weight: FontWeight.w500, trackingEm: 0.0);
  static const V2TypeSpec body = V2TypeSpec(size: 13.0, lineHeight: 20.0, weight: FontWeight.w500, trackingEm: 0.0);
  static const V2TypeSpec bodyL = V2TypeSpec(size: 14.0, lineHeight: 20.0, weight: FontWeight.w500, trackingEm: 0.0);
  static const V2TypeSpec titleS = V2TypeSpec(size: 14.0, lineHeight: 20.0, weight: FontWeight.w700, trackingEm: 0.0);
  static const V2TypeSpec title = V2TypeSpec(size: 16.0, lineHeight: 24.0, weight: FontWeight.w700, trackingEm: -0.005);
  static const V2TypeSpec headline = V2TypeSpec(size: 20.0, lineHeight: 28.0, weight: FontWeight.w700, trackingEm: -0.01);
  static const V2TypeSpec displayS = V2TypeSpec(size: 28.0, lineHeight: 34.0, weight: FontWeight.w800, trackingEm: -0.015);
  static const V2TypeSpec display = V2TypeSpec(size: 40.0, lineHeight: 48.0, weight: FontWeight.w800, trackingEm: -0.025);
  static const V2TypeSpec displayXL = V2TypeSpec(size: 56.0, lineHeight: 62.0, weight: FontWeight.w800, trackingEm: -0.03);
}

/// Spacing tokens (4 px grid) from `space`.
abstract final class V2Space {
  static const double s0 = 0.0;
  static const double s1 = 4.0;
  static const double s2 = 8.0;
  static const double s3 = 12.0;
  static const double s4 = 16.0;
  static const double s5 = 20.0;
  static const double s6 = 24.0;
  static const double s8 = 32.0;
  static const double s10 = 40.0;
  static const double s12 = 48.0;
  static const double s16 = 64.0;
}

/// Desktop layout dimensions from `layout`.
abstract final class V2Layout {
  static const double gutter = 24.0;
  static const double titleBarHeight = 44.0;
  static const double contentTop = 52.0;
  static const double gridMinCardWidth = 150.0;
  static const int gridColumnsMin = 3;
  static const int gridColumnsMax = 6;
  static const double gridColumnsGap = 20.0;
  static const double captionButtonWidth = 46.0;
  static const double sidebarWidth = 240.0;
  static const double sidebarCollapsed = 72.0;
  static const double sidebarCollapsedItemWidth = 48.0;
  static const double sidebarCollapsedItemHeight = 40.0;
  static const double sidebarCollapsedItemRadius = 10.0;
  static const double sidebarCollapsedPanelPaddingV = 16.0;
  static const double sidebarCollapsedPanelPaddingH = 12.0;
  static const double sidebarCollapsedPanelRadius = 22.0;
  static const double sidebarCollapsedMainLeft = 120.0;
  static const double sidebarCollapsedMainWidth = 1296.0;
  static const double playerBarHeight = 84.0;
  static const double dockedPanelWidth = 360.0;
  static const double windowMinWidth = 1100.0;
  static const double windowMinHeight = 700.0;
  static const double contentMaxWidth = 1280.0;
  static const double controlHeightSm = 28.0;
  static const double controlHeightMd = 32.0;
  static const double controlHeightLg = 40.0;
  static const double controlHeightXl = 48.0;
  static const double minHitTarget = 32.0;
}

/// Corner radius tokens from `radius`.
abstract final class V2Radius {
  static const double control = 8.0;
  static const double controlLarge = 10.0;
  static const double xs = 6.0;
  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 20.0;
  static const double xl = 28.0;
  static const double full = 9999.0;
  static const double coverGrid = 12.0;
}

/// Static elevation tokens from `elevation` (dark base + light variant).
abstract final class V2Elevation {
  static const V2ElevationLevel e0 = V2ElevationLevel(shadows: [], insetTop: null, insetBottom: null);
  static const V2ElevationLevel e1 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 1.0), blurRadius: 1.0, spreadRadius: 0.0, color: Color(0x73000000)), BoxShadow(offset: Offset(0.0, 4.0), blurRadius: 10.0, spreadRadius: 0.0, color: Color(0x38000000)), BoxShadow(offset: Offset(0.0, 12.0), blurRadius: 28.0, spreadRadius: 0.0, color: Color(0x47000000))], insetTop: Color(0x0FFFFFFF), insetBottom: Color(0x59000000));
  static const V2ElevationLevel e2 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 1.0), blurRadius: 1.0, spreadRadius: 0.0, color: Color(0x80000000)), BoxShadow(offset: Offset(0.0, 6.0), blurRadius: 12.0, spreadRadius: 0.0, color: Color(0x47000000)), BoxShadow(offset: Offset(0.0, 24.0), blurRadius: 56.0, spreadRadius: 0.0, color: Color(0x6B000000))], insetTop: Color(0x14FFFFFF), insetBottom: Color(0x73000000));
  static const V2ElevationLevel e3 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 2.0), blurRadius: 4.0, spreadRadius: 0.0, color: Color(0x4D000000)), BoxShadow(offset: Offset(0.0, 24.0), blurRadius: 60.0, spreadRadius: 0.0, color: Color(0x73000000))], insetTop: null, insetBottom: null);
  static const V2ElevationLevel e4 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 2.0), blurRadius: 6.0, spreadRadius: 0.0, color: Color(0x59000000)), BoxShadow(offset: Offset(0.0, 16.0), blurRadius: 32.0, spreadRadius: 0.0, color: Color(0x66000000)), BoxShadow(offset: Offset(0.0, 40.0), blurRadius: 80.0, spreadRadius: 0.0, color: Color(0x73000000))], insetTop: null, insetBottom: null);
  static const V2ElevationLevel lightE0 = V2ElevationLevel(shadows: [], insetTop: null, insetBottom: null);
  static const V2ElevationLevel lightE1 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 1.0), blurRadius: 1.0, spreadRadius: 0.0, color: Color(0x2C3C2814)), BoxShadow(offset: Offset(0.0, 4.0), blurRadius: 10.0, spreadRadius: 0.0, color: Color(0x153C2814)), BoxShadow(offset: Offset(0.0, 12.0), blurRadius: 28.0, spreadRadius: 0.0, color: Color(0x1B3C2814))], insetTop: Color(0xB3FFFFFF), insetBottom: Color(0x141E1A16));
  static const V2ElevationLevel lightE2 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 1.0), blurRadius: 1.0, spreadRadius: 0.0, color: Color(0x303C2814)), BoxShadow(offset: Offset(0.0, 6.0), blurRadius: 12.0, spreadRadius: 0.0, color: Color(0x1B3C2814)), BoxShadow(offset: Offset(0.0, 24.0), blurRadius: 56.0, spreadRadius: 0.0, color: Color(0x293C2814))], insetTop: Color(0xB3FFFFFF), insetBottom: Color(0x141E1A16));
  static const V2ElevationLevel lightE3 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 2.0), blurRadius: 4.0, spreadRadius: 0.0, color: Color(0x1D3C2814)), BoxShadow(offset: Offset(0.0, 24.0), blurRadius: 60.0, spreadRadius: 0.0, color: Color(0x2C3C2814))], insetTop: null, insetBottom: null);
  static const V2ElevationLevel lightE4 = V2ElevationLevel(shadows: [BoxShadow(offset: Offset(0.0, 2.0), blurRadius: 6.0, spreadRadius: 0.0, color: Color(0x223C2814)), BoxShadow(offset: Offset(0.0, 16.0), blurRadius: 32.0, spreadRadius: 0.0, color: Color(0x273C2814)), BoxShadow(offset: Offset(0.0, 40.0), blurRadius: 80.0, spreadRadius: 0.0, color: Color(0x2C3C2814))], insetTop: null, insetBottom: null);
  static const V2WellSpec well = V2WellSpec(fill: Color(0xFF0F0B09), innerShadows: [BoxShadow(offset: Offset(0.0, 2.0), blurRadius: 8.0, spreadRadius: 0.0, color: Color(0x8C000000))], edgeLightOffset: Offset(0.0, 1.0), edgeLightColor: Color(0x0FFFFFFF));
  static const V2WellSpec lightWell = V2WellSpec(fill: Color(0xFFECE9E4), innerShadows: [BoxShadow(offset: Offset(0.0, 2.0), blurRadius: 8.0, spreadRadius: 0.0, color: Color(0x353C2814))], edgeLightOffset: Offset(0.0, 1.0), edgeLightColor: Color(0xB3FFFFFF));
}

/// Glass surface tokens from `glass`.
abstract final class V2GlassTokens {
  static const List<String> surfaces = ['sidebarOnlyInVividAndSong', 'playerBar', 'dialog', 'menu', 'dockedPanelHeaderOptional'];
  static const V2GlassAdaptiveSpec fullAdaptive = V2GlassAdaptiveSpec(alphaMin: 0.46, alphaMax: 0.7, backdropBrightnessMax: 0.72, backdropBrightnessMin: 0.58);
  static const V2GlassSpec full = V2GlassSpec(fill: Color(0x752A2521), blur: 30.0, saturate: 1.25, backdropBrightness: 0.72, border: Color(0x17FFFFFF), specularTop: Color(0x1FFFFFFF), insetBottom: Color(0x4D000000), adaptive: fullAdaptive);
  static const V2GlassSpec light = V2GlassSpec(fill: Color(0xA8FCFAF6), blur: 30.0, saturate: 1.25, backdropBrightness: 1.02, border: Color(0x1A1E1A16));
  static const V2GlassSpec off = V2GlassSpec(fill: Color(0xF02A2521), blur: 0.0);
}

/// Motion timing, easing, spring, and reduced-motion tokens from `motion`.
abstract final class V2MotionTokens {
  static const Duration microDuration = Duration(milliseconds: 140);
  static const Duration structuralDuration = Duration(milliseconds: 300);
  static const Duration atmosphericDuration = Duration(milliseconds: 900);
  static const Duration colorCrossfadeDuration = Duration(milliseconds: 1000);
  static const Duration coverTransitionDuration = Duration(milliseconds: 560);
  static const Cubic standardCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Cubic accelerateCurve = Cubic(0.3, 0.0, 0.8, 0.15);
  static const Cubic decelerateCurve = Cubic(0.0, 0.0, 0.0, 1.0);
  static const Cubic inOutCurve = Cubic(0.4, 0.0, 0.2, 1.0);
  static const V2SpringSpec structuralSpring = V2SpringSpec(stiffness: 400.0, damping: 40.0, mass: 1.0);
  static const V2SpringSpec gentleSpring = V2SpringSpec(stiffness: 220.0, damping: 29.7, mass: 1.0);
  static const double pressScale = 0.98;
  static const Duration pressDuration = Duration(milliseconds: 140);
  static const double focusScale = 0.985;
  static const List<V2FocusShadowSpec> focusInnerShadow = [V2FocusShadowSpec(x: 0.0, y: 2.0, blur: 4.0, spread: 0.0, inset: false, color: Color(0x61000000)), V2FocusShadowSpec(x: 0.0, y: 0.0, blur: 0.0, spread: 1.0, inset: true, color: Color(0x1FFFFFFF))];
  static const double hoverCoverLiftY = -2.0;
  static const Duration hoverDuration = Duration(milliseconds: 140);
  static const Duration reducedDuration = Duration(milliseconds: 140);
  static const bool reducedSpringsEnabled = false;
  static const bool reducedAtmosphericStatic = true;
}

/// System UI overlay dimensions and timings from `systemUi`.
abstract final class V2SystemUi {
  static const double searchWidth = 680.0;
  static const double searchTop = 96.0;
  static const double searchRadius = 22.0;
  static const Color searchScrim = Color(0x850A0705);
  static const double searchRowHeight = 48.0;
  static const double searchInputHeight = 60.0;
  static const double searchFooterHeight = 44.0;
  static const double toastWidth = 380.0;
  static const double toastRadius = 16.0;
  static const String toastPosition = 'bottom-centre';
  static const double toastBottom = 112.0;
  static const int toastAutoDismissInfoMs = 5000;
  static const int toastAutoDismissSuccessMs = 5000;
  static const int? toastAutoDismissErrorMs = null;
  static const double dialogWidth = 420.0;
  static const double dialogRadius = 22.0;
  static const double contextMenuMinWidth = 220.0;
  static const double contextMenuItemHeight = 32.0;
  static const double contextMenuRadius = 12.0;
  static const int tooltipDelayMs = 600;
  static const double tooltipHeight = 28.0;
  static const double tooltipRadius = 8.0;
}

/// Z-index layering constants from `z`.
abstract final class V2Z {
  static const int base = 0;
  static const int content = 1;
  static const int stickyHeader = 10;
  static const int glass = 20;
  static const int dockedPanel = 30;
  static const int menu = 40;
  static const int dialog = 50;
  static const int tooltip = 60;
  static const int toast = 70;
}
