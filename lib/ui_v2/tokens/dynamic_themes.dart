import 'dart:ui' show Color;

import 'generated/v2_tokens.g.dart';
import 'oklch.dart';

/// Builds the "Following Song" dynamic theme roles for a cover [hue] in degrees.
///
/// If [hue] is `null`, non-finite, or [chroma] is at or below
/// [V2DynamicThemeTokens.minCoverChroma] (`0.03`), returns
/// [V2StaticThemes.defaultTheme] unchanged (neutral cover keeps default).
V2ColorRoles buildSongThemeRoles({double? hue, double? chroma}) {
  if (_isNeutralCover(hue: hue, chroma: chroma)) {
    return V2StaticThemes.defaultTheme;
  }
  return _buildTintedDarkRoles(
    hue: hue!,
    surfaceChromaBase: V2DynamicThemeTokens.songSurfaceChromaBase,
    accent400L: V2DynamicThemeTokens.songAccent400L,
    accent400C: V2DynamicThemeTokens.songAccent400C,
    accent500L: V2DynamicThemeTokens.songAccent500L,
    accent500C: V2DynamicThemeTokens.songAccent500C,
    accent600L: V2DynamicThemeTokens.songAccent600L,
    accent600C: V2DynamicThemeTokens.songAccent600C,
  );
}

/// Builds the "Vivid" dynamic theme roles for a cover [hue] in degrees.
///
/// If [hue] is `null`, non-finite, or [chroma] is at or below
/// [V2DynamicThemeTokens.minCoverChroma] (`0.03`), returns
/// [V2StaticThemes.defaultTheme] unchanged (neutral cover keeps default).
V2ColorRoles buildVividThemeRoles({double? hue, double? chroma}) {
  if (_isNeutralCover(hue: hue, chroma: chroma)) {
    return V2StaticThemes.defaultTheme;
  }
  return _buildTintedDarkRoles(
    hue: hue!,
    surfaceChromaBase: V2DynamicThemeTokens.vividSurfaceChromaBase,
    accent400L: V2DynamicThemeTokens.vividAccent400L,
    accent400C: V2DynamicThemeTokens.vividAccent400C,
    accent500L: V2DynamicThemeTokens.vividAccent500L,
    accent500C: V2DynamicThemeTokens.vividAccent500C,
    accent600L: V2DynamicThemeTokens.vividAccent600L,
    accent600C: V2DynamicThemeTokens.vividAccent600C,
  );
}

/// Computes the 3 Vivid ambient background blob colours from `themes.vivid.ambient.colours`.
///
/// Falls back to warm default hue `62°` when the cover is neutral (`hue == null`
/// or `chroma <= 0.03`).
List<Color> buildVividAmbientColors({double? hue, double? chroma}) {
  final effectiveHue =
      _isNeutralCover(hue: hue, chroma: chroma) ? 62.0 : hue!;
  return [
    for (final spec in V2DynamicThemeTokens.vividAmbientColorOffsets)
      oklchToColor(spec.l, spec.c, effectiveHue + spec.h),
  ];
}

bool _isNeutralCover({double? hue, double? chroma}) {
  if (hue == null || !hue.isFinite) return true;
  if (chroma != null &&
      (!chroma.isFinite || chroma <= V2DynamicThemeTokens.minCoverChroma)) {
    return true;
  }
  return false;
}

V2ColorRoles _buildTintedDarkRoles({
  required double hue,
  required double surfaceChromaBase,
  required double accent400L,
  required double accent400C,
  required double accent500L,
  required double accent500C,
  required double accent600L,
  required double accent600C,
}) {
  const base = V2StaticThemes.defaultTheme;
  const lRamp = V2ColorPrimitives.neutralLightness;

  Color surfaceAt(int index) {
    final factor = index == 0
        ? V2DynamicThemeTokens.surfaceChromaFloorFactor
        : V2DynamicThemeTokens.surfaceChromaFloorFactor +
            V2DynamicThemeTokens.surfaceChromaRampFactor * (index / 6.0);
    return oklchToColor(lRamp[index], surfaceChromaBase * factor, hue);
  }

  final n0 = surfaceAt(0);
  final n1 = surfaceAt(1);
  final n2 = surfaceAt(2);
  final n3 = surfaceAt(3);
  final n4 = surfaceAt(4);
  final n6 = surfaceAt(6);

  final accentHover = oklchToColor(accent400L, accent400C, hue);
  final accent = oklchToColor(accent500L, accent500C, hue);
  final accentPressed = oklchToColor(accent600L, accent600C, hue);
  final ink = oklchToColor(
    V2DynamicThemeTokens.songInkL,
    V2DynamicThemeTokens.songInkC,
    hue,
  );
  final accentSubtle = accent.withValues(alpha: base.accentSubtle.a);

  return V2ColorRoles(
    brightness: base.brightness,
    well: n0,
    ground: n1,
    surface1: n2,
    surface2: n3,
    surface3: n4,
    borderSubtle: base.borderSubtle,
    borderDefault: base.borderDefault,
    borderStrong: base.borderStrong,
    borderInsetDark: base.borderInsetDark,
    borderInsetLight: base.borderInsetLight,
    // n7..n10 are fixed from the default ramp and never derived from the cover.
    textPrimary: base.textPrimary,
    textSecondary: base.textSecondary,
    textTertiary: base.textTertiary,
    textDisabled: n6,
    textOnAccent: ink,
    accent: accent,
    accentHover: accentHover,
    accentPressed: accentPressed,
    accentSubtle: accentSubtle,
    accentText: accent,
    stateHover: base.stateHover,
    statePressed: base.statePressed,
    stateSelected: base.stateSelected,
    stateFocusRing: accent,
    stateScrim: base.stateScrim,
    danger: base.danger,
    success: base.success,
    warning: base.warning,
    shadowColor: base.shadowColor,
    shadowAlphaMultiplier: base.shadowAlphaMultiplier,
  );
}
