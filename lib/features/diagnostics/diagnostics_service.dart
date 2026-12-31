/// UI-agnostic builder for privacy-scrubbed diagnostic reports.
library;

import 'dart:io';

import '../../audio/audio_engine.dart';
import '../../audio/audio_models.dart';
import '../../diagnostics/app_logger.dart';
import '../../diagnostics/diagnostic_report.dart';
import '../../library/migrations.dart';
import '../../ui/audio_panels/eq_controller.dart';
import '../../ui/glass/glass_quality.dart';
import '../../ui/settings/app_settings.dart';
import '../update/app_version_value.dart';
import '../update/update_service.dart';

/// Loads recent log lines for inclusion in a diagnostic report.
typedef DiagnosticLogLinesLoader = Future<List<String>> Function({int limit});

/// Assembles privacy-scrubbed diagnostic report text without touching
/// `Clipboard` or `BuildContext`.
class DiagnosticsService {
  /// Application name header written into reports.
  final String appName;

  /// Optional OS version override for deterministic tests.
  final String? osVersion;

  /// Optional Dart runtime version override for deterministic tests.
  final String? dartVersion;

  /// Library schema version reported in diagnostics.
  final int schemaVersion;

  final DiagnosticLogLinesLoader _logLinesLoader;

  /// Creates a [DiagnosticsService].
  DiagnosticsService({
    this.appName = 'Aestheticy',
    this.osVersion,
    this.dartVersion,
    this.schemaVersion = kLibrarySchemaVersion,
    DiagnosticLogLinesLoader? logLinesLoader,
  }) : _logLinesLoader = logLinesLoader ?? AppLogger.instance.readRecentLines;

  /// Builds and returns the privacy-scrubbed diagnostic report string.
  Future<String> buildReport({
    required AudioEngine engine,
    required AppSettings settings,
    required GlassQuality effectiveGlassQuality,
    EqController? eqController,
    UpdateService? updateService,
    String? appVersionOverride,
    required int trackCount,
    required int albumCount,
    required int artistCount,
    required int folderCount,
    required int playEventCount,
    String? sessionRestoreSummary,
    int logLimit = 100,
  }) async {
    final logLines = await _logLinesLoader(limit: logLimit);
    final activeDevice = engine.devices.firstWhere(
      (d) => d.id == settings.outputDeviceId,
      orElse: () => AudioDevice.auto,
    );
    final String appVersionText;
    if (appVersionOverride != null && appVersionOverride.isNotEmpty) {
      appVersionText = appVersionOverride;
    } else if (updateService != null) {
      appVersionText = (await updateService.ensureVersionLoaded()).fullVersion;
    } else {
      appVersionText = kAppVersionFallback;
    }

    return buildDiagnosticReport(
      appName: appName,
      appVersion: appVersionText,
      osVersion: osVersion ?? Platform.operatingSystemVersion,
      dartVersion: dartVersion ?? Platform.version,
      engineName: engine.runtimeType.toString(),
      capabilities: engine.capabilities,
      outputDeviceName: activeDevice.name,
      exclusiveMode: settings.exclusiveMode,
      eqEnabled: eqController?.enabled ?? engine.isEqEnabled,
      replayGainMode: switch (settings.replayGainMode) {
        'track' => ReplayGainMode.track,
        'album' => ReplayGainMode.album,
        _ => ReplayGainMode.off,
      },
      glassQuality: effectiveGlassQuality,
      language: settings.language,
      textScale: settings.textScale,
      trackCount: trackCount,
      albumCount: albumCount,
      artistCount: artistCount,
      folderCount: folderCount,
      schemaVersion: schemaVersion,
      resumeSession: settings.resumeSession,
      sessionRestoreSummary: sessionRestoreSummary,
      playEventsCount: playEventCount,
      mediaSessionStatus: settings.mediaControls ? 'active' : 'disabled',
      trayEnabled: settings.closeBehavior == 'tray',
      sleepPreventionEnabled: settings.preventSleepWhilePlaying,
      closeBehavior: settings.closeBehavior,
      lyricsSource: settings.lyricsSource,
      miniPlayerShape: settings.miniPlayerShape,
      miniPlayerPosition: settings.miniPlayerPosition,
      logLines: logLines,
      userNameToScrub: settings.userName,
    );
  }
}
