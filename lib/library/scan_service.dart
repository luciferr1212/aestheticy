/// High-level library scanning service coordinated with [LibraryRepository].
library;

import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/file_path_utils.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';

enum _ScanOpKind { other, rescanAll, rescanFolder }

class _QueuedScanOp {
  final bool isScan;
  final int generation;
  final _ScanOpKind kind;
  final int? folderId;
  bool forceReindex;
  final Future<void> future;
  final Future<void> Function() run;

  _QueuedScanOp({
    required this.isScan,
    required this.generation,
    required this.kind,
    this.folderId,
    this.forceReindex = false,
    required this.future,
    required this.run,
  });
}

class _PendingFolderRemoval {
  final int folderId;
  final Completer<void> completer;

  const _PendingFolderRemoval(this.folderId, this.completer);
}

/// Application service coordinating folder discovery, scanning progress,
/// and reactive updates for user interfaces.
///
/// All scan-affecting operations ([addFolder], [removeFolder], [rescanAll],
/// [rescanFolder], [removeMissingTracksForFolder]) are serialized through a
/// single internal queue so they never overlap.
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

  final Queue<_QueuedScanOp> _opQueue = Queue<_QueuedScanOp>();
  final Queue<_PendingFolderRemoval> _pendingRemovals =
      Queue<_PendingFolderRemoval>();
  final Set<int> _removedDuringSession = <int>{};

  ScanProgress _currentProgress = const ScanProgress();
  bool _isScanning = false;
  bool _isCancelled = false;
  bool _isRunningOp = false;
  bool _disposed = false;
  int _libraryVersion = 0;
  int _cancelGeneration = 0;
  int? _activeScanFolderId;
  int? _cancellingFolderForRemoval;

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
    } on AppError catch (error) {
      AppLogger.instance.warn(
        'ScanService',
        'Rejected adding folder: ${error.code}',
      );
      return Err(error);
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
  ///
  /// When another scan is already running, this operation is queued to run
  /// immediately after the active scan while keeping [isScanning] continuously
  /// `true` until all queued scans complete.
  Future<LibraryFolder> addFolder(String path) {
    return _enqueue<LibraryFolder>(
      isScan: true,
      action: (generation) async {
        final existingFolders = await repository.listFolders();
        for (final existing in existingFolders) {
          switch (FilePathUtils.folderRelation(path, existing.path)) {
            case FolderPathRelation.duplicate:
              throw const ValidationFailure(
                code: 'folder_duplicate',
                messageKey: 'error.folderAlreadyAdded',
              );
            case FolderPathRelation.insideExisting:
              throw const ValidationFailure(
                code: 'folder_inside_existing',
                messageKey: 'error.folderInsideExisting',
              );
            case FolderPathRelation.containsExisting:
              throw const ValidationFailure(
                code: 'folder_contains_existing',
                messageKey: 'error.folderContainsExisting',
              );
            case FolderPathRelation.unrelated:
              break;
          }
        }

        final folder = await repository.addFolder(path);
        if (_disposed || _isCancelledFor(generation)) {
          return folder;
        }
        _beginScanSessionIfNeeded();
        await _scanFolders([folder], generation: generation);
        return folder;
      },
    );
  }

  /// Removes a library folder, deletes its tracks, and notifies listeners so
  /// all library views refresh without flicker.
  ///
  /// If [folderId] is currently being scanned, its active scan is cancelled
  /// cooperatively and awaited before the database rows are deleted. Other
  /// folders in an in-progress [rescanAll] continue scanning without the
  /// removed folder.
  Future<void> removeFolder(int folderId) {
    if (_isRunningOp) {
      final completer = Completer<void>();
      _removedDuringSession.add(folderId);
      _pendingRemovals.add(_PendingFolderRemoval(folderId, completer));
      if (_activeScanFolderId == folderId) {
        _cancellingFolderForRemoval = folderId;
        scanner.cancel();
      }
      return completer.future;
    }

    return _enqueue<void>(
      isScan: false,
      action: (_) => _executeRemoveFolder(folderId),
    );
  }

  /// Rescans all registered library folders sequentially while keeping
  /// [isScanning] continuously `true` until the entire run completes.
  ///
  /// When [forceReindex] is `true`, unchanged files also re-read metadata tags
  /// cleanly without deleting tracks.
  ///
  /// Repeated requests coalesce with an already queued (not yet started)
  /// equivalent `rescanAll` operation so at most one follow-up scan is queued
  /// behind a running scan.
  Future<void> rescanAll({bool forceReindex = false}) {
    return _enqueueRescan(
      kind: _ScanOpKind.rescanAll,
      forceReindex: forceReindex,
      action: (generation, effectiveForceReindex) async {
        if (_disposed || _isCancelledFor(generation)) return;
        _beginScanSessionIfNeeded();
        final folders = await repository.listFolders();
        if (_disposed || _isCancelledFor(generation)) return;
        await _scanFolders(
          folders,
          forceReindex: effectiveForceReindex,
          generation: generation,
        );
      },
    );
  }

  /// Rescans a single registered library folder identified by [folderId].
  ///
  /// Repeated requests for the same [folderId] coalesce with an already queued
  /// (not yet started) equivalent operation so at most one follow-up scan is
  /// queued behind a running scan.
  Future<void> rescanFolder(int folderId, {bool forceReindex = false}) {
    return _enqueueRescan(
      kind: _ScanOpKind.rescanFolder,
      folderId: folderId,
      forceReindex: forceReindex,
      action: (generation, effectiveForceReindex) async {
        if (_disposed || _isCancelledFor(generation)) return;
        final folders = await repository.listFolders();
        final target = folders.where((f) => f.id == folderId).firstOrNull;
        if (target == null) return;
        if (_disposed || _isCancelledFor(generation)) return;
        _beginScanSessionIfNeeded();
        await _scanFolders(
          [target],
          forceReindex: effectiveForceReindex,
          generation: generation,
        );
      },
    );
  }

  /// Removes tracks in [folderId] whose source files no longer exist on disk
  /// from the library database (never deletes any filesystem files).
  ///
  /// Refuses removal if the folder root itself is currently unavailable.
  Future<int> removeMissingTracksForFolder(int folderId) {
    return _enqueue<int>(
      isScan: false,
      action: (_) async {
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
      },
    );
  }

  /// Cancels any currently executing scan and any queued scan operations.
  void cancel() {
    _cancelGeneration++;
    _isCancelled = true;
    scanner.cancel();
    if (_isScanning) {
      _finishScanSession(incrementLibraryVersion: false);
    } else if (!_disposed) {
      _currentProgress = _currentProgress.copyWith(done: true);
      if (!_progressController.isClosed) {
        _progressController.add(_currentProgress);
      }
      notifyListeners();
    }
  }

  bool _isCancelledFor(int generation) =>
      _isCancelled || generation != _cancelGeneration;

  bool _hasPendingScanOps() {
    for (final op in _opQueue) {
      if (op.isScan && op.generation == _cancelGeneration) {
        return true;
      }
    }
    return false;
  }

  void _beginScanSessionIfNeeded() {
    if (_isScanning) return;
    _isScanning = true;
    _isCancelled = false;
    _removedDuringSession.clear();
    _currentProgress = const ScanProgress();
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _enqueueRescan({
    required _ScanOpKind kind,
    int? folderId,
    required bool forceReindex,
    required Future<void> Function(int generation, bool forceReindex) action,
  }) {
    if (!_isRunningOp) {
      _isCancelled = false;
    }
    final generation = _cancelGeneration;

    // Coalesce with an already-queued (not yet started) rescan of the same
    // kind and folderId in the current generation.
    for (final existing in _opQueue) {
      if (existing.generation != generation ||
          existing.kind != kind ||
          existing.folderId != folderId) {
        continue;
      }
      // Same-or-weaker forceReindex coalesces directly; a queued plain rescan
      // that has not started yet is upgraded in-place to forceReindex=true so
      // both callers share the single follow-up scan without merging into any
      // already-running plain scan.
      if (forceReindex && !existing.forceReindex) {
        existing.forceReindex = true;
      }
      return existing.future;
    }

    final completer = Completer<void>();
    late final _QueuedScanOp op;
    op = _QueuedScanOp(
      isScan: true,
      generation: generation,
      kind: kind,
      folderId: folderId,
      forceReindex: forceReindex,
      future: completer.future,
      run: () async {
        try {
          await action(generation, op.forceReindex);
          await _drainPendingRemovals();
          if (_isScanning && !_hasPendingScanOps()) {
            _finishScanSession();
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        } catch (error, stackTrace) {
          AppLogger.instance.debug(
            'ScanService',
            'Queued scan operation failed and forwarded error to caller',
            error,
            stackTrace,
          );
          await _drainPendingRemovals();
          if (_isScanning && !_hasPendingScanOps()) {
            _finishScanSession();
          }
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        }
      },
    );

    _opQueue.add(op);

    if (!_isRunningOp) {
      unawaited(_pumpQueue());
    }

    return completer.future;
  }

  Future<T> _enqueue<T>({
    required bool isScan,
    required Future<T> Function(int generation) action,
  }) {
    if (!_isRunningOp && isScan) {
      _isCancelled = false;
    }
    final generation = _cancelGeneration;
    final completer = Completer<T>();

    _opQueue.add(
      _QueuedScanOp(
        isScan: isScan,
        generation: generation,
        kind: _ScanOpKind.other,
        future: completer.future,
        run: () async {
          try {
            final result = await action(generation);
            await _drainPendingRemovals();
            if (_isScanning && !_hasPendingScanOps()) {
              _finishScanSession();
            }
            if (!completer.isCompleted) {
              completer.complete(result);
            }
          } catch (error, stackTrace) {
            AppLogger.instance.debug(
              'ScanService',
              'Queued scan operation failed and forwarded error to caller',
              error,
              stackTrace,
            );
            await _drainPendingRemovals();
            if (_isScanning && !_hasPendingScanOps()) {
              _finishScanSession();
            }
            if (!completer.isCompleted) {
              completer.completeError(error, stackTrace);
            }
          }
        },
      ),
    );

    if (!_isRunningOp) {
      unawaited(_pumpQueue());
    }

    return completer.future;
  }

  Future<void> _pumpQueue() async {
    if (_isRunningOp) return;
    _isRunningOp = true;
    try {
      while (_opQueue.isNotEmpty || _pendingRemovals.isNotEmpty) {
        if (_pendingRemovals.isNotEmpty) {
          await _drainPendingRemovals();
        }
        if (_opQueue.isEmpty) break;

        final next = _opQueue.removeFirst();
        await next.run();
        await _drainPendingRemovals();

        if (_isScanning && !_hasPendingScanOps()) {
          _finishScanSession();
        }
      }
    } finally {
      _isRunningOp = false;
      if (_isScanning && !_hasPendingScanOps()) {
        _finishScanSession();
      }
      if (_opQueue.isNotEmpty || _pendingRemovals.isNotEmpty) {
        unawaited(_pumpQueue());
      }
    }
  }

  Future<void> _drainPendingRemovals() async {
    while (_pendingRemovals.isNotEmpty) {
      final removal = _pendingRemovals.removeFirst();
      try {
        await _executeRemoveFolder(removal.folderId);
        if (!removal.completer.isCompleted) {
          removal.completer.complete();
        }
      } catch (error, stackTrace) {
        AppLogger.instance.error(
          'ScanService',
          'Failed removing folder id=${removal.folderId}',
          error,
          stackTrace,
        );
        if (!removal.completer.isCompleted) {
          removal.completer.completeError(error, stackTrace);
        }
      }
    }
  }

  Future<void> _executeRemoveFolder(int folderId) async {
    await repository.removeFolder(folderId);
    availabilityService?.removeFolderState(folderId);
    _libraryVersion++;
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _scanFolders(
    List<LibraryFolder> folders, {
    bool forceReindex = false,
    required int generation,
  }) async {
    final repairTags = repairLegacyTagEncodingProvider?.call() ?? true;
    for (var i = 0; i < folders.length; i++) {
      if (_isCancelledFor(generation) || _disposed) break;
      final folder = folders[i];
      final folderId = folder.id;
      if (folderId != null && _removedDuringSession.contains(folderId)) {
        continue;
      }

      _activeScanFolderId = folderId;
      try {
        await for (final progress in scanner.scan(
          folder,
          repairLegacyTagEncoding: repairTags,
          forceReindex: forceReindex,
        )) {
          if (_disposed || _isCancelledFor(generation)) break;
          if (folderId != null && _cancellingFolderForRemoval == folderId) {
            break;
          }
          final forwarded = progress.copyWith(done: false);
          _currentProgress = forwarded;
          if (!_progressController.isClosed) {
            _progressController.add(forwarded);
          }
          if (!_disposed) {
            notifyListeners();
          }
        }
      } finally {
        _activeScanFolderId = null;
        if (_cancellingFolderForRemoval == folderId) {
          _cancellingFolderForRemoval = null;
        }
      }

      await _drainPendingRemovals();
    }
  }

  void _finishScanSession({bool incrementLibraryVersion = true}) {
    if (!_isScanning) return;
    _isScanning = false;
    _removedDuringSession.clear();
    if (incrementLibraryVersion) {
      _libraryVersion++;
    }
    if (!_disposed) {
      _currentProgress = _currentProgress.copyWith(done: true);
      if (!_progressController.isClosed) {
        _progressController.add(_currentProgress);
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
