import 'dart:convert';
import 'dart:io';

/// Default input path for the design tokens JSON relative to the repo root.
const String kDefaultTokensJsonPath = 'docs/design/aestheticy-tokens.json';

/// Default output path for the generated Dart tokens file.
const String kDefaultTokensDartPath =
    'lib/ui_v2/tokens/generated/v2_tokens.g.dart';

/// Top-level JSON keys consumed by `tool/gen_tokens.dart`.
///
/// Must stay in exact parity with `generate.consumed` in
/// `docs/design/aestheticy-tokens.json`.
const List<String> kGeneratorConsumedTopLevelKeys = <String>[
  'color',
  'themes',
  'font',
  'space',
  'layout',
  'radius',
  'elevation',
  'glass',
  'motion',
  'systemUi',
  'component',
  'z',
];

/// CLI entrypoint: reads `docs/design/aestheticy-tokens.json` and writes
/// `lib/ui_v2/tokens/generated/v2_tokens.g.dart`.
Future<void> main(List<String> args) async {
  final inputPath = args.isNotEmpty ? args[0] : kDefaultTokensJsonPath;
  final outputPath = args.length > 1 ? args[1] : kDefaultTokensDartPath;
  final inputFile = File(inputPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('Token JSON not found: $inputPath');
    exitCode = 1;
    return;
  }
  final raw = await inputFile.readAsString();
  final generated = generateV2TokensFromJsonString(raw);
  final outFile = File(outputPath);
  await outFile.parent.create(recursive: true);
  await outFile.writeAsString(generated);
  stdout.writeln('Generated $outputPath (${generated.split('\n').length} lines)');
}

/// Generates the full Dart source for `v2_tokens.g.dart` from raw JSON text.
String generateV2TokensFromJsonString(String rawJson) {
  final decoded = jsonDecode(rawJson);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Top-level tokens JSON must be an object.');
  }
  return generateV2TokensDart(Map<String, Object?>.from(decoded));
}

/// Generates the full Dart source for `v2_tokens.g.dart` from a decoded map.
String generateV2TokensDart(Map<String, Object?> root) {
  return _generateWithTracker(root).$1;
}

/// Runs token generation and returns the top-level keys actually read by the
/// generator (used by parity tests to verify `generate.consumed`).
Set<String> collectGeneratorConsumedTopLevelKeys(Map<String, Object?> root) {
  return _generateWithTracker(root).$2;
}

(String, Set<String>) _generateWithTracker(Map<String, Object?> root) {
  final resolver = _TokenResolver(root);
  final b = StringBuffer();

  b.writeln('// GENERATED CODE - DO NOT MODIFY BY HAND.');
  b.writeln('// Source: docs/design/aestheticy-tokens.json');
  b.writeln('// Generator: tool/gen_tokens.dart');
  b.writeln('');
  b.writeln("import 'dart:ui' show Brightness;");
  b.writeln('');
  b.writeln("import 'package:flutter/animation.dart';");
  b.writeln("import 'package:flutter/painting.dart';");
  b.writeln('');

  _emitTypes(b);
  _emitPrimitives(b, resolver);
  _emitStaticThemes(b, resolver);
  _emitDynamicThemeSpecs(b, resolver);
  _emitTypography(b, resolver);
  _emitSpace(b, resolver);
  _emitLayout(b, resolver);
  _emitRadius(b, resolver);
  _emitElevation(b, resolver);
  _emitGlass(b, resolver);
  _emitMotion(b, resolver);
  _emitSystemUi(b, resolver);
  _emitComponent(b, resolver);
  _emitZ(b, resolver);

  return (b.toString(), Set<String>.unmodifiable(resolver.accessedTopLevelKeys));
}

void _emitTypes(StringBuffer b) {
  b.writeln('''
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
  final Color iconInactive;
  final Color badgeNeutralText;
  final Color badgeNeutralFill;
  final Color badgeNeutralRing;
  final Color badgeCoverScrim;
  final Color accent;
  final Color accentHover;
  final Color accentPressed;
  final Color accentSubtle;
  final Color accentText;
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
  final Color stateHover;
  final Color statePressed;
  final Color stateSelected;
  final Color stateFocusRing;
  final Color stateScrim;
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

/// Glass opacity and rim specification for a floating surface tier (`glass.tiers`).
class V2GlassTierSpec {
  final double alpha;
  final Color border;
  final Color specularTop;
  const V2GlassTierSpec({
    required this.alpha,
    required this.border,
    required this.specularTop,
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
''');
}

void _emitPrimitives(StringBuffer b, _TokenResolver r) {
  final neutral = r.mapAt('color.primitive.neutral');
  final accent = r.mapAt('color.primitive.accent');
  final status = r.mapAt('color.primitive.status');

  b.writeln('/// Colour primitives from `color.primitive`.');
  b.writeln('abstract final class V2ColorPrimitives {');
  final neutralKeys = ['n0', 'n1', 'n2', 'n3', 'n4', 'n5', 'n6', 'n7', 'n8', 'n9', 'n10'];
  final lightnesses = <double>[];
  for (final k in neutralKeys) {
    final hex = r.resolveColorHex(neutral[k]);
    final oklch = _parseOklchTuple((neutral[k] as Map)['oklch'] as String);
    lightnesses.add(oklch.$1);
    b.writeln('  static const Color $k = ${_colorLiteral(hex)};');
  }
  b.writeln(
    '  static const List<double> neutralLightness = [${lightnesses.map(_fmtDouble).join(', ')}];',
  );
  b.writeln(
    '  static const Color sand300 = ${_colorLiteral(r.resolveColorHex(accent['sand-300']))};',
  );
  b.writeln(
    '  static const Color sand400 = ${_colorLiteral(r.resolveColorHex(accent['sand-400']))};',
  );
  b.writeln(
    '  static const Color sand500 = ${_colorLiteral(r.resolveColorHex(accent['sand-500']))};',
  );
  b.writeln(
    '  static const Color sand600 = ${_colorLiteral(r.resolveColorHex(accent['sand-600']))};',
  );
  b.writeln(
    '  static const Color sand700 = ${_colorLiteral(r.resolveColorHex(accent['sand-700']))};',
  );
  b.writeln(
    '  static const Color ink = ${_colorLiteral(r.resolveColorHex(accent['ink']))};',
  );
  b.writeln(
    '  static const Color danger = ${_colorLiteral(r.resolveColorHex(status['danger']))};',
  );
  b.writeln(
    '  static const Color success = ${_colorLiteral(r.resolveColorHex(status['success']))};',
  );
  b.writeln(
    '  static const Color warning = ${_colorLiteral(r.resolveColorHex(status['warning']))};',
  );
  b.writeln('}');
  b.writeln('');
}

