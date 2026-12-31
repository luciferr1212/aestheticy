import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

void main() {
  group('buildV2Theme widget & token tests', () {
    testWidgets('every V2ThemeId builds cleanly and attaches V2ThemeTokens', (
      tester,
    ) async {
      for (final themeId in V2ThemeId.values) {
        final theme = buildV2Theme(
          themeId: themeId,
          hue: themeId.isDynamic ? 205.3 : null,
        );
        late V2ThemeTokens resolved;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Builder(
              builder: (context) {
                resolved = V2ThemeTokens.of(context);
                return Scaffold(
                  body: Text('Theme ${themeId.id}'),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(resolved.themeId, equals(themeId));
        expect(
          resolved.brightness,
          equals(themeId.isLight ? Brightness.light : Brightness.dark),
        );
        expect(theme.scaffoldBackgroundColor, equals(resolved.ground));
        expect(theme.splashFactory, equals(NoSplash.splashFactory));
        expect(
          theme.textTheme.bodyMedium?.fontFamily,
          equals(V2FontTokens.familyEn),
        );
        expect(
          theme.textTheme.bodyMedium?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        expect(
          theme.textButtonTheme.style?.mouseCursor?.resolve({}),
          equals(SystemMouseCursors.basic),
        );
        expect(
          theme.elevatedButtonTheme.style?.mouseCursor?.resolve({}),
          equals(SystemMouseCursors.basic),
        );
        expect(
          theme.switchTheme.mouseCursor?.resolve({}),
          equals(SystemMouseCursors.basic),
        );
        expect(
          theme.sliderTheme.mouseCursor?.resolve({}),
          equals(SystemMouseCursors.basic),
        );
        expect(
          theme.popupMenuTheme.mouseCursor?.resolve({}),
          equals(SystemMouseCursors.basic),
        );
        if (themeId == V2ThemeId.vivid) {
          expect(resolved.ambientColors, hasLength(3));
        } else {
          expect(resolved.ambientColors, isEmpty);
        }
      }
    });

    testWidgets('Arabic builds with IBM Plex Sans Arabic and applies arabicAdjust', (
      tester,
    ) async {
      final enTheme = buildV2Theme(language: 'en');
      final arTheme = buildV2Theme(language: 'ar');

      late V2ThemeTokens arTokens;
      late TextStyle resolvedBody;
      await tester.pumpWidget(
        MaterialApp(
          theme: arTheme,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
              builder: (context) {
                arTokens = V2ThemeTokens.of(context);
                resolvedBody = Theme.of(context).textTheme.bodyMedium!;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(resolvedBody.fontFamily, equals(V2FontTokens.familyAr));
      expect(
        resolvedBody.fontSize,
        closeTo(V2TypeScale.body.size + V2FontTokens.arabicSizeDelta, 0.001),
      );
      expect(
        resolvedBody.fontSize! * resolvedBody.height!,
        closeTo(
          V2TypeScale.body.lineHeight * V2FontTokens.arabicLineHeightMultiplier,
          0.01,
        ),
      );
      expect(resolvedBody.letterSpacing, equals(0.0));
      expect(arTokens.typography.overline.letterSpacing, equals(0.0));
      expect(arTokens.typography.uppercaseOverline, isFalse);
      expect(
        enTheme.extension<V2ThemeTokens>()!.typography.uppercaseOverline,
        isTrue,
      );
    });

    testWidgets('uiFont overrides default family when not system', (
      tester,
    ) async {
      final custom = buildV2Theme(language: 'en', uiFont: 'Roboto');
      late TextStyle style;
      await tester.pumpWidget(
        MaterialApp(
          theme: custom,
          home: Builder(
            builder: (context) {
              style = Theme.of(context).textTheme.bodyMedium!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(style.fontFamily, equals('Roboto'));
      expect(style.fontFamilyFallback, contains(V2FontTokens.familyEn));
    });

    testWidgets('textScale applies to ThemeData typography sizes', (
      tester,
    ) async {
      final small = buildV2Theme(textScale: 'small');
      final normal = buildV2Theme(textScale: 'normal');
      final large = buildV2Theme(textScale: 'large');

      double? readBodySize(ThemeData data) => data.textTheme.bodyMedium?.fontSize;

      expect(readBodySize(small), closeTo(V2TypeScale.body.size * 0.92, 0.001));
      expect(readBodySize(normal), closeTo(V2TypeScale.body.size * 1.0, 0.001));
      expect(readBodySize(large), closeTo(V2TypeScale.body.size * 1.10, 0.001));

      await tester.pumpWidget(
        MaterialApp(
          theme: large,
          home: Builder(
            builder: (context) {
              final ext = V2ThemeTokens.of(context);
              expect(
                ext.typography.display.fontSize,
                closeTo(V2TypeScale.display.size * 1.10, 0.001),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    });

    test('V2ThemeId.fromId falls back to defaultTheme and exposes swatch metadata', () {
      expect(V2ThemeId.fromId('unknown'), equals(V2ThemeId.defaultTheme));
      expect(V2ThemeId.fromId(null), equals(V2ThemeId.defaultTheme));
      for (final id in V2ThemeId.values) {
        expect(V2ThemeId.fromId(id.id), equals(id));
        expect(id.swatch.ground.a, equals(1.0));
        expect(id.swatch.accent.a, equals(1.0));
        expect(AppStrings.en[id.nameKey], isNotNull);
        expect(AppStrings.ar[id.nameKey], isNotNull);
        expect(AppStrings.en[id.descriptionKey], isNotNull);
        expect(AppStrings.ar[id.descriptionKey], isNotNull);
      }
      expect(AppStrings.en['settings.appearance.theme'], isNotNull);
      expect(AppStrings.ar['settings.appearance.theme'], isNotNull);
      expect(V2ThemeId.vivid.swatch.hasAmbientBlobs, isTrue);
      expect(V2ThemeId.vivid.swatch.ambientBlobColors, hasLength(3));
      expect(V2ThemeId.defaultTheme.swatch.hasAmbientBlobs, isFalse);
    });

    test('V2ThemeTokens.lerp interpolates cleanly between dark and light themes', () {
      final a = buildV2Theme(themeId: V2ThemeId.defaultTheme)
          .extension<V2ThemeTokens>()!;
      final b = buildV2Theme(themeId: V2ThemeId.light)
          .extension<V2ThemeTokens>()!;
      final mid = a.lerp(b, 0.5);
      expect(mid.ground, equals(Color.lerp(a.ground, b.ground, 0.5)));
      expect(mid.accent, equals(Color.lerp(a.accent, b.accent, 0.5)));
    });
  });
}
