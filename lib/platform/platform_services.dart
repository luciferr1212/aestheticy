import 'dart:io';

import '../features/update/update_install_launcher.dart';
import 'file_association_service.dart';
import 'file_drop_service.dart';
import 'media_session_service.dart';
import 'noop_platform_services.dart';
import 'power_status_service.dart';
import 'sleep_inhibitor.dart';
import 'startup_service.dart';
import 'tray_service.dart';
import 'url_opener.dart';
import 'window_service.dart';
import 'windows/folder_opener.dart';
import 'windows/smtc_media_session.dart';
import 'windows/win32_power_status_service.dart';
import 'windows/win32_sleep_inhibitor.dart';
import 'windows/windows_file_association_service.dart';
import 'windows/windows_file_drop_service.dart';
import 'windows/windows_startup_service.dart';
import 'windows/windows_tray_service.dart';
import 'windows/windows_update_install_launcher.dart';
import 'windows/windows_url_opener.dart';
import 'windows/windows_window_service.dart';

/// Platform-specific service bundle selected by host OS (`Platform.isWindows`),
/// with safe no-op fallbacks for non-Windows hosts (e.g. macOS/Linux CI).
class PlatformServices {
  final MediaSessionService mediaSession;
  final SleepInhibitor sleepInhibitor;
  final TrayService tray;
  final WindowService window;
  final FileAssociationService fileAssociation;
  final StartupService startup;
  final FileDropService fileDrop;
  final PowerStatusService powerStatus;
  final Future<void> Function(String path) openFolder;
  final UrlOpener urlOpener;
  final UpdateInstallLauncher updateInstallLauncher;

  const PlatformServices({
    required this.mediaSession,
    required this.sleepInhibitor,
    required this.tray,
    required this.window,
    required this.fileAssociation,
    required this.startup,
    required this.fileDrop,
    required this.powerStatus,
    required this.openFolder,
    this.urlOpener = const NoopUrlOpener(),
    this.updateInstallLauncher = const NoopUpdateInstallLauncher(),
  });

  /// Creates the platform service implementations for the current OS, or
  /// for the explicit [isWindowsOverride] in tests.
  factory PlatformServices.create({bool? isWindowsOverride}) {
    final useWindows = isWindowsOverride ?? Platform.isWindows;
    if (useWindows) {
      return PlatformServices(
        mediaSession: SmtcMediaSession(),
        sleepInhibitor: Win32SleepInhibitor(),
        tray: WindowsTrayService(),
        window: WindowsWindowService(),
        fileAssociation: WindowsFileAssociationService(),
        startup: WindowsStartupService(),
        fileDrop: WindowsFileDropService(),
        powerStatus: Win32PowerStatusService(),
        openFolder: openFolderInExplorer,
        urlOpener: const WindowsUrlOpener(),
        updateInstallLauncher: const WindowsUpdateInstallLauncher(),
      );
    }
    return PlatformServices(
      mediaSession: NoopMediaSessionService(),
      sleepInhibitor: NoopSleepInhibitor(),
      tray: NoopTrayService(),
      window: NoopWindowService(),
      fileAssociation: NoopFileAssociationService(),
      startup: NoopStartupService(),
      fileDrop: NoopFileDropService(),
      powerStatus: NoopPowerStatusService(),
      openFolder: (_) async {},
      urlOpener: const NoopUrlOpener(),
      updateInstallLauncher: const NoopUpdateInstallLauncher(),
    );
  }

  /// Creates a standalone [WindowService] for the current OS (or no-op fallback).
  static WindowService createWindowService({bool? isWindowsOverride}) {
    final useWindows = isWindowsOverride ?? Platform.isWindows;
    return useWindows ? WindowsWindowService() : NoopWindowService();
  }
}
