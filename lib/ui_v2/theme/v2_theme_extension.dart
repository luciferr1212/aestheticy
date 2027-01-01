import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../tokens/generated/v2_tokens.g.dart';
import 'v2_theme_id.dart';

/// Resolved type styles for all UI v2 typography scale roles.
class V2ResolvedTypography {
  final TextStyle overline;
  final TextStyle caption;
  final TextStyle bodyS;
  final TextStyle body;
  final TextStyle bodyL;
  final TextStyle titleS;
  final TextStyle title;
  final TextStyle headline;
  final TextStyle displayS;
  final TextStyle display;
  final TextStyle displayXL;
  final bool uppercaseOverline;

  const V2ResolvedTypography({
    required this.overline,
    required this.caption,
    required this.bodyS,
    required this.body,
    required this.bodyL,
    required this.titleS,
    required this.title,
    required this.headline,
    required this.displayS,
    required this.display,
    required this.displayXL,
    required this.uppercaseOverline,
  });

  static V2ResolvedTypography lerp(
    V2ResolvedTypography a,
    V2ResolvedTypography b,
    double t,
  ) {
    return V2ResolvedTypography(
      overline: TextStyle.lerp(a.overline, b.overline, t)!,
      caption: TextStyle.lerp(a.caption, b.caption, t)!,
      bodyS: TextStyle.lerp(a.bodyS, b.bodyS, t)!,
      body: TextStyle.lerp(a.body, b.body, t)!,
      bodyL: TextStyle.lerp(a.bodyL, b.bodyL, t)!,
      titleS: TextStyle.lerp(a.titleS, b.titleS, t)!,
      title: TextStyle.lerp(a.title, b.title, t)!,
      headline: TextStyle.lerp(a.headline, b.headline, t)!,
      displayS: TextStyle.lerp(a.displayS, b.displayS, t)!,
      display: TextStyle.lerp(a.display, b.display, t)!,
      displayXL: TextStyle.lerp(a.displayXL, b.displayXL, t)!,
      uppercaseOverline: t < 0.5 ? a.uppercaseOverline : b.uppercaseOverline,
    );
  }
}

/// Complete UI v2 design token bundle exposed via `Theme.of(context).extension<V2ThemeTokens>()`.
class V2ThemeTokens extends ThemeExtension<V2ThemeTokens> {
  final V2ThemeId themeId;
  final Brightness brightness;

  // Surfaces
  final Color well;
  final Color ground;
  final Color surface1;
  final Color surface2;
  final Color surface3;

  // Borders
  final Color borderSubtle;
  final Color borderDefault;
  final Color borderStrong;
  final Color borderInsetDark;
  final Color borderInsetLight;

  // Text
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color textOnAccent;

  // Icons & badges
  final Color iconInactive;
  final Color badgeNeutralText;
  final Color badgeNeutralFill;
  final Color badgeNeutralRing;
  final Color badgeCoverScrim;

  // Accent
  final Color accent;
  final Color accentHover;
  final Color accentPressed;
  final Color accentSubtle;
  final Color accentText;

  // Accent tints & rings
  final Color tintNowPlayingRow;
  final Color tintSelectedRow;
  final Color tintSelectedRowRing;
  final Color tintSelectedRowMulti;
  final Color tintNavItemActive;
  final Color tintSettingsTabActive;
  final Color tintStopAfterFill;
  final Color tintStopAfterRing;
  final Color tintChipSelectedFill;
  final Color tintChipSelectedRing;
  final Color tintChipSelectedFilterFill;
  final Color tintChipSelectedFilterRing;
  final Color tintChipPressedFill;
  final Color tintChipPressedRing;

  // State overlays
  final Color stateHover;
  final Color statePressed;
  final Color stateSelected;
  final Color stateFocusRing;
  final Color stateScrim;

  // Status & danger roles
  final Color danger;
  final Color dangerSubtleFill;
  final Color dangerTileFill;
  final Color dangerInlineFill;
  final Color dangerBorder;

