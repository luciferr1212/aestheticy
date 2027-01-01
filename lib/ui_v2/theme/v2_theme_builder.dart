import 'package:flutter/material.dart';

import '../tokens/dynamic_themes.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_theme_extension.dart';
import 'v2_theme_id.dart';

/// Maps `AppSettings.textScale` ('small', 'normal', 'large') to a multiplier.
double v2TextScaleFactor(String textScale) {
  return switch (textScale) {
    'small' => 0.92,
    'large' => 1.10,
    _ => 1.0,
  };
}

/// Builds a complete Material 3 [ThemeData] with [V2ThemeTokens] attached.
///
/// * Font family defaults to `Manrope` for English and `IBM Plex Sans Arabic`
///   for Arabic when [uiFont] is `'system'` or empty; any other [uiFont] value
///   overrides the primary family.
/// * Arabic typography applies `font.arabicAdjust` (`+1` size, `×1.12` line
///   height, zero tracking, no uppercase).
/// * Tabular numerals (`tnum`) are enabled on every text style.
/// * Interactive controls use the desktop arrow cursor (`SystemMouseCursors.basic`).
ThemeData buildV2Theme({
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
  String textScale = 'normal',
  String uiFont = 'system',
  double? hue,
}) {
  final isArabic = language == 'ar';
  final scale = v2TextScaleFactor(textScale);

  final defaultFamily = isArabic ? V2FontTokens.familyAr : V2FontTokens.familyEn;
  final isSystemFont = uiFont.isEmpty || uiFont == 'system';
  final effectiveFamily = isSystemFont ? defaultFamily : uiFont;
  final fallbackFamilies = <String>[
    if (!isSystemFont) defaultFamily,
    isArabic ? V2FontTokens.familyEn : V2FontTokens.familyAr,
    'Segoe UI Variable',
    'Segoe UI',
    'Tahoma',
    'Arial',
  ];

  final roles = _resolveRoles(themeId: themeId, hue: hue);
  final isLight = roles.brightness == Brightness.light;

  final typography = _buildTypography(
    roles: roles,
    fontFamily: effectiveFamily,
    fontFamilyFallback: fallbackFamilies,
    isArabic: isArabic,
    scale: scale,
  );

  final glassFull = isLight
      ? V2GlassTokens.lightTheme
      : V2GlassSpec(
          fill: roles.surface2.withValues(alpha: V2GlassTokens.full.fill.a),
          blur: V2GlassTokens.full.blur,
          saturate: V2GlassTokens.full.saturate,
          backdropBrightness: V2GlassTokens.full.backdropBrightness,
          border: V2GlassTokens.full.border,
          specularTop: V2GlassTokens.full.specularTop,
          insetBottom: V2GlassTokens.full.insetBottom,
          adaptive: V2GlassTokens.full.adaptive,
        );

  final glassQualityLight = V2GlassSpec(
    fill: roles.surface2.withValues(alpha: V2GlassTokens.qualityLight.fill.a),
    blur: V2GlassTokens.qualityLight.blur,
  );

  final glassOff = V2GlassSpec(
    fill: roles.surface2.withValues(alpha: V2GlassTokens.off.fill.a),
    blur: V2GlassTokens.off.blur,
  );

  V2GlassTierSpec resolveTier(V2GlassTierSpec darkTier) {
    if (!isLight) return darkTier;
    return V2GlassTierSpec(
      alpha: darkTier.alpha,
      border: V2GlassTokens.lightTheme.border ?? roles.borderDefault,
      specularTop: roles.borderInsetLight,
    );
  }

  final tokens = V2ThemeTokens(
    themeId: themeId,
    brightness: roles.brightness,
    well: roles.well,
    ground: roles.ground,
    surface1: roles.surface1,
    surface2: roles.surface2,
    surface3: roles.surface3,
    borderSubtle: roles.borderSubtle,
    borderDefault: roles.borderDefault,
    borderStrong: roles.borderStrong,
    borderInsetDark: roles.borderInsetDark,
    borderInsetLight: roles.borderInsetLight,
    textPrimary: roles.textPrimary,
    textSecondary: roles.textSecondary,
    textTertiary: roles.textTertiary,
    textDisabled: roles.textDisabled,
    textOnAccent: roles.textOnAccent,
    iconInactive: roles.iconInactive,
    badgeNeutralText: roles.badgeNeutralText,
    badgeNeutralFill: roles.badgeNeutralFill,
    badgeNeutralRing: roles.badgeNeutralRing,
    badgeCoverScrim: roles.badgeCoverScrim,
    accent: roles.accent,
    accentHover: roles.accentHover,
    accentPressed: roles.accentPressed,
    accentSubtle: roles.accentSubtle,
    accentText: roles.accentText,
    tintNowPlayingRow: roles.tintNowPlayingRow,
    tintSelectedRow: roles.tintSelectedRow,
    tintSelectedRowRing: roles.tintSelectedRowRing,
    tintSelectedRowMulti: roles.tintSelectedRowMulti,
    tintNavItemActive: roles.tintNavItemActive,
    tintSettingsTabActive: roles.tintSettingsTabActive,
    tintStopAfterFill: roles.tintStopAfterFill,
    tintStopAfterRing: roles.tintStopAfterRing,
    tintChipSelectedFill: roles.tintChipSelectedFill,
    tintChipSelectedRing: roles.tintChipSelectedRing,
    tintChipSelectedFilterFill: roles.tintChipSelectedFilterFill,
    tintChipSelectedFilterRing: roles.tintChipSelectedFilterRing,
    tintChipPressedFill: roles.tintChipPressedFill,
    tintChipPressedRing: roles.tintChipPressedRing,
    stateHover: roles.stateHover,
    statePressed: roles.statePressed,
    stateSelected: roles.stateSelected,
    stateFocusRing: roles.stateFocusRing,
    stateScrim: roles.stateScrim,
    danger: roles.danger,
    dangerSubtleFill: roles.dangerSubtleFill,
    dangerTileFill: roles.dangerTileFill,
    dangerInlineFill: roles.dangerInlineFill,
    dangerBorder: roles.dangerBorder,
    dangerClosePressed: roles.dangerClosePressed,
    success: roles.success,
    successFill: roles.successFill,
    successRing: roles.successRing,
    warning: roles.warning,
    warningFill: roles.warningFill,
    warningRing: roles.warningRing,
    skeletonBase: roles.skeletonBase,
    skeletonHighlight: roles.skeletonHighlight,
    skeletonReducedStatic: roles.skeletonReducedStatic,
    progressTrack: roles.progressTrack,
    sliderTrackFill: roles.sliderTrackFill,
    sliderVolumeTrackFill: roles.sliderVolumeTrackFill,
    checkboxUncheckedRing: roles.checkboxUncheckedRing,
    switchOffRing: roles.switchOffRing,
    switchOffThumb: roles.switchOffThumb,
    elevation0: isLight ? V2Elevation.lightE0 : V2Elevation.e0,
    elevation1: isLight ? V2Elevation.lightE1 : V2Elevation.e1,
    elevation2: isLight ? V2Elevation.lightE2 : V2Elevation.e2,
    elevation3: isLight ? V2Elevation.lightE3 : V2Elevation.e3,
    elevation4: isLight ? V2Elevation.lightE4 : V2Elevation.e4,
    wellElevation: isLight
        ? V2Elevation.lightWell
        : V2WellSpec(
            fill: roles.well,
            innerShadows: V2Elevation.well.innerShadows,
            edgeLightOffset: V2Elevation.well.edgeLightOffset,
            edgeLightColor: V2Elevation.well.edgeLightColor,
          ),
    glassFull: glassFull,
    glassQualityLight: glassQualityLight,
    glassOff: glassOff,
    glassTierSoft: resolveTier(V2GlassTokens.tierSoft),
    glassTierFloating: resolveTier(V2GlassTokens.tierFloating),
    glassTierSheet: resolveTier(V2GlassTokens.tierSheet),
    durationMicro: V2MotionTokens.microDuration,
    durationStructural: V2MotionTokens.structuralDuration,
    durationAtmospheric: V2MotionTokens.atmosphericDuration,
    durationColorCrossfade: V2MotionTokens.colorCrossfadeDuration,
    durationCoverTransition: V2MotionTokens.coverTransitionDuration,
    durationReduced: V2MotionTokens.reducedDuration,
    curveStandard: V2MotionTokens.standardCurve,
    curveAccelerate: V2MotionTokens.accelerateCurve,
    curveDecelerate: V2MotionTokens.decelerateCurve,
    curveInOut: V2MotionTokens.inOutCurve,
    springStructural: V2MotionTokens.structuralSpring,
    springGentle: V2MotionTokens.gentleSpring,
    pressScale: V2MotionTokens.pressScale,
    focusScale: V2MotionTokens.focusScale,
    hoverCoverLiftY: V2MotionTokens.hoverCoverLiftY,
    typography: typography,
    ambientColors:
        themeId == V2ThemeId.vivid ? buildVividAmbientColors(hue: hue) : const [],
  );

  final colorScheme = ColorScheme(
    brightness: roles.brightness,
    primary: roles.accent,
    onPrimary: roles.textOnAccent,
    primaryContainer: roles.accentSubtle,
    onPrimaryContainer: roles.textPrimary,
    secondary: roles.accentHover,
    onSecondary: roles.textOnAccent,
    error: roles.danger,
    onError: roles.textOnAccent,
    surface: roles.surface1,
    onSurface: roles.textPrimary,
    surfaceContainerLowest: roles.well,
    surfaceContainerLow: roles.ground,
    surfaceContainer: roles.surface1,
    surfaceContainerHigh: roles.surface2,
    surfaceContainerHighest: roles.surface3,
    onSurfaceVariant: roles.textSecondary,
    outline: roles.borderDefault,
    outlineVariant: roles.borderSubtle,
    scrim: roles.stateScrim,
  );

  const arrowCursor =
      WidgetStatePropertyAll<MouseCursor>(SystemMouseCursors.basic);
  const arrowButtonStyle = ButtonStyle(mouseCursor: arrowCursor);

  return ThemeData(
    useMaterial3: true,
    brightness: roles.brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: roles.ground,
    splashFactory: NoSplash.splashFactory,
    hoverColor: roles.stateHover,
    highlightColor: roles.statePressed,
    focusColor: roles.stateHover,
    fontFamily: effectiveFamily,
    fontFamilyFallback: fallbackFamilies,
    textTheme: TextTheme(
      displayLarge: typography.displayXL,
      displayMedium: typography.display,
      displaySmall: typography.displayS,
      headlineMedium: typography.headline,
      titleLarge: typography.title,
      titleMedium: typography.titleS,
      bodyLarge: typography.bodyL,
      bodyMedium: typography.body,
      bodySmall: typography.bodyS,
      labelLarge: typography.titleS,
      labelMedium: typography.caption,
      labelSmall: typography.overline,
    ),
    textButtonTheme: const TextButtonThemeData(style: arrowButtonStyle),
    elevatedButtonTheme: const ElevatedButtonThemeData(style: arrowButtonStyle),
    outlinedButtonTheme: const OutlinedButtonThemeData(style: arrowButtonStyle),
    filledButtonTheme: const FilledButtonThemeData(style: arrowButtonStyle),
    iconButtonTheme: const IconButtonThemeData(style: arrowButtonStyle),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: arrowButtonStyle,
    ),
    menuButtonTheme: const MenuButtonThemeData(style: arrowButtonStyle),
    popupMenuTheme: const PopupMenuThemeData(mouseCursor: arrowCursor),
    switchTheme: const SwitchThemeData(mouseCursor: arrowCursor),
    checkboxTheme: const CheckboxThemeData(mouseCursor: arrowCursor),
    radioTheme: const RadioThemeData(mouseCursor: arrowCursor),
    sliderTheme: const SliderThemeData(mouseCursor: arrowCursor),
    listTileTheme: const ListTileThemeData(mouseCursor: arrowCursor),
    tabBarTheme: const TabBarThemeData(mouseCursor: arrowCursor),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: V2SystemUi.tooltipDelayMs),
      decoration: BoxDecoration(
        color: roles.surface2,
        borderRadius: BorderRadius.circular(V2SystemUi.tooltipRadius),
        border: Border.all(color: roles.borderDefault),
        boxShadow: tokens.elevation4.shadows,
      ),
      textStyle: typography.bodyS.copyWith(color: roles.textPrimary),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.resolveWith<double>(
        (states) => states.contains(WidgetState.hovered) ? 10.0 : 8.0,
      ),
      radius: const Radius.circular(V2Radius.full),
      thumbColor: WidgetStatePropertyAll<Color>(roles.borderStrong),
    ),
    extensions: <ThemeExtension<dynamic>>[tokens],
  );
}