void _emitStaticThemes(StringBuffer b, _TokenResolver r) {
  final darkBg = r.mapAt('color.dark.bg');
  final darkBorder = r.mapAt('color.dark.border');
  final darkText = r.mapAt('color.dark.text');
  final darkAccent = r.mapAt('color.dark.accent');
  final darkState = r.mapAt('color.dark.state');
  final darkIcon = r.mapAt('color.dark.icon');
  final darkBadge = r.mapAt('color.dark.badge');
  final darkTint = r.mapAt('color.dark.tint');
  final darkDanger = r.mapAt('color.dark.danger');
  final darkStatusTint = r.mapAt('color.dark.statusTint');
  final e1InsetTop = r.resolveColorWithAlpha(r.mapAt('elevation.e1.insetTop'));

  final compBadge = r.mapAt('component.badge');
  final compBadgeNeutral = _asMap(compBadge['neutral']);
  final compBadgeScrim = _asMap(compBadge['coverScrim']);
  final compSkeleton = r.mapAt('component.skeleton');
  final compProgress = r.mapAt('component.progress');
  final compControl = r.mapAt('component.control');
  final compCheckbox = _asMap(compControl['checkbox']);
  final compSwitch = _asMap(compControl['switch']);
  final compSliderH = _asMap(compControl['sliderHorizontal']);

  final darkThemeNeutral = r.mapAt('themes.dark.neutral');
  final light = r.resolveNode(r.valueAt('themes.light')) as Map<String, Object?>;
  final lightBorder = _asMap(light['border']);
  final lightState = _asMap(light['state']);
  final lightAccentScale = _asMap(light['accentScale']);
  final lightNeutral = _asMap(light['neutral']);
  final lightShadow = _asMap(light['shadow']);
  final lightIcon = _asMap(light['icon']);
  final lightBadge = _asMap(light['badge']);
  final lightTint = _asMap(light['tint']);
  final lightDanger = _asMap(light['danger']);

  final success = r.resolveColorHex(r.valueAt('color.primitive.status.success'));
  final warning = r.resolveColorHex(r.valueAt('color.primitive.status.warning'));

  final darkWarningTint = _asMap(darkStatusTint['warning']);
  final darkSuccessTint = _asMap(darkStatusTint['success']);
  final darkStopAfter = _asMap(darkTint['stopAfterBadge']);
  final darkChipSel = _asMap(darkTint['chipSelected']);
  final darkChipFilter = _asMap(darkTint['chipSelectedFilter']);
  final darkChipPress = _asMap(darkTint['chipPressed']);

  final coverScrimAlpha = (compBadgeScrim['alpha'] as num).toDouble();
  final badgeNeutralFillAlpha =
      (_asMap(compBadgeNeutral['fill'])['alpha'] as num).toDouble();
  final badgeNeutralRingAlpha =
      (_asMap(compBadgeNeutral['ring'])['alpha'] as num).toDouble();
  final skelBaseAlpha = (_asMap(compSkeleton['base'])['alpha'] as num).toDouble();
  final skelHiAlpha =
      (_asMap(compSkeleton['highlight'])['alpha'] as num).toDouble();
  final skelStaticAlpha =
      (_asMap(compSkeleton['reducedMotionStatic'])['alpha'] as num).toDouble();
  final progTrackAlpha =
      (_asMap(compProgress['track'])['alpha'] as num).toDouble();
  final sliderTrackAlpha =
      (_asMap(compSliderH['trackFill'])['alpha'] as num).toDouble();
  final sliderVolTrackAlpha =
      (_asMap(compSliderH['volumeTrackFill'])['alpha'] as num).toDouble();
  final cbRingAlpha =
      (_asMap(compCheckbox['uncheckedRing'])['alpha'] as num).toDouble();
  final swRingAlpha = (_asMap(compSwitch['offRing'])['alpha'] as num).toDouble();

  b.writeln('/// Static colour role sets for Default, Dark, and Light themes.');
  b.writeln('abstract final class V2StaticThemes {');

  // Default theme
  _emitColorRolesConst(b, 'defaultTheme', {
    'brightness': 'Brightness.dark',
    'well': _colorLiteral(r.resolveColorHex(darkBg['well'])),
    'ground': _colorLiteral(r.resolveColorHex(darkBg['ground'])),
    'surface1': _colorLiteral(r.resolveColorHex(darkBg['surface1'])),
    'surface2': _colorLiteral(r.resolveColorHex(darkBg['surface2'])),
    'surface3': _colorLiteral(r.resolveColorHex(darkBg['surface3'])),
    'borderSubtle': _colorLiteral(r.resolveColorWithAlpha(darkBorder['subtle'])),
    'borderDefault': _colorLiteral(r.resolveColorWithAlpha(darkBorder['default'])),
    'borderStrong': _colorLiteral(r.resolveColorWithAlpha(darkBorder['strong'])),
    'borderInsetDark': _colorLiteral(r.resolveColorWithAlpha(darkBorder['insetDark'])),
    'borderInsetLight': _colorLiteral(e1InsetTop),
    'textPrimary': _colorLiteral(r.resolveColorHex(darkText['primary'])),
    'textSecondary': _colorLiteral(r.resolveColorHex(darkText['secondary'])),
    'textTertiary': _colorLiteral(r.resolveColorHex(darkText['tertiary'])),
    'textDisabled': _colorLiteral(r.resolveColorHex(darkText['disabled'])),
    'textOnAccent': _colorLiteral(r.resolveColorHex(darkText['onAccent'])),
    'iconInactive': _colorLiteral(r.resolveColorHex(darkIcon['inactive'])),
    'badgeNeutralText': _colorLiteral(r.resolveColorHex(darkBadge['neutralText'])),
    'badgeNeutralFill': _colorLiteral(r.resolveColorWithAlpha(compBadgeNeutral['fill'])),
    'badgeNeutralRing': _colorLiteral(r.resolveColorWithAlpha(compBadgeNeutral['ring'])),
    'badgeCoverScrim': _colorLiteral(r.resolveColorWithAlpha(compBadgeScrim)),
    'accent': _colorLiteral(r.resolveColorHex(darkAccent['default'])),
    'accentHover': _colorLiteral(r.resolveColorHex(darkAccent['hover'])),
    'accentPressed': _colorLiteral(r.resolveColorHex(darkAccent['pressed'])),
    'accentSubtle': _colorLiteral(r.resolveColorWithAlpha(darkAccent['subtle'])),
    'accentText': _colorLiteral(r.resolveColorHex(darkAccent['text'])),
    'tintNowPlayingRow': _colorLiteral(r.resolveColorWithAlpha(darkTint['nowPlayingRow'])),
    'tintSelectedRow': _colorLiteral(r.resolveColorWithAlpha(darkTint['selectedRow'])),
    'tintSelectedRowRing': _colorLiteral(r.resolveColorWithAlpha(darkTint['selectedRowRing'])),
    'tintSelectedRowMulti': _colorLiteral(r.resolveColorWithAlpha(darkTint['selectedRowMulti'])),
    'tintNavItemActive': _colorLiteral(r.resolveColorWithAlpha(darkTint['navItemActive'])),
    'tintSettingsTabActive': _colorLiteral(r.resolveColorWithAlpha(darkTint['settingsTabActive'])),
    'tintStopAfterFill': _colorLiteral(r.resolveColorWithAlpha(darkStopAfter['fill'])),
    'tintStopAfterRing': _colorLiteral(r.resolveColorWithAlpha(darkStopAfter['ring'])),
    'tintChipSelectedFill': _colorLiteral(r.resolveColorWithAlpha(darkChipSel['fill'])),
    'tintChipSelectedRing': _colorLiteral(r.resolveColorWithAlpha(darkChipSel['ring'])),
    'tintChipSelectedFilterFill': _colorLiteral(r.resolveColorWithAlpha(darkChipFilter['fill'])),
    'tintChipSelectedFilterRing': _colorLiteral(r.resolveColorWithAlpha(darkChipFilter['ring'])),
    'tintChipPressedFill': _colorLiteral(r.resolveColorWithAlpha(darkChipPress['fill'])),
    'tintChipPressedRing': _colorLiteral(r.resolveColorWithAlpha(darkChipPress['ring'])),
    'stateHover': _colorLiteral(r.resolveColorWithAlpha(darkState['hover'])),
    'statePressed': _colorLiteral(r.resolveColorWithAlpha(darkState['pressed'])),
    'stateSelected': _colorLiteral(r.resolveColorWithAlpha(darkState['selected'])),
    'stateFocusRing': _colorLiteral(r.resolveColorHex(darkState['focusRing'])),
    'stateScrim': _colorLiteral(r.resolveColorWithAlpha(darkState['scrim'])),
    'danger': _colorLiteral(r.resolveColorHex(darkDanger['base'])),
    'dangerSubtleFill': _colorLiteral(r.resolveColorWithAlpha(darkDanger['subtleFill'])),
    'dangerTileFill': _colorLiteral(r.resolveColorWithAlpha(darkDanger['tileFill'])),
    'dangerInlineFill': _colorLiteral(r.resolveColorWithAlpha(darkDanger['inlineFill'])),
    'dangerBorder': _colorLiteral(r.resolveColorWithAlpha(darkDanger['border'])),
    'dangerClosePressed': _colorLiteral(r.resolveColorWithAlpha(darkDanger['closeButtonPressed'])),
    'success': _colorLiteral(success),
    'successFill': _colorLiteral(r.resolveColorWithAlpha(darkSuccessTint['fill'])),
    'successRing': _colorLiteral(r.resolveColorWithAlpha(darkSuccessTint['ring'])),
    'warning': _colorLiteral(warning),
    'warningFill': _colorLiteral(r.resolveColorWithAlpha(darkWarningTint['fill'])),
    'warningRing': _colorLiteral(r.resolveColorWithAlpha(darkWarningTint['ring'])),
    'skeletonBase': _colorLiteral(r.resolveColorWithAlpha(compSkeleton['base'])),
    'skeletonHighlight': _colorLiteral(r.resolveColorWithAlpha(compSkeleton['highlight'])),
    'skeletonReducedStatic': _colorLiteral(r.resolveColorWithAlpha(compSkeleton['reducedMotionStatic'])),
    'progressTrack': _colorLiteral(r.resolveColorWithAlpha(compProgress['track'])),
    'sliderTrackFill': _colorLiteral(r.resolveColorWithAlpha(compSliderH['trackFill'])),
    'sliderVolumeTrackFill': _colorLiteral(r.resolveColorWithAlpha(compSliderH['volumeTrackFill'])),
    'checkboxUncheckedRing': _colorLiteral(r.resolveColorWithAlpha(compCheckbox['uncheckedRing'])),
    'switchOffRing': _colorLiteral(r.resolveColorWithAlpha(compSwitch['offRing'])),
    'switchOffThumb': _colorLiteral(r.resolveColorHex(compSwitch['offThumb'])),
    'shadowColor': 'Color(0xFF000000)',
    'shadowAlphaMultiplier': '1.0',
  });

  // Dark theme (near-black neutral ramp, sand accent unchanged)
  final darkN0Hex = r.resolveColorHex(darkThemeNeutral['n0']);
  final darkN9Hex = r.resolveColorHex(darkThemeNeutral['n9']);
  _emitColorRolesConst(b, 'darkTheme', {
    'brightness': 'Brightness.dark',
    'well': _colorLiteral(darkN0Hex),
    'ground': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n1'])),
    'surface1': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n2'])),
    'surface2': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n3'])),
    'surface3': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n4'])),
    'borderSubtle': _colorLiteral(r.resolveColorWithAlpha(darkBorder['subtle'])),
    'borderDefault': _colorLiteral(r.resolveColorWithAlpha(darkBorder['default'])),
    'borderStrong': _colorLiteral(r.resolveColorWithAlpha(darkBorder['strong'])),
    'borderInsetDark': _colorLiteral(r.resolveColorWithAlpha(darkBorder['insetDark'])),
    'borderInsetLight': _colorLiteral(e1InsetTop),
    'textPrimary': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n10'])),
    'textSecondary': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n8'])),
    'textTertiary': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n7'])),
    'textDisabled': _colorLiteral(r.resolveColorHex(darkThemeNeutral['n6'])),
    'textOnAccent': _colorLiteral(r.resolveColorHex(darkText['onAccent'])),
    'iconInactive': _colorLiteral(darkN9Hex),
    'badgeNeutralText': _colorLiteral(darkN9Hex),
    'badgeNeutralFill': _colorLiteral(r.resolveColorWithAlpha(compBadgeNeutral['fill'])),
    'badgeNeutralRing': _colorLiteral(r.resolveColorWithAlpha(compBadgeNeutral['ring'])),
    'badgeCoverScrim': _colorLiteral(_applyAlpha(darkN0Hex, coverScrimAlpha)),
    'accent': _colorLiteral(r.resolveColorHex(darkAccent['default'])),
    'accentHover': _colorLiteral(r.resolveColorHex(darkAccent['hover'])),
    'accentPressed': _colorLiteral(r.resolveColorHex(darkAccent['pressed'])),
    'accentSubtle': _colorLiteral(r.resolveColorWithAlpha(darkAccent['subtle'])),
    'accentText': _colorLiteral(r.resolveColorHex(darkAccent['text'])),
    'tintNowPlayingRow': _colorLiteral(r.resolveColorWithAlpha(darkTint['nowPlayingRow'])),
    'tintSelectedRow': _colorLiteral(r.resolveColorWithAlpha(darkTint['selectedRow'])),
    'tintSelectedRowRing': _colorLiteral(r.resolveColorWithAlpha(darkTint['selectedRowRing'])),
    'tintSelectedRowMulti': _colorLiteral(r.resolveColorWithAlpha(darkTint['selectedRowMulti'])),
    'tintNavItemActive': _colorLiteral(r.resolveColorWithAlpha(darkTint['navItemActive'])),
    'tintSettingsTabActive': _colorLiteral(r.resolveColorWithAlpha(darkTint['settingsTabActive'])),
    'tintStopAfterFill': _colorLiteral(r.resolveColorWithAlpha(darkStopAfter['fill'])),
    'tintStopAfterRing': _colorLiteral(r.resolveColorWithAlpha(darkStopAfter['ring'])),
    'tintChipSelectedFill': _colorLiteral(r.resolveColorWithAlpha(darkChipSel['fill'])),
    'tintChipSelectedRing': _colorLiteral(r.resolveColorWithAlpha(darkChipSel['ring'])),
    'tintChipSelectedFilterFill': _colorLiteral(r.resolveColorWithAlpha(darkChipFilter['fill'])),
    'tintChipSelectedFilterRing': _colorLiteral(r.resolveColorWithAlpha(darkChipFilter['ring'])),
    'tintChipPressedFill': _colorLiteral(r.resolveColorWithAlpha(darkChipPress['fill'])),
    'tintChipPressedRing': _colorLiteral(r.resolveColorWithAlpha(darkChipPress['ring'])),
    'stateHover': _colorLiteral(r.resolveColorWithAlpha(darkState['hover'])),
    'statePressed': _colorLiteral(r.resolveColorWithAlpha(darkState['pressed'])),
    'stateSelected': _colorLiteral(r.resolveColorWithAlpha(darkState['selected'])),
    'stateFocusRing': _colorLiteral(r.resolveColorHex(darkState['focusRing'])),
    'stateScrim': _colorLiteral(r.resolveColorWithAlpha(darkState['scrim'])),
    'danger': _colorLiteral(r.resolveColorHex(darkDanger['base'])),
    'dangerSubtleFill': _colorLiteral(r.resolveColorWithAlpha(darkDanger['subtleFill'])),
    'dangerTileFill': _colorLiteral(r.resolveColorWithAlpha(darkDanger['tileFill'])),
    'dangerInlineFill': _colorLiteral(r.resolveColorWithAlpha(darkDanger['inlineFill'])),
    'dangerBorder': _colorLiteral(r.resolveColorWithAlpha(darkDanger['border'])),
    'dangerClosePressed': _colorLiteral(r.resolveColorWithAlpha(darkDanger['closeButtonPressed'])),
    'success': _colorLiteral(success),
    'successFill': _colorLiteral(r.resolveColorWithAlpha(darkSuccessTint['fill'])),
    'successRing': _colorLiteral(r.resolveColorWithAlpha(darkSuccessTint['ring'])),
    'warning': _colorLiteral(warning),
    'warningFill': _colorLiteral(r.resolveColorWithAlpha(darkWarningTint['fill'])),
    'warningRing': _colorLiteral(r.resolveColorWithAlpha(darkWarningTint['ring'])),
    'skeletonBase': _colorLiteral(r.resolveColorWithAlpha(compSkeleton['base'])),
    'skeletonHighlight': _colorLiteral(r.resolveColorWithAlpha(compSkeleton['highlight'])),
    'skeletonReducedStatic': _colorLiteral(r.resolveColorWithAlpha(compSkeleton['reducedMotionStatic'])),
    'progressTrack': _colorLiteral(r.resolveColorWithAlpha(compProgress['track'])),
    'sliderTrackFill': _colorLiteral(r.resolveColorWithAlpha(compSliderH['trackFill'])),
    'sliderVolumeTrackFill': _colorLiteral(r.resolveColorWithAlpha(compSliderH['volumeTrackFill'])),
    'checkboxUncheckedRing': _colorLiteral(r.resolveColorWithAlpha(compCheckbox['uncheckedRing'])),
    'switchOffRing': _colorLiteral(r.resolveColorWithAlpha(compSwitch['offRing'])),
    'switchOffThumb': _colorLiteral(darkN9Hex),
    'shadowColor': 'Color(0xFF000000)',
    'shadowAlphaMultiplier': '1.0',
  });

  // Light theme (resolved via themes.light.$ref -> color.light; `{neutral.*}`
  // inside color.light refers to `color.light.neutral`).
  String resolveLightNeutralRef(Object? node) {
    if (node is String && node.startsWith('{neutral.') && node.endsWith('}')) {
      final key = node.substring('{neutral.'.length, node.length - 1);
      return r.resolveColorHex(lightNeutral[key]);
    }
    return r.resolveColorHex(node);
  }

  final lightInkHex = r.resolveColorHex(light['ink']);
  final lightWellHex = r.resolveColorHex(light['well']);
  final lightAccentHex = r.resolveColorHex(light['accent']);
  final lightShadowColor = r.resolveColorHex(lightShadow['color']);
  final lightShadowMul = (lightShadow['alphaMultiplier'] as num).toDouble();
  final lightIconInactiveHex = resolveLightNeutralRef(lightIcon['inactive']);
  final lightBadgeNeutralTextHex =
      resolveLightNeutralRef(lightBadge['neutralText']);
  final lightChipSel = _asMap(lightTint['chipSelected']);
  final lightDangerBaseHex = r.resolveColorHex(lightDanger['base']);

  _emitColorRolesConst(b, 'lightTheme', {
    'brightness': 'Brightness.light',
    'well': _colorLiteral(lightWellHex),
    'ground': _colorLiteral(r.resolveColorHex(light['ground'])),
    'surface1': _colorLiteral(r.resolveColorHex(light['surface1'])),
    'surface2': _colorLiteral(r.resolveColorHex(light['surface2'])),
    'surface3': _colorLiteral(r.resolveColorHex(light['surface3'])),
    'borderSubtle': _colorLiteral(r.resolveColorWithAlpha(lightBorder['subtle'])),
    'borderDefault': _colorLiteral(r.resolveColorWithAlpha(lightBorder['default'])),
    'borderStrong': _colorLiteral(r.resolveColorWithAlpha(lightBorder['strong'])),
    'borderInsetDark': _colorLiteral(_applyAlpha(lightInkHex, 0.08)),
    'borderInsetLight': _colorLiteral(r.resolveColorWithAlpha(lightBorder['insetLight'])),
    'textPrimary': _colorLiteral(r.resolveColorHex(light['textPrimary'])),
    'textSecondary': _colorLiteral(r.resolveColorHex(light['textSecondary'])),
    'textTertiary': _colorLiteral(r.resolveColorHex(light['textTertiary'])),
    'textDisabled': _colorLiteral(r.resolveColorHex(lightNeutral['n6'])),
    'textOnAccent': _colorLiteral(r.resolveColorHex(light['onAccent'])),
    'iconInactive': _colorLiteral(lightIconInactiveHex),
    'badgeNeutralText': _colorLiteral(lightBadgeNeutralTextHex),
    'badgeNeutralFill': _colorLiteral(_applyAlpha(lightInkHex, badgeNeutralFillAlpha)),
    'badgeNeutralRing': _colorLiteral(_applyAlpha(lightInkHex, badgeNeutralRingAlpha)),
    'badgeCoverScrim': _colorLiteral(_applyAlpha(lightWellHex, coverScrimAlpha)),
    'accent': _colorLiteral(lightAccentHex),
    'accentHover': _colorLiteral(r.resolveColorHex(lightAccentScale['400'])),
    'accentPressed': _colorLiteral(r.resolveColorHex(lightAccentScale['600'])),
    'accentSubtle': _colorLiteral(r.resolveColorWithAlpha(lightState['accentSubtle'])),
    'accentText': _colorLiteral(lightAccentHex),
    'tintNowPlayingRow': _colorLiteral(r.resolveColorWithAlpha(lightTint['nowPlayingRow'])),
    'tintSelectedRow': _colorLiteral(r.resolveColorWithAlpha(lightTint['selectedRow'])),
    'tintSelectedRowRing': _colorLiteral(r.resolveColorWithAlpha(lightTint['selectedRowRing'])),
    'tintSelectedRowMulti': _colorLiteral(r.resolveColorWithAlpha(lightTint['selectedRowMulti'])),
    'tintNavItemActive': _colorLiteral(r.resolveColorWithAlpha(lightTint['navItemActive'])),
    'tintSettingsTabActive': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkTint['settingsTabActive'])['alpha'] as num).toDouble())),
    'tintStopAfterFill': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkStopAfter['fill'])['alpha'] as num).toDouble())),
    'tintStopAfterRing': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkStopAfter['ring'])['alpha'] as num).toDouble())),
    'tintChipSelectedFill': _colorLiteral(r.resolveColorWithAlpha(lightChipSel['fill'])),
    'tintChipSelectedRing': _colorLiteral(r.resolveColorWithAlpha(lightChipSel['ring'])),
    'tintChipSelectedFilterFill': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkChipFilter['fill'])['alpha'] as num).toDouble())),
    'tintChipSelectedFilterRing': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkChipFilter['ring'])['alpha'] as num).toDouble())),
    'tintChipPressedFill': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkChipPress['fill'])['alpha'] as num).toDouble())),
    'tintChipPressedRing': _colorLiteral(_applyAlpha(lightAccentHex, (_asMap(darkChipPress['ring'])['alpha'] as num).toDouble())),
    'stateHover': _colorLiteral(r.resolveColorWithAlpha(lightState['hover'])),
    'statePressed': _colorLiteral(r.resolveColorWithAlpha(lightState['pressed'])),
    'stateSelected': _colorLiteral(r.resolveColorWithAlpha(lightState['selected'])),
    'stateFocusRing': _colorLiteral(r.resolveColorHex(lightState['focusRing'])),
    'stateScrim': _colorLiteral(r.resolveColorWithAlpha(lightState['scrim'])),
    'danger': _colorLiteral(lightDangerBaseHex),
    'dangerSubtleFill': _colorLiteral(r.resolveColorWithAlpha(lightDanger['subtleFill'])),
    'dangerTileFill': _colorLiteral(r.resolveColorWithAlpha(lightDanger['tileFill'])),
    'dangerInlineFill': _colorLiteral(r.resolveColorWithAlpha(lightDanger['inlineFill'])),
    'dangerBorder': _colorLiteral(r.resolveColorWithAlpha(lightDanger['border'])),
    'dangerClosePressed': _colorLiteral(r.resolveColorWithAlpha(lightDanger['closeButtonPressed'])),
    'success': _colorLiteral(success),
    'successFill': _colorLiteral(_applyAlpha(success, (_asMap(darkSuccessTint['fill'])['alpha'] as num).toDouble())),
    'successRing': _colorLiteral(_applyAlpha(success, (_asMap(darkSuccessTint['ring'])['alpha'] as num).toDouble())),
    'warning': _colorLiteral(warning),
    'warningFill': _colorLiteral(_applyAlpha(warning, (_asMap(darkWarningTint['fill'])['alpha'] as num).toDouble())),
    'warningRing': _colorLiteral(_applyAlpha(warning, (_asMap(darkWarningTint['ring'])['alpha'] as num).toDouble())),
    'skeletonBase': _colorLiteral(_applyAlpha(lightInkHex, skelBaseAlpha)),
    'skeletonHighlight': _colorLiteral(_applyAlpha(lightInkHex, skelHiAlpha)),
    'skeletonReducedStatic': _colorLiteral(_applyAlpha(lightInkHex, skelStaticAlpha)),
    'progressTrack': _colorLiteral(_applyAlpha(lightInkHex, progTrackAlpha)),
    'sliderTrackFill': _colorLiteral(_applyAlpha(lightInkHex, sliderTrackAlpha)),
    'sliderVolumeTrackFill': _colorLiteral(_applyAlpha(lightInkHex, sliderVolTrackAlpha)),
    'checkboxUncheckedRing': _colorLiteral(_applyAlpha(lightInkHex, cbRingAlpha)),
    'switchOffRing': _colorLiteral(_applyAlpha(lightInkHex, swRingAlpha)),
    'switchOffThumb': _colorLiteral(lightIconInactiveHex),
    'shadowColor': _colorLiteral(lightShadowColor),
    'shadowAlphaMultiplier': _fmtDouble(lightShadowMul),
  });

  b.writeln('}');
  b.writeln('');
}

