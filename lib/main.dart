import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:aestheticy/app/aestheticy_app.dart';
import 'package:aestheticy/app/app_bootstrap.dart';
import 'package:aestheticy/app/flutter_error_handler.dart';
import 'package:aestheticy/app/init_error_apps.dart';
import 'package:aestheticy/app/launch_args.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/platform/local_single_instance_service.dart';
import 'package:aestheticy/platform/single_instance_service.dart';

export 'package:aestheticy/app/aestheticy_app.dart';
export 'package:aestheticy/app/init_error_apps.dart';

/// Testable application entry pipeline ensuring bootstrap never leaves a
/// windowless process holding `instance.lock`.
Future<void> runAestheticyEntry(
  List<String> args, {
  SingleInstanceService Function()? createSingleInstance,
  Future<AppBootstrapResult> Function({
    required LaunchArgs launchArgs,
    required SingleInstanceService singleInstanceService,
  })? bootstrap,
  void Function(Widget app)? appRunner,
  void Function(int code)? exitProcess,
  bool ensureBinding = true,
  bool initLogger = true,
}) async {
  final effectiveAppRunner = appRunner ?? runApp;
  final effectiveExit = exitProcess ?? exit;
  final effectiveBootstrap = bootstrap ??
      ({
        required LaunchArgs launchArgs,
        required SingleInstanceService singleInstanceService,
      }) =>
          AppBootstrap.initialize(
            launchArgs: launchArgs,
            singleInstanceService: singleInstanceService,
          );

  SingleInstanceService? activeSingleInstance;
  var reachedRunApp = false;

  Future<void> releaseLockSafely() async {
    final instance = activeSingleInstance;
    if (instance == null) return;
    try {
      await instance.dispose();
    } catch (e, st) {
      AppLogger.instance.error(
        'SingleInstance',
        'Failed releasing single-instance lock during startup error: $e',
        e,
        st,
      );
    }
  }

  Future<void> flushLogsSafely() async {
    try {
      await AppLogger.instance.flush();
    } catch (_) {
      // ignore-silent: flushing AppLogger on fatal startup cannot log recursively
    }
  }

  final done = Completer<void>();

  unawaited(runZonedGuarded(() async {
    try {
      if (ensureBinding) {
        WidgetsFlutterBinding.ensureInitialized();
      }
      if (initLogger) {
        await AppLogger.instance.init();
      }

      FlutterError.onError = handleFlutterError;

      PlatformDispatcher.instance.onError = (error, stack) {
        AppLogger.instance.error(
          'Platform',
          'PlatformDispatcher error: $error',
          error,
          stack,
        );
        return true;
      };

      final singleInstance =
          createSingleInstance?.call() ?? LocalSingleInstanceService();
      activeSingleInstance = singleInstance;

      SingleInstanceAcquireResult acquireResult;
      try {
        acquireResult = await singleInstance.acquireOrForward(args);
      } catch (error, stackTrace) {
        AppLogger.instance.error(
          'SingleInstance',
          'Unexpected single-instance failure; continuing standalone: $error',
          error,
          stackTrace,
        );
        acquireResult = const SingleInstanceStandalone();
      }
      if (acquireResult is SingleInstanceSecondaryForwarded ||
          acquireResult is SingleInstanceSecondaryFailed) {
        await releaseLockSafely();
        await flushLogsSafely();
        effectiveExit(0);
        return;
      }

      final launchArgs = LaunchArgs.parse(args);
      try {
        final result = await effectiveBootstrap(
          launchArgs: launchArgs,
          singleInstanceService: singleInstance,
        );
        switch (result) {
          case AppBootstrapAudioFailure(:final error, :final stackTrace):
            await releaseLockSafely();
            reachedRunApp = true;
            effectiveAppRunner(AudioInitErrorApp(
              error: error.toString(),
              stackTrace: stackTrace.toString(),
            ));
          case AppBootstrapLibraryFailure(:final error, :final stackTrace):
            await releaseLockSafely();
            reachedRunApp = true;
            effectiveAppRunner(LibraryInitErrorApp(
              error: error.toString(),
              stackTrace: stackTrace.toString(),
            ));
          case AppBootstrapSuccess(:final services):
            reachedRunApp = true;
            effectiveAppRunner(AestheticyApp.fromServices(services));
        }
      } catch (error, stackTrace) {
        AppLogger.instance.error(
          'Bootstrap',
          'Fatal unexpected startup error: $error',
          error,
          stackTrace,
        );
        await releaseLockSafely();
        await flushLogsSafely();
        reachedRunApp = true;
        effectiveAppRunner(StartupFatalErrorApp(
          error: error.toString(),
          stackTrace: stackTrace.toString(),
          onClose: () => effectiveExit(1),
        ));
      }
    } finally {
      if (!done.isCompleted) {
        done.complete();
      }
    }
  }, (error, stack) {
    AppLogger.instance.error(
      'Zone',
      'Unhandled zone error: $error',
      error,
      stack,
    );
    if (!reachedRunApp) {
      unawaited(() async {
        await releaseLockSafely();
        await flushLogsSafely();
        effectiveExit(1);
        if (!done.isCompleted) {
          done.complete();
        }
      }());
    }
  }));

  await done.future;
}

void main(List<String> args) {
  unawaited(runAestheticyEntry(args));
}