V2ColorRoles _resolveRoles({
  required V2ThemeId themeId,
  required double? hue,
}) {
  return switch (themeId) {
    V2ThemeId.defaultTheme => V2StaticThemes.defaultTheme,
    V2ThemeId.dark => V2StaticThemes.darkTheme,
    V2ThemeId.light => V2StaticThemes.lightTheme,
    V2ThemeId.song => buildSongThemeRoles(hue: hue),
    V2ThemeId.vivid => buildVividThemeRoles(hue: hue),
  };
}

V2ResolvedTypography _buildTypography({
  required V2ColorRoles roles,
  required String fontFamily,
  required List<String> fontFamilyFallback,
  required bool isArabic,
  required double scale,
}) {
  TextStyle resolve(V2TypeSpec spec, Color color) {
    final baseSize =
        isArabic ? spec.size + V2FontTokens.arabicSizeDelta : spec.size;
    final baseLine = isArabic
        ? spec.lineHeight * V2FontTokens.arabicLineHeightMultiplier
        : spec.lineHeight;
    final fontSize = baseSize * scale;
    final trackingEm =
        isArabic ? V2FontTokens.arabicTrackingEm : spec.trackingEm;
    final weight = isArabic && spec.weight == FontWeight.w800
        ? FontWeight.w700
        : spec.weight;

    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: fontSize,
      height: baseLine / baseSize,
      fontWeight: weight,
      letterSpacing: trackingEm * fontSize,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: color,
    );
  }

  return V2ResolvedTypography(
    overline: resolve(V2TypeScale.overline, roles.textTertiary),
    caption: resolve(V2TypeScale.caption, roles.textSecondary),
    bodyS: resolve(V2TypeScale.bodyS, roles.textSecondary),
    body: resolve(V2TypeScale.body, roles.textPrimary),
    bodyL: resolve(V2TypeScale.bodyL, roles.textPrimary),
    titleS: resolve(V2TypeScale.titleS, roles.textPrimary),
    title: resolve(V2TypeScale.title, roles.textPrimary),
    headline: resolve(V2TypeScale.headline, roles.textPrimary),
    displayS: resolve(V2TypeScale.displayS, roles.textPrimary),
    display: resolve(V2TypeScale.display, roles.textPrimary),
    displayXL: resolve(V2TypeScale.displayXL, roles.textPrimary),
    uppercaseOverline: !isArabic || V2FontTokens.arabicUppercase,
  );
}
