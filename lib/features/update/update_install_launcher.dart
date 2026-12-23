/// Abstract detached installer launcher contract for verified update packages.
library;

import 'dart:io';

/// Exact Inno Setup silent upgrade arguments passed when launching a verified
/// installer after clean application shutdown.
const List<String> kUpdateInstallerArguments = <String>[
  '/SILENT',
  '/SUPPRESSMSGBOXES',
  '/NORESTART',
  '/CLOSEAPPLICATIONS',
  '/RELAUNCH=1',
];

/// Launches a SHA-256-verified installer executable detached from the app process.
abstract class UpdateInstallLauncher {
  /// Starts [installerFile] detached with exact [arguments].
  Future<void> launchDetached(File installerFile, List<String> arguments);
}

/// Non-Windows fallback that refuses to execute Windows installers.
class NoopUpdateInstallLauncher implements UpdateInstallLauncher {
  /// Creates a [NoopUpdateInstallLauncher].
  const NoopUpdateInstallLauncher();

  @override
  Future<void> launchDetached(File installerFile, List<String> arguments) {
    throw UnsupportedError('Update installer launch is only supported on Windows');
  }
}
