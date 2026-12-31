import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/features/diagnostics/diagnostics_service.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';

void main() {
  test('DiagnosticsService builds expected sections and scrubs user paths outside app data dir', () async {
    final engine = FakeAudioEngine();
    await engine.init();
    final eqStore = EqStore(
      initialSettings: const EqSettings(enabled: true),
    );
    final eq = EqController(engine: engine, store: eqStore);

    addTearDown(() async {
      eq.dispose();
      eqStore.dispose();
      await engine.dispose();
    });

    final service = DiagnosticsService(
      osVersion: 'Windows 11 Test',
      dartVersion: '3.13.7 Test',
      schemaVersion: 7,
      logLinesLoader: ({int limit = 100}) async => [
        '2026-06-15T12:00:00Z [WARN] [Scanner] Failed reading C:\\Users\\Alice\\Music\\SecretAlbum\\track.flac',
        '2026-06-15T12:00:01Z [INFO] [Player] Opened file:///D:/PrivateLibrary/hidden.mp3',
        '2026-06-15T12:00:02Z [INFO] [Home] Greeting Alice',
      ],
    );

    final report = await service.buildReport(
      engine: engine,
      settings: const AppSettings(
        language: 'en',
        userName: 'Alice',
        glassQuality: GlassQuality.full,
        replayGainMode: 'track',
      ),
      effectiveGlassQuality: GlassQuality.light,
      eqController: eq,
      appVersionOverride: '0.9.0+1',
      trackCount: 120,
      albumCount: 12,
      artistCount: 6,
      folderCount: 2,
      playEventCount: 45,
      sessionRestoreSummary: 'restored 4 tracks',
    );

    expect(report, contains('=== Aestheticy Diagnostic Report ==='));
    expect(report, contains('App Version: 0.9.0+1'));
    expect(report, contains('OS Version: Windows 11 Test'));
    expect(report, contains('Dart Runtime: 3.13.7 Test'));
    expect(report, contains('Audio Engine: FakeAudioEngine'));
    expect(report, contains('EQ Enabled: true'));
    expect(report, contains('ReplayGain Mode: track'));
    expect(report, contains('Glass Quality: light'));
    expect(
      report,
      contains('Library Counts: 120 tracks, 12 albums, 6 artists, 2 folders'),
    );
    expect(report, contains('Schema Version: 7'));
    expect(report, contains('Play Events Count: 45'));
    expect(report, contains('Session Restore: restored 4 tracks'));
    expect(report, contains('=== Recent Logs (Last 100 lines) ==='));

    // Privacy assertions: user name & directories outside app data dir must be absent.
    expect(report, isNot(contains('Alice')));
    expect(report, isNot(contains('SecretAlbum')));
    expect(report, isNot(contains('PrivateLibrary')));
    expect(report, isNot(contains(r'C:\Users\')));
    expect(report, isNot(contains('file:///D:/')));
  });
}