void _emitColorRolesConst(
  StringBuffer b,
  String name,
  Map<String, String> fields,
) {
  b.writeln('  static const V2ColorRoles $name = V2ColorRoles(');
  for (final e in fields.entries) {
    b.writeln('    ${e.key}: ${e.value},');
  }
  b.writeln('  );');
}

void _emitDynamicThemeSpecs(StringBuffer b, _TokenResolver r) {
  final song = r.mapAt('themes.song');
  final vivid = r.mapAt('themes.vivid');
  final songChroma = _extractLeadingDouble(
    _asMap(song['surfaceChroma'])['formula'] as String,
  );
  final vividChroma = _extractLeadingDouble(
    _asMap(vivid['surfaceChroma'])['formula'] as String,
  );
  final songAccent = _asMap(song['accent']);
  final vividAccent = _asMap(vivid['accent']);
  final songA400 = _parseOklchDynamic(songAccent['400'] as String);
  final songA500 = _parseOklchDynamic(songAccent['500'] as String);
  final songA600 = _parseOklchDynamic(songAccent['600'] as String);
  final songInk = _parseOklchDynamic(song['ink'] as String);
  final vividA400 = _parseOklchDynamic(vividAccent['400'] as String);
  final vividA500 = _parseOklchDynamic(vividAccent['500'] as String);
  final vividA600 = _parseOklchDynamic(vividAccent['600'] as String);
  final vividAmbient = _asMap(vivid['ambient']);
  final songSample = _asMap(song['sampleTeal']);
  final vividSample = _asMap(vivid['sampleTeal']);
  final vividColours = (vividAmbient['colours'] as List)
      .cast<String>()
      .map(_parseOklchDynamic)
      .toList();

  b.writeln('/// Dynamic theme derivation constants from `themes.song` and `themes.vivid`.');
  b.writeln('abstract final class V2DynamicThemeTokens {');
  b.writeln('  static const double minCoverChroma = 0.03;');
  b.writeln('  static const double surfaceChromaFloorFactor = 0.55;');
  b.writeln('  static const double surfaceChromaRampFactor = 0.45;');
  b.writeln('  static const int songUpdateMs = ${(song['updateMs'] as num).toInt()};');
  b.writeln('  static const double songSurfaceChromaBase = ${_fmtDouble(songChroma)};');
  b.writeln('  static const double songAccent400L = ${_fmtDouble(songA400.$1)};');
  b.writeln('  static const double songAccent400C = ${_fmtDouble(songA400.$2)};');
  b.writeln('  static const double songAccent500L = ${_fmtDouble(songA500.$1)};');
  b.writeln('  static const double songAccent500C = ${_fmtDouble(songA500.$2)};');
  b.writeln('  static const double songAccent600L = ${_fmtDouble(songA600.$1)};');
  b.writeln('  static const double songAccent600C = ${_fmtDouble(songA600.$2)};');
  b.writeln('  static const double songInkL = ${_fmtDouble(songInk.$1)};');
  b.writeln('  static const double songInkC = ${_fmtDouble(songInk.$2)};');
  b.writeln('  static const double songSampleTealHue = ${_fmtDouble((songSample['hue'] as num).toDouble())};');
  b.writeln('  static const Color songSampleTealN1 = ${_colorLiteral(r.resolveColorHex(songSample['n1']))};');
  b.writeln('  static const Color songSampleTealN2 = ${_colorLiteral(r.resolveColorHex(songSample['n2']))};');
  b.writeln('  static const Color songSampleTealAccent500 = ${_colorLiteral(r.resolveColorHex(songSample['accent500']))};');
  b.writeln('  static const double vividSurfaceChromaBase = ${_fmtDouble(vividChroma)};');
  b.writeln('  static const double vividAccent400L = ${_fmtDouble(vividA400.$1)};');
  b.writeln('  static const double vividAccent400C = ${_fmtDouble(vividA400.$2)};');
  b.writeln('  static const double vividAccent500L = ${_fmtDouble(vividA500.$1)};');
  b.writeln('  static const double vividAccent500C = ${_fmtDouble(vividA500.$2)};');
  b.writeln('  static const double vividAccent600L = ${_fmtDouble(vividA600.$1)};');
  b.writeln('  static const double vividAccent600C = ${_fmtDouble(vividA600.$2)};');
  b.writeln('  static const int vividAmbientBlobs = ${(vividAmbient['blobs'] as num).toInt()};');
  final opacity = (vividAmbient['opacity'] as List).cast<num>();
  final blurPx = (vividAmbient['blurPx'] as List).cast<num>();
  final loopSec = (vividAmbient['loopSeconds'] as List).cast<num>();
  b.writeln('  static const List<double> vividAmbientOpacity = [${opacity.map((n) => _fmtDouble(n.toDouble())).join(', ')}];');
  b.writeln('  static const List<double> vividAmbientBlurPx = [${blurPx.map((n) => _fmtDouble(n.toDouble())).join(', ')}];');
  b.writeln('  static const List<int> vividAmbientLoopSeconds = [${loopSec.map((n) => n.toInt()).join(', ')}];');
  b.writeln(
    '  static const List<V2OklchSpec> vividAmbientColorOffsets = [${vividColours.map((c) => 'V2OklchSpec(${_fmtDouble(c.$1)}, ${_fmtDouble(c.$2)}, ${_fmtDouble(c.$3)})').join(', ')}];',
  );
  b.writeln('  static const Color vividSampleTealN1 = ${_colorLiteral(r.resolveColorHex(vividSample['n1']))};');
  b.writeln('  static const Color vividSampleTealN2 = ${_colorLiteral(r.resolveColorHex(vividSample['n2']))};');
  b.writeln('  static const Color vividSampleTealAccent500 = ${_colorLiteral(r.resolveColorHex(vividSample['accent500']))};');
  b.writeln('}');
  b.writeln('');
}

