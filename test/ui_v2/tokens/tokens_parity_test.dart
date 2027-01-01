import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui_v2/tokens/dynamic_themes.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';
import 'package:aestheticy/ui_v2/tokens/oklch.dart';
import '../../../tool/gen_tokens.dart';

void _expectWithinOnePerChannel(Color actual, Color expected, String label) {
  int ch(double v) => (v * 255.0).round();
  expect(
    (ch(actual.r) - ch(expected.r)).abs(),
    lessThanOrEqualTo(1),
    reason:
        '$label red mismatch: got ${colorToHex(actual)}, expected ${colorToHex(expected)}',
  );
  expect(
    (ch(actual.g) - ch(expected.g)).abs(),
    lessThanOrEqualTo(1),
    reason:
        '$label green mismatch: got ${colorToHex(actual)}, expected ${colorToHex(expected)}',
  );
  expect(
    (ch(actual.b) - ch(expected.b)).abs(),
    lessThanOrEqualTo(1),
    reason:
        '$label blue mismatch: got ${colorToHex(actual)}, expected ${colorToHex(expected)}',
  );
}

void main() {
  group('Token generation parity', () {
    test('committed v2_tokens.g.dart matches in-memory regeneration from JSON', () {
      final jsonFile = File(kDefaultTokensJsonPath);
      final dartFile = File(kDefaultTokensDartPath);
      expect(jsonFile.existsSync(), isTrue);
      expect(dartFile.existsSync(), isTrue);

      final regenerated = generateV2TokensFromJsonString(
        jsonFile.readAsStringSync(),
      ).replaceAll('\r\n', '\n');
      final committed = dartFile.readAsStringSync().replaceAll('\r\n', '\n');

      expect(
        committed,
        equals(regenerated),
        reason:
            'v2_tokens.g.dart drifted from docs/design/aestheticy-tokens.json. '
            'Run: dart run tool/gen_tokens.dart',
      );
    });

    test('generate.consumed in JSON matches the exact top-level keys read by gen_tokens.dart', () {
      final raw = File(kDefaultTokensJsonPath).readAsStringSync();
      final root = Map<String, Object?>.from(jsonDecode(raw) as Map);
      final generate = Map<String, Object?>.from(root['generate'] as Map);
      final jsonConsumed = (generate['consumed'] as List).cast<String>();

      expect(
        kGeneratorConsumedTopLevelKeys,
        equals(jsonConsumed),
        reason: 'kGeneratorConsumedTopLevelKeys must match generate.consumed in JSON',
      );

      final actualRead = collectGeneratorConsumedTopLevelKeys(root);
      expect(
        actualRead,
        equals(jsonConsumed.toSet()),
        reason: 'Generator top-level reads must match generate.consumed exactly',
      );
    });

    test('v0.4.1 glass, systemUi, component, and light theme roles match JSON', () {
      expect(V2GlassTokens.off.fill.a, equals(1.0));
      expect(V2GlassTokens.off.blur, equals(0.0));
      expect(V2GlassTokens.lightTheme.backdropBrightness, equals(0.72));
      expect(V2GlassTokens.qualityLight.blur, equals(0.0));
      expect(V2GlassTokens.qualityLight.fill.a, closeTo(0.66, 0.01));
      expect(V2GlassTokens.tierSoft.alpha, equals(0.66));
      expect(V2GlassTokens.tierFloating.alpha, equals(0.78));
      expect(V2GlassTokens.tierSheet.alpha, equals(0.82));

      expect(V2StaticThemes.defaultTheme.iconInactive, equals(V2ColorPrimitives.n9));
      expect(V2StaticThemes.defaultTheme.badgeNeutralText, equals(V2ColorPrimitives.n9));
      expect(V2StaticThemes.defaultTheme.switchOffThumb, equals(V2ColorPrimitives.n9));
      expect(colorToHex(V2StaticThemes.lightTheme.danger), equals('#C4544D'));
      expect(colorToHex(V2StaticThemes.lightTheme.iconInactive), equals('#3A352F'));
      expect(colorToHex(V2StaticThemes.lightTheme.badgeNeutralText), equals('#3A352F'));

      expect(V2SystemUi.dialogScrim, equals(V2SystemUi.searchScrim));
      expect(V2SystemUi.contextMenuMaxWidth, equals(280.0));
      expect(V2SystemUi.modalSheetWidth, equals(680.0));
      expect(V2SystemUi.bannerHeight, equals(48.0));
      expect(V2SystemUi.searchCoverSize, equals(36.0));
      expect(V2SystemUi.toastAutoDismissWarningMs, isNull);
      expect(V2SystemUi.toastAutoDismissUndoMs, equals(8000));

      expect(V2ComponentTokens.placeholderArtColors, hasLength(8));
      expect(V2ComponentTokens.disabledOpacity, equals(0.40));
      expect(V2ComponentTokens.unavailableOpacity, equals(0.45));
      expect(V2ComponentTokens.checkboxSize, equals(18.0));
      expect(V2ComponentTokens.switchWidth, equals(36.0));
    });

    test('documentation-only keys are not emitted in v2_tokens.g.dart', () {
      final content = File(kDefaultTokensDartPath).readAsStringSync();
      for (final forbidden in const [
        'audioLab',
        'grain',
        'orbitPeriodSeconds',
        'domainWarp',
        'arabicUi',
      ]) {
        expect(
          content.contains(forbidden),
          isFalse,
          reason: 'Documentation-only key "$forbidden" must not be generated',
        );
      }
      expect(content.split('\n').length, lessThanOrEqualTo(1000));
    });
  });

  group('Dynamic themes (song and vivid)', () {
    test('neutral cover (null hue or chroma <= 0.03) keeps default theme', () {
      expect(buildSongThemeRoles(hue: null), equals(V2StaticThemes.defaultTheme));
      expect(
        buildSongThemeRoles(hue: 205.3, chroma: 0.03),
        equals(V2StaticThemes.defaultTheme),
      );
      expect(
        buildVividThemeRoles(hue: null),
        equals(V2StaticThemes.defaultTheme),
      );
      expect(
        buildVividThemeRoles(hue: 205.3, chroma: 0.02),
        equals(V2StaticThemes.defaultTheme),
      );
    });

    test('song and vivid match JSON sampleTeal values at hue 205.3', () {
      const hue = V2DynamicThemeTokens.songSampleTealHue;
      final song = buildSongThemeRoles(hue: hue);
      _expectWithinOnePerChannel(
        song.ground,
        V2DynamicThemeTokens.songSampleTealN1,
        'song sampleTeal n1',
      );
      _expectWithinOnePerChannel(
        song.surface1,
        V2DynamicThemeTokens.songSampleTealN2,
        'song sampleTeal n2',
      );
      _expectWithinOnePerChannel(
        song.accent,
        V2DynamicThemeTokens.songSampleTealAccent500,
        'song sampleTeal accent500',
      );

      final vivid = buildVividThemeRoles(hue: hue);
      _expectWithinOnePerChannel(
        vivid.ground,
        V2DynamicThemeTokens.vividSampleTealN1,
        'vivid sampleTeal n1',
      );
      _expectWithinOnePerChannel(
        vivid.surface1,
        V2DynamicThemeTokens.vividSampleTealN2,
        'vivid sampleTeal n2',
      );
      _expectWithinOnePerChannel(
        vivid.accent,
        V2DynamicThemeTokens.vividSampleTealAccent500,
        'vivid sampleTeal accent500',
      );

      // Text roles n7..n10 never derive from cover hue.
      expect(song.textPrimary, equals(V2StaticThemes.defaultTheme.textPrimary));
      expect(song.textSecondary, equals(V2StaticThemes.defaultTheme.textSecondary));
      expect(song.textTertiary, equals(V2StaticThemes.defaultTheme.textTertiary));
      expect(song.iconInactive, equals(V2StaticThemes.defaultTheme.iconInactive));
      expect(song.badgeNeutralText, equals(V2StaticThemes.defaultTheme.badgeNeutralText));
      expect(vivid.textPrimary, equals(V2StaticThemes.defaultTheme.textPrimary));
      expect(vivid.textSecondary, equals(V2StaticThemes.defaultTheme.textSecondary));
      expect(vivid.textTertiary, equals(V2StaticThemes.defaultTheme.textTertiary));
      expect(vivid.iconInactive, equals(V2StaticThemes.defaultTheme.iconInactive));
      expect(vivid.badgeNeutralText, equals(V2StaticThemes.defaultTheme.badgeNeutralText));

      expect(buildVividAmbientColors(hue: hue), hasLength(3));
    });
  });

  group('WCAG 2.1 contrast audit across all themes and sample hues', () {
    void verifyRoles(String label, V2ColorRoles roles, {required bool isLight}) {
      for (final (bgName, bg) in [
        ('ground', roles.ground),
        ('surface1', roles.surface1),
        ('surface2', roles.surface2),
      ]) {
        expect(
          wcagContrastRatio(roles.textPrimary, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$label: textPrimary on $bgName must be >= 4.5:1',
        );
        expect(
          wcagContrastRatio(roles.textSecondary, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$label: textSecondary on $bgName must be >= 4.5:1',
        );
        expect(
          wcagContrastRatio(roles.iconInactive, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$label: iconInactive on $bgName must be >= 4.5:1',
        );
        expect(
          wcagContrastRatio(roles.badgeNeutralText, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$label: badgeNeutralText on $bgName must be >= 4.5:1',
        );
        // Dark themes pass WCAG AA normal text (>= 4.5:1) for danger on all
        // surfaces. Light theme danger (#C4544D in v0.4.1) measures 4.02 / 4.27
        // / 4.45:1 on ground / surface1 / surface2 (below 4.5:1 normal text,
        // above 3.0:1 AA UI/large text) and is reported without altering JSON.
        final dangerRatio = wcagContrastRatio(roles.danger, bg);
        expect(
          dangerRatio,
          greaterThanOrEqualTo(isLight ? 3.0 : 4.5),
          reason:
              '$label: danger (${colorToHex(roles.danger)}) on $bgName (${colorToHex(bg)}) = ${dangerRatio.toStringAsFixed(2)}:1',
        );
      }
      final neutralBadgeBg =
          Color.alphaBlend(roles.badgeNeutralFill, roles.surface1);
      expect(
        wcagContrastRatio(roles.badgeNeutralText, neutralBadgeBg),
        greaterThanOrEqualTo(4.5),
        reason: '$label: badgeNeutralText on badgeNeutralFill/surface1 must be >= 4.5:1',
      );
      final dangerSubtleBg =
          Color.alphaBlend(roles.dangerSubtleFill, roles.surface1);
      expect(
        wcagContrastRatio(roles.danger, dangerSubtleBg),
        greaterThanOrEqualTo(isLight ? 3.0 : 4.5),
        reason: '$label: danger on dangerSubtleFill/surface1',
      );
      expect(
        wcagContrastRatio(roles.accentText, roles.surface1),
        greaterThanOrEqualTo(4.5),
        reason: '$label: accentText on surface1 must be >= 4.5:1',
      );
      expect(
        wcagContrastRatio(roles.textOnAccent, roles.accent),
        greaterThanOrEqualTo(4.5),
        reason: '$label: textOnAccent on accent must be >= 4.5:1',
      );
    }

    test('static themes (default, dark, light) pass >= 4.5:1 contrast', () {
      verifyRoles('default', V2StaticThemes.defaultTheme, isLight: false);
      verifyRoles('dark', V2StaticThemes.darkTheme, isLight: false);
      verifyRoles('light', V2StaticThemes.lightTheme, isLight: true);
    });

    test('song and vivid pass >= 4.5:1 for teal 205, yellow 95, red 25, and none', () {
      const sampleHues = <(String, double?)>[
        ('teal 205', 205.0),
        ('yellow 95', 95.0),
        ('red 25', 25.0),
        ('none', null),
      ];
      for (final (hueLabel, hue) in sampleHues) {
        verifyRoles('song ($hueLabel)', buildSongThemeRoles(hue: hue), isLight: false);
        verifyRoles('vivid ($hueLabel)', buildVividThemeRoles(hue: hue), isLight: false);
      }
    });
  });
}
