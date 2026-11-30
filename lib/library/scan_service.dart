/// High-level library scanning service coordinated with [LibraryRepository].
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';

/// Application service coordinating folder discovery, scanning progress,
/// and reactive updates for user interfaces.
class ScanService extends ChangeNotifier {
  /// The underlying music storage repository.
  final LibraryRepository repository;

  /// The active scanner instance.
  final LibraryScanner scanner;

  /// Optional in-memory availability service shared with UI and watchers.
  final FolderAvailabilityService? availabilityService;

  /// Optional callback returning whether legacy tag encoding repair is active.
  bool Function()? repairLegacyTagEncodingProvider;

  final StreamController<ScanProgress> _progressController =
      StreamController<ScanProgress>.broadcast();

  ScanProgress _currentProgress = const ScanProgress();
  bool _isScanning = false;
  bool _isCancelled = false;
  bool _disposed = false;
  int _libraryVersion = 0;

  /// Creates a [ScanService].
  ScanService({
    required this.repository,
    LibraryScanner? scanner,
    this.availabilityService,
    this.repairLegacyTagEncodingProvider,
  }) : scanner = scanner ??
            LibraryScanner(
              repository: repository,
              availabilityService: availabilityService,
            );

  /// Current progress state of the active or most recent scan.
  ScanProgress get currentProgress => _currentProgress;

  /// Whether a scan operation is currently in progress.
  bool get isScanning => _isScanning;

  /// Monotonically incremented whenever a scan finishes or a library folder is
  /// added/removed so dependent caches and pages revalidate consistently.
  int get libraryVersion => _libraryVersion;

  /// Broadcast stream of [ScanProgress] events emitted during scans.
  Stream<ScanProgress> get progressStream => _progressController.stream;

  /// Adds a filesystem folder path to the library and scans it immediately,
  /// returning a typed [Result] without throwing on I/O or database failures.
  Future<Result<LibraryFolder>> addFolderResult(String path) async {
    try {
      final folder = await addFolder(path);
      return Ok(folder);
    } catch (error, stackTrace) {
      AppLogger.instance.error(
        'ScanService',
        'Failed to add folder',
        error,
        stackTrace,
      );
      return Err(
        AppError.fromException(error, stackTrace, 'error.folderAddFailed'),
      );
    }
  }

  /// Adds a filesystem folder path to the library and scans it immediately.
  Future<LibraryFolder> addFolder(String path) async {
    final folder = await repository.addFolder(path);
    _isScanning = true;
    _isCancelled = false;
    _currentProgress = const ScanProgress();
    notifyListeners();

    try {
      await _scanFolders([folder]);
    } finally {
      _finishScanSession();
    }
    return folder;
  }

  /// Removes a library folder, deletes its tracks, and notifies listeners so
  /// all library views refresh without flicker.
  Future<void> removeFolder(int folderId) async {
    await repository.removeFolder(folderId);
    availabilityService?.removeFolderState(folderId);
    _libraryVersion++;
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Rescans all registered library folders sequentially while keeping
  /// [isScanning] continuously `true` until the entire run completes.
  ///
  /// When [forceReindex] is `true`, unchanged files also re-read metadata tags
  /// cleanly without deleting tracks.
  Future<void> rescanAll({bool forceReindex = false}) async {
    if (_isScanning) return;
    _isScanning = true;
    _isCancelled = false;
    _currentProgress = const ScanProgress();
    notifyListeners();

    try {
      final folders = await repository.listFolders();
      await _scanFolders(folders, forceReindex: forceReindex);
    } finally {
      _finishScanSession();
    }
  }

  /// Rescans a single registered library folder identified by [folderId].
  Future<void> rescanFolder(int folderId, {bool forceReindex = false}) async {
    if (_isScanning) return;
    final folders = await repository.listFolders();
    final target = folders.where((f) => f.id == folderId).firstOrNull;
    if (target == null) return;

    _isScanning = true;
    _isCancelled = false;
    _currentProgress = const ScanProgress();
    notifyListeners();

    try {
      await _scanFolders([target], forceReindex: forceReindex);
    } finally {
      _finishScanSession();
    }
  }

  /// Removes tracks in [folderId] whose source files no longer exist on disk
  /// from the library database (never deletes any filesystem files).
  ///
  /// Refuses removal if the folder root itself is currently unavailable.
  Future<int> removeMissingTracksForFolder(int folderId) async {
    final folders = await repository.listFolders();
    final folder = folders.where((f) => f.id == folderId).firstOrNull;
    if (folder == null) return 0;

    final available = availabilityService != null
        ? await availabilityService!.checkFolder(folder)
        : scanner.folderProbe(folder.path);
    if (!available) {
      AppLogger.instance.warn(
        'ScanService',
        'Refusing to remove missing tracks for unavailable folder: ${folder.path}',
      );
      return 0;
    }

    final existing = await repository.existingFiles(folderId);
    final missingPaths = <String>[];
    for (final path in existing.keys) {
      if (!File(path).existsSync()) {
        missingPaths.add(path);
      }
    }

    availabilityService?.clearNeedsReview(folderId);

    if (missingPaths.isEmpty) {
      return 0;
    }

    await repository.removeTracksByPath(missingPaths);
    await repository.reconcileTrackIdentities(markUnmatchedMissing: true);
    await repository.rebuildArtistLinks();
    _libraryVersion++;
    if (!_disposed) {
      notifyListeners();
    }
    return missingPaths.length;
  }

  /// Cancels any currently executing scan.
  void cancel() {
    _isCancelled = true;
    scanner.cancel();
    _isScanning = false;
    _currentProgress = _currentProgress.copyWith(done: true);
    if (!_progressController.isClosed) {
      _progressController.add(_currentProgress);
    }
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _scanFolders(
    List<LibraryFolder> folders, {
    bool forceReindex = false,
  }) async {
    final repairTags = repairLegacyTagEncodingProvider?.call() ?? true;
    for (var i = 0; i < folders.length; i++) {
      if (_isCancelled || _disposed) break;
      final isLast = i == folders.length - 1;
      await for (final progress in scanner.scan(
        folders[i],
        repairLegacyTagEncoding: repairTags,
        forceReindex: forceReindex,
      )) {
        if (_disposed || _isCancelled) break;
        final forwarded = isLast ? progress : progress.copyWith(done: false);
        _currentProgress = forwarded;
        if (!_progressController.isClosed) {
          _progressController.add(forwarded);
        }
        notifyListeners();
      }
    }
  }

  void _finishScanSession() {
    _isScanning = false;
    _libraryVersion++;
    if (!_disposed) {
      if (!_currentProgress.done) {
        _currentProgress = _currentProgress.copyWith(done: true);
        if (!_progressController.isClosed) {
          _progressController.add(_currentProgress);
        }
      }
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
    _progressController.close();
    super.dispose();
  }
}