void _emitTypography(StringBuffer b, _TokenResolver r) {
  final family = r.mapAt('font.family');
  final scale = r.mapAt('font.scale');
  final ar = r.mapAt('font.arabicAdjust');

  String cleanFamily(String raw) {
    final idx = raw.indexOf(' (');
    return idx >= 0 ? raw.substring(0, idx).trim() : raw.trim();
  }

  b.writeln('/// Font families and Arabic adjustments from `font`.');
  b.writeln('abstract final class V2FontTokens {');
  b.writeln("  static const String familyEn = '${cleanFamily(family['en'] as String)}';");
  b.writeln("  static const String familyAr = '${cleanFamily(family['ar'] as String)}';");
  b.writeln("  static const String familyMono = '${cleanFamily(family['mono'] as String)}';");
  b.writeln('  static const double arabicSizeDelta = ${_fmtDouble((ar['sizeDelta'] as num).toDouble())};');
  b.writeln('  static const double arabicLineHeightMultiplier = ${_fmtDouble((ar['lineHeightMultiplier'] as num).toDouble())};');
  b.writeln('  static const double arabicTrackingEm = ${_fmtDouble((ar['trackingEm'] as num).toDouble())};');
  b.writeln('  static const bool arabicUppercase = ${ar['uppercase'] as bool};');
  b.writeln('}');
  b.writeln('');

  b.writeln('/// Type scale tokens from `font.scale`.');
  b.writeln('abstract final class V2TypeScale {');
  for (final entry in scale.entries) {
    final m = _asMap(entry.value);
    final size = (m['size'] as num).toDouble();
    final line = (m['line'] as num).toDouble();
    final weight = (m['weight'] as num).toInt();
    final tracking = (m['trackingEm'] as num).toDouble();
    final upper = (m['case'] is String) && (m['case'] as String).contains('upper');
    b.writeln(
      '  static const V2TypeSpec ${entry.key} = V2TypeSpec(size: ${_fmtDouble(size)}, lineHeight: ${_fmtDouble(line)}, weight: FontWeight.w$weight, trackingEm: ${_fmtDouble(tracking)}${upper ? ', uppercaseEnOnly: true' : ''});',
    );
  }
  b.writeln('}');
  b.writeln('');
}

