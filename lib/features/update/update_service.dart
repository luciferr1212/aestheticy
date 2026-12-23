/// Stateful update orchestrator: signed manifest check, SHA-256-verified
/// download, portable fallback, and opt-in shutdown -> detached install -> exit.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../diagnostics/app_logger.dart';
import '../../platform/url_opener.dart';
import '../../ui/settings/settings_store.dart';
import '../integration/app_shutdown.dart';
import 'app_version.dart';
import 'update_config.dart';
import 'update_install_launcher.dart';
import 'update_manifest.dart';
import 'update_transport.dart';
import 'update_verifier.dart';

/// Resolver returning the path to the currently running executable.
typedef ExecutablePathResolver = String Function();

/// Delay callback used by [UpdateService.maybeAutoCheck] for deterministic tests.
typedef UpdateDelayCallback = Future<void> Function(Duration duration);

/// Process exit callback injected for deterministic testing.
typedef UpdateExitCallback = void Function(int exitCode);

/// Machine-readable error categories mapped to localized [AppStrings] keys in UI.
enum UpdateErrorCode {
  networkError,
  verificationFailed,
  downloadFailed,
  hashMismatch,
  notInstalledBuild,
  installLaunchFailed,
  openPageFailed,
}

/// Sealed state machine exposed by [UpdateService].
sealed class UpdateState {
  const UpdateState();
}

/// Feature disabled because owner or public key is still unconfigured (`REPLACE_ME`).
final class UpdateStateNotConfigured extends UpdateState {
  const UpdateStateNotConfigured();
}

/// Configured and idle (no check currently running, no pending update).
final class UpdateStateIdle extends UpdateState {
  const UpdateStateIdle();
}

/// Fetching and verifying `latest.json` + `latest.json.sig`.
final class UpdateStateChecking extends UpdateState {
  /// Whether this check was triggered manually by the user.
  final bool isManual;

  const UpdateStateChecking({required this.isManual});
}

/// Running version is already up to date (or manifest schema unsupported).
final class UpdateStateUpToDate extends UpdateState {
  /// Timestamp of the completed check.
  final DateTime checkedAt;

  const UpdateStateUpToDate({required this.checkedAt});
}

/// A signed, strictly newer release is available.
final class UpdateStateAvailable extends UpdateState {
  /// Verified release manifest.
  final UpdateManifest manifest;

  /// Whether this state originated from a background auto-check.
  final bool fromAutoCheck;

  /// Whether the user dismissed the non-intrusive shell notice.
  final bool noticeDismissed;

  const UpdateStateAvailable({
    required this.manifest,
    this.fromAutoCheck = false,
    this.noticeDismissed = false,
  });

  UpdateStateAvailable copyWith({
    bool? fromAutoCheck,
    bool? noticeDismissed,
  }) {
    return UpdateStateAvailable(
      manifest: manifest,
      fromAutoCheck: fromAutoCheck ?? this.fromAutoCheck,
      noticeDismissed: noticeDismissed ?? this.noticeDismissed,
    );
  }
}

/// User-initiated installer download is in progress.
final class UpdateStateDownloading extends UpdateState {
  /// Verified release manifest being downloaded.
  final UpdateManifest manifest;

  /// Bytes written so far.
  final int receivedBytes;

  /// Total expected bytes (from manifest).
  final int? totalBytes;

  const UpdateStateDownloading({
    required this.manifest,
    required this.receivedBytes,
    required this.totalBytes,
  });

  /// Normalized progress in `0.0..1.0`, or `null` when total is unknown.
  double? get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    final ratio = receivedBytes / total;
    if (ratio < 0.0) return 0.0;
    if (ratio > 1.0) return 1.0;
    return ratio;
  }
}

/// Installer downloaded and verified (exact size + SHA-256) inside `updates/`.
final class UpdateStateReadyToInstall extends UpdateState {
  /// Verified release manifest.
  final UpdateManifest manifest;

  /// Verified installer file inside the app-support `updates/` directory.
  final File installerFile;

