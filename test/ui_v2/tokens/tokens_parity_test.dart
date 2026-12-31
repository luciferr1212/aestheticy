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
      expect(vivid.textPrimary, equals(V2StaticThemes.defaultTheme.textPrimary));
      expect(vivid.textSecondary, equals(V2StaticThemes.defaultTheme.textSecondary));
      expect(vivid.textTertiary, equals(V2StaticThemes.defaultTheme.textTertiary));

      expect(buildVividAmbientColors(hue: hue), hasLength(3));
    });
  });

  group('WCAG 2.1 contrast audit across all themes and sample hues', () {
    void verifyRoles(String label, V2ColorRoles roles) {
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
      }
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
      verifyRoles('default', V2StaticThemes.defaultTheme);
      verifyRoles('dark', V2StaticThemes.darkTheme);
      verifyRoles('light', V2StaticThemes.lightTheme);
    });

    test('song and vivid pass >= 4.5:1 for teal 205, yellow 95, red 25, and none', () {
      const sampleHues = <(String, double?)>[
        ('teal 205', 205.0),
        ('yellow 95', 95.0),
        ('red 25', 25.0),
        ('none', null),
      ];
      for (final (hueLabel, hue) in sampleHues) {
        verifyRoles('song ($hueLabel)', buildSongThemeRoles(hue: hue));
        verifyRoles('vivid ($hueLabel)', buildVividThemeRoles(hue: hue));
      }
    });
  });
}
