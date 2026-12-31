import 'dart:ui' show Color;

import '../tokens/dynamic_themes.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/oklch.dart';

/// Preview swatch colours for a UI v2 theme option in Settings > Appearance.
class V2ThemeSwatch {
  /// Window ground colour shown in the swatch preview.
  final Color ground;

  /// Primary card/panel surface colour shown in the swatch preview.
  final Color surface1;

  /// Raised surface colour shown in the swatch preview.
  final Color surface2;

  /// Accent colour shown in the swatch preview.
  final Color accent;

  /// Primary text bar colour shown in the swatch preview.
  final Color textPrimary;

  /// Secondary text bar colour shown in the swatch preview.
  final Color textSecondary;

  /// Whether the swatch renders ambient background blobs (Vivid only).
  final bool hasAmbientBlobs;

  /// Optional preview blob colours for ambient themes.
  final List<Color> ambientBlobColors;

  /// Creates a [V2ThemeSwatch].
  const V2ThemeSwatch({
    required this.ground,
    required this.surface1,
    required this.surface2,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    this.hasAmbientBlobs = false,
    this.ambientBlobColors = const [],
  });
}

/// Supported UI v2 themes (`default`, `dark`, `light`, `song`, `vivid`).
enum V2ThemeId {
  /// Warm charcoal ground with sand accent.
  defaultTheme('default'),

  /// Near-black neutral ramp with sand accent.
  dark('dark'),

  /// Warm paper light theme with bronze accent.
  light('light'),

  /// Calm cover-tinted dark theme (Following Song).
  song('song'),

  /// Richer cover-tinted dark theme with slow moving ambient blobs.
  vivid('vivid');

  /// Persisted string identifier stored in `AppSettings.themeId`.
  final String id;

  const V2ThemeId(this.id);

  /// Resolves [id] to a [V2ThemeId], falling back to [defaultTheme] if unknown.
  static V2ThemeId fromId(String? id) {
    return switch (id) {
      'dark' => V2ThemeId.dark,
      'light' => V2ThemeId.light,
      'song' => V2ThemeId.song,
      'vivid' => V2ThemeId.vivid,
      _ => V2ThemeId.defaultTheme,
    };
  }

  /// Whether this theme derives its palette from the active cover hue.
  bool get isDynamic => this == V2ThemeId.song || this == V2ThemeId.vivid;

  /// Whether this theme uses a light surface palette.
  bool get isLight => this == V2ThemeId.light;

  /// `AppStrings` key for this theme's display name.
  String get nameKey => 'theme.$id.name';

  /// `AppStrings` key for this theme's one-line description.
  String get descriptionKey => 'theme.$id.description';

  /// Static preview swatch metadata derived from tokens (`Settings.dc.html`).
  V2ThemeSwatch get swatch {
    switch (this) {
      case V2ThemeId.defaultTheme:
        const t = V2StaticThemes.defaultTheme;
        return V2ThemeSwatch(
          ground: t.ground,
          surface1: t.surface1,
          surface2: t.surface2,
          accent: t.accent,
          textPrimary: t.textPrimary,
          textSecondary: t.textSecondary,
        );
      case V2ThemeId.dark:
        const t = V2StaticThemes.darkTheme;
        return V2ThemeSwatch(
          ground: t.ground,
          surface1: t.surface1,
          surface2: t.surface2,
          accent: t.accent,
          textPrimary: t.textPrimary,
          textSecondary: t.textSecondary,
        );
      case V2ThemeId.light:
        const t = V2StaticThemes.lightTheme;
        return V2ThemeSwatch(
          ground: t.ground,
          surface1: t.surface1,
          surface2: t.surface2,
          accent: t.accent,
          textPrimary: t.textPrimary,
          textSecondary: t.textSecondary,
        );
      case V2ThemeId.song:
        const hue = V2DynamicThemeTokens.songSampleTealHue;
        final s2 = oklchToColor(
          V2ColorPrimitives.neutralLightness[3],
          V2DynamicThemeTokens.songSurfaceChromaBase *
              (V2DynamicThemeTokens.surfaceChromaFloorFactor +
                  V2DynamicThemeTokens.surfaceChromaRampFactor * (3 / 6.0)),
          hue,
        );
        return V2ThemeSwatch(
          ground: V2DynamicThemeTokens.songSampleTealN1,
          surface1: V2DynamicThemeTokens.songSampleTealN2,
          surface2: s2,
          accent: V2DynamicThemeTokens.songSampleTealAccent500,
          textPrimary: V2StaticThemes.defaultTheme.textPrimary,
          textSecondary: V2StaticThemes.defaultTheme.textSecondary,
        );
      case V2ThemeId.vivid:
        const hue = V2DynamicThemeTokens.songSampleTealHue;
        final s2 = oklchToColor(
          V2ColorPrimitives.neutralLightness[3],
          V2DynamicThemeTokens.vividSurfaceChromaBase *
              (V2DynamicThemeTokens.surfaceChromaFloorFactor +
                  V2DynamicThemeTokens.surfaceChromaRampFactor * (3 / 6.0)),
          hue,
        );
        return V2ThemeSwatch(
          ground: V2DynamicThemeTokens.vividSampleTealN1,
          surface1: V2DynamicThemeTokens.vividSampleTealN2,
          surface2: s2,
          accent: V2DynamicThemeTokens.vividSampleTealAccent500,
          textPrimary: V2StaticThemes.defaultTheme.textPrimary,
          textSecondary: V2StaticThemes.defaultTheme.textSecondary,
          hasAmbientBlobs: true,
          ambientBlobColors: buildVividAmbientColors(hue: hue),
        );
    }
  }
}
