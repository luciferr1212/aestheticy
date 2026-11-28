import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/main.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/intro/intro_overlay.dart';
import 'package:aestheticy/ui/mini_player/mini_player_controller.dart';
import 'package:aestheticy/ui/mini_player/mini_player_view.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/app_shell.dart';

const Key _overlayKey = Key('intro_overlay');

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  const timeout = Timeout(Duration(seconds: 30));

  group('AestheticyApp intro integration', () {
    testWidgets(
      'overlay sits above the shell at launch, the shell initializes behind it, then the overlay removes itself',
      timeout: timeout,
      (tester) async {
        final store = SettingsStore(
          initialSettings: const AppSettings(userName: 'Mido'),
        );
        addTearDown(store.dispose);
        await tester.pumpWidget(
          AestheticyApp(settingsStore: store, introEnabled: true),
        );
        await tester.pump();

        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(find.byType(IntroOverlay), findsOneWidget);
        expect(find.byType(AppShell), findsOneWidget);
        final shellBefore = tester.element(find.byType(AppShell));

        await tester.pump(const Duration(milliseconds: 1500));
        expect(find.byKey(_overlayKey), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 2500));
        await tester.pump();

        expect(find.byKey(_overlayKey), findsNothing);
        expect(find.byType(IntroOverlay), findsNothing);
        // The shell was never rebuilt from scratch by the overlay removal.
        expect(
          identical(shellBefore, tester.element(find.byType(AppShell))),
          isTrue,
        );
        await _unmount(tester);
      },
    );

    testWidgets(
      'introEnabled null follows the showIntro setting; true/false override it',
      timeout: timeout,
      (tester) async {
        Future<bool> overlayShown({
          bool? override,
          required bool setting,
        }) async {
          final store = SettingsStore(
            initialSettings: AppSettings(showIntro: setting),
          );
          addTearDown(store.dispose);
          await tester.pumpWidget(
            AestheticyApp(settingsStore: store, introEnabled: override),
          );
          await tester.pump();
          final shown = find.byKey(_overlayKey).evaluate().isNotEmpty;
          await _unmount(tester);
          return shown;
        }

        expect(await overlayShown(setting: true), isTrue);
        expect(await overlayShown(setting: false), isFalse);
        expect(await overlayShown(override: false, setting: true), isFalse);
        expect(await overlayShown(override: true, setting: false), isTrue);
      },
    );

    testWidgets(
      'when the setting is off the intro never builds at all',
      timeout: timeout,
      (tester) async {
        final store = SettingsStore(
          initialSettings: const AppSettings(showIntro: false),
        );
        addTearDown(store.dispose);
        await tester.pumpWidget(AestheticyApp(settingsStore: store));
        await tester.pump();
        expect(find.byKey(_overlayKey), findsNothing);
        expect(find.byType(IntroOverlay), findsNothing);
        expect(find.byType(AppShell), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        expect(find.byKey(_overlayKey), findsNothing);
        await _unmount(tester);
      },
    );

    testWidgets(
      'shows once per launch: toggling the setting later does not replay it',
      timeout: timeout,
      (tester) async {
        final store = SettingsStore();
        addTearDown(store.dispose);
        await tester.pumpWidget(AestheticyApp(settingsStore: store));
        await tester.pump();
        expect(find.byKey(_overlayKey), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 4200));
        await tester.pump();
        expect(find.byKey(_overlayKey), findsNothing);

        store.update((s) => s.copyWith(showIntro: false));
        await tester.pump();
        store.update((s) => s.copyWith(showIntro: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(_overlayKey), findsNothing);
        await _unmount(tester);
      },
    );

    testWidgets(
      'the mini player never shows the intro (entered mid-intro and never replayed)',
      timeout: timeout,
      (tester) async {
        final store = SettingsStore();
        final window = FakeWindowService();
        final mini = MiniPlayerController(
          windowService: window,
          settingsStore: store,
        );
        addTearDown(() async {
          mini.dispose();
          await window.dispose();
          store.dispose();
        });
        await tester.pumpWidget(
          AestheticyApp(
            settingsStore: store,
            introEnabled: true,
            windowService: window,
            miniPlayerController: mini,
          ),
        );
        await tester.pump();
        expect(find.byKey(_overlayKey), findsOneWidget);

        await tester.runAsync(() => mini.enter());
        await tester.pump();
        expect(find.byType(MiniPlayerView), findsOneWidget);
        expect(find.byKey(_overlayKey), findsNothing);

        await tester.runAsync(() => mini.exit());
        await tester.pump();
        expect(find.byType(AppShell), findsOneWidget);
        expect(find.byKey(_overlayKey), findsNothing);
        await tester.pump(const Duration(seconds: 5));
        expect(find.byKey(_overlayKey), findsNothing);
        await _unmount(tester);
      },
    );

    testWidgets(
      'launching straight into mini mode never builds the intro',
      timeout: timeout,
      (tester) async {
        final store = SettingsStore();
        final window = FakeWindowService();
        final mini = MiniPlayerController(
          windowService: window,
          settingsStore: store,
        );
        addTearDown(() async {
          mini.dispose();
          await window.dispose();
          store.dispose();
        });
        await tester.runAsync(() => mini.enter());
        await tester.pumpWidget(
          AestheticyApp(
            settingsStore: store,
            introEnabled: true,
            windowService: window,
            miniPlayerController: mini,
          ),
        );
        await tester.pump();
        expect(find.byType(MiniPlayerView), findsOneWidget);
        expect(find.byKey(_overlayKey), findsNothing);
        await _unmount(tester);
      },
    );
  });
}