void _emitSpace(StringBuffer b, _TokenResolver r) {
  final space = r.mapAt('space');
  b.writeln('/// Spacing tokens (4 px grid) from `space`.');
  b.writeln('abstract final class V2Space {');
  for (final entry in space.entries) {
    b.writeln('  static const double s${entry.key} = ${_fmtDouble((entry.value as num).toDouble())};');
  }
  b.writeln('}');
  b.writeln('');
}

void _emitLayout(StringBuffer b, _TokenResolver r) {
  final l = r.mapAt('layout');
  final cols = (l['gridColumns'] as List).cast<num>();
  final item = _asMap(l['sidebarCollapsedItem']);
  final panel = _asMap(l['sidebarCollapsedPanel']);
  final padParts = (panel['padding'] as String).trim().split(RegExp(r'\s+')).map(double.parse).toList();
  final winMin = _asMap(l['windowMin']);
  final ch = _asMap(l['controlHeight']);

  b.writeln('/// Desktop layout dimensions from `layout`.');
  b.writeln('abstract final class V2Layout {');
  b.writeln('  static const double gutter = ${_fmtDouble((l['gutter'] as num).toDouble())};');
  b.writeln('  static const double titleBarHeight = ${_fmtDouble((l['titleBarHeight'] as num).toDouble())};');
  b.writeln('  static const double contentTop = ${_fmtDouble((l['contentTop'] as num).toDouble())};');
  b.writeln('  static const double gridMinCardWidth = ${_fmtDouble((l['gridMinCardWidth'] as num).toDouble())};');
  b.writeln('  static const int gridColumnsMin = ${cols[0].toInt()};');
  b.writeln('  static const int gridColumnsMax = ${cols[1].toInt()};');
  b.writeln('  static const double gridColumnsGap = ${_fmtDouble((l['gridColumnsGap'] as num).toDouble())};');
  b.writeln('  static const double captionButtonWidth = ${_fmtDouble((l['captionButtonWidth'] as num).toDouble())};');
  b.writeln('  static const double sidebarWidth = ${_fmtDouble((l['sidebarWidth'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsed = ${_fmtDouble((l['sidebarCollapsed'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsedItemWidth = ${_fmtDouble((item['w'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsedItemHeight = ${_fmtDouble((item['h'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsedItemRadius = ${_fmtDouble((item['radius'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsedPanelPaddingV = ${_fmtDouble(padParts[0])};');
  b.writeln('  static const double sidebarCollapsedPanelPaddingH = ${_fmtDouble(padParts[1])};');
  b.writeln('  static const double sidebarCollapsedPanelRadius = ${_fmtDouble((panel['radius'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsedMainLeft = ${_fmtDouble((panel['mainLeft'] as num).toDouble())};');
  b.writeln('  static const double sidebarCollapsedMainWidth = ${_fmtDouble((panel['mainWidth'] as num).toDouble())};');
  b.writeln('  static const double playerBarHeight = ${_fmtDouble((l['playerBarHeight'] as num).toDouble())};');
  b.writeln('  static const double dockedPanelWidth = ${_fmtDouble((l['dockedPanelWidth'] as num).toDouble())};');
  b.writeln('  static const double windowMinWidth = ${_fmtDouble((winMin['w'] as num).toDouble())};');
  b.writeln('  static const double windowMinHeight = ${_fmtDouble((winMin['h'] as num).toDouble())};');
  b.writeln('  static const double contentMaxWidth = ${_fmtDouble((l['contentMaxWidth'] as num).toDouble())};');
  b.writeln('  static const double controlHeightSm = ${_fmtDouble((ch['sm'] as num).toDouble())};');
  b.writeln('  static const double controlHeightMd = ${_fmtDouble((ch['md'] as num).toDouble())};');
  b.writeln('  static const double controlHeightLg = ${_fmtDouble((ch['lg'] as num).toDouble())};');
  b.writeln('  static const double controlHeightXl = ${_fmtDouble((ch['xl'] as num).toDouble())};');
  b.writeln('  static const double minHitTarget = ${_fmtDouble((l['minHitTarget'] as num).toDouble())};');
  b.writeln('}');
  b.writeln('');
}

void _emitRadius(StringBuffer b, _TokenResolver r) {
  final rad = r.mapAt('radius');
  final cover = _asMap(rad['cover']);
  b.writeln('/// Corner radius tokens from `radius`.');
  b.writeln('abstract final class V2Radius {');
  for (final k in ['control', 'controlLarge', 'xs', 'sm', 'md', 'lg', 'xl', 'full']) {
    b.writeln('  static const double $k = ${_fmtDouble((rad[k] as num).toDouble())};');
  }
  b.writeln('  static const double coverGrid = ${_fmtDouble((cover['grid'] as num).toDouble())};');
  b.writeln('}');
  b.writeln('');
}