  /// derived
  final Color dangerClosePressed;
  final Color success;
  final Color successFill;
  final Color successRing;
  final Color warning;
  final Color warningFill;
  final Color warningRing;

  // Skeleton, progress & form control tints
  final Color skeletonBase;
  final Color skeletonHighlight;

  /// derived
  final Color skeletonReducedStatic;
  final Color progressTrack;
  final Color sliderTrackFill;
  final Color sliderVolumeTrackFill;
  final Color checkboxUncheckedRing;
  final Color switchOffRing;
  final Color switchOffThumb;

  // Elevation
  final V2ElevationLevel elevation0;
  final V2ElevationLevel elevation1;
  final V2ElevationLevel elevation2;
  final V2ElevationLevel elevation3;
  final V2ElevationLevel elevation4;
  final V2WellSpec wellElevation;

  // Glass
  final V2GlassSpec glassFull;

  /// derived
  final V2GlassSpec glassQualityLight;
  final V2GlassSpec glassOff;
  final V2GlassTierSpec glassTierSoft;
  final V2GlassTierSpec glassTierFloating;
  final V2GlassTierSpec glassTierSheet;

  // Motion
  final Duration durationMicro;
  final Duration durationStructural;
  final Duration durationAtmospheric;
  final Duration durationColorCrossfade;
  final Duration durationCoverTransition;
  final Duration durationReduced;
  final Curve curveStandard;
  final Curve curveAccelerate;
  final Curve curveDecelerate;
  final Curve curveInOut;
  final V2SpringSpec springStructural;
  final V2SpringSpec springGentle;
  final double pressScale;
  final double focusScale;
  final double hoverCoverLiftY;

  // Typography & dynamic ambient
  final V2ResolvedTypography typography;
  final List<Color> ambientColors;

  /// Creates a [V2ThemeTokens] theme extension.
  const V2ThemeTokens({
    required this.themeId,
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
    required this.iconInactive,
    required this.badgeNeutralText,
    required this.badgeNeutralFill,
    required this.badgeNeutralRing,
    required this.badgeCoverScrim,
    required this.accent,
    required this.accentHover,
    required this.accentPressed,
    required this.accentSubtle,
    required this.accentText,
    required this.tintNowPlayingRow,
    required this.tintSelectedRow,
    required this.tintSelectedRowRing,
    required this.tintSelectedRowMulti,
    required this.tintNavItemActive,
    required this.tintSettingsTabActive,
    required this.tintStopAfterFill,
    required this.tintStopAfterRing,
    required this.tintChipSelectedFill,
    required this.tintChipSelectedRing,
    required this.tintChipSelectedFilterFill,
    required this.tintChipSelectedFilterRing,
    required this.tintChipPressedFill,
    required this.tintChipPressedRing,
    required this.stateHover,
    required this.statePressed,
    required this.stateSelected,
    required this.stateFocusRing,
    required this.stateScrim,
    required this.danger,
    required this.dangerSubtleFill,
    required this.dangerTileFill,
    required this.dangerInlineFill,
    required this.dangerBorder,
    required this.dangerClosePressed,
    required this.success,
    required this.successFill,
    required this.successRing,
    required this.warning,
    required this.warningFill,
    required this.warningRing,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.skeletonReducedStatic,
    required this.progressTrack,
    required this.sliderTrackFill,
    required this.sliderVolumeTrackFill,
    required this.checkboxUncheckedRing,
    required this.switchOffRing,
    required this.switchOffThumb,
    required this.elevation0,
    required this.elevation1,
    required this.elevation2,
    required this.elevation3,
    required this.elevation4,
    required this.wellElevation,
    required this.glassFull,
    required this.glassQualityLight,
    required this.glassOff,
    required this.glassTierSoft,
    required this.glassTierFloating,
    required this.glassTierSheet,
    required this.durationMicro,
    required this.durationStructural,
    required this.durationAtmospheric,
    required this.durationColorCrossfade,
    required this.durationCoverTransition,
    required this.durationReduced,
    required this.curveStandard,
    required this.curveAccelerate,
    required this.curveDecelerate,
    required this.curveInOut,
    required this.springStructural,
    required this.springGentle,
    required this.pressScale,
    required this.focusScale,
    required this.hoverCoverLiftY,
    required this.typography,
    this.ambientColors = const [],
  });

