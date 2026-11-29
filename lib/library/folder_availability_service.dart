import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/models.dart';

/// Availability and health status of a registered library root folder.
enum FolderStatus {
  /// Root folder exists, is listable, and has no pending missing-track review.
  available,

  /// Root folder does not exist or cannot be listed (e.g. disconnected drive).
  unavailable,

  /// Clean scan detected a bulk disappearance (>50% AND >20 tracks missing)
  /// and held removal pending user confirmation.
  needsReview,
}

/// Snapshot of the current in-memory availability state for one folder.
class FolderAvailabilityEntry {
  final int folderId;
  final String path;
  final FolderStatus status;
  final int missingTrackCount;
  final List<String> pendingMissingPaths;
  final DateTime lastCheckedAt;

  FolderAvailabilityEntry({
    required this.folderId,
    required this.path,
    required this.status,
    this.missingTrackCount = 0,
    List<String> pendingMissingPaths = const [],
    required this.lastCheckedAt,
  }) : pendingMissingPaths = List.unmodifiable(pendingMissingPaths);

  FolderAvailabilityEntry copyWith({
    String? path,
    FolderStatus? status,
    int? missingTrackCount,
    List<String>? pendingMissingPaths,
    DateTime? lastCheckedAt,
  }) {
    return FolderAvailabilityEntry(
      folderId: folderId,
      path: path ?? this.path,
      status: status ?? this.status,
      missingTrackCount: missingTrackCount ?? this.missingTrackCount,
      pendingMissingPaths: pendingMissingPaths ?? this.pendingMissingPaths,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

/// Synchronous probe returning `true` iff [path] exists and its root entries
/// can be listed without error.
typedef FolderProbe = bool Function(String path);

/// Default filesystem probe checking existence and listability of [path].
bool defaultFolderProbe(String path) {
  try {
    final dir = Directory(path);
    if (!dir.existsSync()) {
      return false;
    }
    dir.listSync(followLinks: false);
    return true;
  } on FileSystemException catch (e, st) {
    AppLogger.instance.warn(
      'FolderAvailability',
      'Folder probe failed for "$path"',
      e,
      st,
    );
    return false;
  } catch (e, st) {
    AppLogger.instance.warn(
      'FolderAvailability',
      'Unexpected error probing folder "$path"',
      e,
      st,
    );
    return false;
  }
}

/// Tracks in-memory folder availability and `needsReview` safety-valve holds.
///
/// Re-checks unavailable folders every [recheckInterval] only while at least one
/// folder is unavailable, and notifies [onFolderBecameAvailable] when a
/// previously unavailable folder becomes reachable again.
class FolderAvailabilityService extends ChangeNotifier {
  static const Duration defaultRecheckInterval = Duration(seconds: 30);

  FolderProbe _probe;
  final Duration recheckInterval;
  final DateTime Function() _now;

  Future<List<LibraryFolder>> Function()? loadFolders;
  Future<void> Function(LibraryFolder folder)? onFolderBecameAvailable;

  final Map<int, FolderAvailabilityEntry> _entries = {};
  Timer? _recheckTimer;
  bool _isChecking = false;
  bool _disposed = false;

  FolderAvailabilityService({
    FolderProbe? probe,
    this.recheckInterval = defaultRecheckInterval,
    DateTime Function()? now,
    this.loadFolders,
    this.onFolderBecameAvailable,
  })  : _probe = probe ?? defaultFolderProbe,
        _now = now ?? DateTime.now;

  /// Updates callbacks after dependency construction.
  void updateCallbacks({
    Future<List<LibraryFolder>> Function()? loadFolders,
    Future<void> Function(LibraryFolder folder)? onFolderBecameAvailable,
  }) {
    if (loadFolders != null) this.loadFolders = loadFolders;
    if (onFolderBecameAvailable != null) {
      this.onFolderBecameAvailable = onFolderBecameAvailable;
    }
  }

  /// Replaces the probe function (useful in tests).
  @visibleForTesting
  void setProbeForTesting(FolderProbe probe) {
    _probe = probe;
  }

  /// Whether at least one tracked folder is currently [FolderStatus.unavailable].
  bool get hasUnavailableFolders =>
      _entries.values.any((e) => e.status == FolderStatus.unavailable);

  /// Whether at least one tracked folder is currently [FolderStatus.needsReview].
  bool get hasFoldersNeedingReview =>
      _entries.values.any((e) => e.status == FolderStatus.needsReview);

  /// Whether the periodic re-check timer is currently active.
  @visibleForTesting
  bool get isRecheckTimerActive => _recheckTimer?.isActive ?? false;

  /// Unmodifiable view of tracked entries keyed by `folderId`.
  Map<int, FolderAvailabilityEntry> get entries =>
      Map.unmodifiable(_entries);

  /// Current status for [folderId] (defaults to [FolderStatus.available]).
  FolderStatus statusFor(int folderId) =>
      _entries[folderId]?.status ?? FolderStatus.available;

  /// Current entry for [folderId], if checked or marked.
  FolderAvailabilityEntry? entryFor(int folderId) => _entries[folderId];

  /// Returns `true` iff [folderId] is currently marked [FolderStatus.unavailable].
  bool isFolderUnavailable(int folderId) =>
      _entries[folderId]?.status == FolderStatus.unavailable;

  /// Probes [folder] and updates its availability state.
  ///
  /// Returns `true` if the folder exists and is listable.
  Future<bool> checkFolder(LibraryFolder folder) async {
    final folderId = folder.id;
    if (_disposed || folderId == null) return false;

    final available = _probe(folder.path);
    final prev = _entries[folderId];
    final prevStatus = prev?.status;
    final checkedAt = _now().toUtc();

    var becameAvailable = false;
    var stateChanged = false;

    if (!available) {
      if (prevStatus != FolderStatus.unavailable ||
          prev?.path != folder.path) {
        stateChanged = true;
      }
      _entries[folderId] = FolderAvailabilityEntry(
        folderId: folderId,
        path: folder.path,
        status: FolderStatus.unavailable,
        missingTrackCount: 0,
        pendingMissingPaths: const [],
        lastCheckedAt: checkedAt,
      );
    } else if (prevStatus == FolderStatus.unavailable) {
      becameAvailable = true;
      stateChanged = true;
      _entries[folderId] = FolderAvailabilityEntry(
        folderId: folderId,
        path: folder.path,
        status: FolderStatus.available,
        missingTrackCount: 0,
        pendingMissingPaths: const [],
        lastCheckedAt: checkedAt,
      );
    } else if (prevStatus == FolderStatus.needsReview && prev != null) {
      _entries[folderId] = prev.copyWith(
        path: folder.path,
        lastCheckedAt: checkedAt,
      );
    } else {
      if (prev == null || prev.status != FolderStatus.available) {
        stateChanged = true;
      }
      _entries[folderId] = FolderAvailabilityEntry(
        folderId: folderId,
        path: folder.path,
        status: FolderStatus.available,
        missingTrackCount: 0,
        pendingMissingPaths: const [],
        lastCheckedAt: checkedAt,
      );
    }

    _syncRecheckTimer();

    if (stateChanged && !_disposed) {
      notifyListeners();
    }

    if (becameAvailable && !_disposed) {
      await _notifyBecameAvailable(folder);
    }

    return available;
  }

  /// Checks all [folders] (or loads them via `loadFolders`), pruning stale
  /// entries for folders no longer present in the library.
  Future<void> checkAll([List<LibraryFolder>? folders]) async {
    if (_disposed || _isChecking) return;
    _isChecking = true;
    try {
      final loader = loadFolders;
      final List<LibraryFolder> targetFolders = folders ??
          (loader == null ? const <LibraryFolder>[] : await loader());
      if (_disposed) return;

      final activeIds = <int>{};
      final recovered = <LibraryFolder>[];
      var changed = false;

      for (final folder in targetFolders) {
        final folderId = folder.id;
        if (folderId == null) continue;
        activeIds.add(folderId);

        final available = _probe(folder.path);
        final prev = _entries[folderId];
        final prevStatus = prev?.status;
        final checkedAt = _now().toUtc();

        if (!available) {
          if (prevStatus != FolderStatus.unavailable ||
              prev?.path != folder.path) {
            changed = true;
          }
          _entries[folderId] = FolderAvailabilityEntry(
            folderId: folderId,
            path: folder.path,
            status: FolderStatus.unavailable,
            missingTrackCount: 0,
            pendingMissingPaths: const [],
            lastCheckedAt: checkedAt,
          );
        } else if (prevStatus == FolderStatus.unavailable) {
          changed = true;
          _entries[folderId] = FolderAvailabilityEntry(
            folderId: folderId,
            path: folder.path,
            status: FolderStatus.available,
            missingTrackCount: 0,
            pendingMissingPaths: const [],
            lastCheckedAt: checkedAt,
          );
          recovered.add(folder);
        } else if (prevStatus == FolderStatus.needsReview && prev != null) {
          _entries[folderId] = prev.copyWith(
            path: folder.path,
            lastCheckedAt: checkedAt,
          );
        } else {
          if (prev == null || prev.status != FolderStatus.available) {
            changed = true;
          }
          _entries[folderId] = FolderAvailabilityEntry(
            folderId: folderId,
            path: folder.path,
            status: FolderStatus.available,
            missingTrackCount: 0,
            pendingMissingPaths: const [],
            lastCheckedAt: checkedAt,
          );
        }
      }

      final staleIds = _entries.keys
          .where((id) => !activeIds.contains(id))
          .toList(growable: false);
      for (final id in staleIds) {
        _entries.remove(id);
        changed = true;
      }

      _syncRecheckTimer();

      if (changed && !_disposed) {
        notifyListeners();
      }

      for (final folder in recovered) {
        if (_disposed) break;
        await _notifyBecameAvailable(folder);
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'FolderAvailability',
        'checkAll failed',
        e,
        st,
      );
    } finally {
      _isChecking = false;
    }
  }

  /// Marks [folder] as needing user confirmation before removing [missingPaths].
  void markNeedsReview(LibraryFolder folder, List<String> missingPaths) {
    final folderId = folder.id;
    if (_disposed || folderId == null) return;

    _entries[folderId] = FolderAvailabilityEntry(
      folderId: folderId,
      path: folder.path,
      status: FolderStatus.needsReview,
      missingTrackCount: missingPaths.length,
      pendingMissingPaths: missingPaths,
      lastCheckedAt: _now().toUtc(),
    );
    _syncRecheckTimer();
    notifyListeners();
  }

  /// Clears a `needsReview` state for [folderId], returning it to [FolderStatus.available].
  void clearNeedsReview(int folderId) {
    if (_disposed) return;
    final prev = _entries[folderId];
    if (prev == null || prev.status != FolderStatus.needsReview) return;

    _entries[folderId] = FolderAvailabilityEntry(
      folderId: folderId,
      path: prev.path,
      status: FolderStatus.available,
      missingTrackCount: 0,
      pendingMissingPaths: const [],
      lastCheckedAt: _now().toUtc(),
    );
    _syncRecheckTimer();
    notifyListeners();
  }

  /// Removes availability state for [folderId] (e.g. when a folder is removed).
  void removeFolderState(int folderId) {
    if (_disposed) return;
    final removed = _entries.remove(folderId);
    _syncRecheckTimer();
    if (removed != null) {
      notifyListeners();
    }
  }

  /// Immediately executes one re-check cycle (exposed for lifecycle & tests).
  @visibleForTesting
  Future<void> triggerRecheckNow() => checkAll();

  Future<void> _notifyBecameAvailable(LibraryFolder folder) async {
    final cb = onFolderBecameAvailable;
    if (cb == null) return;
    try {
      await cb(folder);
    } catch (e, st) {
      AppLogger.instance.warn(
        'FolderAvailability',
        'Failed follow-up action when folder became available: ${folder.path}',
        e,
        st,
      );
    }
  }

  void _syncRecheckTimer() {
    if (_disposed) {
      _recheckTimer?.cancel();
      _recheckTimer = null;
      return;
    }
    if (hasUnavailableFolders) {
      if (_recheckTimer == null || !_recheckTimer!.isActive) {
        _recheckTimer = Timer.periodic(recheckInterval, (_) {
          if (_disposed) return;
          unawaited(checkAll());
        });
      }
    } else {
      _recheckTimer?.cancel();
      _recheckTimer = null;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _recheckTimer?.cancel();
    _recheckTimer = null;
    super.dispose();
  }
}