  const UpdateStateReadyToInstall({
    required this.manifest,
    required this.installerFile,
  });
}

/// Shutting down Aestheticy cleanly and launching the verified installer.
final class UpdateStateInstalling extends UpdateState {
  /// Verified release manifest being installed.
  final UpdateManifest manifest;

  const UpdateStateInstalling({required this.manifest});
}

/// Visible error state for manual check, download, verification, or install.
final class UpdateStateError extends UpdateState {
  /// Machine-readable error code for localized presentation.
  final UpdateErrorCode code;

  /// Optional manifest context preserved so the user can retry or view notes.
  final UpdateManifest? manifest;

  /// True when [AppShutdownCoordinator.shutdown] already ran before launcher
  /// start failed, meaning the user must restart Aestheticy manually.
  final bool fatalRestartRequired;

  const UpdateStateError({
    required this.code,
    this.manifest,
    this.fatalRestartRequired = false,
  });
}

/// Coordinates signed manifest checks, verified installer downloads, and
/// opt-in detached installation for Aestheticy.
class UpdateService extends ChangeNotifier {
  static const Duration autoCheckThrottle = Duration(hours: 24);
  static const Duration defaultAutoCheckDelay = Duration(seconds: 20);

  final UpdateConfig config;
  final SettingsStore settingsStore;
  final AppVersionProvider versionProvider;
  final UpdateTransport transport;
  final UpdateVerifier verifier;
  final AppShutdownCoordinator shutdownCoordinator;
  final UpdateInstallLauncher installLauncher;
  final UrlOpener urlOpener;
  final DateTime Function() _clock;
  final ExecutablePathResolver _executablePathResolver;
  final Future<Directory> Function() _updatesDirProvider;
  final Duration autoCheckDelay;
  final UpdateDelayCallback _delay;
  final UpdateExitCallback _exitProcess;

  UpdateState _state;
  UpdateCancelToken? _activeDownloadCancel;
  Future<void>? _autoCheckFuture;
  bool _autoCheckTriggered = false;
  bool _disposed = false;
  AppVersion _currentVersion;

  /// Creates an [UpdateService].
  UpdateService({
    required this.settingsStore,
    required this.versionProvider,
    required this.transport,
    required this.shutdownCoordinator,
    required this.installLauncher,
    required this.urlOpener,
    this.config = UpdateConfig.production,
    UpdateVerifier? verifier,
    DateTime Function()? clock,
    ExecutablePathResolver? executablePathResolver,
    Future<Directory> Function()? updatesDirProvider,
    this.autoCheckDelay = defaultAutoCheckDelay,
    UpdateDelayCallback? delay,
    UpdateExitCallback? exitProcess,
  })  : verifier = verifier ?? UpdateVerifier(),
        _clock = clock ?? DateTime.now,
        _executablePathResolver =
            executablePathResolver ?? _defaultExecutablePath,
        _updatesDirProvider = updatesDirProvider ?? _defaultUpdatesDir,
        _delay = delay ?? Future<void>.delayed,
        _exitProcess = exitProcess ?? exit,
        _currentVersion = versionProvider.cachedVersion,
        _state = config.isConfigured
            ? const UpdateStateIdle()
            : const UpdateStateNotConfigured();

  static String _defaultExecutablePath() => Platform.resolvedExecutable;

