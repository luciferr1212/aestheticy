import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

void main() {
  group('showIntro setting (AppSettings)', () {
    test('defaults to true and old files without the key default to true', () {
      expect(const AppSettings().showIntro, isTrue);
      expect(AppSettings.fromJson(const <String, Object?>{}).showIntro, isTrue);
      expect(
        AppSettings.fromJson(const <String, Object?>{'volume': 0.5}).showIntro,
        isTrue,
      );
    });

    test('non-bool values fall back to true; bool values are respected', () {
      expect(
        AppSettings.fromJson(const <String, Object?>{'showIntro': 'no'})
            .showIntro,
        isTrue,
      );
      expect(
        AppSettings.fromJson(const <String, Object?>{'showIntro': 0}).showIntro,
        isTrue,
      );
      expect(
        AppSettings.fromJson(const <String, Object?>{'showIntro': false})
            .showIntro,
        isFalse,
      );
    });

    test('toJson / fromJson / copyWith round trip and equality', () {
      const off = AppSettings(showIntro: false);
      expect(off.toJson()['showIntro'], isFalse);
      expect(const AppSettings().toJson()['showIntro'], isTrue);

      final restored = AppSettings.fromJson(off.toJson());
      expect(restored.showIntro, isFalse);
      expect(restored, equals(off));
      expect(restored.hashCode, off.hashCode);

      expect(const AppSettings().copyWith(showIntro: false), equals(off));
      expect(off.copyWith(showIntro: true).showIntro, isTrue);
      expect(off.copyWith(volume: 0.4).showIntro, isFalse);
      expect(off == const AppSettings(), isFalse);
    });
  });

  group('showIntro setting (SettingsStore persistence)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_intro_set_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    test('an old settings file without showIntro loads as true', () async {
      await File(p.join(tempDir.path, 'ui_settings.json')).writeAsString(
        jsonEncode({'schemaVersion': 1, 'language': 'ar'}),
      );
      final store = SettingsStore(directory: tempDir);
      await store.init();
      expect(store.settings.language, 'ar');
      expect(store.settings.showIntro, isTrue);
      store.dispose();
    });

    test('false round-trips through disk and unknown keys are preserved',
        () async {
      await File(p.join(tempDir.path, 'ui_settings.json')).writeAsString(
        jsonEncode({'schemaVersion': 1, 'futureKey': 7}),
      );
      final store = SettingsStore(directory: tempDir);
      await store.init();
      store.update((s) => s.copyWith(showIntro: false));
      await store.flush();
      store.dispose();

      final raw = jsonDecode(
        await File(p.join(tempDir.path, 'ui_settings.json')).readAsString(),
      ) as Map<String, Object?>;
      expect(raw['showIntro'], isFalse);
      expect(raw['futureKey'], 7);

      final store2 = SettingsStore(directory: tempDir);
      await store2.init();
      expect(store2.settings.showIntro, isFalse);
      store2.dispose();
    });
  });

  group('intro strings', () {
    test('en + ar parity for the new keys with the specified wording', () {
      expect(AppStrings.t('intro.welcomeTo', language: 'en'), 'Welcome to');
      expect(AppStrings.t('intro.welcomeTo', language: 'ar'), 'أهلاً بك في');
      for (final key in const [
        'intro.welcomeTo',
        'settings.showIntro',
        'settings.showIntroHint',
      ]) {
        expect(AppStrings.en[key], isNotNull, reason: 'en $key');
        expect(AppStrings.ar[key], isNotNull, reason: 'ar $key');
        expect(AppStrings.en[key]!.trim(), isNotEmpty);
        expect(AppStrings.ar[key]!.trim(), isNotEmpty);
      }
    });
  });

  group('showIntro toggle in Settings', () {
    testWidgets(
      'switch reflects and updates the setting in en and ar',
      timeout: const Timeout(Duration(seconds: 30)),
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final engine = FakeAudioEngine();
        await engine.init();
        final repo = SqliteLibraryRepository.inMemory();
        final store = SettingsStore();
        final artistNames = ArtistNameStore();
        final navigator = AppNavigator();
        final applier = AudioSettingsApplier(
          engine: engine,
          settingsStore: store,
        );
        addTearDown(() async {
          store.dispose();
          artistNames.dispose();
          await repo.close();
          await engine.dispose();
        });

        await tester.pumpWidget(
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: (context, child) => Directionality(
                textDirection: store.settings.language == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: SettingsScope(
                  store: store,
                  child: ArtistNameScope(store: artistNames, child: child!),
                ),
              ),
              home: Scaffold(
                body: SettingsView(
                  engine: engine,
                  repository: repo,
                  settingsStore: store,
                  navigator: navigator,
                  audioSettingsApplier: applier,
                  artistNameStore: artistNames,
                  onOpenFolders: () {},
                  isWindowsOverride: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        const switchKey = Key('settings_show_intro_switch');
        final scrollFinder = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.byKey(switchKey),
          250.0,
          scrollable: scrollFinder,
        );
        await tester.pumpAndSettle();

        expect(find.text('Welcome animation'), findsOneWidget);
        expect(tester.widget<Switch>(find.byKey(switchKey)).value, isTrue);

        await tester.tap(find.byKey(switchKey));
        await tester.pump();
        expect(store.settings.showIntro, isFalse);
        expect(tester.widget<Switch>(find.byKey(switchKey)).value, isFalse);

        store.update((s) => s.copyWith(language: 'ar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.text(AppStrings.t('settings.showIntro', language: 'ar')),
          findsOneWidget,
        );
        await tester.ensureVisible(find.byKey(switchKey));
        await tester.tap(find.byKey(switchKey));
        await tester.pump();
        expect(store.settings.showIntro, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });
}
