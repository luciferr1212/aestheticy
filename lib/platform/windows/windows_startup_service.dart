import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../diagnostics/app_logger.dart';
import '../startup_service.dart';

/// Injectable process execution callback (defaults to [Process.run]).
typedef ProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// Windows implementation of [StartupService] managing the per-user Run key
/// via `reg.exe` (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`).
class WindowsStartupService implements StartupService {
  /// Per-user Windows Run registry key.
  static const String runKeyPath =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';

  /// Registry value name under [runKeyPath].
  static const String valueName = 'Aestheticy';

  final ProcessRunner _processRunner;
  final String Function() _executablePathProvider;
  final bool _isDebugMode;
  final bool _isWindows;
  final AppLogger _logger;

  /// Creates a [WindowsStartupService] with optional test injections.
  WindowsStartupService({
    ProcessRunner? processRunner,
    String Function()? executablePathProvider,
    bool? isDebugMode,
    bool? isWindowsOverride,
    AppLogger? logger,
  })  : _processRunner = processRunner ?? _defaultProcessRunner,
        _executablePathProvider =
            executablePathProvider ?? (() => Platform.resolvedExecutable),
        _isDebugMode = isDebugMode ?? kDebugMode,
        _isWindows = isWindowsOverride ?? Platform.isWindows,
        _logger = logger ?? AppLogger.instance;

  static Future<ProcessResult> _defaultProcessRunner(
    String executable,
    List<String> arguments,
  ) =>
      Process.run(executable, arguments);

  @override
  bool get isSupported => _isWindows && !_isDebugMode;

  @override
  bool get isBlockedInDebugMode => _isWindows && _isDebugMode;

  /// Builds the `reg.exe` arguments to query the startup registry value.
  static List<String> buildQueryArgs() => const [
        'query',
        runKeyPath,
        '/v',
        valueName,
      ];

  /// Builds the `reg.exe` arguments to register `"<exePath>" --minimized`.
  static List<String> buildAddArgs(String executablePath) => [
        'add',
        runKeyPath,
        '/v',
        valueName,
        '/t',
        'REG_SZ',
        '/d',
        '"$executablePath" --minimized',
        '/f',
      ];

  /// Builds the `reg.exe` arguments to remove the startup registry value.
  static List<String> buildDeleteArgs() => const [
        'delete',
        runKeyPath,
        '/v',
        valueName,
        '/f',
      ];

  @override
  Future<bool> isEnabled() async {
    if (!_isWindows) return false;
    try {
      final result = await _processRunner('reg.exe', buildQueryArgs());
      return result.exitCode == 0;
    } catch (e, st) {
      _logger.warn(
        'Startup',
        'Failed querying Windows startup registry key (${e.runtimeType})',
        e,
        st,
      );
      return false;
    }
  }

  @override
  Future<bool> setEnabled(bool enabled) async {
    if (!_isWindows || _isDebugMode) {
      return false;
    }
    try {
      final args = enabled
          ? buildAddArgs(_executablePathProvider())
          : buildDeleteArgs();
      final result = await _processRunner('reg.exe', args);
      if (result.exitCode != 0) {
        _logger.warn(
          'Startup',
          'reg.exe exited with code ${result.exitCode} while updating startup setting',
        );
        return false;
      }
      return true;
    } catch (e, st) {
      _logger.warn(
        'Startup',
        'Failed updating Windows startup registry key (${e.runtimeType})',
        e,
        st,
      );
      return false;
    }
  }
}
