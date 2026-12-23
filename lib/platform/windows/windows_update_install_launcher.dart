/// Windows detached process launcher for SHA-256-verified update installers.
library;

import 'dart:io';

import '../../features/update/update_install_launcher.dart';

/// Launches a verified Windows `.exe` installer via `Process.start(..., detached)`.
class WindowsUpdateInstallLauncher implements UpdateInstallLauncher {
  /// Creates a [WindowsUpdateInstallLauncher].
  const WindowsUpdateInstallLauncher();

  @override
  Future<void> launchDetached(File installerFile, List<String> arguments) async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Installer launch is only supported on Windows');
    }
    if (!installerFile.path.toLowerCase().endsWith('.exe')) {
      throw ArgumentError('Installer file must have .exe extension');
    }
    if (!installerFile.existsSync()) {
      throw FileSystemException(
        'Verified installer file does not exist',
        installerFile.path,
      );
    }
    await Process.start(
      installerFile.path,
      arguments,
      mode: ProcessStartMode.detached,
    );
  }
}
