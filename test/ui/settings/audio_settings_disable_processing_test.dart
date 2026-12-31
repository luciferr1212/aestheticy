import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _RecordingFakeAudioEngine extends FakeAudioEngine {
  final List<String> calls = [];
  bool failReplayGainMode = false;

  @override
  Future<void> setEqEnabled(bool enabled) async {
    calls.add('setEqEnabled:$enabled');
    await super.setEqEnabled(enabled);
  }

  @override
  Future<void> setReplayGainMode(ReplayGainMode mode) async {
    calls.add('setReplayGainMode:${mode.name}');
    if (failReplayGainMode) {
      throw StateError('Simulated ReplayGain mode failure');
    }
    await super.setReplayGainMode(mode);
  }

  @override
  Future<void> setReplayGainPreamp(double db) async {
    calls.add('setReplayGainPreamp:$db');
    await super.setReplayGainPreamp(db);
  }
}

void main() {
  group('AudioSettingsApplier.disableAllProcessing', () {
    test('runs all 3 steps in exact order and returns Ok', () async {
      final engine = _RecordingFakeAudioEngine();
      await engine.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(
          replayGainMode: 'track',
          replayGainPreampDb: 3.5,
        ),
      );
      final eqStore = EqStore(
        initialSettings: const EqSettings(enabled: true),
      );
      final eq = EqController(engine: engine, store: eqStore);
      final applier = AudioSettingsApplier(
        engine: engine,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        eq.dispose();
        eqStore.dispose();
        settingsStore.dispose();
        await engine.dispose();
      });

      final result = await applier.disableAllProcessing(eq: eq);

      expect(result.isOk, isTrue);
      expect(
        engine.calls,
        [
          'setEqEnabled:false',
          'setReplayGainMode:off',
          'setReplayGainPreamp:0.0',
        ],
      );
      expect(eq.enabled, isFalse);
      expect(settingsStore.settings.replayGainMode, 'off');
      expect(settingsStore.settings.replayGainPreampDb, 0.0);
    });

    test('stops and returns Err when step 2 fails', () async {
      final engine = _RecordingFakeAudioEngine()..failReplayGainMode = true;
      await engine.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(
          replayGainMode: 'album',
          replayGainPreampDb: 4.0,
        ),
      );
      final eqStore = EqStore(
        initialSettings: const EqSettings(enabled: true),
      );
      final eq = EqController(engine: engine, store: eqStore);
      final applier = AudioSettingsApplier(
        engine: engine,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        eq.dispose();
        eqStore.dispose();
        settingsStore.dispose();
        await engine.dispose();
      });

      final result = await applier.disableAllProcessing(eq: eq);

      expect(result.isErr, isTrue);
      expect(
        engine.calls,
        [
          'setEqEnabled:false',
          'setReplayGainMode:off',
        ],
      );
      // Step 2 failed so settings for steps 2 & 3 remain unchanged.
      expect(settingsStore.settings.replayGainMode, 'album');
      expect(settingsStore.settings.replayGainPreampDb, 4.0);
    });
  });
}