  static Future<Directory> _defaultUpdatesDir() async {
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'Aestheticy', 'updates'));
  }

  /// Current update workflow state.
  UpdateState get state => _state;

  /// Running application version (updated on first async check/init).
  AppVersion get currentVersion => _currentVersion;

  /// Whether update checks are configured (owner + public key present).
  bool get isConfigured => config.isConfigured;

  /// Whether this running instance was installed via the Windows Inno Setup
  /// installer (`unins000.exe` exists next to the running executable).
  ///
  /// Portable and local development builds return `false` and use the
  /// "Open download page" path instead of in-place installation.
  bool get isInstalledBuild {
    try {
      final exePath = _executablePathResolver();
      if (exePath.trim().isEmpty) return false;
      final uninstaller = File(p.join(p.dirname(exePath), 'unins000.exe'));
      return uninstaller.existsSync();
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Failed determining whether running build is installed',
        e,
        st,
      );
      return false;
    }
  }

  /// Whether the non-intrusive shell update banner should be displayed.
  bool get shouldShowUpdateNotice {
    final current = _state;
    return current is UpdateStateAvailable &&
        current.fromAutoCheck &&
        !current.noticeDismissed;
  }

  /// Loads the running [AppVersion] from [versionProvider] once so UI and
  /// diagnostics can display it synchronously.
  Future<AppVersion> ensureVersionLoaded() async {
    try {
      final resolved = await versionProvider.getCurrentVersion();
      if (!_disposed && resolved != _currentVersion) {
        _currentVersion = resolved;
        notifyListeners();
      }
      return resolved;
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Failed loading running application version',
        e,
        st,
      );
      return _currentVersion;
    }
  }

  /// Schedules a non-blocking, silent background update check after
  /// [_autoCheckDelay] (default ~20 s).
  ///
  /// Never blocks startup and never throws. Performs zero network calls while
  /// [isConfigured] is `false`, when `updateAutoCheckEnabled` is `false`, or
  /// within 24 hours of `updateLastCheckMs`. Also removes leftover files inside
  /// `updates/` after the startup delay.
  Future<void> maybeAutoCheck() {
    if (_disposed || _autoCheckTriggered) {
      return _autoCheckFuture ?? Future<void>.value();
    }
    if (!config.isConfigured) {
      _setState(const UpdateStateNotConfigured());
      return Future<void>.value();
    }
    _autoCheckTriggered = true;
    final future = _runAutoCheckAfterDelay();
    _autoCheckFuture = future;
    return future;
  }

  Future<void> _runAutoCheckAfterDelay() async {
    try {
      if (autoCheckDelay > Duration.zero) {
        await _delay(autoCheckDelay);
      }
      if (_disposed) return;

      await ensureVersionLoaded();
      if (_disposed) return;

      // Clean leftover installer artifacts strictly inside updatesDir unless
      // the user has already started a manual download/install.
      if (_state is! UpdateStateDownloading &&
          _state is! UpdateStateReadyToInstall &&
          _state is! UpdateStateInstalling) {
        await _cleanupLeftoverUpdateFiles();
      }
      if (_disposed) return;

      if (!settingsStore.settings.updateAutoCheckEnabled) return;
      if (_state is UpdateStateChecking ||
          _state is UpdateStateDownloading ||
          _state is UpdateStateReadyToInstall ||
          _state is UpdateStateInstalling) {
        return;
      }

      final nowMs = _clock().toUtc().millisecondsSinceEpoch;
      final lastMs = settingsStore.settings.updateLastCheckMs;
      if (lastMs > 0 && nowMs - lastMs <= autoCheckThrottle.inMilliseconds) {
        return;
      }

      await _performCheck(isManual: false);
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Background auto-check failed unexpectedly',
        e,
        st,
      );
      if (!_disposed && _state is UpdateStateChecking) {
        _setState(const UpdateStateIdle());
      }
    }
  }

  /// Manually checks GitHub Releases for a signed update manifest.
  ///
  /// Surfaces localized errors via [UpdateStateError] on failure.
  Future<void> checkNow() async {
    if (_disposed) return;
    if (!config.isConfigured) {
      _setState(const UpdateStateNotConfigured());
      return;
    }
    if (_state is UpdateStateChecking ||
        _state is UpdateStateDownloading ||
        _state is UpdateStateInstalling) {
      return;
    }
    await ensureVersionLoaded();
    if (_disposed) return;
    await _performCheck(isManual: true);
  }

  Future<void> _performCheck({required bool isManual}) async {
    _setState(UpdateStateChecking(isManual: isManual));

    try {
      final manifestBytes = await transport.getBytes(
        config.manifestUri,
        maxBytes: kUpdateMaxManifestBytes,
      );
      if (_disposed) return;

      final sigBytes = await transport.getBytes(
        config.signatureUri,
        maxBytes: kUpdateMaxSignatureBytes,
      );
      if (_disposed) return;

      final String sigText;
      try {
        sigText = utf8.decode(sigBytes, allowMalformed: false);
      } on FormatException catch (e, st) {
        AppLogger.instance.warn(
          'Update',
          'Update signature file is not valid UTF-8',
          e,
          st,
        );
        _handleCheckFailure(
          isManual: isManual,
          code: UpdateErrorCode.verificationFailed,
        );
        return;
      }

      final verified = await verifier.verifyAndParse(
        manifestBytes: manifestBytes,
        signatureBase64: sigText,
        config: config,
        maxManifestBytes: kUpdateMaxManifestBytes,
        onError: (msg, [err, st]) =>
            AppLogger.instance.warn('Update', msg, err, st),
      );
      if (_disposed) return;

      switch (verified) {
        case VerifiedManifestFailed(:final kind, :final reason):
          AppLogger.instance.warn(
            'Update',
            'Manifest verification/validation failed (${kind.name}): $reason',
          );
          _handleCheckFailure(
            isManual: isManual,
            code: UpdateErrorCode.verificationFailed,
          );
          return;

        case VerifiedManifestUnsupportedSchema(:final schema):
          AppLogger.instance.info(
            'Update',
            'Ignoring unsupported update manifest schema v$schema; treating as up to date',
          );
          _recordSuccessfulCheckTimestamp();
          _setState(
            isManual
                ? UpdateStateUpToDate(checkedAt: _clock())
                : const UpdateStateIdle(),
          );
          return;

        case VerifiedManifestOk(:final manifest):
          _recordSuccessfulCheckTimestamp();
          if (!manifest.isNewerThan(_currentVersion)) {
            AppLogger.instance.info(
              'Update',
              'Running version ${_currentVersion.fullVersion} is up to date '
                  '(latest ${manifest.appVersion.fullVersion})',
            );
            _setState(
              isManual
                  ? UpdateStateUpToDate(checkedAt: _clock())
                  : const UpdateStateIdle(),
            );
            return;
          }

          final skipped = settingsStore.settings.updateSkippedVersion.trim();
          if (!isManual &&
              skipped.isNotEmpty &&
              (skipped == manifest.appVersion.fullVersion ||
                  skipped == manifest.version)) {
            AppLogger.instance.info(
              'Update',
              'Skipping auto-check notice for user-skipped version '
                  '${manifest.appVersion.fullVersion}',
            );
            _setState(const UpdateStateIdle());
            return;
          }

          AppLogger.instance.info(
            'Update',
            'Signed update available: ${manifest.appVersion.fullVersion}',
          );
          _setState(
            UpdateStateAvailable(
              manifest: manifest,
              fromAutoCheck: !isManual,
              noticeDismissed: false,
            ),
          );
      }
    } on UpdateTransportException catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Update check transport error (${e.code.name}): ${e.message}',
        e,
        st,
      );
      _handleCheckFailure(
        isManual: isManual,
        code: UpdateErrorCode.networkError,
      );
    } catch (e, st) {
      AppLogger.instance.error(
        'Update',
        'Unexpected error during update check',
        e,
        st,
      );
      _handleCheckFailure(
        isManual: isManual,
        code: UpdateErrorCode.networkError,
      );
    }
  }

  void _handleCheckFailure({
    required bool isManual,
    required UpdateErrorCode code,
  }) {
    if (_disposed) return;
    if (isManual) {
      _setState(UpdateStateError(code: code));
    } else {
      // Auto-check failures stay silent in UI (logged above).
      _setState(const UpdateStateIdle());
    }
  }

  void _recordSuccessfulCheckTimestamp() {
    try {
      final nowMs = _clock().toUtc().millisecondsSinceEpoch;
      settingsStore.update((s) => s.copyWith(updateLastCheckMs: nowMs));
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Failed recording updateLastCheckMs in settings',
        e,
        st,
      );
    }
  }

  /// Downloads the verified manifest's installer into `<support>/updates/` and
  /// checks exact byte length AND SHA-256 before moving to [UpdateStateReadyToInstall].
  Future<void> downloadAndVerify() async {
    if (_disposed || !config.isConfigured) return;

    final UpdateManifest? manifest = switch (_state) {
      UpdateStateAvailable(:final manifest) => manifest,
      UpdateStateError(:final manifest, :final fatalRestartRequired)
          when !fatalRestartRequired =>
        manifest,
      _ => null,
    };
    if (manifest == null) return;

    if (!isInstalledBuild) {
      AppLogger.instance.warn(
        'Update',
        'Refusing in-app installer download on portable/dev build',
      );
      _setState(
        UpdateStateError(
          code: UpdateErrorCode.notInstalledBuild,
          manifest: manifest,
        ),
      );
      return;
    }

    final cancelToken = UpdateCancelToken();
    _activeDownloadCancel = cancelToken;
    _setState(
      UpdateStateDownloading(
        manifest: manifest,
        receivedBytes: 0,
        totalBytes: manifest.installer.size,
      ),
    );

    File? targetFile;
    try {
      final updatesDir = await _updatesDirProvider();
      if (_disposed) return;
      if (!updatesDir.existsSync()) {
        await updatesDir.create(recursive: true);
      }

      final safeFileName =
          'Aestheticy-Setup-${manifest.version}-b${manifest.build}.exe';
      targetFile = File(p.join(updatesDir.path, safeFileName));
      if (!_isStrictlyInsideDirectory(updatesDir, targetFile)) {
        throw const FileSystemException('Resolved installer path escaped updates directory');
      }

      await transport.download(
        manifest.installer.url,
        targetFile,
        maxBytes: manifest.installer.size,
        expectedBytes: manifest.installer.size,
        cancel: cancelToken,
        onProgress: (received, total) {
          if (_disposed || cancelToken.isCancelled) return;
          _setState(
            UpdateStateDownloading(
              manifest: manifest,
              receivedBytes: received,
              totalBytes: total ?? manifest.installer.size,
            ),
          );
        },
      );
      if (_disposed) return;

      final verifiedOk = await _verifyInstallerFile(
        updatesDir: updatesDir,
        installerFile: targetFile,
        expectedSize: manifest.installer.size,
        expectedSha256: manifest.installer.sha256,
      );
      if (_disposed) return;

      if (!verifiedOk) {
        await _deleteFileSafely(targetFile);
        AppLogger.instance.error(
          'Update',
          'Downloaded installer failed size/SHA-256 verification and was removed',
        );
        _setState(
          UpdateStateError(
            code: UpdateErrorCode.hashMismatch,
            manifest: manifest,
          ),
        );
        return;
      }

      AppLogger.instance.info(
        'Update',
        'Installer verified (SHA-256 matched) for ${manifest.appVersion.fullVersion}',
      );
      _setState(
        UpdateStateReadyToInstall(
          manifest: manifest,
          installerFile: targetFile,
        ),
      );
    } on UpdateTransportException catch (e, st) {
      if (e.code == UpdateTransportErrorCode.cancelled) {
        AppLogger.instance.info('Update', 'Installer download cancelled by user');
        if (targetFile != null) {
          await _deleteFileSafely(targetFile);
        }
        if (!_disposed) {
          _setState(
            UpdateStateAvailable(
              manifest: manifest,
              fromAutoCheck: false,
              noticeDismissed: true,
            ),
          );
        }
        return;
      }

      AppLogger.instance.warn(
        'Update',
        'Installer download failed (${e.code.name}): ${e.message}',
        e,
        st,
      );
      if (targetFile != null) {
        await _deleteFileSafely(targetFile);
      }
      if (!_disposed) {
        _setState(
          UpdateStateError(
            code: UpdateErrorCode.downloadFailed,
            manifest: manifest,
          ),
        );
      }
    } catch (e, st) {
      AppLogger.instance.error(
        'Update',
        'Unexpected error downloading or verifying installer',
        e,
        st,
      );
      if (targetFile != null) {
        await _deleteFileSafely(targetFile);
      }
      if (!_disposed) {
        _setState(
          UpdateStateError(
            code: UpdateErrorCode.downloadFailed,
            manifest: manifest,
          ),
        );
      }
    } finally {
      if (identical(_activeDownloadCancel, cancelToken)) {
        _activeDownloadCancel = null;
      }
    }
  }

  /// Cancels an active download if one is running.
  void cancelDownload() {
    _activeDownloadCancel?.cancel();
  }

  /// Opens the verified release page in the user's browser (for portable/dev
  /// builds or manual inspection).
  Future<bool> openDownloadPage() async {
    if (_disposed) return false;
    final manifest = _currentManifest;
    if (manifest == null) return false;

    final uri = manifest.pageUrl;
    if (!uri.toString().startsWith(config.releasePageUrlPrefix) ||
        uri.scheme != 'https') {
      AppLogger.instance.warn(
        'Update',
        'Refused opening non-allowlisted release page URL',
      );
      _setState(
        UpdateStateError(
          code: UpdateErrorCode.openPageFailed,
          manifest: manifest,
        ),
      );
      return false;
    }

    final ok = await urlOpener.openUrl(uri);
    if (!ok && !_disposed) {
      AppLogger.instance.warn('Update', 'Failed opening release page in browser');
      _setState(
        UpdateStateError(
          code: UpdateErrorCode.openPageFailed,
          manifest: manifest,
        ),
      );
    }
    return ok;
  }

  /// Cleanly shuts down Aestheticy, launches the re-verified installer detached
  /// with exact silent relaunch flags, and exits with code `0`.
  ///
  /// Refuses if not an installed build, not in [UpdateStateReadyToInstall], or
  /// if the file path/hash fails re-verification. If launching fails AFTER
  /// shutdown, logs and transitions to [UpdateStateError] with
  /// `fatalRestartRequired: true` without exiting.
  Future<bool> installAndRestart() async {
    if (_disposed || !config.isConfigured) return false;
    final ready = _state;
    if (ready is! UpdateStateReadyToInstall) return false;

    if (!isInstalledBuild) {
      AppLogger.instance.warn(
        'Update',
        'Refusing installAndRestart on portable/dev build',
      );
      _setState(
        UpdateStateError(
          code: UpdateErrorCode.notInstalledBuild,
          manifest: ready.manifest,
        ),
      );
      return false;
    }

    final Directory updatesDir;
    try {
      updatesDir = await _updatesDirProvider();
    } catch (e, st) {
      AppLogger.instance.error(
        'Update',
        'Failed resolving updates directory prior to install',
        e,
        st,
      );
      _setState(
        UpdateStateError(
          code: UpdateErrorCode.hashMismatch,
          manifest: ready.manifest,
        ),
      );
      return false;
    }

    // Re-verify path containment, exact size, and SHA-256 right before shutdown.
    final verified = await _verifyInstallerFile(
      updatesDir: updatesDir,
      installerFile: ready.installerFile,
      expectedSize: ready.manifest.installer.size,
      expectedSha256: ready.manifest.installer.sha256,
    );
    if (!verified) {
      await _deleteFileSafely(ready.installerFile);
      AppLogger.instance.error(
        'Update',
        'Pre-launch installer verification failed; aborted install and removed file',
      );
      _setState(
        UpdateStateError(
          code: UpdateErrorCode.hashMismatch,
          manifest: ready.manifest,
        ),
      );
      return false;
    }

    _setState(UpdateStateInstalling(manifest: ready.manifest));

    // 1. Clean application shutdown FIRST (stop playback, flush history/session,
    //    close SQLite, release single-instance lock, flush logs).
    await shutdownCoordinator.shutdown();

    // 2. Start verified installer DETACHED with exact arguments.
    try {
      await installLauncher.launchDetached(
        ready.installerFile,
        kUpdateInstallerArguments,
      );
    } catch (e, st) {
      AppLogger.instance.error(
        'Update',
        'Failed launching verified installer after shutdown; manual restart required',
        e,
        st,
      );
      if (!_disposed) {
        _setState(
          UpdateStateError(
            code: UpdateErrorCode.installLaunchFailed,
            manifest: ready.manifest,
            fatalRestartRequired: true,
          ),
        );
      }
      return false;
    }

    // 3. Exit cleanly ONLY after detached installer started successfully.
    _exitProcess(0);
    return true;
  }

  /// Marks [version] as skipped so future background auto-checks do not
  /// re-announce it (newer versions will still be announced).
  void skipVersion(String version) {
    if (_disposed) return;
    final trimmed = version.trim();
    if (trimmed.isEmpty) return;
    settingsStore.update((s) => s.copyWith(updateSkippedVersion: trimmed));
    final current = _state;
    if (current is UpdateStateAvailable &&
        (current.manifest.appVersion.fullVersion == trimmed ||
            current.manifest.version == trimmed)) {
      _setState(const UpdateStateIdle());
    }
  }

  /// Dismisses the non-intrusive auto-check notice banner while preserving
  /// update details inside Settings -> Updates.
  void dismiss() {
    if (_disposed) return;
    final current = _state;
    if (current is UpdateStateAvailable && !current.noticeDismissed) {
      _setState(current.copyWith(noticeDismissed: true));
    }
  }

  UpdateManifest? get _currentManifest => switch (_state) {
        UpdateStateAvailable(:final manifest) => manifest,
        UpdateStateDownloading(:final manifest) => manifest,
        UpdateStateReadyToInstall(:final manifest) => manifest,
        UpdateStateInstalling(:final manifest) => manifest,
        UpdateStateError(:final manifest) => manifest,
        _ => null,
      };

  Future<bool> _verifyInstallerFile({
    required Directory updatesDir,
    required File installerFile,
    required int expectedSize,
    required String expectedSha256,
  }) async {
    try {
      if (!_isStrictlyInsideDirectory(updatesDir, installerFile)) {
        AppLogger.instance.error(
          'Update',
          'Installer file path is outside updates directory',
        );
        return false;
      }
      final entityType = FileSystemEntity.typeSync(
        installerFile.path,
        followLinks: false,
      );
      if (entityType != FileSystemEntityType.file) {
        AppLogger.instance.warn(
          'Update',
          'Installer path is missing or not a regular file',
        );
        return false;
      }
      final stat = installerFile.statSync();
      if (stat.size != expectedSize) {
        AppLogger.instance.warn(
          'Update',
          'Installer size ${stat.size} does not match manifest size $expectedSize',
        );
        return false;
      }
      final digest = await sha256.bind(installerFile.openRead()).first;
      final actualHash = digest.toString().toLowerCase();
      if (actualHash != expectedSha256.toLowerCase()) {
        AppLogger.instance.warn(
          'Update',
          'Installer SHA-256 mismatch (expected $expectedSha256, got $actualHash)',
        );
        return false;
      }
      return true;
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Error verifying installer file integrity',
        e,
        st,
      );
      return false;
    }
  }

  Future<void> _cleanupLeftoverUpdateFiles() async {
    try {
      final updatesDir = await _updatesDirProvider();
      if (!updatesDir.existsSync()) return;
      final canonicalRoot = p.canonicalize(updatesDir.path);
      final entities = updatesDir.listSync(followLinks: false);
      for (final entity in entities) {
        if (entity is! File) continue;
        final canonicalEntry = p.canonicalize(entity.path);
        if (!p.isWithin(canonicalRoot, canonicalEntry)) continue;
        await _deleteFileSafely(entity);
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Failed cleaning leftover files in updates directory',
        e,
        st,
      );
    }
  }

  bool _isStrictlyInsideDirectory(Directory root, File file) {
    final canonicalRoot = p.canonicalize(root.path);
    final canonicalFile = p.canonicalize(file.path);
    return p.isWithin(canonicalRoot, canonicalFile);
  }

  Future<void> _deleteFileSafely(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Failed removing update artifact file',
        e,
        st,
      );
    }
  }

  void _setState(UpdateState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _activeDownloadCancel?.cancel();
    _activeDownloadCancel = null;
    super.dispose();
  }
}
