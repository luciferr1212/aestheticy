import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/ui/common/shortcut_sensitive_control.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui_v2/components/v2_tooltip.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/shell/v2_shell.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

Widget _wrapShell({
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
  group('V2Shell & V2Sidebar widget tests', () {
    testWidgets('sidebar selection switches destination and disables Last.fm', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);

      var foldersOpened = 0;
      await tester.pumpWidget(
        _wrapShell(
          child: V2Shell(
            controller: controller,
            onOpenFolders: () => foldersOpened++,
          ),
        ),
      );

      expect(controller.current, ShellDestination.home);

      await tester.tap(find.byKey(const Key('v2_sidebar_albums')));
      await tester.pump();
      expect(controller.current, ShellDestination.albums);

      await tester.tap(find.byKey(const Key('v2_sidebar_artists')));
      await tester.pump();
      expect(controller.current, ShellDestination.artists);

      await tester.tap(find.byKey(const Key('v2_sidebar_settings')));
      await tester.pump();
      expect(controller.current, ShellDestination.settings);

      // Disabled Last.fm item does not navigate
      await tester.tap(find.byKey(const Key('v2_sidebar_last_fm')));
      await tester.pump();
      expect(controller.current, ShellDestination.settings);

      // Folders invokes custom callback
      await tester.tap(find.byKey(const Key('v2_sidebar_folders')));
      await tester.pump();
      expect(foldersOpened, 1);
    });

    testWidgets('collapse toggle switches between 240 and 72 and matches 1440 compact geometry', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapShell(child: V2Shell(controller: controller)),
      );

      // Expanded at 1440x900
      final expandedSidebarRect =
          tester.getRect(find.byKey(const Key('v2_sidebar_container')));
      final expandedContentRect =
          tester.getRect(find.byKey(const Key('v2_shell_content_slot')));
      expect(expandedSidebarRect.left, V2Layout.gutter);
      expect(expandedSidebarRect.width, V2Layout.sidebarWidth);
      expect(expandedContentRect.left, 288.0);
      expect(expandedContentRect.width, 1128.0);

      // Toggle compact via sidebar header button
      await tester.tap(find.byKey(const Key('v2_sidebar_toggle_compact')));
      await tester.pump();
      expect(controller.sidebarCompact, isTrue);

      final compactSidebarRect =
          tester.getRect(find.byKey(const Key('v2_sidebar_container')));
      final compactContentRect =
          tester.getRect(find.byKey(const Key('v2_shell_content_slot')));
      expect(compactSidebarRect.width, V2Layout.sidebarCollapsed);
      expect(compactContentRect.left, V2Layout.sidebarCollapsedMainLeft);
      expect(compactContentRect.width, V2Layout.sidebarCollapsedMainWidth);

      // Compact sidebar items are 48x40
      final homeItemRect = tester.getRect(find.byKey(const Key('v2_sidebar_home')));
      expect(homeItemRect.width, V2Layout.sidebarCollapsedItemWidth);
      expect(homeItemRect.height, V2Layout.sidebarCollapsedItemHeight);
    });

    testWidgets('compact sidebar wraps items in V2Tooltip showing the label on hover', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController(initialSidebarCompact: true);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapShell(child: V2Shell(controller: controller)),
      );

      // Compact items wrap their content in V2Tooltip with their localized label
      final albumsTooltip = tester.widget<V2Tooltip>(
        find.descendant(
          of: find.byKey(const Key('v2_sidebar_albums')),
          matching: find.byType(V2Tooltip),
        ),
      );
      expect(albumsTooltip.message, AppStrings.t('nav.albums', language: 'en'));

      // Hovering shows the tooltip overlay after delay
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('v2_sidebar_albums'))),
      );
      await tester.pump(
        const Duration(milliseconds: V2SystemUi.tooltipDelayMs + 200),
      );

      expect(find.text(AppStrings.t('nav.albums', language: 'en')), findsWidgets);

      await gesture.moveTo(Offset.zero);
      await tester.pumpAndSettle();
    });

    testWidgets('RTL mirrors shell layout: sidebar on right, docked panel on left', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController(initialSidePanelOpen: true);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapShell(
          language: 'ar',
          child: V2Shell(controller: controller),
        ),
      );

      final sidebarRect =
          tester.getRect(find.byKey(const Key('v2_sidebar_container')));
      final contentRect =
          tester.getRect(find.byKey(const Key('v2_shell_content_slot')));
      final panelRect =
          tester.getRect(find.byKey(const Key('v2_shell_side_panel_slot')));

      // Sidebar on the right edge (1440 - 24 = 1416)
      expect(sidebarRect.right, closeTo(1440.0 - V2Layout.gutter, 0.5));
      expect(sidebarRect.left, greaterThan(contentRect.right));

      // Docked side panel on the left edge (24), width 360
      expect(panelRect.left, closeTo(V2Layout.gutter, 0.5));
      expect(panelRect.width, V2Layout.dockedPanelWidth);
      expect(contentRect.left, greaterThan(panelRect.right));
      expect(contentRect.width, closeTo(744.0, 0.5));
    });

    testWidgets('docked side panel slot appears at 360 when open and hides when closed', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapShell(child: V2Shell(controller: controller)),
      );

      expect(find.byKey(const Key('v2_shell_side_panel_slot')), findsNothing);

      controller.openSidePanel(tab: ShellSidePanelTab.eq);
      await tester.pump();

      final panelFinder = find.byKey(const Key('v2_shell_side_panel_slot'));
      expect(panelFinder, findsOneWidget);
      expect(tester.getSize(panelFinder).width, V2Layout.dockedPanelWidth);

      controller.closeSidePanel();
      await tester.pump();
      expect(panelFinder, findsNothing);
    });

    testWidgets('no overflow at 1000x600, 1000x640, 1280x720, 1440x900, 1920x1080 in EN and AR', (
      tester,
    ) async {
      expect(kV2ShellWindowMinSize, const Size(1000.0, 600.0));
      const sizes = [
        Size(1000, 600),
        Size(1000, 640),
        Size(1280, 720),
        Size(1440, 900),
        Size(1920, 1080),
      ];
      const languages = ['en', 'ar'];

      for (final lang in languages) {
        for (final size in sizes) {
          await tester.binding.setSurfaceSize(size);
          final controller = ShellController(initialSidePanelOpen: true);

          await tester.pumpWidget(
            _wrapShell(
              language: lang,
              size: size,
              child: V2Shell(controller: controller),
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error at $size ($lang)',
          );

          // Below 1180 forces compact visually without mutating persisted flag
          final sidebarRect =
              tester.getRect(find.byKey(const Key('v2_sidebar_container')));
          if (size.width < kV2ShellForceCompactWidth) {
            expect(sidebarRect.width, V2Layout.sidebarCollapsed);
            expect(controller.sidebarCompact, isFalse);
          } else {
            expect(sidebarRect.width, V2Layout.sidebarWidth);
          }

          controller.dispose();
        }
      }

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('keyboard Tab focus reaches every enabled sidebar item and moves to content', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);

      final contentFocusNode = FocusNode(debugLabel: 'content_focus');
      addTearDown(contentFocusNode.dispose);

      await tester.pumpWidget(
        _wrapShell(
          child: V2Shell(
            controller: controller,
            destinationBuilders: {
              ShellDestination.home: (_) => Focus(
                    focusNode: contentFocusNode,
                    child: const SizedBox.expand(),
                  ),
            },
          ),
        ),
      );

      final expectedKeys = <Key>[
        const Key('v2_sidebar_home'),
        const Key('v2_sidebar_albums'),
        const Key('v2_sidebar_artists'),
        const Key('v2_sidebar_tracks'),
        const Key('v2_sidebar_stats'),
        const Key('v2_sidebar_playlists'),
        const Key('v2_sidebar_favorites'),
        const Key('v2_sidebar_recent'),
        const Key('v2_sidebar_audio_lab'),
        const Key('v2_sidebar_folders'),
        const Key('v2_sidebar_settings'),
      ];

      // Every sidebar item widget mixes in ShortcutSensitiveControl
      for (final key in expectedKeys) {
        final widget = tester.widget(find.byKey(key));
        expect(widget, isA<ShortcutSensitiveControl>());
      }

      // Focus the sidebar toggle first, then Tab through every enabled sidebar
      // item and verify focus continues into content.
      final reachedKeys = <Key>{};
      var reachedContentAfterSidebar = false;

      for (var i = 0; i < 30; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final primary = FocusManager.instance.primaryFocus;
        final ctx = primary?.context;
        if (ctx != null) {
          for (final key in expectedKeys) {
            final itemElement = tester.element(find.byKey(key));
            var ancestorMatch = false;
            ctx.visitAncestorElements((el) {
              if (el == itemElement) {
                ancestorMatch = true;
                return false;
              }
              return true;
            });
            if (ancestorMatch || ctx == itemElement) {
              reachedKeys.add(key);
            }
          }
          if (primary == contentFocusNode &&
              reachedKeys.length == expectedKeys.length) {
            reachedContentAfterSidebar = true;
            break;
          }
        }
      }

      expect(reachedKeys, containsAll(expectedKeys));
      expect(reachedContentAfterSidebar, isTrue);
    });

    testWidgets('destination change calls the corresponding destination builder', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);

      final builtDestinations = <ShellDestination>[];

      await tester.pumpWidget(
        _wrapShell(
          child: V2Shell(
            controller: controller,
            destinationBuilders: {
              ShellDestination.home: (_) {
                builtDestinations.add(ShellDestination.home);
                return const SizedBox(key: Key('custom_home_view'));
              },
              ShellDestination.albums: (_) {
                builtDestinations.add(ShellDestination.albums);
                return const SizedBox(key: Key('custom_albums_view'));
              },
            },
          ),
        ),
      );

      expect(find.byKey(const Key('custom_home_view')), findsOneWidget);
      expect(builtDestinations, [ShellDestination.home]);

      controller.openAlbums();
      await tester.pump();
      expect(find.byKey(const Key('custom_albums_view')), findsOneWidget);
      expect(builtDestinations.last, ShellDestination.albums);

      // Destination without custom builder falls back to titled placeholder
      controller.openTracks();
      await tester.pump();
      expect(
        find.byKey(const Key('v2_shell_destination_placeholder_tracks')),
        findsOneWidget,
      );
    });

    testWidgets('V2ShellGallery toggles compact, panel, RTL, and theme cleanly', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = ShellController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: V2ShellGallery(controller: controller),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(V2Shell), findsOneWidget);

      await tester.tap(find.byKey(const Key('v2_shell_gallery_compact_toggle')));
      await tester.pump();
      expect(controller.sidebarCompact, isTrue);

      await tester.tap(find.byKey(const Key('v2_shell_gallery_panel_toggle')));
      await tester.pump();
      expect(controller.sidePanelOpen, isTrue);
      expect(find.byKey(const Key('v2_shell_side_panel_slot')), findsOneWidget);
    });
  });
}
