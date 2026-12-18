import 'dart:io';

import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/settings/widgets/settings_shortcuts_section.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

class _StubLibraryRepo extends Fake implements LibraryRepository {
  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;

  @override
  Future<List<LibraryFolder>> listFolders() async => const [];

  @override
  Future<int> trackCount() async => 0;

  @override
  Future<int> albumCount() async => 0;

  @override
  Future<int> artistCount() async => 0;

  @override
  Future<int> playEventCount({bool countedOnly = false}) async => 0;
}

void main() {
  group('Settings → Shortcuts UI Tests', () {
    late Directory tempDir;
    late SettingsStore settingsStore;
    late ArtistNameStore artistNameStore;
    late FakeAudioEngine engine;
    late _StubLibraryRepo repository;
    late AppNavigator navigator;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_shortcuts_ui_');
      settingsStore = SettingsStore();
      artistNameStore = ArtistNameStore(directory: tempDir, initialEntries: const {});
      engine = FakeAudioEngine();
      await engine.init();
      repository = _StubLibraryRepo();
      navigator = AppNavigator();
      navigator.navigateTo(AppDestination.home);
      navigator.navigateTo(AppDestination.settings);
    });

    tearDown(() async {
      settingsStore.dispose();
      artistNameStore.dispose();
      await engine.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    Widget buildSettingsHarness({
      String language = 'en',
      Size size = const Size(1280, 900),
    }) {
      return ListenableBuilder(
        listenable: settingsStore,
        builder: (context, _) {
          final lang = settingsStore.settings.language;
          return MaterialApp(
            locale: Locale(lang),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(size: size),
              child: Directionality(
                textDirection:
                    lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                child: SettingsScope(
                  store: settingsStore,
                  child: ArtistNameScope(
                    store: artistNameStore,
                    child: child!,
                  ),
                ),
              ),
            ),
            home: Scaffold(
              body: SettingsView(
                engine: engine,
                repository: repository,
                settingsStore: settingsStore,
                navigator: navigator,
                audioSettingsApplier: AudioSettingsApplier(
                  engine: engine,
                  settingsStore: settingsStore,
                ),
                artistNameStore: artistNameStore,
                onOpenFolders: () {},
              ),
            ),
          );
        },
      );
    }

    Future<void> scrollToKey(WidgetTester tester, Key key) async {
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(key),
        120.0,
        scrollable: scrollable,
      );
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
    }

    testWidgets('grouped by area, click to record, Esc cancels without leaving Settings, Backspace clears',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildSettingsHarness());
      await tester.pumpAndSettle();

      await scrollToKey(
        tester,
        const Key('settings_open_shortcuts_cheat_sheet'),
      );

      // Area headings rendered
      expect(find.text('Playback'), findsWidgets);
      expect(find.text('Volume'), findsWidgets);
      expect(find.text('Views & Panels'), findsWidgets);
      expect(find.text('Navigation & Search'), findsWidgets);
      expect(find.text('Queue'), findsWidgets);
      expect(find.byKey(const Key('shortcuts_media_keys_note')), findsOneWidget);

      // 1. Click playback.togglePause pill -> Esc cancels without changing binding OR navigating back
      await scrollToKey(tester, const Key('shortcut_bind_playback.togglePause'));
      await tester.tap(find.byKey(const Key('shortcut_bind_playback.togglePause')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shortcuts_recording_banner')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shortcuts_recording_banner')), findsNothing);
      expect(navigator.current, equals(AppDestination.settings));
      expect(
        settingsStore.shortcutRegistry.displayLabelFor('playback.togglePause'),
        equals('Space'),
      );

      // 2. Click volume.mute -> press KeyM -> assigns 'M' and persists
      await scrollToKey(tester, const Key('shortcut_bind_volume.mute'));
      await tester.tap(find.byKey(const Key('shortcut_bind_volume.mute')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.pumpAndSettle();
      expect(
        settingsStore.settings.shortcutOverrides['volume.mute'],
        equals('KeyM'),
      );

      // 3. Click playback.togglePause -> press Backspace -> clears to Not set
      await scrollToKey(tester, const Key('shortcut_bind_playback.togglePause'));
      await tester.tap(find.byKey(const Key('shortcut_bind_playback.togglePause')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(
        settingsStore.settings.shortcutOverrides['playback.togglePause'],
        equals(''),
      );
      expect(find.text('Not set'), findsWidgets);

      // 4. Per-row Reset restores playback.togglePause to Space
      await tester.tap(find.byKey(const Key('shortcut_reset_playback.togglePause')));
      await tester.pumpAndSettle();
      expect(
        settingsStore.settings.shortcutOverrides.containsKey('playback.togglePause'),
        isFalse,
      );

      // 5. Reset all confirms and clears remaining overrides
      await scrollToKey(tester, const Key('settings_shortcuts_reset_all'));
      await tester.tap(find.byKey(const Key('settings_shortcuts_reset_all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shortcut_reset_all_confirm_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shortcut_reset_all_confirm_button')));
      await tester.pumpAndSettle();
      expect(settingsStore.settings.shortcutOverrides, isEmpty);

      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('rejects reserved keys and shows conflict dialog with Reassign / Cancel',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildSettingsHarness());
      await tester.pumpAndSettle();

      await scrollToKey(tester, const Key('shortcut_bind_volume.mute'));
      await tester.tap(find.byKey(const Key('shortcut_bind_volume.mute')));
      await tester.pumpAndSettle();

      // Reserved combinations rejected without closing recording mode
      Future<void> expectRejected(
        LogicalKeyboardKey trigger, {
        List<LogicalKeyboardKey> mods = const [],
      }) async {
        for (final m in mods) {
          await tester.sendKeyDownEvent(m);
        }
        await tester.sendKeyEvent(trigger);
        for (final m in mods.reversed) {
          await tester.sendKeyUpEvent(m);
        }
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('shortcuts_reserved_warning')), findsOneWidget);
        expect(find.byKey(const Key('shortcuts_recording_banner')), findsOneWidget);
      }

      await expectRejected(LogicalKeyboardKey.f4, mods: [LogicalKeyboardKey.altLeft]);
      await expectRejected(LogicalKeyboardKey.keyK, mods: [LogicalKeyboardKey.metaLeft]);
      await expectRejected(
        LogicalKeyboardKey.delete,
        mods: [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.altLeft],
      );
      await expectRejected(LogicalKeyboardKey.tab);
      await expectRejected(LogicalKeyboardKey.tab, mods: [LogicalKeyboardKey.shiftLeft]);
      await expectRejected(LogicalKeyboardKey.tab, mods: [LogicalKeyboardKey.altLeft]);

      // Bare modifier keeps recording active without assigning
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(settingsStore.settings.shortcutOverrides.containsKey('volume.mute'), isFalse);

      // Press Space -> conflict with Play / Pause -> Cancel preserves Play / Pause
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shortcut_conflict_dialog')), findsOneWidget);
      expect(find.textContaining('Play / Pause'), findsWidgets);

      await tester.tap(find.byKey(const Key('shortcut_conflict_cancel')));
      await tester.pumpAndSettle();
      expect(settingsStore.shortcutRegistry.displayLabelFor('playback.togglePause'), equals('Space'));
      expect(settingsStore.shortcutRegistry.bindingFor('volume.mute'), isNull);

      // Record Space again -> Reassign moves Space to volume.mute & clears playback.togglePause
      await tester.tap(find.byKey(const Key('shortcut_bind_volume.mute')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shortcut_conflict_reassign')));
      await tester.pumpAndSettle();

      expect(settingsStore.shortcutRegistry.displayLabelFor('volume.mute'), equals('Space'));
      expect(settingsStore.shortcutRegistry.bindingFor('playback.togglePause'), isNull);

      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('Arabic RTL UI stays symmetric with LTR key chips and cheat sheet shows overrides',
        (tester) async {
      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      settingsStore.update(
        (s) => s.copyWith(
          language: 'ar',
          shortcutOverrides: {
            'playback.togglePause': 'Ctrl+Shift+KeyP',
            'volume.mute': 'KeyM',
            'view.designGallery': '',
          },
        ),
      );
      await tester.pump();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SettingsScope(
              store: settingsStore,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SettingsShortcutsSection(settingsStore: settingsStore),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Arabic area headings & media keys note present without overflow
      expect(find.text('التشغيل'), findsOneWidget);
      expect(find.text('الصوت'), findsOneWidget);
      expect(find.byKey(const Key('shortcuts_media_keys_note')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Key chips inside binding pill stay TextDirection.ltr
      final pillFinder = find.byKey(const Key('shortcut_bind_playback.togglePause'));
      final dirWidget = tester.widget<Directionality>(
        find
            .descendant(
              of: pillFinder,
              matching: find.byType(Directionality),
            )
            .first,
      );
      expect(dirWidget.textDirection, equals(TextDirection.ltr));

      // Open cheat sheet -> shows overridden binding and omits cleared view.designGallery
      await tester.tap(find.byKey(const Key('settings_open_shortcuts_cheat_sheet')));
      await tester.pumpAndSettle();

      final dialog = find.byKey(const Key('shortcuts_cheat_sheet_dialog'));
      expect(dialog, findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text('P')), findsWidgets);
      expect(find.descendant(of: dialog, matching: find.text('M')), findsWidgets);
      expect(find.descendant(of: dialog, matching: find.text('معرض التصميم')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
