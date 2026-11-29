import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_scope.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import 'package:aestheticy/ui/shell/app_shell.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';

void main() {
  const dacDevice = AudioDevice(id: 'wasapi/usb-dac', name: 'USB DAC');
  const speakersDevice =
      AudioDevice(id: 'wasapi/speakers', name: 'Speakers');
  const sampleTrack = AudioSource(
    'file:///music/track1.flac',
    extras: {'title': 'Sample Song', 'artist': 'Artist A', 'album': 'Album A'},
  );

  Future<
      ({
        FakeAudioEngine engine,
        PlaybackController controller,
        SqliteLibraryRepository repo,
        ScanService scanService,
        SettingsStore settingsStore,
        AudioSettingsApplier applier,
        AppNavigator navigator,
        EqController eqController,
        ArtistNameStore artistNameStore,
        GlassController glassController,
      })> createHarness({
    String language = 'en',
  }) async {
    final engine = FakeAudioEngine();
    engine.fakeDevices = [AudioDevice.auto, dacDevice, speakersDevice];
    await engine.init();

    final controller = PlaybackController(
      engine: engine,
      queue: PlaybackQueue(),
    );
    await controller.init();

    final repo = SqliteLibraryRepository.inMemory();
    final scanService = ScanService(repository: repo);
    final settingsStore = SettingsStore(
      initialSettings: AppSettings(
        language: language,
        outputDeviceId: dacDevice.id,
        pauseOnDeviceLoss: true,
        reduceMotion: true,
      ),
    );
    final glassController = GlassController();
    settingsStore.bindGlassController(glassController);

    final eqStore = EqStore();
    final eqController = EqController(engine: engine, store: eqStore);
    final artistNameStore = ArtistNameStore(initialEntries: const {});
    final applier = AudioSettingsApplier(
      engine: engine,
      settingsStore: settingsStore,
    );
    await applier.applyAll();

    return (
      engine: engine,
      controller: controller,
      repo: repo,
      scanService: scanService,
      settingsStore: settingsStore,
      applier: applier,
      navigator: AppNavigator(),
      eqController: eqController,
      artistNameStore: artistNameStore,
      glassController: glassController,
    );
  }

  Future<void> disposeHarness(dynamic h) async {
    h.scanService.dispose();
    await h.controller.dispose();
    await h.engine.dispose();
    await h.repo.close();
    h.settingsStore.dispose();
    h.eqController.dispose();
    h.artistNameStore.dispose();
    h.navigator.dispose();
  }

  group('Device loss UI notice & settings toggle', () {
    testWidgets(
      'Settings toggle controls pauseOnDeviceLoss and updates PlaybackController',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final h = await createHarness(language: 'en');
        addTearDown(() => disposeHarness(h));

        void syncSetting() {
          h.controller.pauseOnDeviceLoss =
              h.settingsStore.settings.pauseOnDeviceLoss;
        }

        h.settingsStore.addListener(syncSetting);
        addTearDown(() => h.settingsStore.removeListener(syncSetting));

        await tester.pumpWidget(
          SettingsScope(
            store: h.settingsStore,
            child: GlassScope(
              controller: h.glassController,
              child: EqScope(
                controller: h.eqController,
                child: ArtistNameScope(
                  store: h.artistNameStore,
                  child: MaterialApp(
                    theme: buildAppTheme(),
                    home: Scaffold(
                      body: SettingsView(
                        engine: h.engine,
                        repository: h.repo,
                        settingsStore: h.settingsStore,
                        navigator: h.navigator,
                        audioSettingsApplier: h.applier,
                        artistNameStore: h.artistNameStore,
                        eqController: h.eqController,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final toggleFinder =
            find.byKey(const Key('settings_pause_on_device_loss_switch'));
        await tester.scrollUntilVisible(
          toggleFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();

        expect(toggleFinder, findsOneWidget);
        expect(find.text('Pause when output device disconnects'), findsOneWidget);
        expect(h.settingsStore.settings.pauseOnDeviceLoss, isTrue);

        await tester.tap(toggleFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(h.settingsStore.settings.pauseOnDeviceLoss, isFalse);
        expect(h.controller.pauseOnDeviceLoss, isFalse);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'disconnecting explicit device in AppShell shows notice with Choose device picker',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final h = await createHarness(language: 'en');
        addTearDown(() => disposeHarness(h));

        await h.controller.playQueue([sampleTrack]);
        await tester.pumpWidget(
          SettingsScope(
            store: h.settingsStore,
            child: GlassScope(
              controller: h.glassController,
              child: EqScope(
                controller: h.eqController,
                child: ArtistNameScope(
                  store: h.artistNameStore,
                  child: MaterialApp(
                    theme: buildAppTheme(),
                    home: AppShell(
                      engine: h.engine,
                      controller: h.controller,
                      repository: h.repo,
                      scanService: h.scanService,
                      settingsStore: h.settingsStore,
                      navigator: h.navigator,
                      audioSettingsApplier: h.applier,
                      artistNameStore: h.artistNameStore,
                      eqController: h.eqController,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(h.controller.currentState, PlaybackState.playing);

        h.engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(h.controller.currentState, PlaybackState.paused);
        expect(
          find.byKey(const Key('device_loss_snackbar')),
          findsOneWidget,
        );
        expect(
          find.text('Output device disconnected, playback paused'),
          findsOneWidget,
        );
        final chooseAction = find.text('Choose device');
        expect(chooseAction, findsOneWidget);

        await tester.tap(chooseAction);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byKey(const Key('output_device_picker_dialog')),
          findsOneWidget,
        );
        expect(find.text('Choose output device'), findsOneWidget);

        await tester.tap(
          find.byKey(Key('output_device_option_${speakersDevice.id}')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(
          find.byKey(const Key('output_device_picker_dialog')),
          findsNothing,
        );
        expect(h.engine.currentDevice.id, speakersDevice.id);
        expect(h.settingsStore.settings.outputDeviceId, speakersDevice.id);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'Arabic RTL renders localized device loss notice and device picker cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final h = await createHarness(language: 'ar');
        addTearDown(() => disposeHarness(h));

        await h.controller.playQueue([sampleTrack]);
        await tester.pumpWidget(
          SettingsScope(
            store: h.settingsStore,
            child: GlassScope(
              controller: h.glassController,
              child: EqScope(
                controller: h.eqController,
                child: ArtistNameScope(
                  store: h.artistNameStore,
                  child: MaterialApp(
                    theme: buildAppTheme(),
                    home: Directionality(
                      textDirection: TextDirection.rtl,
                      child: AppShell(
                        engine: h.engine,
                        controller: h.controller,
                        repository: h.repo,
                        scanService: h.scanService,
                        settingsStore: h.settingsStore,
                        navigator: h.navigator,
                        audioSettingsApplier: h.applier,
                        artistNameStore: h.artistNameStore,
                        eqController: h.eqController,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        h.engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('تم فصل جهاز الإخراج، وتوقف التشغيل مؤقتاً'),
          findsOneWidget,
        );
        await tester.tap(find.text('اختر جهازاً'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('اختيار جهاز الإخراج'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  });
}
