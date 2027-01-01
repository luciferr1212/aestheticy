import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/result.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/scan_service.dart';
import '../../ui/settings/settings_store.dart';
import 'welcome_state.dart';

/// Injectable directory picker callback returning a chosen folder path or `null`
/// when the user cancels.
typedef WelcomeDirectoryPicker = Future<String?> Function();

/// UI-agnostic controller coordinating first-run / empty-library Welcome state
/// over existing [LibraryRepository], [ScanService], and [SettingsStore].
///
/// Owns zero scanning or filesystem logic: every add-folder, rescan, and cancel
/// command forwards directly to [ScanService].
class WelcomeController extends ChangeNotifier {
  /// Library repository supplying folder and track counts.
  final LibraryRepository repository;

  /// Existing scan service coordinating folder addition, scanning, and cancellation.
  final ScanService scanService;

  /// Settings store persisting the user's greeting name.
  final SettingsStore settingsStore;

  /// Directory picker callback invoked by [addFolder].
  final WelcomeDirectoryPicker? directoryPicker;

  /// Optional callback fired when the controller transitions into [WelcomePhase.ready].
  final VoidCallback? onLibraryReady;

  int _folderCount = 0;
  int _trackCount = 0;
  int _lastObservedLibraryVersion = 0;
  int _refreshToken = 0;
  bool _isPickingFolder = false;
  bool _disposed = false;
  AppError? _lastError;
  late WelcomeState _state;

  /// Creates a [WelcomeController] and subscribes to [scanService] and [settingsStore].
  WelcomeController({
    required this.repository,
    required this.scanService,
    required this.settingsStore,
    this.directoryPicker,
    this.onLibraryReady,
    bool autoRefresh = true,
  }) {
    _lastObservedLibraryVersion = scanService.libraryVersion;
    _state = _buildState();
    scanService.addListener(_onScanServiceChanged);
    settingsStore.addListener(_onSettingsChanged);
    if (autoRefresh) {
      unawaited(refresh());
    }
  }

  /// Current immutable view-model state.
  WelcomeState get state => _state;

  /// Normalizes, clamps to [kWelcomeMaxUserNameLength] (40 chars), and persists
  /// [rawName] into [settingsStore] when non-empty.
  ///
  /// Returns the saved name, or `null` if [rawName] trims to empty.
  String? saveUserName(String rawName) {
    if (_disposed) return null;
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;
    final clamped = trimmed.length > kWelcomeMaxUserNameLength
        ? trimmed.substring(0, kWelcomeMaxUserNameLength)
        : trimmed;
    settingsStore.update((s) => s.copyWith(userName: clamped));
    _recompute();
    return clamped;
  }

  /// Reloads folder and track counts from [repository] with stale-request guarding.
  Future<void> refresh() async {
    if (_disposed) return;
    final token = ++_refreshToken;
    try {
      final results = await Future.wait<Object>([
        repository.listFolders(),
        repository.trackCount(),
      ]);
      if (_disposed || token != _refreshToken) return;
      final folders = results[0] as List<LibraryFolder>;
      final tracks = results[1] as int;
      _folderCount = folders.length;
      _trackCount = tracks;
      _recompute();
    } catch (error, stackTrace) {
      if (_disposed || token != _refreshToken) return;
      AppLogger.instance.warn(
        'WelcomeController',
        'Failed loading library counts',
        error,
        stackTrace,
      );
      _lastError = AppError.fromException(
        error,
        stackTrace,
        'error.folderAddFailed',
      );
      _recompute();
    }
  }

