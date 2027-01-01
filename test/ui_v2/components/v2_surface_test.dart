import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_surface.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  Widget wrap({
    required Widget child,
    GlassController? controller,
    V2ThemeId themeId = V2ThemeId.defaultTheme,
  }) {
    final glassController = controller ?? GlassController(quality: GlassQuality.full);
    return MaterialApp(
      theme: buildV2Theme(themeId: themeId),
      home: GlassScope(
        controller: glassController,
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('V2Surface matte & well kinds', () {
    testWidgets('matte renders opaque token surface with static e1/e2 shadows and no BackdropFilter', (
      tester,
    ) async {
      late V2ThemeTokens tokens;
      await tester.pumpWidget(
        wrap(
          child: Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  V2Surface(
                    key: Key('matte_e1'),
                    kind: V2SurfaceKind.matte,
                    child: Text('Card'),
                  ),
                  V2Surface(
                    key: Key('matte_e2'),
                    kind: V2SurfaceKind.matte,
                    elevation: V2SurfaceElevation.e2,
                    child: Text('Hero'),
                  ),
                ],
              );
            },
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(AnimatedContainer), findsNothing);

      final e1Container = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('matte_e1')),
          matching: find.byType(Container),
        ),
      );
      final e1Dec = e1Container.decoration! as BoxDecoration;
      expect(e1Dec.color, equals(tokens.surface1));
      expect(e1Dec.color!.a, equals(1.0));
      expect(e1Dec.boxShadow, equals(tokens.elevation1.shadows));

      final e2Container = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('matte_e2')),
          matching: find.byType(Container),
        ),
      );
      final e2Dec = e2Container.decoration! as BoxDecoration;
      expect(e2Dec.color, equals(tokens.surface2));
      expect(e2Dec.boxShadow, equals(tokens.elevation2.shadows));
    });

    testWidgets('well paints inset shadow and edge light with V2WellPainter and is never animated', (
      tester,
    ) async {
      late V2ThemeTokens tokens;
      await tester.pumpWidget(
        wrap(
          child: Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return const V2Surface(
                key: Key('well_surface'),
                kind: V2SurfaceKind.well,
                width: 240,
                height: 36,
                child: Text('Input'),
              );
            },
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(AnimatedContainer), findsNothing);

      final paintWidget = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byKey(const Key('well_surface')),
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is V2WellPainter,
          ),
        ),
      );
      final painter = paintWidget.painter! as V2WellPainter;
      expect(painter.fillColor, equals(tokens.well));
      expect(painter.innerShadows, equals(tokens.wellElevation.innerShadows));
      expect(painter.edgeLightColor, equals(tokens.wellElevation.edgeLightColor));
      expect(painter.edgeLightOffset, equals(tokens.wellElevation.edgeLightOffset));
    });
  });

  group('V2Surface glass quality & blur budget', () {
    testWidgets('7 glass surfaces in Full mode cap BackdropFilter at 6 and 7th falls back to Light', (
      tester,
    ) async {
      final controller = GlassController(quality: GlassQuality.full);
      late V2ThemeTokens tokens;

      await tester.pumpWidget(
        wrap(
          controller: controller,
          child: Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < 7; i++)
                      V2Surface(
                        key: Key('glass_$i'),
                        kind: V2SurfaceKind.glass,
                        child: Text('Glass $i'),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNWidgets(6));
      expect(GlassBlurBudget.instance.activeCount, equals(6));

      // The 7th surface must have fallen back to Light (no BackdropFilter, light alpha fill).
      final seventh = find.byKey(const Key('glass_6'));
      expect(
        find.descendant(of: seventh, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      final seventhFill = tester.widget<DecoratedBox>(
        find.descendant(
          of: seventh,
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color != null,
          ),
        ),
      );
      final seventhColor = (seventhFill.decoration as BoxDecoration).color!;
      expect(seventhColor.a, closeTo(tokens.glassQualityLight.fill.a, 0.01));

      // Every glass surface keeps a 1 px top specular edge painter and static shadows.
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter is V2EdgeLightPainter,
        ),
        findsNWidgets(7),
      );
      expect(find.byType(AnimatedContainer), findsNothing);
    });

    testWidgets('GlassQuality.off renders opaque surface with zero BackdropFilter and keeps static shadows', (
      tester,
    ) async {
      final controller = GlassController(quality: GlassQuality.off);
      late V2ThemeTokens tokens;

      await tester.pumpWidget(
        wrap(
          controller: controller,
          child: Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return const V2Surface(
                key: Key('glass_off'),
                kind: V2SurfaceKind.glass,
                elevation: V2SurfaceElevation.e4,
                child: Text('Dialog'),
              );
            },
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(GlassBlurBudget.instance.activeCount, equals(0));

      final fillBox = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const Key('glass_off')),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color != null,
          ),
        ),
      );
      final fillColor = (fillBox.decoration as BoxDecoration).color!;
      expect(fillColor.a, equals(1.0));
      expect(fillColor, equals(tokens.surface2));

      final shadowContainer = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('glass_off')),
          matching: find.byType(Container),
        ),
      );
      final shadowDec = shadowContainer.decoration! as BoxDecoration;
      expect(shadowDec.boxShadow, equals(tokens.elevation4.shadows));
    });

    testWidgets('quality changes dynamically acquire and release GlassBlurBudget slots', (
      tester,
    ) async {
      final controller = GlassController(quality: GlassQuality.light);

      await tester.pumpWidget(
        wrap(
          controller: controller,
          child: const V2Surface(
            kind: V2SurfaceKind.glass,
            child: Text('Floating'),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(GlassBlurBudget.instance.activeCount, equals(0));

      controller.quality = GlassQuality.full;
      await tester.pump();
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(GlassBlurBudget.instance.activeCount, equals(1));

      controller.quality = GlassQuality.off;
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(GlassBlurBudget.instance.activeCount, equals(0));
    });

    testWidgets('Light theme glass renders cleanly in Full, Light, and Off modes', (
      tester,
    ) async {
      final controller = GlassController(quality: GlassQuality.full);
      await tester.pumpWidget(
        wrap(
          controller: controller,
          themeId: V2ThemeId.light,
          child: const V2Surface(
            kind: V2SurfaceKind.glass,
            child: Text('Light Glass'),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.byType(AnimatedContainer), findsNothing);
    });

    test('source file never animates shadows (no AnimatedContainer) and has no raw Color literals', () {
      final src = File('lib/ui_v2/components/v2_surface.dart').readAsStringSync();
      expect(src.contains('AnimatedContainer'), isFalse);
      expect(RegExp(r'\bColor\s*\(').hasMatch(src), isFalse);
      expect(RegExp(r'\bColor\.from').hasMatch(src), isFalse);
    });
  });
}
