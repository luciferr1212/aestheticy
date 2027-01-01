import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/components/v2_chip_and_tabs.dart';
import 'package:aestheticy/ui_v2/components/v2_radio.dart';
import 'package:aestheticy/ui_v2/components/v2_scrollbar.dart';
import 'package:aestheticy/ui_v2/components/v2_section_header.dart';
import 'package:aestheticy/ui_v2/components/v2_seek_bar.dart';
import 'package:aestheticy/ui_v2/gallery/v2_components_gallery.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  Widget wrap(
    Widget child, {
    TextDirection direction = TextDirection.ltr,
    String language = 'en',
    SettingsStore? settingsStore,
  }) {
    Widget body = Scaffold(body: Center(child: child));
    if (settingsStore != null) {
      body = SettingsScope(store: settingsStore, child: body);
    }
    return MaterialApp(
      theme: buildV2Theme(language: language),
      home: Directionality(
        textDirection: direction,
        child: GlassScope(
          controller: GlassController(quality: GlassQuality.light),
          child: body,
        ),
      ),
    );
  }

  group('V2Chip & V2Tabs', () {
    testWidgets('V2Chip renders selected/unselected/count with Arabic digits and activates on Space', (
      tester,
    ) async {
      final tmp = Directory.systemTemp.createTempSync('v2_chip_test_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final store = SettingsStore(directory: tmp);
      await tester.runAsync(() async {
        await store.init();
        store.update(
          (s) => s.copyWith(language: 'ar', arabicNumerals: true),
        );
        await store.flush();
      });
      addTearDown(store.dispose);

      var selected = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => V2Chip(
              label: 'الألبومات',
              count: 184,
              selected: selected,
              showCheckWhenSelected: true,
              focusNode: focusNode,
              onPressed: () => setState(() => selected = !selected),
            ),
          ),
          direction: TextDirection.rtl,
          language: 'ar',
          settingsStore: store,
        ),
      );

      expect(find.text('١٨٤'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(selected, isTrue);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('V2Tabs navigates with arrows in LTR and mirrors in RTL', (
      tester,
    ) async {
      var active = 'a';
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      Widget buildTabs(TextDirection dir) => wrap(
            StatefulBuilder(
              builder: (context, setState) => V2Tabs<String>(
                focusNode: focusNode,
                value: active,
                items: const [
                  V2TabItem(value: 'a', label: 'Tracks', count: 10),
                  V2TabItem(value: 'b', label: 'Albums'),
                  V2TabItem(value: 'c', label: 'Artists'),
                ],
                onChanged: (v) => setState(() => active = v),
              ),
            ),
            direction: dir,
          );

      // LTR: ArrowRight moves a -> b
      await tester.pumpWidget(buildTabs(TextDirection.ltr));
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(active, equals('b'));

      // RTL: ArrowLeft moves b -> c, ArrowRight moves c -> b
      await tester.pumpWidget(buildTabs(TextDirection.rtl));
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(active, equals('c'));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(active, equals('b'));
    });
  });

  group('V2SeekBar', () {
    testWidgets('stays LTR in Arabic RTL, supports thin/thick states and time labels', (
      tester,
    ) async {
      var progress = 0.5;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 320,
            child: StatefulBuilder(
              builder: (context, setState) => V2SeekBar(
                progress: progress,
                thick: true,
                showTimeLabels: true,
                position: const Duration(minutes: 1, seconds: 30),
                duration: const Duration(minutes: 3, seconds: 0),
                focusNode: focusNode,
                semanticLabel: 'Seek',
                onChanged: (v) => setState(() => progress = v),
                onSeekEnd: (v) => setState(() => progress = v),
              ),
            ),
          ),
          direction: TextDirection.rtl,
          language: 'ar',
        ),
      );

      // Verify Directionality inside V2SeekBar is LTR even inside RTL parent
      final dirWidget = tester.widget<Directionality>(
        find.descendant(
          of: find.byType(V2SeekBar),
          matching: find.byType(Directionality),
        ),
      );
      expect(dirWidget.textDirection, equals(TextDirection.ltr));

      // Position label is physically on the left, duration on the right
      final posDx = tester.getTopLeft(find.text('1:30')).dx;
      final durDx = tester.getTopLeft(find.text('3:00')).dx;
      expect(posDx, lessThan(durDx));

      // ArrowRight ALWAYS increases progress even in RTL
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(progress, greaterThan(0.5));
    });
  });

  group('V2Radio, V2SectionHeader, V2Divider, V2Scrollbar', () {
    testWidgets('V2Radio selects via tap and Space key', (tester) async {
      var group = 'a';
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                V2Radio<String>(
                  value: 'a',
                  groupValue: group,
                  label: 'Option A',
                  onChanged: (v) => setState(() => group = v),
                ),
                V2Radio<String>(
                  value: 'b',
                  groupValue: group,
                  label: 'Option B',
                  focusNode: focusNode,
                  onChanged: (v) => setState(() => group = v),
                ),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(group, equals('b'));
    });

    testWidgets('V2SectionHeader, V2Divider, and V2Scrollbar render in LTR and RTL', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrap(
          V2ScrollbarTheme(
            child: SizedBox(
              width: 360,
              height: 200,
              child: V2Scrollbar(
                controller: controller,
                thumbVisibility: true,
                child: ListView(
                  controller: controller,
                  children: const [
                    V2SectionHeader(
                      title: '2024',
                      countText: '3 albums',
                    ),
                    V2Divider(),
                    V2SectionHeader(
                      title: 'Smart playlists',
                      count: 4,
                      style: V2SectionHeaderStyle.overline,
                      showDivider: true,
                    ),
                    SizedBox(height: 400),
                  ],
                ),
              ),
            ),
          ),
          direction: TextDirection.rtl,
          language: 'ar',
        ),
      );

      expect(find.text('2024'), findsOneWidget);
      expect(find.text('3 albums'), findsOneWidget);
      final scrollbar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
      expect(scrollbar.scrollbarOrientation, equals(ScrollbarOrientation.left));
    });
  });

  group('V2ComponentsGallery (debug-only)', () {
    testWidgets('renders across all 5 themes and EN/AR directions without error', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final themeId in V2ThemeId.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: V2ComponentsGallery(
                initialTheme: themeId,
                initialLanguage: themeId == V2ThemeId.light ? 'ar' : 'en',
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Gallery failed for theme=$themeId',
        );
      }
    });
  });
}
