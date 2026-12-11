import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/integration/battery_effects_controller.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/platform/power_status_service.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/glass/glass_surface.dart';
import 'package:aestheticy/ui/now_playing/full_screen_view.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/shell/ambient_background.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

class _FakePeriodicTimer implements Timer {
  final Duration interval;
  final void Function(Timer timer) callback;
  bool _active = true;
  int _tick = 0;

  _FakePeriodicTimer(this.interval, this.callback);

  @override
  void cancel() {
    _active = false;
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;

  void fire() {
    if (!_active) return;
    _tick++;
    callback(this);
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('aestheticy_battery_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  group('resolveWindowsPowerStatus flag mapping', () {
    test('maps battery, AC, no battery, and unknown accurately', () {
      // On battery: ACLineStatus=0, BatteryFlag=1 (high) / 2 (low) / 4 (critical)
      expect(
        resolveWindowsPowerStatus(acLineStatus: 0, batteryFlag: 1),
        equals(PowerSourceStatus.onBattery),
      );
      expect(
        resolveWindowsPowerStatus(acLineStatus: 0, batteryFlag: 2),
        equals(PowerSourceStatus.onBattery),
      );

      // Plugged in: ACLineStatus=1
      expect(
        resolveWindowsPowerStatus(acLineStatus: 1, batteryFlag: 8),
        equals(PowerSourceStatus.pluggedIn),
      );

      // Desktop / no battery: BatteryFlag bit 128 -> always plugged in
      expect(
        resolveWindowsPowerStatus(acLineStatus: 0, batteryFlag: 128),
        equals(PowerSourceStatus.pluggedIn),
      );
      expect(
        resolveWindowsPowerStatus(acLineStatus: 255, batteryFlag: 128),
        equals(PowerSourceStatus.pluggedIn),
      );

      // Unknown BatteryFlag or ACLineStatus -> plugged in
      expect(
        resolveWindowsPowerStatus(acLineStatus: 0, batteryFlag: 255),
        equals(PowerSourceStatus.pluggedIn),
      );
      expect(
        resolveWindowsPowerStatus(acLineStatus: 255, batteryFlag: 1),
        equals(PowerSourceStatus.pluggedIn),
      );
    });
  });

  group('BatteryEffectsController & persistence invariants', () {
    test(
        'battery sets effective quality to Light without persisting chosen quality, AC restores, Off stays Off',
        () async {
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          glassQuality: GlassQuality.full,
          reduceEffectsOnBattery: true,
        ),
      );
      await settingsStore.init();
      // Persist chosen quality to disk first.
      settingsStore.update((s) => s.copyWith(glassQuality: GlassQuality.full));
      await settingsStore.flush();

      final glassController = GlassController();
      settingsStore.bindGlassController(glassController);

      final powerService = FakePowerStatusService(
        status: PowerSourceStatus.onBattery,
      );
      final timers = <_FakePeriodicTimer>[];

      final batteryController = BatteryEffectsController(
        powerStatusService: powerService,
        settingsStore: settingsStore,
        glassController: glassController,
        timerFactory: (d, cb) {
          final t = _FakePeriodicTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      await batteryController.pendingRefresh;

      expect(timers, hasLength(1));
      expect(timers.single.interval, equals(const Duration(seconds: 30)));
      expect(timers.single.isActive, isTrue);

      // On battery: effective quality is Light, chosen stays Full.
      expect(glassController.quality, equals(GlassQuality.light));
      expect(glassController.chosenQuality, equals(GlassQuality.full));
      expect(glassController.isBatteryEffectsReduced, isTrue);
      expect(glassController.pauseAmbientAnimations, isTrue);
      expect(settingsStore.settings.glassQuality, equals(GlassQuality.full));

      // Verify on disk that glassQuality was NEVER overwritten or persisted as light.
      await settingsStore.flush();
      final settingsFile = File(p.join(tempDir.path, 'ui_settings.json'));
      final diskJson =
          jsonDecode(settingsFile.readAsStringSync()) as Map<String, Object?>;
      expect(diskJson['glassQuality'], equals('full'));

      // If user chose Off while on battery, effective quality MUST stay Off.
      settingsStore.update((s) => s.copyWith(glassQuality: GlassQuality.off));
      expect(glassController.quality, equals(GlassQuality.off));
      expect(glassController.isBatteryEffectsReduced, isFalse);

      // Restore chosen quality to Full while still on battery -> effective is Light again.
      settingsStore.update((s) => s.copyWith(glassQuality: GlassQuality.full));
      expect(glassController.quality, equals(GlassQuality.light));

      // Switch to AC on next 30s poll -> effective restores to Full.
      powerService.status = PowerSourceStatus.pluggedIn;
      timers.single.fire();
      await batteryController.pendingRefresh;
      expect(glassController.quality, equals(GlassQuality.full));
      expect(glassController.isBatteryEffectsReduced, isFalse);
      expect(glassController.pauseAmbientAnimations, isFalse);

      batteryController.dispose();
      expect(timers.single.isActive, isFalse);
      glassController.dispose();
      settingsStore.dispose();
    });

    test(
        'setting OFF and hidden window stop polling immediately; error treats as plugged in and logs once',
        () async {
      final logBuffer = StringBuffer();
      final testLogger = AppLogger(
        logsDirectory: tempDir,
        customSink: logBuffer,
      );

      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          glassQuality: GlassQuality.full,
          reduceEffectsOnBattery: true,
        ),
      );
      await settingsStore.init();
      final glassController = GlassController();
      settingsStore.bindGlassController(glassController);

      final powerService = FakePowerStatusService(
        status: PowerSourceStatus.onBattery,
      );
      final timers = <_FakePeriodicTimer>[];

      final batteryController = BatteryEffectsController(
        powerStatusService: powerService,
        settingsStore: settingsStore,
        glassController: glassController,
        logger: testLogger,
        timerFactory: (d, cb) {
          final t = _FakePeriodicTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      await batteryController.pendingRefresh;
      expect(powerService.queryCount, equals(1));
      expect(glassController.quality, equals(GlassQuality.light));
      expect(batteryController.isPollingActive, isTrue);

      // Turning setting OFF stops polling immediately and restores Full quality.
      settingsStore.update((s) => s.copyWith(reduceEffectsOnBattery: false));
      expect(batteryController.isPollingActive, isFalse);
      expect(timers.last.isActive, isFalse);
      expect(glassController.quality, equals(GlassQuality.full));

      // Re-enabling starts polling again and checks power status.
      settingsStore.update((s) => s.copyWith(reduceEffectsOnBattery: true));
      await batteryController.pendingRefresh;
      expect(batteryController.isPollingActive, isTrue);
      expect(powerService.queryCount, equals(2));
      expect(glassController.quality, equals(GlassQuality.light));

      // Hiding window stops polling immediately.
      batteryController.setWindowVisible(false);
      expect(batteryController.isPollingActive, isFalse);
      expect(timers.last.isActive, isFalse);

      // Showing window resumes polling and refreshes immediately.
      powerService.throwError = StateError('WMI unavailable');
      batteryController.setWindowVisible(true);
      await batteryController.pendingRefresh;
      expect(batteryController.isPollingActive, isTrue);
      // Error treated as plugged in -> Full quality.
      expect(glassController.quality, equals(GlassQuality.full));
      final firstLogs = logBuffer.toString();
      expect(firstLogs.split('[PowerStatus]').length - 1, equals(1));

      // Subsequent polling errors do NOT spam logs (logged once).
      timers.last.fire();
      await batteryController.pendingRefresh;
      expect(glassController.quality, equals(GlassQuality.full));
      expect(
        logBuffer.toString().split('[PowerStatus]').length - 1,
        equals(1),
      );

      batteryController.dispose();
      glassController.dispose();
      settingsStore.dispose();
    });
  });

  group('Battery-aware UI widgets & Settings note', () {
    testWidgets(
        'AmbientBackground, GlassSurface, and FullScreenView ticker read effective quality and pause on battery',
        (tester) async {
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          glassQuality: GlassQuality.full,
          reduceMotion: false,
          reduceEffectsOnBattery: true,
        ),
      );
      await settingsStore.init();
      final glassController = GlassController();
      settingsStore.bindGlassController(glassController);

      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      final navigator = AppNavigator();

      final fullScreenKey = GlobalKey<FullScreenViewState>();
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() async {
        tester.view.resetPhysicalSize();
        await playback.dispose();
        await engine.dispose();
        glassController.dispose();
        settingsStore.dispose();
      });

      await tester.pumpWidget(
        GlassScope(
          controller: glassController,
          child: SettingsScope(
            store: settingsStore,
            child: MaterialApp(
              home: Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    AmbientBackground(settingsStore: settingsStore),
                    GlassSurface(
                      child: FullScreenView(
                        key: fullScreenKey,
                        controller: playback,
                        engine: engine,
                        navigator: navigator,
                        settingsStore: settingsStore,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Initially plugged in -> GlassQuality.full -> BackdropFilter present and ticker active.
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(fullScreenKey.currentState!.isTickerActive, isTrue);

      // Battery reduction active -> effective Light -> no BackdropFilter & ticker paused.
      glassController.reduceEffectsForBattery = true;
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(fullScreenKey.currentState!.isTickerActive, isFalse);
      // Chosen setting remains full.
      expect(settingsStore.settings.glassQuality, equals(GlassQuality.full));

      // Plugged back in -> BackdropFilter & ticker resume.
      glassController.reduceEffectsForBattery = false;
      await tester.pump();
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(fullScreenKey.currentState!.isTickerActive, isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'Settings shows localized battery reduced note only while active in EN and AR RTL',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      final repo = SqliteLibraryRepository.inMemory();
      final engine = FakeAudioEngine();
      await engine.init();
      final settingsStore = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          language: 'en',
          glassQuality: GlassQuality.full,
          reduceEffectsOnBattery: true,
        ),
      );
      await settingsStore.init();
      final glassController = GlassController();
      settingsStore.bindGlassController(glassController);
      final powerService = FakePowerStatusService(
        status: PowerSourceStatus.onBattery,
      );
      final batteryController = BatteryEffectsController(
        powerStatusService: powerService,
        settingsStore: settingsStore,
        glassController: glassController,
      );
      await batteryController.pendingRefresh;

      final artistStore = ArtistNameStore(directory: tempDir);
      final applier = AudioSettingsApplier(
        engine: engine,
        settingsStore: settingsStore,
      );
      final navigator = AppNavigator();

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        artistStore.dispose();
        glassController.dispose();
        await engine.dispose();
        await repo.close();
      });

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: settingsStore,
          builder: (context, _) {
            final isAr = settingsStore.settings.language == 'ar';
            return GlassScope(
              controller: glassController,
              child: SettingsScope(
                store: settingsStore,
                child: MaterialApp(
                  builder: (context, child) => Directionality(
                    textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                    child: child!,
                  ),
                  home: Scaffold(
                    body: SettingsView(
                      engine: engine,
                      repository: repo,
                      settingsStore: settingsStore,
                      navigator: navigator,
                      audioSettingsApplier: applier,
                      artistNameStore: artistStore,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Active on battery -> English note visible.
      expect(
        find.byKey(const Key('settings_battery_effects_active_note')),
        findsOneWidget,
      );
      expect(find.text('Currently on battery: effects reduced'), findsOneWidget);

      // Arabic RTL -> localized Arabic note visible without overflow.
      settingsStore.update((s) => s.copyWith(language: 'ar'));
      await tester.pumpAndSettle();
      expect(
        find.text('على البطارية حاليًا: تم تقليل التأثيرات'),
        findsOneWidget,
      );

      // Toggling setting OFF hides the note immediately.
      await tester.tap(
        find.byKey(const Key('settings_reduce_effects_on_battery_switch')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings_battery_effects_active_note')),
        findsNothing,
      );

      // Toggling back ON while plugged in -> note stays hidden.
      powerService.status = PowerSourceStatus.pluggedIn;
      await tester.tap(
        find.byKey(const Key('settings_reduce_effects_on_battery_switch')),
      );
      await batteryController.pendingRefresh;
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings_battery_effects_active_note')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox());
      batteryController.dispose();
      settingsStore.dispose();
    });
  });
}
