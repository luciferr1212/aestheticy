import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/window_chrome/fake_window_chrome.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/shell/title_bar/v2_title_bar.dart';
import 'package:aestheticy/ui_v2/shell/v2_shell.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

Widget _wrapTitleBar({
  required Widget child,
  String language = 'en',
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  Size size = const Size(1440, 900),
}) {
  final isArabic = language == 'ar';
  final theme = buildV2Theme(themeId: themeId, language: language);
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(quality: GlassQuality.light),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

void main() {
  group('V2TitleBar & V2CaptionButtons widget tests', () {
    testWidgets('caption buttons call chrome minimize, toggleMaximize, and close, and toggle maximize/restore label', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        _wrapTitleBar(
          size: const Size(1440, 200),
          child: V2TitleBar(chrome: chrome),
        ),
      );

      expect(
        tester.getSemantics(find.byKey(const Key('v2_caption_maximize'))).label,
        AppStrings.t('titleBar.maximize', language: 'en'),
      );

      await tester.tap(find.byKey(const Key('v2_caption_minimize')));
      await tester.pump();
      expect(chrome.calls, contains('minimize'));

      await tester.tap(find.byKey(const Key('v2_caption_maximize')));
      await tester.pump();
      expect(chrome.isMaximized.value, isTrue);
      expect(
        tester.getSemantics(find.byKey(const Key('v2_caption_maximize'))).label,
        AppStrings.t('titleBar.restore', language: 'en'),
      );

      await tester.tap(find.byKey(const Key('v2_caption_close')));
      await tester.pump();
      expect(chrome.calls, contains('close'));
    });

    testWidgets('drag region starts dragging on pan and toggles maximize on double-click', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        _wrapTitleBar(
          size: const Size(1440, 200),
          child: V2TitleBar(chrome: chrome),
        ),
      );

      final barCenter = tester.getCenter(find.byKey(const Key('v2_title_bar')));

      // Drag on empty bar region calls startDragging
      await tester.dragFrom(barCenter, const Offset(40, 0));
      await tester.pump();
      expect(chrome.calls, contains('startDragging'));

      // Double-click on empty bar region calls toggleMaximize
      await tester.tapAt(barCenter);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(barCenter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(chrome.isMaximized.value, isTrue);
    });

    testWidgets('interactive children do not start dragging', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      var backCalls = 0;
      var searchCalls = 0;

      await tester.pumpWidget(
        _wrapTitleBar(
          size: const Size(1440, 200),
          child: V2TitleBar(
            chrome: chrome,
            canGoBack: true,
            canGoForward: true,
            onBack: () => backCalls++,
            onForward: () {},
            onSearchTap: () => searchCalls++,
            searchShortcutHint: 'Ctrl K',
          ),
        ),
      );

      // Dragging starting on Back, Search, or Close must NOT call startDragging
      await tester.drag(
        find.byKey(const Key('v2_title_bar_back')),
        const Offset(30, 0),
      );
      await tester.drag(
        find.byKey(const Key('v2_title_bar_search')),
        const Offset(30, 0),
      );
      await tester.drag(
        find.byKey(const Key('v2_caption_close')),
        const Offset(30, 0),
      );
      await tester.pump();

      expect(chrome.calls.contains('startDragging'), isFalse);

      // Tapping them still activates their own callbacks
      await tester.tap(find.byKey(const Key('v2_title_bar_back')));
      await tester.tap(find.byKey(const Key('v2_title_bar_search')));
      await tester.pump();
      expect(backCalls, 1);
      expect(searchCalls, 1);
    });

    testWidgets('close hover uses danger token, min/max hover uses stateHover, and unfocused dims captions', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome(initialFocused: true);
      addTearDown(chrome.dispose);

      late V2ThemeTokens tokens;
      await tester.pumpWidget(
        _wrapTitleBar(
          size: const Size(1440, 200),
          child: Builder(
            builder: (context) {
              tokens = V2ThemeTokens.of(context);
              return V2TitleBar(chrome: chrome);
            },
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      // Hover Close -> background == tokens.danger
      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('v2_caption_close'))),
      );
      await tester.pump();

      final closeContainer = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('v2_caption_close')),
          matching: find.byType(Container),
        ),
      );
      final closeDeco = closeContainer.decoration as BoxDecoration;
      expect(closeDeco.color, tokens.danger);

      // Hover Minimize -> background == tokens.stateHover
      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('v2_caption_minimize'))),
      );
      await tester.pump();

      final minContainer = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('v2_caption_minimize')),
          matching: find.byType(Container),
        ),
      );
      final minDeco = minContainer.decoration as BoxDecoration;
      expect(minDeco.color, tokens.stateHover);

      // Move away & unfocus window -> brand text dims to textDisabled
      await gesture.moveTo(Offset.zero);
      chrome.setFocused(false);
      await tester.pump();

      final brandText = tester.widget<Text>(
        find.text(AppStrings.t('app.name', language: 'en')),
      );
      expect(brandText.style?.color, tokens.textDisabled);
    });

    testWidgets('RTL mirrors title bar per RTL.dc.html with Close at outer left edge', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        _wrapTitleBar(
          language: 'ar',
          size: const Size(1440, 200),
          child: V2TitleBar(
            chrome: chrome,
            canGoBack: true,
            canGoForward: true,
            onBack: () {},
            onForward: () {},
            onSearchTap: () {},
          ),
        ),
      );

      final closeRect = tester.getRect(find.byKey(const Key('v2_caption_close')));
      final maxRect = tester.getRect(find.byKey(const Key('v2_caption_maximize')));
      final minRect = tester.getRect(find.byKey(const Key('v2_caption_minimize')));
      final backRect = tester.getRect(find.byKey(const Key('v2_title_bar_back')));

      // Caption buttons on the left edge, Close outermost -> Max -> Min inward
      expect(closeRect.left, closeTo(0.0, 0.5));
      expect(closeRect.right, closeTo(maxRect.left, 0.5));
      expect(maxRect.right, closeTo(minRect.left, 0.5));

      // Back button sits on the right side in RTL
      expect(backRect.left, greaterThan(minRect.right));
    });

    testWidgets('hidden in full screen and V2Shell reserves 0 height for title bar', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);
      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        _wrapTitleBar(
          size: const Size(1440, 900),
          child: V2Shell(
            controller: controller,
            isFullScreen: chrome.isFullScreen,
            titleBar: V2TitleBar(chrome: chrome),
          ),
        ),
      );

      expect(find.byKey(const Key('v2_title_bar')), findsOneWidget);
      final normalSidebarTop =
          tester.getRect(find.byKey(const Key('v2_sidebar_container'))).top;
      expect(normalSidebarTop, V2Layout.contentTop);

      // Enter full screen -> title bar disappears and shell reserves 0 title bar height
      await chrome.toggleFullScreen();
      await tester.pump();

      expect(find.byKey(const Key('v2_title_bar')), findsNothing);
      expect(find.byKey(const Key('v2_shell_title_bar_slot')), findsNothing);
      final fsSidebarTop =
          tester.getRect(find.byKey(const Key('v2_sidebar_container'))).top;
      expect(fsSidebarTop, V2Layout.gutter);
    });

    testWidgets('no overflow across widths 640..1920 in EN and AR', (tester) async {
      const widths = [640.0, 800.0, 1000.0, 1280.0, 1440.0, 1920.0];
      const languages = ['en', 'ar'];

      for (final lang in languages) {
        for (final width in widths) {
          final size = Size(width, 120);
          await tester.binding.setSurfaceSize(size);
          final chrome = FakeWindowChrome();

          await tester.pumpWidget(
            _wrapTitleBar(
              language: lang,
              size: size,
              child: V2TitleBar(
                chrome: chrome,
                canGoBack: true,
                canGoForward: true,
                onBack: () {},
                onForward: () {},
                onSearchTap: () {},
                searchShortcutHint: 'Ctrl K',
              ),
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error at width $width ($lang)',
          );
          await chrome.dispose();
        }
      }

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('keyboard Tab traversal reaches back, forward, search, and all 3 caption buttons', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        _wrapTitleBar(
          size: const Size(1440, 200),
          child: V2TitleBar(
            chrome: chrome,
            canGoBack: true,
            canGoForward: true,
            onBack: () {},
            onForward: () {},
            onSearchTap: () {},
          ),
        ),
      );

      final expectedKeys = <Key>[
        const Key('v2_title_bar_back'),
        const Key('v2_title_bar_forward'),
        const Key('v2_title_bar_search'),
        const Key('v2_caption_minimize'),
        const Key('v2_caption_maximize'),
        const Key('v2_caption_close'),
      ];

      final visitedOrder = <Key>[];
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final ctx = FocusManager.instance.primaryFocus?.context;
        if (ctx == null) continue;
        for (final key in expectedKeys) {
          final targetEl = tester.element(find.byKey(key));
          var matched = ctx == targetEl;
          if (!matched) {
            ctx.visitAncestorElements((el) {
              if (el == targetEl) {
                matched = true;
                return false;
              }
              return true;
            });
          }
          if (matched && !visitedOrder.contains(key)) {
            visitedOrder.add(key);
          }
        }
      }

      expect(visitedOrder, equals(expectedKeys));
    });

    testWidgets('V2ShellGallery hosts V2TitleBar driven by FakeWindowChrome', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final chrome = FakeWindowChrome();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: V2ShellGallery(chrome: chrome),
          ),
        ),
      );

      expect(find.byType(V2TitleBar), findsOneWidget);
      await tester.tap(find.byKey(const Key('v2_shell_gallery_fullscreen_toggle')));
      await tester.pump();
      expect(chrome.isFullScreen.value, isTrue);
      expect(find.byKey(const Key('v2_title_bar')), findsNothing);
    });
  });
}
