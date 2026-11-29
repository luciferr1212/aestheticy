import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

void main() {
  const dacDevice = AudioDevice(id: 'wasapi/usb-dac', name: 'USB DAC');
  const speakersDevice =
      AudioDevice(id: 'wasapi/speakers', name: 'Built-in Speakers');
  const sampleTrack = AudioSource(
    'file:///music/track1.flac',
    extras: {'title': 'Track 1', 'artist': 'Artist A', 'album': 'Album A'},
  );
  const secondTrack = AudioSource(
    'file:///music/track2.flac',
    extras: {'title': 'Track 2', 'artist': 'Artist A', 'album': 'Album A'},
  );

  late FakeAudioEngine engine;
  late PlaybackQueue queue;
  late PlaybackController controller;

  setUp(() async {
    engine = FakeAudioEngine();
    engine.fakeDevices = [AudioDevice.auto, dacDevice, speakersDevice];
    await engine.init();
    queue = PlaybackQueue();
    controller = PlaybackController(
      engine: engine,
      queue: queue,
      fadeProfile: FadeProfile.smooth,
    );
    await controller.init();
  });

  tearDown(() async {
    await controller.dispose();
    await engine.dispose();
  });

  group('PlaybackController output device loss', () {
    test(
      'explicitly selected device removed while playing pauses immediately without fade and preserves selection',
      () async {
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();
        expect(controller.currentState, PlaybackState.playing);

        engine.fadeGainHistory.clear();
        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.paused);
        expect(losses, [dacDevice]);
        expect(engine.currentDevice.id, dacDevice.id);
        // Immediate pause must not ramp down volume via fade ticks.
        expect(
          engine.fadeGainHistory.every((g) => (g - 1.0).abs() < 1e-6),
          isTrue,
        );
      },
    );

    test(
      'device removed while paused keeps device selection and does not emit loss notice',
      () async {
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();
        await controller.pause();
        await pumpEventQueue();
        expect(controller.currentState, PlaybackState.paused);

        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.paused);
        expect(losses, isEmpty);
        expect(engine.currentDevice.id, dacDevice.id);
      },
    );

    test(
      'device removed while stopped/idle does not emit loss notice or crash',
      () async {
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        expect(controller.currentState, PlaybackState.idle);
        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.idle);
        expect(losses, isEmpty);
        expect(engine.currentDevice.id, dacDevice.id);
      },
    );

    test(
      'unrelated device removed does not pause or emit loss notice',
      () async {
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();

        engine.simulateDevices([AudioDevice.auto, dacDevice]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.playing);
        expect(losses, isEmpty);
        expect(engine.currentDevice.id, dacDevice.id);
      },
    );

    test(
      'automatic device selection ignores device removals',
      () async {
        await engine.selectDevice(AudioDevice.auto.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();

        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();
        engine.simulateDevices([AudioDevice.auto]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.playing);
        expect(losses, isEmpty);
      },
    );

    test(
      'when device returns it never auto-resumes, and next Play uses it cleanly',
      () async {
        await engine.selectDevice(dacDevice.id);
        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();

        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();
        expect(controller.currentState, PlaybackState.paused);

        engine.failOnMissingDevice = true;
        engine.simulateDevices([AudioDevice.auto, speakersDevice, dacDevice]);
        await pumpEventQueue();

        // Still paused — returning device never auto-resumes playback.
        expect(controller.currentState, PlaybackState.paused);
        expect(engine.currentDevice.id, dacDevice.id);

        // Next Play succeeds on the returned device.
        await controller.play();
        await pumpEventQueue();
        expect(controller.currentState, PlaybackState.playing);
        expect(engine.currentDevice.id, dacDevice.id);
      },
    );

    test(
      'Play failing with deviceUnavailable pauses and emits loss notice instead of skipping track',
      () async {
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final errors = <AudioError>[];
        final subLoss = controller.deviceLossStream.listen(losses.add);
        final subErr = controller.errorStream.listen(errors.add);
        addTearDown(subLoss.cancel);
        addTearDown(subErr.cancel);

        await controller.playQueue([sampleTrack, secondTrack]);
        await pumpEventQueue();
        await controller.pause();
        await pumpEventQueue();

        engine.failOnMissingDevice = true;
        // Disconnect while paused (no loss notice during pause).
        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();
        expect(losses, isEmpty);

        // User hits Play while the selected device is still missing.
        await controller.play();
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.paused);
        expect(controller.queue.currentIndex, 0);
        expect(losses, hasLength(1));
        expect(losses.single.id, dacDevice.id);
        expect(
          errors.any((e) => e.code == AudioErrorCode.deviceUnavailable),
          isTrue,
        );
      },
    );

    test(
      'setting pauseOnDeviceLoss false disables pause and loss notice on disconnect',
      () async {
        controller.pauseOnDeviceLoss = false;
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();

        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.playing);
        expect(losses, isEmpty);
      },
    );

    test(
      'rapid disconnect/reconnect toggles remain stable and pause cleanly',
      () async {
        await engine.selectDevice(dacDevice.id);
        final losses = <AudioDevice>[];
        final sub = controller.deviceLossStream.listen(losses.add);
        addTearDown(sub.cancel);

        await controller.playQueue([sampleTrack]);
        await pumpEventQueue();

        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        engine.simulateDevices([AudioDevice.auto, speakersDevice, dacDevice]);
        engine.simulateDevices([AudioDevice.auto, speakersDevice]);
        await pumpEventQueue();

        expect(controller.currentState, PlaybackState.paused);
        expect(losses, hasLength(1));
        expect(engine.currentDevice.id, dacDevice.id);
      },
    );
  });

  group('AppSettings & SettingsStore pauseOnDeviceLoss persistence', () {
    test('defaults to true and preserves unknown JSON keys on save', () async {
      final tempDir =
          Directory.systemTemp.createTempSync('aestheticy_devloss_settings_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      const defaults = AppSettings();
      expect(defaults.pauseOnDeviceLoss, isTrue);

      final parsedOld = AppSettings.fromJson(const {});
      expect(parsedOld.pauseOnDeviceLoss, isTrue);

      final file = File('${tempDir.path}/ui_settings.json');
      await file.writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'outputDeviceId': dacDevice.id,
          'futureFlag': 'keep_me',
        }),
      );

      final store = SettingsStore(directory: tempDir);
      await store.init();
      addTearDown(store.dispose);

      expect(store.settings.pauseOnDeviceLoss, isTrue);
      expect(store.settings.outputDeviceId, dacDevice.id);

      store.update((s) => s.copyWith(pauseOnDeviceLoss: false));
      await store.flush();

      final savedData =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      expect(savedData['pauseOnDeviceLoss'], isFalse);
      expect(savedData['futureFlag'], 'keep_me');

      final store2 = SettingsStore(directory: tempDir);
      await store2.init();
      addTearDown(store2.dispose);
      expect(store2.settings.pauseOnDeviceLoss, isFalse);
    });

    test(
      'AudioSettingsApplier preserves unavailable saved device selection cleanly',
      () async {
        final tempDir =
            Directory.systemTemp.createTempSync('aestheticy_applier_keep_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final store = SettingsStore(
          directory: tempDir,
          initialSettings: AppSettings(outputDeviceId: dacDevice.id),
        );
        await store.init();
        addTearDown(store.dispose);

        engine.fakeDevices = [AudioDevice.auto, speakersDevice];
        final applier = AudioSettingsApplier(
          engine: engine,
          settingsStore: store,
        );
        await applier.applyAll();

        expect(store.settings.outputDeviceId, dacDevice.id);
      },
    );
  });
}