void _emitElevation(StringBuffer b, _TokenResolver r) {
  final elev = r.mapAt('elevation');
  final lightShadow = r.mapAt('color.light.shadow');
  final lightShadowHex = r.resolveColorHex(lightShadow['color']);
  final lightShadowMul = (lightShadow['alphaMultiplier'] as num).toDouble();
  final lightInsetTop = r.resolveColorWithAlpha(r.mapAt('color.light.border.insetLight'));
  final lightInk = r.resolveColorHex(r.valueAt('color.light.ink'));
  final lightInsetBottom = _applyAlpha(lightInk, 0.08);
  final lightWellFill = r.resolveColorHex(r.valueAt('color.light.well'));

  String emitShadows(List<Object?> list, {String? overrideHex, double alphaMul = 1.0}) {
    if (list.isEmpty) return '[]';
    final parts = <String>[];
    for (final item in list) {
      final m = _asMap(item);
      final x = (m['x'] as num).toDouble();
      final y = (m['y'] as num).toDouble();
      final blur = (m['blur'] as num).toDouble();
      final spread = ((m['spread'] as num?) ?? 0).toDouble();
      final baseHex = overrideHex ?? r.resolveColorHex(m['color']);
      final alpha = (m['alpha'] as num).toDouble() * alphaMul;
      parts.add(
        'BoxShadow(offset: Offset(${_fmtDouble(x)}, ${_fmtDouble(y)}), blurRadius: ${_fmtDouble(blur)}, spreadRadius: ${_fmtDouble(spread)}, color: ${_colorLiteral(_applyAlpha(baseHex, alpha))})',
      );
    }
    return '[${parts.join(', ')}]';
  }

  b.writeln('/// Static elevation tokens from `elevation` (dark base + light variant).');
  b.writeln('abstract final class V2Elevation {');
  for (final level in ['e0', 'e1', 'e2', 'e3', 'e4']) {
    final m = _asMap(elev[level]);
    final shadows = (m['shadow'] as List).cast<Object?>();
    final insetTop = m.containsKey('insetTop')
        ? _colorLiteral(r.resolveColorWithAlpha(m['insetTop']))
        : 'null';
    final insetBottom = m.containsKey('insetBottom')
        ? _colorLiteral(r.resolveColorWithAlpha(m['insetBottom']))
        : 'null';
    b.writeln(
      '  static const V2ElevationLevel $level = V2ElevationLevel(shadows: ${emitShadows(shadows)}, insetTop: $insetTop, insetBottom: $insetBottom);',
    );
  }
  for (final level in ['e0', 'e1', 'e2', 'e3', 'e4']) {
    final m = _asMap(elev[level]);
    final shadows = (m['shadow'] as List).cast<Object?>();
    final hasInset = m.containsKey('insetTop') || m.containsKey('insetBottom');
    final insetTop = hasInset ? _colorLiteral(lightInsetTop) : 'null';
    final insetBottom = hasInset ? _colorLiteral(lightInsetBottom) : 'null';
    final lightName = 'light${level[0].toUpperCase()}${level.substring(1)}';
    b.writeln(
      '  static const V2ElevationLevel $lightName = V2ElevationLevel(shadows: ${emitShadows(shadows, overrideHex: lightShadowHex, alphaMul: lightShadowMul)}, insetTop: $insetTop, insetBottom: $insetBottom);',
    );
  }

  final well = _asMap(elev['well']);
  final wellFill = r.resolveColorHex(well['fill']);
  final wellShadows = (well['innerShadow'] as List).cast<Object?>();
  final wellEdge = _asMap(well['edgeLight']);
  b.writeln(
    '  static const V2WellSpec well = V2WellSpec(fill: ${_colorLiteral(wellFill)}, innerShadows: ${emitShadows(wellShadows)}, edgeLightOffset: Offset(${_fmtDouble((wellEdge['x'] as num).toDouble())}, ${_fmtDouble((wellEdge['y'] as num).toDouble())}), edgeLightColor: ${_colorLiteral(r.resolveColorWithAlpha(wellEdge))});',
  );
  b.writeln(
    '  static const V2WellSpec lightWell = V2WellSpec(fill: ${_colorLiteral(lightWellFill)}, innerShadows: ${emitShadows(wellShadows, overrideHex: lightShadowHex, alphaMul: lightShadowMul)}, edgeLightOffset: Offset(${_fmtDouble((wellEdge['x'] as num).toDouble())}, ${_fmtDouble((wellEdge['y'] as num).toDouble())}), edgeLightColor: ${_colorLiteral(lightInsetTop)});',
  );
  b.writeln('}');
  b.writeln('');
}

void _emitGlass(StringBuffer b, _TokenResolver r) {
  final glass = r.mapAt('glass');
  final surfaces = (glass['surfaces'] as List).cast<String>();
  final full = _asMap(glass['full']);
  final adaptive = _asMap(full['adaptive']);
  final alphaRange = (adaptive['alphaRange'] as List).cast<num>();
  final brightRange = (adaptive['backdropBrightnessRange'] as List).cast<num>();
  final lightTheme = _asMap(r.resolveNode(glass['lightTheme']));
  final qualityLight = _asMap(glass['qualityLight']);
  final off = _asMap(glass['off']);
  final tiers = _asMap(glass['tiers']);
  final tierSoft = _asMap(tiers['soft']);
  final tierFloating = _asMap(tiers['floating']);
  final tierSheet = _asMap(tiers['sheet']);

  String emitTier(Map<String, Object?> t) =>
      'V2GlassTierSpec(alpha: ${_fmtDouble((t['alpha'] as num).toDouble())}, border: ${_colorLiteral(r.resolveColorWithAlpha(t['border']))}, specularTop: ${_colorLiteral(r.resolveColorWithAlpha(t['specularTop']))})';

  b.writeln('/// Glass surface tokens from `glass`.');
  b.writeln('abstract final class V2GlassTokens {');
  b.writeln(
    "  static const List<String> surfaces = [${surfaces.map((s) => "'$s'").join(', ')}];",
  );
  b.writeln(
    '  static const V2GlassAdaptiveSpec fullAdaptive = V2GlassAdaptiveSpec(alphaMin: ${_fmtDouble(alphaRange[0].toDouble())}, alphaMax: ${_fmtDouble(alphaRange[1].toDouble())}, backdropBrightnessMax: ${_fmtDouble(brightRange[0].toDouble())}, backdropBrightnessMin: ${_fmtDouble(brightRange[1].toDouble())});',
  );
  b.writeln(
    '  static const V2GlassSpec full = V2GlassSpec(fill: ${_colorLiteral(r.resolveColorWithAlpha(full['fill']))}, blur: ${_fmtDouble((full['blur'] as num).toDouble())}, saturate: ${_fmtDouble((full['saturate'] as num).toDouble())}, backdropBrightness: ${_fmtDouble((full['backdropBrightness'] as num).toDouble())}, border: ${_colorLiteral(r.resolveColorWithAlpha(full['border']))}, specularTop: ${_colorLiteral(r.resolveColorWithAlpha(full['specularTop']))}, insetBottom: ${_colorLiteral(r.resolveColorWithAlpha(full['insetBottom']))}, adaptive: fullAdaptive);',
  );
  b.writeln(
    '  static const V2GlassSpec lightTheme = V2GlassSpec(fill: ${_colorLiteral(r.resolveColorWithAlpha(lightTheme['fill']))}, blur: ${_fmtDouble((lightTheme['blur'] as num).toDouble())}, saturate: ${_fmtDouble((lightTheme['saturate'] as num).toDouble())}, backdropBrightness: ${_fmtDouble((lightTheme['backdropBrightness'] as num).toDouble())}, border: ${_colorLiteral(r.resolveColorWithAlpha(lightTheme['border']))});',
  );
  b.writeln('  /// derived');
  b.writeln(
    '  static const V2GlassSpec qualityLight = V2GlassSpec(fill: ${_colorLiteral(r.resolveColorWithAlpha(qualityLight['fill']))}, blur: ${_fmtDouble((qualityLight['blur'] as num).toDouble())});',
  );
  b.writeln(
    '  static const V2GlassSpec off = V2GlassSpec(fill: ${_colorLiteral(r.resolveColorWithAlpha(off['fill']))}, blur: ${_fmtDouble((off['blur'] as num).toDouble())});',
  );
  b.writeln('  static const V2GlassTierSpec tierSoft = ${emitTier(tierSoft)};');
  b.writeln('  static const V2GlassTierSpec tierFloating = ${emitTier(tierFloating)};');
  b.writeln('  static const V2GlassTierSpec tierSheet = ${emitTier(tierSheet)};');
  b.writeln('}');
  b.writeln('');
}