  /// Saves optional [pendingUserName], opens [directoryPicker], and forwards any
  /// chosen folder to [ScanService.addFolderResult].
  ///
  /// Returns `null` when the user cancels the directory picker or an operation
  /// is already in progress.
  Future<Result<LibraryFolder>?> addFolder({String? pendingUserName}) async {
    if (_disposed || !_state.canAddFolder) return null;
    if (pendingUserName != null) {
      saveUserName(pendingUserName);
    }

    final picker = directoryPicker;
    if (picker == null) return null;

    _isPickingFolder = true;
    _lastError = null;
    _recompute();

    String? pickedPath;
    try {
      pickedPath = await picker();
    } catch (error, stackTrace) {
      if (_disposed) return null;
      AppLogger.instance.error(
        'WelcomeController',
        'Directory picker failed in Welcome flow',
        error,
        stackTrace,
      );
      _isPickingFolder = false;
      _lastError = AppError.fromException(
        error,
        stackTrace,
        'error.folderAddFailed',
      );
      _recompute();
      return Err(_lastError!);
    }

    if (_disposed) return null;
    _isPickingFolder = false;
    _recompute();

    if (pickedPath == null || pickedPath.trim().isEmpty) {
      return null;
    }

    final result = await scanService.addFolderResult(pickedPath);
    if (_disposed) return result;
    switch (result) {
      case Ok():
        _lastError = null;
        await refresh();
      case Err(:final error):
        _lastError = error;
        _recompute();
    }
    return result;
  }

  /// Forwards a full library rescan to [ScanService.rescanAll].
  Future<void> rescan() async {
    if (_disposed || !_state.canRescan) return;
    _lastError = null;
    _recompute();
    try {
      await scanService.rescanAll();
      if (_disposed) return;
      await refresh();
    } on AppError catch (error) {
      if (_disposed) return;
      AppLogger.instance.warn(
        'WelcomeController',
        'Rescan failed: ${error.code}',
      );
      _lastError = error;
      _recompute();
    } catch (error, stackTrace) {
      if (_disposed) return;
      AppLogger.instance.error(
        'WelcomeController',
        'Unexpected error during Welcome rescan',
        error,
        stackTrace,
      );
      _lastError = AppError.fromException(
        error,
        stackTrace,
        'error.folderAddFailed',
      );
      _recompute();
    }
  }

  /// Cancels any active scan in [ScanService].
  void cancelScan() {
    if (_disposed) return;
    scanService.cancel();
    _recompute();
  }

  /// Clears any displayed scan error and returns to the underlying library phase.
  void clearError() {
    if (_disposed || _lastError == null) return;
    _lastError = null;
    _recompute();
  }

  void _onScanServiceChanged() {
    if (_disposed) return;
    final currentVersion = scanService.libraryVersion;
    if (scanService.isScanning) {
      _lastError = null;
      _recompute();
      return;
    }
    if (currentVersion != _lastObservedLibraryVersion) {
      _lastObservedLibraryVersion = currentVersion;
      unawaited(refresh());
    } else {
      _recompute();
    }
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    _recompute();
  }

  void _recompute() {
    if (_disposed) return;
    final prevPhase = _state.phase;
    _state = _buildState();
    notifyListeners();
    if (prevPhase != WelcomePhase.ready && _state.phase == WelcomePhase.ready) {
      onLibraryReady?.call();
    }
  }

  WelcomeState _buildState() {
    final isScanning = scanService.isScanning;
    final progress = scanService.currentProgress;
    final savedName = settingsStore.settings.userName.trim();

    final WelcomePhase phase;
    if (isScanning) {
      phase = WelcomePhase.scanning;
    } else if (_lastError != null) {
      phase = WelcomePhase.scanError;
    } else if (_folderCount == 0) {
      phase = WelcomePhase.noFolders;
    } else if (_trackCount == 0) {
      phase = WelcomePhase.emptyLibrary;
    } else {
      phase = WelcomePhase.ready;
    }

    return WelcomeState(
      phase: phase,
      folderCount: _folderCount,
      trackCount: _trackCount,
      savedUserName: savedName,
      showNameField: savedName.isEmpty,
      isPickingFolder: _isPickingFolder,
      isScanning: isScanning,
      scanFound: progress.found,
      scanProcessed: progress.processed,
      scanErrors: progress.errors,
      lastError: _lastError,
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    scanService.removeListener(_onScanServiceChanged);
    settingsStore.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
