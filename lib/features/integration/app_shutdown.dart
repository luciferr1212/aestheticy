import 'dart:async';

import '../../audio/audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/folder_availability_service.dart';
import '../../library/folder_watcher_service.dart';
import '../../library/library_repository.dart';
import '../../platform/file_drop_service.dart';
import '../../platform/media_session_service.dart';
import '../../platform/single_instance_service.dart';
import '../../platform/sleep_inhibitor.dart';
import '../../platform/tray_service.dart';
import '../../platform/window_service.dart';
import '../../ui/settings/settings_store.dart';
import '../history/play_recorder.dart';
import '../session/session_saver.dart';
import 'battery_effects_controller.dart';

/// Centralized, ordered, and idempotent shutdown coordinator for Aestheticy.
///
/// Ensures all volatile state (playback session, play history, settings,
/// audio engine, SQLite connections, single-instance lock, and logs) is
/// flushed and released in strict order before terminating the process.
class AppShutdownCoordinator {
  final SessionSaver? sessionSaver;
  final PlayRecorder? playRecorder;
  final SettingsStore? settingsStore;
  final PlaybackController? playbackController;
  final AudioEngine? audioEngine;
  final LibraryRepository? repository;
  final AppLogger logger;
  final MediaSessionService? mediaSessionService;
  final SleepInhibitor? sleepInhibitor;
  final TrayService? trayService;
  final WindowService? windowService;
  final SingleInstanceService? singleInstanceService;
  final LibraryFolderWatcher? folderWatcher;
  final FolderAvailabilityService? folderAvailabilityService;
  final FileDropService? fileDropService;
  final BatteryEffectsController? batteryEffectsController;
  final Duration stepTimeout;

  Future<void>? _shutdownFuture;
  bool _hasShutdown = false;

  /// Creates an [AppShutdownCoordinator].
  AppShutdownCoordinator({
    this.sessionSaver,
    this.playRecorder,
    this.settingsStore,
    this.playbackController,
    this.audioEngine,
    this.repository,
    AppLogger? logger,
    this.mediaSessionService,
    this.sleepInhibitor,
    this.trayService,
    this.windowService,
    this.singleInstanceService,
    this.folderWatcher,
    this.folderAvailabilityService,
    this.fileDropService,
    this.batteryEffectsController,
    this.stepTimeout = const Duration(milliseconds: 1500),
  }) : logger = logger ?? AppLogger.instance;

  /// Whether shutdown has completed.
  bool get hasShutdown => _hasShutdown;

  /// Executes an ordered, failure-tolerant, idempotent application shutdown.
  Future<void> shutdown() {
    if (_hasShutdown) return Future<void>.value();
    final inFlight = _shutdownFuture;
    if (inFlight != null) return inFlight;

    final future = _performShutdown();
    _shutdownFuture = future;
    return future;
  }

  Future<void> _performShutdown() async {
    final totalSw = Stopwatch()..start();

    // Phase 1: Independent auxiliary cleanup in parallel (bounded timeout each).
    final parallelSw = Stopwatch()..start();
    await Future.wait([
      _runStep('Settings flush', () async {
        if (settingsStore != null) {
          await settingsStore!.flush();
        }
      }),
      _runStep('Media session disable', () async {
        if (mediaSessionService != null) {
          await mediaSessionService!.disable();
        }
      }),
      _runStep('Sleep inhibitor release', () async {
        sleepInhibitor?.release();
      }),
      _runStep('Tray hide', () async {
        if (trayService != null) {
          await trayService!.hide();
        }
      }),
      _runStep('Full screen exit', () async {
        if (windowService != null) {
          await windowService!.setFullScreen(false);
        }
      }),
      _runStep('Folder watch & availability cleanup', () async {
        folderWatcher?.dispose();
        folderAvailabilityService?.dispose();
      }),
      _runStep('File drop & battery cleanup', () async {
        batteryEffectsController?.dispose();
        if (fileDropService != null) {
          await fileDropService!.dispose();
        }
      }),
    ]);
    parallelSw.stop();
    logger.info(
      'Shutdown',
      'Auxiliary cleanup finished in ${parallelSw.elapsedMilliseconds}ms',
    );

    // Phase 2: Strict ordered final teardown steps.
    // 1. Stop playback / dispose controller
    await _runStep('Stop playback & dispose controller', () async {
      if (playbackController != null) {
        try {
          await playbackController!.pause();
        } catch (e, st) {
          logger.warning(
            'Shutdown',
            'Playback pause before controller dispose failed: $e',
            e,
            st,
          );
        }
        await playbackController!.dispose();
      }
    });

    // 2. Await PlayRecorder final flush
    await _runStep('Step 2 (play recorder)', () async {
      if (playRecorder != null) {
        await playRecorder!.dispose();
      }
    });

    // 3. SessionSaver final save
    await _runStep('SessionSaver final save (session snapshot)', () async {
      if (sessionSaver != null) {
        sessionSaver!.saveSnapshotSync();
        await sessionSaver!.dispose();
      }
    });

    // 4. Dispose audio engine
    await _runStep('AudioEngine dispose', () async {
      if (audioEngine != null) {
        await audioEngine!.dispose();
      }
    });

    // 5. Close library & userdata SQLite connections (WAL checkpoint + close)
    await _runStep('Repository close', () async {
      if (repository != null) {
        await repository!.close();
      }
    });

    // 6. Release single-instance lock & socket
    await _runStep('Single-instance release', () async {
      if (singleInstanceService != null) {
        await singleInstanceService!.dispose();
      }
    });

    totalSw.stop();
    logger.info(
      'Shutdown',
      'Total shutdown finished in ${totalSw.elapsedMilliseconds}ms',
    );

    // 7. Flush logs LAST
    try {
      await logger.flush().timeout(stepTimeout);
    } catch (_) {
      // ignore-silent: flushing AppLogger during shutdown cannot log recursively
    }

    _hasShutdown = true;
    _shutdownFuture = null;
  }

  Future<void> _runStep(String name, FutureOr<void> Function() action) async {
    final sw = Stopwatch()..start();
    try {
      await Future<void>.sync(action).timeout(stepTimeout);
      sw.stop();
      logger.info('Shutdown', '$name finished in ${sw.elapsedMilliseconds}ms');
    } on TimeoutException {
      sw.stop();
      logger.warning(
        'Shutdown',
        '$name timed out after ${stepTimeout.inMilliseconds}ms (took ${sw.elapsedMilliseconds}ms)',
      );
    } catch (e, st) {
      sw.stop();
      logger.error(
        'Shutdown',
        '$name failed after ${sw.elapsedMilliseconds}ms: $e',
        e,
        st,
      );
    }
  }
}
