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

void main(List<String> args) {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await AppLogger.instance.init();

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

    final singleInstance = LocalSingleInstanceService();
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
      await singleInstance.dispose();
      await AppLogger.instance.flush();
      exit(0);
    }

    final launchArgs = LaunchArgs.parse(args);
    final result = await AppBootstrap.initialize(
      launchArgs: launchArgs,
      singleInstanceService: singleInstance,
    );
    switch (result) {
      case AppBootstrapAudioFailure(:final error, :final stackTrace):
        await singleInstance.dispose();
        runApp(AudioInitErrorApp(
          error: error.toString(),
          stackTrace: stackTrace.toString(),
        ));
      case AppBootstrapLibraryFailure(:final error, :final stackTrace):
        await singleInstance.dispose();
        runApp(LibraryInitErrorApp(
          error: error.toString(),
          stackTrace: stackTrace.toString(),
        ));
      case AppBootstrapSuccess(:final services):
        runApp(AestheticyApp.fromServices(services));
    }
  }, (error, stack) {
    AppLogger.instance.error(
      'Zone',
      'Unhandled zone error: $error',
      error,
      stack,
    );
  });
}