  /// Returns the [V2ThemeTokens] from the nearest [Theme], throwing if absent.
  static V2ThemeTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<V2ThemeTokens>();
    assert(ext != null, 'V2ThemeTokens not found in ThemeData.extensions');
    return ext!;
  }

  /// Returns the [V2ThemeTokens] from the nearest [Theme], or `null` if absent.
  static V2ThemeTokens? maybeOf(BuildContext context) =>
      Theme.of(context).extension<V2ThemeTokens>();

  @override
  V2ThemeTokens copyWith({
    V2ThemeId? themeId,
    Brightness? brightness,
    Color? well,
    Color? ground,
    Color? surface1,
    Color? surface2,
    Color? surface3,
    Color? borderSubtle,
    Color? borderDefault,
    Color? borderStrong,
    Color? borderInsetDark,
    Color? borderInsetLight,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textDisabled,
    Color? textOnAccent,
    Color? iconInactive,
    Color? badgeNeutralText,
    Color? badgeNeutralFill,
    Color? badgeNeutralRing,
    Color? badgeCoverScrim,
    Color? accent,
    Color? accentHover,
    Color? accentPressed,
    Color? accentSubtle,
    Color? accentText,
    Color? tintNowPlayingRow,
    Color? tintSelectedRow,
    Color? tintSelectedRowRing,
    Color? tintSelectedRowMulti,
    Color? tintNavItemActive,
    Color? tintSettingsTabActive,
    Color? tintStopAfterFill,
    Color? tintStopAfterRing,
    Color? tintChipSelectedFill,
    Color? tintChipSelectedRing,
    Color? tintChipSelectedFilterFill,
    Color? tintChipSelectedFilterRing,
    Color? tintChipPressedFill,
    Color? tintChipPressedRing,
    Color? stateHover,
    Color? statePressed,
    Color? stateSelected,
    Color? stateFocusRing,
    Color? stateScrim,
    Color? danger,
    Color? dangerSubtleFill,
    Color? dangerTileFill,
    Color? dangerInlineFill,
    Color? dangerBorder,
    Color? dangerClosePressed,
    Color? success,
    Color? successFill,
    Color? successRing,
    Color? warning,
    Color? warningFill,
    Color? warningRing,
    Color? skeletonBase,
    Color? skeletonHighlight,
    Color? skeletonReducedStatic,
    Color? progressTrack,
    Color? sliderTrackFill,
    Color? sliderVolumeTrackFill,
    Color? checkboxUncheckedRing,
    Color? switchOffRing,
    Color? switchOffThumb,
    V2ElevationLevel? elevation0,
    V2ElevationLevel? elevation1,
    V2ElevationLevel? elevation2,
    V2ElevationLevel? elevation3,
    V2ElevationLevel? elevation4,
    V2WellSpec? wellElevation,
    V2GlassSpec? glassFull,
    V2GlassSpec? glassQualityLight,
    V2GlassSpec? glassOff,
    V2GlassTierSpec? glassTierSoft,
    V2GlassTierSpec? glassTierFloating,
    V2GlassTierSpec? glassTierSheet,
    Duration? durationMicro,
    Duration? durationStructural,
    Duration? durationAtmospheric,
    Duration? durationColorCrossfade,
    Duration? durationCoverTransition,
    Duration? durationReduced,
    Curve? curveStandard,
    Curve? curveAccelerate,
    Curve? curveDecelerate,
    Curve? curveInOut,
    V2SpringSpec? springStructural,
    V2SpringSpec? springGentle,
    double? pressScale,
    double? focusScale,
    double? hoverCoverLiftY,
    V2ResolvedTypography? typography,
    List<Color>? ambientColors,
  }) {
    return V2ThemeTokens(
      themeId: themeId ?? this.themeId,
      brightness: brightness ?? this.brightness,
      well: well ?? this.well,
      ground: ground ?? this.ground,
      surface1: surface1 ?? this.surface1,
      surface2: surface2 ?? this.surface2,
      surface3: surface3 ?? this.surface3,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderDefault: borderDefault ?? this.borderDefault,
      borderStrong: borderStrong ?? this.borderStrong,
      borderInsetDark: borderInsetDark ?? this.borderInsetDark,
      borderInsetLight: borderInsetLight ?? this.borderInsetLight,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textDisabled: textDisabled ?? this.textDisabled,
      textOnAccent: textOnAccent ?? this.textOnAccent,
      iconInactive: iconInactive ?? this.iconInactive,
      badgeNeutralText: badgeNeutralText ?? this.badgeNeutralText,
      badgeNeutralFill: badgeNeutralFill ?? this.badgeNeutralFill,
      badgeNeutralRing: badgeNeutralRing ?? this.badgeNeutralRing,
      badgeCoverScrim: badgeCoverScrim ?? this.badgeCoverScrim,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      accentPressed: accentPressed ?? this.accentPressed,
      accentSubtle: accentSubtle ?? this.accentSubtle,
      accentText: accentText ?? this.accentText,
      tintNowPlayingRow: tintNowPlayingRow ?? this.tintNowPlayingRow,
      tintSelectedRow: tintSelectedRow ?? this.tintSelectedRow,
      tintSelectedRowRing: tintSelectedRowRing ?? this.tintSelectedRowRing,
      tintSelectedRowMulti: tintSelectedRowMulti ?? this.tintSelectedRowMulti,
      tintNavItemActive: tintNavItemActive ?? this.tintNavItemActive,
      tintSettingsTabActive:
          tintSettingsTabActive ?? this.tintSettingsTabActive,
      tintStopAfterFill: tintStopAfterFill ?? this.tintStopAfterFill,
      tintStopAfterRing: tintStopAfterRing ?? this.tintStopAfterRing,
      tintChipSelectedFill: tintChipSelectedFill ?? this.tintChipSelectedFill,
      tintChipSelectedRing: tintChipSelectedRing ?? this.tintChipSelectedRing,
      tintChipSelectedFilterFill:
          tintChipSelectedFilterFill ?? this.tintChipSelectedFilterFill,
      tintChipSelectedFilterRing:
          tintChipSelectedFilterRing ?? this.tintChipSelectedFilterRing,
      tintChipPressedFill: tintChipPressedFill ?? this.tintChipPressedFill,
      tintChipPressedRing: tintChipPressedRing ?? this.tintChipPressedRing,
      stateHover: stateHover ?? this.stateHover,
      statePressed: statePressed ?? this.statePressed,
      stateSelected: stateSelected ?? this.stateSelected,
      stateFocusRing: stateFocusRing ?? this.stateFocusRing,
      stateScrim: stateScrim ?? this.stateScrim,
      danger: danger ?? this.danger,
      dangerSubtleFill: dangerSubtleFill ?? this.dangerSubtleFill,
      dangerTileFill: dangerTileFill ?? this.dangerTileFill,
      dangerInlineFill: dangerInlineFill ?? this.dangerInlineFill,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      dangerClosePressed: dangerClosePressed ?? this.dangerClosePressed,
      success: success ?? this.success,
      successFill: successFill ?? this.successFill,
      successRing: successRing ?? this.successRing,
      warning: warning ?? this.warning,
      warningFill: warningFill ?? this.warningFill,
      warningRing: warningRing ?? this.warningRing,
      skeletonBase: skeletonBase ?? this.skeletonBase,
      skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
      skeletonReducedStatic:
          skeletonReducedStatic ?? this.skeletonReducedStatic,
      progressTrack: progressTrack ?? this.progressTrack,
      sliderTrackFill: sliderTrackFill ?? this.sliderTrackFill,
      sliderVolumeTrackFill:
          sliderVolumeTrackFill ?? this.sliderVolumeTrackFill,
      checkboxUncheckedRing:
          checkboxUncheckedRing ?? this.checkboxUncheckedRing,
      switchOffRing: switchOffRing ?? this.switchOffRing,
      switchOffThumb: switchOffThumb ?? this.switchOffThumb,
      elevation0: elevation0 ?? this.elevation0,
      elevation1: elevation1 ?? this.elevation1,
      elevation2: elevation2 ?? this.elevation2,
      elevation3: elevation3 ?? this.elevation3,
      elevation4: elevation4 ?? this.elevation4,
      wellElevation: wellElevation ?? this.wellElevation,
      glassFull: glassFull ?? this.glassFull,
      glassQualityLight: glassQualityLight ?? this.glassQualityLight,
      glassOff: glassOff ?? this.glassOff,
      glassTierSoft: glassTierSoft ?? this.glassTierSoft,
      glassTierFloating: glassTierFloating ?? this.glassTierFloating,
      glassTierSheet: glassTierSheet ?? this.glassTierSheet,
      durationMicro: durationMicro ?? this.durationMicro,
      durationStructural: durationStructural ?? this.durationStructural,
      durationAtmospheric: durationAtmospheric ?? this.durationAtmospheric,
      durationColorCrossfade:
          durationColorCrossfade ?? this.durationColorCrossfade,
      durationCoverTransition:
          durationCoverTransition ?? this.durationCoverTransition,
      durationReduced: durationReduced ?? this.durationReduced,
      curveStandard: curveStandard ?? this.curveStandard,
      curveAccelerate: curveAccelerate ?? this.curveAccelerate,
      curveDecelerate: curveDecelerate ?? this.curveDecelerate,
      curveInOut: curveInOut ?? this.curveInOut,
      springStructural: springStructural ?? this.springStructural,
      springGentle: springGentle ?? this.springGentle,
      pressScale: pressScale ?? this.pressScale,
      focusScale: focusScale ?? this.focusScale,
      hoverCoverLiftY: hoverCoverLiftY ?? this.hoverCoverLiftY,
      typography: typography ?? this.typography,
      ambientColors: ambientColors ?? this.ambientColors,
    );
  }

  @override
  V2ThemeTokens lerp(ThemeExtension<V2ThemeTokens>? other, double t) {
    if (other is! V2ThemeTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return V2ThemeTokens(
      themeId: t < 0.5 ? themeId : other.themeId,
      brightness: t < 0.5 ? brightness : other.brightness,
      well: c(well, other.well),
      ground: c(ground, other.ground),
      surface1: c(surface1, other.surface1),
      surface2: c(surface2, other.surface2),
      surface3: c(surface3, other.surface3),
      borderSubtle: c(borderSubtle, other.borderSubtle),
      borderDefault: c(borderDefault, other.borderDefault),
      borderStrong: c(borderStrong, other.borderStrong),
      borderInsetDark: c(borderInsetDark, other.borderInsetDark),
      borderInsetLight: c(borderInsetLight, other.borderInsetLight),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      textDisabled: c(textDisabled, other.textDisabled),
      textOnAccent: c(textOnAccent, other.textOnAccent),
      iconInactive: c(iconInactive, other.iconInactive),
      badgeNeutralText: c(badgeNeutralText, other.badgeNeutralText),
      badgeNeutralFill: c(badgeNeutralFill, other.badgeNeutralFill),
      badgeNeutralRing: c(badgeNeutralRing, other.badgeNeutralRing),
      badgeCoverScrim: c(badgeCoverScrim, other.badgeCoverScrim),
      accent: c(accent, other.accent),
      accentHover: c(accentHover, other.accentHover),
      accentPressed: c(accentPressed, other.accentPressed),
      accentSubtle: c(accentSubtle, other.accentSubtle),
      accentText: c(accentText, other.accentText),
      tintNowPlayingRow: c(tintNowPlayingRow, other.tintNowPlayingRow),
      tintSelectedRow: c(tintSelectedRow, other.tintSelectedRow),
      tintSelectedRowRing: c(tintSelectedRowRing, other.tintSelectedRowRing),
      tintSelectedRowMulti: c(tintSelectedRowMulti, other.tintSelectedRowMulti),
      tintNavItemActive: c(tintNavItemActive, other.tintNavItemActive),
      tintSettingsTabActive:
          c(tintSettingsTabActive, other.tintSettingsTabActive),
      tintStopAfterFill: c(tintStopAfterFill, other.tintStopAfterFill),
      tintStopAfterRing: c(tintStopAfterRing, other.tintStopAfterRing),
      tintChipSelectedFill: c(tintChipSelectedFill, other.tintChipSelectedFill),
      tintChipSelectedRing: c(tintChipSelectedRing, other.tintChipSelectedRing),
      tintChipSelectedFilterFill:
          c(tintChipSelectedFilterFill, other.tintChipSelectedFilterFill),
      tintChipSelectedFilterRing:
          c(tintChipSelectedFilterRing, other.tintChipSelectedFilterRing),
      tintChipPressedFill: c(tintChipPressedFill, other.tintChipPressedFill),
      tintChipPressedRing: c(tintChipPressedRing, other.tintChipPressedRing),
      stateHover: c(stateHover, other.stateHover),
      statePressed: c(statePressed, other.statePressed),
      stateSelected: c(stateSelected, other.stateSelected),
      stateFocusRing: c(stateFocusRing, other.stateFocusRing),
      stateScrim: c(stateScrim, other.stateScrim),
      danger: c(danger, other.danger),
      dangerSubtleFill: c(dangerSubtleFill, other.dangerSubtleFill),
      dangerTileFill: c(dangerTileFill, other.dangerTileFill),
      dangerInlineFill: c(dangerInlineFill, other.dangerInlineFill),
      dangerBorder: c(dangerBorder, other.dangerBorder),
      dangerClosePressed: c(dangerClosePressed, other.dangerClosePressed),
      success: c(success, other.success),
      successFill: c(successFill, other.successFill),
      successRing: c(successRing, other.successRing),
      warning: c(warning, other.warning),
      warningFill: c(warningFill, other.warningFill),
      warningRing: c(warningRing, other.warningRing),
      skeletonBase: c(skeletonBase, other.skeletonBase),
      skeletonHighlight: c(skeletonHighlight, other.skeletonHighlight),
      skeletonReducedStatic:
          c(skeletonReducedStatic, other.skeletonReducedStatic),
      progressTrack: c(progressTrack, other.progressTrack),
      sliderTrackFill: c(sliderTrackFill, other.sliderTrackFill),
      sliderVolumeTrackFill:
          c(sliderVolumeTrackFill, other.sliderVolumeTrackFill),
      checkboxUncheckedRing:
          c(checkboxUncheckedRing, other.checkboxUncheckedRing),
      switchOffRing: c(switchOffRing, other.switchOffRing),
      switchOffThumb: c(switchOffThumb, other.switchOffThumb),
      elevation0: _lerpElevation(elevation0, other.elevation0, t),
      elevation1: _lerpElevation(elevation1, other.elevation1, t),
      elevation2: _lerpElevation(elevation2, other.elevation2, t),
      elevation3: _lerpElevation(elevation3, other.elevation3, t),
      elevation4: _lerpElevation(elevation4, other.elevation4, t),
      wellElevation: _lerpWell(wellElevation, other.wellElevation, t),
      glassFull: _lerpGlass(glassFull, other.glassFull, t),
      glassQualityLight:
          _lerpGlass(glassQualityLight, other.glassQualityLight, t),
      glassOff: _lerpGlass(glassOff, other.glassOff, t),
      glassTierSoft: _lerpGlassTier(glassTierSoft, other.glassTierSoft, t),
      glassTierFloating:
          _lerpGlassTier(glassTierFloating, other.glassTierFloating, t),
      glassTierSheet: _lerpGlassTier(glassTierSheet, other.glassTierSheet, t),
      durationMicro: t < 0.5 ? durationMicro : other.durationMicro,
      durationStructural:
          t < 0.5 ? durationStructural : other.durationStructural,
      durationAtmospheric:
          t < 0.5 ? durationAtmospheric : other.durationAtmospheric,
      durationColorCrossfade:
          t < 0.5 ? durationColorCrossfade : other.durationColorCrossfade,
      durationCoverTransition:
          t < 0.5 ? durationCoverTransition : other.durationCoverTransition,
      durationReduced: t < 0.5 ? durationReduced : other.durationReduced,
      curveStandard: t < 0.5 ? curveStandard : other.curveStandard,
      curveAccelerate: t < 0.5 ? curveAccelerate : other.curveAccelerate,
      curveDecelerate: t < 0.5 ? curveDecelerate : other.curveDecelerate,
      curveInOut: t < 0.5 ? curveInOut : other.curveInOut,
      springStructural: t < 0.5 ? springStructural : other.springStructural,
      springGentle: t < 0.5 ? springGentle : other.springGentle,
      pressScale: lerpDouble(pressScale, other.pressScale, t)!,
      focusScale: lerpDouble(focusScale, other.focusScale, t)!,
      hoverCoverLiftY: lerpDouble(hoverCoverLiftY, other.hoverCoverLiftY, t)!,
      typography: V2ResolvedTypography.lerp(typography, other.typography, t),
      ambientColors: _lerpColorList(ambientColors, other.ambientColors, t),
    );
  }
}