void _emitMotion(StringBuffer b, _TokenResolver r) {
  final m = r.mapAt('motion');
  final dur = _asMap(m['duration']);
  final ease = _asMap(m['easing']);
  final spring = _asMap(m['spring']);
  final press = _asMap(m['press']);
  final focus = _asMap(m['focus']);
  final hover = _asMap(m['hover']);
  final reduced = _asMap(m['reduced']);
  final reducedMs = _extractFirstInt(reduced['structural'] as String);
  final reducedSprings = (reduced['springs'] as String).toLowerCase() != 'off';

  String cubicLit(List<Object?> pts) {
    final nums = pts.cast<num>().map((n) => _fmtDouble(n.toDouble())).toList();
    return 'Cubic(${nums.join(', ')})';
  }

  String springLit(Map<String, Object?> s) {
    return 'V2SpringSpec(stiffness: ${_fmtDouble((s['stiffness'] as num).toDouble())}, damping: ${_fmtDouble((s['damping'] as num).toDouble())}, mass: ${_fmtDouble((s['mass'] as num).toDouble())})';
  }

  final focusShadows = (focus['innerShadow'] as List).cast<Object?>().map((e) {
    final sm = _asMap(e);
    final x = ((sm['x'] as num?) ?? 0).toDouble();
    final y = ((sm['y'] as num?) ?? 0).toDouble();
    final blur = ((sm['blur'] as num?) ?? 0).toDouble();
    final spread = ((sm['spread'] as num?) ?? 0).toDouble();
    final inset = (sm['inset'] as bool?) ?? false;
    final col = _applyAlpha(
      r.resolveColorHex(sm['color']),
      (sm['alpha'] as num).toDouble(),
    );
    return 'V2FocusShadowSpec(x: ${_fmtDouble(x)}, y: ${_fmtDouble(y)}, blur: ${_fmtDouble(blur)}, spread: ${_fmtDouble(spread)}, inset: $inset, color: ${_colorLiteral(col)})';
  }).join(', ');

  b.writeln('/// Motion timing, easing, spring, and reduced-motion tokens from `motion`.');
  b.writeln('abstract final class V2MotionTokens {');
  for (final k in ['micro', 'structural', 'atmospheric', 'colorCrossfade', 'coverTransition']) {
    b.writeln('  static const Duration ${k}Duration = Duration(milliseconds: ${(dur[k] as num).toInt()});');
  }
  for (final k in ['standard', 'accelerate', 'decelerate', 'inOut']) {
    b.writeln('  static const Cubic ${k}Curve = ${cubicLit((ease[k] as List).cast<Object?>())};');
  }
  b.writeln('  static const V2SpringSpec structuralSpring = ${springLit(_asMap(spring['structural']))};');
  b.writeln('  static const V2SpringSpec gentleSpring = ${springLit(_asMap(spring['gentle']))};');
  b.writeln('  static const double pressScale = ${_fmtDouble((press['scale'] as num).toDouble())};');
  b.writeln('  static const Duration pressDuration = Duration(milliseconds: ${(press['duration'] as num).toInt()});');
  b.writeln('  static const double focusScale = ${_fmtDouble((focus['scale'] as num).toDouble())};');
  b.writeln('  static const List<V2FocusShadowSpec> focusInnerShadow = [$focusShadows];');
  b.writeln('  static const double hoverCoverLiftY = ${_fmtDouble((hover['coverLiftY'] as num).toDouble())};');
  b.writeln('  static const Duration hoverDuration = Duration(milliseconds: ${(hover['duration'] as num).toInt()});');
  b.writeln('  static const Duration reducedDuration = Duration(milliseconds: $reducedMs);');
  b.writeln('  static const bool reducedSpringsEnabled = $reducedSprings;');
  b.writeln('  static const bool reducedAtmosphericStatic = true;');
  b.writeln('}');
  b.writeln('');
}

void _emitSystemUi(StringBuffer b, _TokenResolver r) {
  final sys = r.mapAt('systemUi');
  final search = _asMap(sys['search']);
  final toast = _asMap(sys['toast']);
  final toastDismiss = _asMap(toast['autoDismissMs']);
  final dialog = _asMap(sys['dialog']);
  final modalSheet = _asMap(sys['modalSheet']);
  final banner = _asMap(sys['banner']);
  final menu = _asMap(sys['contextMenu']);
  final tooltip = _asMap(sys['tooltip']);

  String optInt(Object? v) => v == null ? 'null' : '${(v as num).toInt()}';

  b.writeln('/// System UI overlay dimensions and timings from `systemUi`.');
  b.writeln('abstract final class V2SystemUi {');
  b.writeln('  static const double searchWidth = ${_fmtDouble((search['width'] as num).toDouble())};');
  b.writeln('  static const double searchTop = ${_fmtDouble((search['top'] as num).toDouble())};');
  b.writeln('  static const double searchRadius = ${_fmtDouble((search['radius'] as num).toDouble())};');
  b.writeln('  static const Color searchScrim = ${_colorLiteral(r.resolveColorWithAlpha(search['scrim']))};');
  b.writeln('  static const double searchRowHeight = ${_fmtDouble((search['rowHeight'] as num).toDouble())};');
  b.writeln('  static const double searchInputHeight = ${_fmtDouble((search['inputHeight'] as num).toDouble())};');
  b.writeln('  static const double searchFooterHeight = ${_fmtDouble((search['footerHeight'] as num).toDouble())};');
  b.writeln('  static const double searchCoverSize = ${_fmtDouble((search['coverSize'] as num).toDouble())};');
  b.writeln('  static const double searchCoverRadius = ${_fmtDouble((search['coverRadius'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double searchMaxHeight = ${_fmtDouble((search['maxHeight'] as num).toDouble())};');
  b.writeln('  static const double toastWidth = ${_fmtDouble((toast['width'] as num).toDouble())};');
  b.writeln('  static const double toastRadius = ${_fmtDouble((toast['radius'] as num).toDouble())};');
  b.writeln("  static const String toastPosition = '${toast['position']}';");
  b.writeln('  static const double toastBottom = ${_fmtDouble((toast['bottom'] as num).toDouble())};');
  b.writeln('  static const int toastAutoDismissInfoMs = ${(toastDismiss['info'] as num).toInt()};');
  b.writeln('  static const int toastAutoDismissSuccessMs = ${(toastDismiss['success'] as num).toInt()};');
  b.writeln('  static const int? toastAutoDismissErrorMs = ${optInt(toastDismiss['error'])};');
  b.writeln('  /// derived');
  b.writeln('  static const int? toastAutoDismissWarningMs = ${optInt(toastDismiss['warning'])};');
  b.writeln('  /// derived');
  b.writeln('  static const int toastAutoDismissUndoMs = ${(toastDismiss['undo'] as num).toInt()};');
  b.writeln('  static const double dialogWidth = ${_fmtDouble((dialog['width'] as num).toDouble())};');
  b.writeln('  static const double dialogRadius = ${_fmtDouble((dialog['radius'] as num).toDouble())};');
  b.writeln('  static const Color dialogScrim = ${_colorLiteral(r.resolveColorWithAlpha(dialog['scrim']))};');
  b.writeln('  static const double modalSheetWidth = ${_fmtDouble((modalSheet['width'] as num).toDouble())};');
  b.writeln('  static const double modalSheetRadius = ${_fmtDouble((modalSheet['radius'] as num).toDouble())};');
  b.writeln('  static const double modalSheetPadding = ${_fmtDouble((modalSheet['padding'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double modalSheetMaxHeightFraction = ${_fmtDouble((modalSheet['maxHeightFraction'] as num).toDouble())};');
  b.writeln("  static const String modalSheetGlassTier = '${modalSheet['glassTier']}';");
  b.writeln('  static const double bannerHeight = ${_fmtDouble((banner['height'] as num).toDouble())};');
  b.writeln('  static const double contextMenuMinWidth = ${_fmtDouble((menu['minWidth'] as num).toDouble())};');
  b.writeln('  static const double contextMenuMaxWidth = ${_fmtDouble((menu['maxWidth'] as num).toDouble())};');
  b.writeln('  static const double contextMenuItemHeight = ${_fmtDouble((menu['itemHeight'] as num).toDouble())};');
  b.writeln('  static const double contextMenuRadius = ${_fmtDouble((menu['radius'] as num).toDouble())};');
  b.writeln('  static const int tooltipDelayMs = ${(tooltip['delayMs'] as num).toInt()};');
  b.writeln('  static const double tooltipHeight = ${_fmtDouble((tooltip['height'] as num).toDouble())};');
  b.writeln('  static const double tooltipRadius = ${_fmtDouble((tooltip['radius'] as num).toDouble())};');
  b.writeln('}');
  b.writeln('');
}