V2ElevationLevel _lerpElevation(
  V2ElevationLevel a,
  V2ElevationLevel b,
  double t,
) {
  return V2ElevationLevel(
    shadows: BoxShadow.lerpList(a.shadows, b.shadows, t) ?? const [],
    insetTop: Color.lerp(a.insetTop, b.insetTop, t),
    insetBottom: Color.lerp(a.insetBottom, b.insetBottom, t),
  );
}

V2WellSpec _lerpWell(V2WellSpec a, V2WellSpec b, double t) {
  return V2WellSpec(
    fill: Color.lerp(a.fill, b.fill, t)!,
    innerShadows:
        BoxShadow.lerpList(a.innerShadows, b.innerShadows, t) ?? const [],
    edgeLightOffset: Offset.lerp(a.edgeLightOffset, b.edgeLightOffset, t)!,
    edgeLightColor: Color.lerp(a.edgeLightColor, b.edgeLightColor, t)!,
  );
}

V2GlassSpec _lerpGlass(V2GlassSpec a, V2GlassSpec b, double t) {
  return V2GlassSpec(
    fill: Color.lerp(a.fill, b.fill, t)!,
    blur: lerpDouble(a.blur, b.blur, t)!,
    saturate: lerpDouble(a.saturate, b.saturate, t)!,
    backdropBrightness:
        lerpDouble(a.backdropBrightness, b.backdropBrightness, t)!,
    border: Color.lerp(a.border, b.border, t),
    specularTop: Color.lerp(a.specularTop, b.specularTop, t),
    insetBottom: Color.lerp(a.insetBottom, b.insetBottom, t),
    adaptive: t < 0.5 ? a.adaptive : b.adaptive,
  );
}

V2GlassTierSpec _lerpGlassTier(
  V2GlassTierSpec a,
  V2GlassTierSpec b,
  double t,
) {
  return V2GlassTierSpec(
    alpha: lerpDouble(a.alpha, b.alpha, t)!,
    border: Color.lerp(a.border, b.border, t)!,
    specularTop: Color.lerp(a.specularTop, b.specularTop, t)!,
  );
}

List<Color> _lerpColorList(List<Color> a, List<Color> b, double t) {
  if (a.isEmpty && b.isEmpty) return const [];
  if (a.length != b.length) return t < 0.5 ? a : b;
  return [for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!];
}