void _emitComponent(StringBuffer b, _TokenResolver r) {
  final comp = r.mapAt('component');
  final badge = _asMap(comp['badge']);
  final badgeNeutral = _asMap(badge['neutral']);
  final badgeScrim = _asMap(badge['coverScrim']);
  final state = _asMap(comp['state']);
  final skeleton = _asMap(comp['skeleton']);
  final skeletonStops = (skeleton['stops'] as List).cast<num>();
  final progress = _asMap(comp['progress']);
  final panelMotion = _asMap(comp['panelMotion']);
  final art = _asMap(comp['placeholderArt']);
  final artColors = (art['colors'] as List).cast<String>();
  final control = _asMap(comp['control']);
  final checkbox = _asMap(control['checkbox']);
  final checkboxRing = _asMap(checkbox['uncheckedRing']);
  final radio = _asMap(control['radio']);
  final sw = _asMap(control['switch']);
  final sliderH = _asMap(control['sliderHorizontal']);
  final sliderV = _asMap(control['sliderVertical']);

  b.writeln('/// Component-level metrics, opacities, and presets from `component`.');
  b.writeln('abstract final class V2ComponentTokens {');
  b.writeln('  static const double badgeNeutralHeight = ${_fmtDouble((badgeNeutral['height'] as num).toDouble())};');
  b.writeln('  static const double badgeNeutralRadius = ${_fmtDouble((badgeNeutral['radius'] as num).toDouble())};');
  b.writeln('  static const double badgeNeutralPaddingX = ${_fmtDouble((badgeNeutral['paddingX'] as num).toDouble())};');
  b.writeln('  static const double badgeNeutralFontSize = ${_fmtDouble((badgeNeutral['fontSize'] as num).toDouble())};');
  b.writeln('  static const FontWeight badgeNeutralWeight = FontWeight.w${(badgeNeutral['weight'] as num).toInt()};');
  b.writeln('  static const double badgeNeutralTrackingEm = ${_fmtDouble((badgeNeutral['trackingEm'] as num).toDouble())};');
  b.writeln('  static const double badgeCoverChipHeight = ${_fmtDouble((badgeScrim['chipHeight'] as num).toDouble())};');
  b.writeln('  static const double badgeCoverChipRadius = ${_fmtDouble((badgeScrim['chipRadius'] as num).toDouble())};');
  b.writeln('  static const double badgeCoverChipPaddingX = ${_fmtDouble((badgeScrim['chipPaddingX'] as num).toDouble())};');
  b.writeln('  static const double disabledOpacity = ${_fmtDouble((state['disabledOpacity'] as num).toDouble())};');
  b.writeln('  static const double unavailableOpacity = ${_fmtDouble((state['unavailableOpacity'] as num).toDouble())};');
  b.writeln('  static const double skeletonGradientDeg = ${_fmtDouble((skeleton['gradientDeg'] as num).toDouble())};');
  b.writeln('  static const List<double> skeletonStops = [${skeletonStops.map((n) => _fmtDouble(n.toDouble())).join(', ')}];');
  b.writeln('  /// derived');
  b.writeln('  static const Duration skeletonShimmerDuration = Duration(milliseconds: ${(skeleton['shimmerMs'] as num).toInt()});');
  b.writeln('  static const double progressHeight = ${_fmtDouble((progress['height'] as num).toDouble())};');
  b.writeln('  static const double progressRadius = ${_fmtDouble((progress['radius'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const Duration panelSlideDuration = Duration(milliseconds: ${(panelMotion['panelSlideMs'] as num).toInt()});');
  b.writeln('  /// derived');
  b.writeln('  static const Duration overlayDuration = Duration(milliseconds: ${(panelMotion['overlayMs'] as num).toInt()});');
  b.writeln('  /// derived');
  b.writeln('  static const List<Color> placeholderArtColors = [${artColors.map((c) => _colorLiteral(r.resolveColorHex(c))).join(', ')}];');
  b.writeln('  static const Color placeholderArtInitialsInk = ${_colorLiteral(r.resolveColorWithAlpha(art['initialsInk']))};');
  b.writeln('  static const double placeholderArtInitialsSizeFraction = ${_fmtDouble((art['initialsSizeFraction'] as num).toDouble())};');
  b.writeln('  static const FontWeight placeholderArtWeight = FontWeight.w${(art['weight'] as num).toInt()};');
  b.writeln('  static const double placeholderArtTrackingEm = ${_fmtDouble((art['trackingEm'] as num).toDouble())};');
  b.writeln('  static const double checkboxSize = ${_fmtDouble((checkbox['size'] as num).toDouble())};');
  b.writeln('  static const double checkboxRadius = ${_fmtDouble((checkbox['radius'] as num).toDouble())};');
  b.writeln('  static const double checkboxUncheckedStrokeWidth = ${_fmtDouble((checkboxRing['width'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double radioSize = ${_fmtDouble((radio['size'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double radioDotSize = ${_fmtDouble((radio['dot'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double radioStrokeWidth = ${_fmtDouble((radio['stroke'] as num).toDouble())};');
  b.writeln('  static const double switchWidth = ${_fmtDouble((sw['width'] as num).toDouble())};');
  b.writeln('  static const double switchHeight = ${_fmtDouble((sw['height'] as num).toDouble())};');
  b.writeln('  static const double switchRadius = ${_fmtDouble((sw['radius'] as num).toDouble())};');
  b.writeln('  static const double switchThumbSize = ${_fmtDouble((sw['thumb'] as num).toDouble())};');
  b.writeln('  static const double switchThumbInset = ${_fmtDouble((sw['inset'] as num).toDouble())};');
  b.writeln('  static const double switchPressedThumbWidth = ${_fmtDouble((sw['pressedThumbWidth'] as num).toDouble())};');
  b.writeln('  static const double sliderHorizontalTrack = ${_fmtDouble((sliderH['track'] as num).toDouble())};');
  b.writeln('  static const double sliderHorizontalTrackHover = ${_fmtDouble((sliderH['trackHover'] as num).toDouble())};');
  b.writeln('  static const double sliderHorizontalThumbComponents = ${_fmtDouble((sliderH['thumbComponents'] as num).toDouble())};');
  b.writeln('  static const double sliderHorizontalThumbVolume = ${_fmtDouble((sliderH['thumbVolume'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double sliderVerticalTrack = ${_fmtDouble((sliderV['track'] as num).toDouble())};');
  b.writeln('  /// derived');
  b.writeln('  static const double sliderVerticalThumb = ${_fmtDouble((sliderV['thumb'] as num).toDouble())};');
  b.writeln('}');
  b.writeln('');
}

void _emitZ(StringBuffer b, _TokenResolver r) {
  final z = r.mapAt('z');
  b.writeln('/// Z-index layering constants from `z`.');
  b.writeln('abstract final class V2Z {');
  for (final entry in z.entries) {
    b.writeln('  static const int ${entry.key} = ${(entry.value as num).toInt()};');
  }
  b.writeln('}');
}

class _TokenResolver {
  final Map<String, Object?> root;
  final Set<String> accessedTopLevelKeys = <String>{};
  _TokenResolver(this.root);

  Object? valueAt(String dotPath) {
    final parts = dotPath.split('.');
    if (parts.isNotEmpty) {
      accessedTopLevelKeys.add(parts.first);
    }
    Object? cur = root;
    for (final part in parts) {
      if (cur is Map && cur.containsKey(part)) {
        cur = cur[part];
      } else {
        throw StateError('Token path not found: $dotPath');
      }
    }
    return cur;
  }

  Map<String, Object?> mapAt(String dotPath) => _asMap(resolveNode(valueAt(dotPath)));

  Object? resolveNode(Object? node, {int depth = 0}) {
    if (depth > 12) throw StateError('Circular token reference detected');
    if (node is Map) {
      final ref = node[r'$ref'];
      if (ref is String) {
        return resolveNode(valueAt(ref), depth: depth + 1);
      }
    }
    if (node is String && node.startsWith('{') && node.endsWith('}')) {
      final inner = node.substring(1, node.length - 1);
      final target = _lookupBracedRef(inner);
      return resolveNode(target, depth: depth + 1);
    }
    return node;
  }

  Object? _lookupBracedRef(String refPath) {
    if (refPath.startsWith('neutral.') ||
        refPath.startsWith('accent.') ||
        refPath.startsWith('status.')) {
      return valueAt('color.primitive.$refPath');
    }
    return valueAt(refPath);
  }

  String resolveColorHex(Object? node) {
    final resolved = resolveNode(node);
    if (resolved is String) {
      if (resolved.startsWith('#') && (resolved.length == 7 || resolved.length == 9)) {
        return resolved.toUpperCase();
      }
      throw StateError('Expected hex colour, got: $resolved');
    }
    if (resolved is Map && resolved['hex'] is String) {
      return (resolved['hex'] as String).toUpperCase();
    }
    throw StateError('Could not resolve colour from: $node');
  }

  String resolveColorWithAlpha(Object? node) {
    final resolved = resolveNode(node);
    final m = _asMap(resolved);
    final baseHex = resolveColorHex(m['base'] ?? m['color']);
    final alpha = (m['alpha'] as num).toDouble();
    return _applyAlpha(baseHex, alpha);
  }
}

Map<String, Object?> _asMap(Object? v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  throw StateError('Expected map, got ${v.runtimeType}: $v');
}

String _applyAlpha(String hexRgb, double alpha) {
  final clean = hexRgb.startsWith('#') ? hexRgb.substring(1) : hexRgb;
  final rgb = clean.length == 8 ? clean.substring(2) : clean;
  final a = (alpha.clamp(0.0, 1.0) * 255.0).round();
  final aHex = a.toRadixString(16).toUpperCase().padLeft(2, '0');
  return '#$aHex$rgb';
}

String _colorLiteral(String hex) {
  final clean = hex.startsWith('#') ? hex.substring(1) : hex;
  if (clean.length == 6) return 'Color(0xFF$clean)';
  if (clean.length == 8) return 'Color(0x$clean)';
  throw StateError('Invalid hex colour: $hex');
}

String _fmtDouble(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(1);
  return v.toString();
}

(double, double, double) _parseOklchTuple(String raw) {
  final match = RegExp(r'oklch\(\s*([0-9.]+)\s+([0-9.]+)\s+([0-9.]+)\s*\)').firstMatch(raw);
  if (match == null) throw StateError('Invalid oklch literal: $raw');
  return (
    double.parse(match.group(1)!),
    double.parse(match.group(2)!),
    double.parse(match.group(3)!),
  );
}

(double, double, double) _parseOklchDynamic(String raw) {
  final match = RegExp(
    r'oklch\(\s*([0-9.]+)\s+([0-9.]+)\s+hue(?:\s*\+\s*([0-9.]+))?\s*\)',
  ).firstMatch(raw);
  if (match == null) throw StateError('Invalid dynamic oklch expression: $raw');
  final offset = match.group(3) != null ? double.parse(match.group(3)!) : 0.0;
  return (double.parse(match.group(1)!), double.parse(match.group(2)!), offset);
}

double _extractLeadingDouble(String raw) {
  final match = RegExp(r'([0-9]+\.[0-9]+|[0-9]+)').firstMatch(raw);
  if (match == null) throw StateError('No number in expression: $raw');
  return double.parse(match.group(1)!);
}

int _extractFirstInt(String raw) {
  final match = RegExp(r'(\d+)').firstMatch(raw);
  if (match == null) throw StateError('No integer in expression: $raw');
  return int.parse(match.group(1)!);
}
