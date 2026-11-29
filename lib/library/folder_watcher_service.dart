import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';

/// Factory creating directory change streams (injectable for testing).
typedef DirectoryWatchFactory = Stream<FileSystemEvent> Function(String path);

/// Timer factory used for debounce and size-stability scheduling (injectable for testing).
typedef WatchTimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

/// Reads a file's byte length synchronously, or returns `null` if unavailable.
typedef WatchFileSizeReader = int? Function(String path);

Stream<FileSystemEvent> _defaultWatchFactory(String path) =>
    Directory(path).watch(recursive: true);

int? _defaultFileSizeReader(String path) {
  try {
    final file = File(path);
    if (!file.existsSync()) return null;
    return file.lengthSync();
  } on FileSystemException catch (e, st) {
    AppLogger.instance.warn(
      'FolderWatcher',
      'Unable to stat watched file "$path"',
      e,
      st,
    );
    return null;
  }
}

/// Watches available library root folders for audio file changes and triggers
/// narrow folder-level rescans after debouncing and size-stability checks.
class LibraryFolderWatcher {
  static const Duration defaultDebounceDuration = Duration(seconds: 3);
  static const Duration defaultStabilityInterval = Duration(seconds: 1);
  static const int _maxStabilityChecks = 60;

  static const Set<String> _ignoredTempExtensions = {
    '.tmp',
    '.part',
    '.crdownload',
  };

  final Duration debounceDuration;
  final Duration stabilityCheckInterval;
  final DirectoryWatchFactory watchFactory;
  final WatchTimerFactory timerFactory;
  final WatchFileSizeReader fileSizeReader;
  final FolderProbe folderProbe;
  final FolderAvailabilityService? availabilityService;
  final Future<void> Function(int folderId) rescanFolder;
  final bool Function() isScanRunning;

  late bool _enabled;
  bool _disposed = false;
  bool _processingFollowUp = false;

  final Map<int, LibraryFolder> _watchedFolders = {};
  final Map<int, StreamSubscription<FileSystemEvent>> _subscriptions = {};
  final Map<int, Timer> _debounceTimers = {};
  final Map<int, Set<String>> _coalescedPaths = {};
  final Set<int> _pausedFollowUpFolders = {};
  final Map<String, Timer> _stabilityTimers = {};
  final Set<int> _loggedFailureFolders = {};

  LibraryFolderWatcher({
    required this.rescanFolder,
    required this.isScanRunning,
    this.availabilityService,
    this.debounceDuration = defaultDebounceDuration,
    this.stabilityCheckInterval = defaultStabilityInterval,
    this.watchFactory = _defaultWatchFactory,
    this.timerFactory = Timer.new,
    this.fileSizeReader = _defaultFileSizeReader,
    this.folderProbe = defaultFolderProbe,
    bool enabled = true,
  }) {
    _enabled = enabled;
  }

  /// Whether folder watching is currently enabled.
  bool get isEnabled => _enabled;

  /// Currently active folder IDs being watched.
  @visibleForTesting
  Set<int> get watchedFolderIds => Set.unmodifiable(_subscriptions.keys);

  /// Current coalesced paths accumulated for [folderId] awaiting debounce flush.
  @visibleForTesting
  Set<String> pendingPathsForFolder(int folderId) =>
      Set.unmodifiable(_coalescedPaths[folderId] ?? const <String>{});

  /// Returns `true` when [path] uses a temporary or partial download filename.
  static bool isTempOrPartialPath(String path) {
    final name = p.basename(path).toLowerCase();
    if (name.isEmpty) return true;
    if (name.startsWith('.')) return true;
    for (final ext in _ignoredTempExtensions) {
      if (name.endsWith(ext)) return true;
    }
    return false;
  }

  /// Returns `true` when [path] is a supported audio file and not a temp/partial file.
  static bool isRelevantAudioPath(String path) {
    if (isTempOrPartialPath(path)) return false;
    final ext = p.extension(path).toLowerCase();
    return LibraryScanner.supportedExtensions.contains(ext);
  }

  /// Enables or disables watching across all synchronized folders.
  void setEnabled(bool enabled, [List<LibraryFolder>? folders]) {
    if (_disposed || _enabled == enabled) return;
    _enabled = enabled;
    if (!enabled) {
      _cancelAllWatches();
    } else if (folders != null) {
      syncFolders(folders);
    }
  }

  /// Synchronizes active watchers to match [folders] and availability state.
  void syncFolders(List<LibraryFolder> folders) {
    if (_disposed) return;
    if (!_enabled) {
      _cancelAllWatches();
      return;
    }

    final desiredById = <int, LibraryFolder>{};
    for (final folder in folders) {
      final id = folder.id;
      if (id == null) continue;
      desiredById[id] = folder;
    }

    // Stop watchers for removed folders or path changes.
    final currentIds = _watchedFolders.keys.toList(growable: false);
    for (final id in currentIds) {
      final desired = desiredById[id];
      final existing = _watchedFolders[id];
      if (desired == null || existing?.path != desired.path) {
        unwatchFolder(id);
      }
    }

    // Attach or detach based on current folder availability.
    for (final entry in desiredById.entries) {
      final folderId = entry.key;
      final folder = entry.value;
      final isUnavailable =
          availabilityService?.isFolderUnavailable(folderId) ?? false;
      final reachable = !isUnavailable && folderProbe(folder.path);

      if (!reachable) {
        unwatchFolder(folderId);
        continue;
      }

      if (_subscriptions.containsKey(folderId)) {
        continue;
      }
      if (_loggedFailureFolders.contains(folderId)) {
        continue;
      }

      _startWatcher(folder);
    }
  }

  /// Stops watching [folderId] and cancels any associated timers/pending paths.
  void unwatchFolder(int folderId) {
    _watchedFolders.remove(folderId);
    _loggedFailureFolders.remove(folderId);
    _pausedFollowUpFolders.remove(folderId);
    _coalescedPaths.remove(folderId);
    _debounceTimers.remove(folderId)?.cancel();

    final sub = _subscriptions.remove(folderId);
    if (sub != null) {
      unawaited(sub.cancel());
    }

    final prefix = '$folderId::';
    final stabilityKeys = _stabilityTimers.keys
        .where((k) => k.startsWith(prefix))
        .toList(growable: false);
    for (final key in stabilityKeys) {
      _stabilityTimers.remove(key)?.cancel();
    }
  }

  /// Notifies the watcher that a scan started or finished so queued events
  /// coalesce into one follow-up scan after an active scan ends.
  void notifyScanStateChanged() {
    if (_disposed || !_enabled) return;
    if (isScanRunning() || _processingFollowUp) return;
    if (_pausedFollowUpFolders.isEmpty) return;

    final pendingIds = _pausedFollowUpFolders.toList(growable: false);
    _pausedFollowUpFolders.clear();
    unawaited(_runFollowUpScans(pendingIds));
  }

  Future<void> _runFollowUpScans(List<int> folderIds) async {
    if (_disposed || _processingFollowUp) return;
    _processingFollowUp = true;
    try {
      for (final folderId in folderIds) {
        if (_disposed || !_enabled) break;
        if (!_watchedFolders.containsKey(folderId)) continue;
        while (isScanRunning() && !_disposed) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        if (_disposed || !_enabled) break;
        _coalescedPaths.remove(folderId);
        await rescanFolder(folderId);
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'FolderWatcher',
        'Follow-up folder rescan failed',
        e,
        st,
      );
    } finally {
      _processingFollowUp = false;
      if (!_disposed &&
          _enabled &&
          !isScanRunning() &&
          _pausedFollowUpFolders.isNotEmpty) {
        notifyScanStateChanged();
      }
    }
  }

  void _startWatcher(LibraryFolder folder) {
    final folderId = folder.id!;
    _watchedFolders[folderId] = folder;
    try {
      final stream = watchFactory(folder.path);
      // Cancelled cleanly in unwatchFolder / dispose via _subscriptions.
      // ignore: cancel_subscriptions
      final sub = stream.listen(
        (event) => _handleEvent(folder, event),
        onError: (Object error, StackTrace stackTrace) {
          _handleWatcherFailure(folder, error, stackTrace);
        },
        cancelOnError: true,
      );
      _subscriptions[folderId] = sub;
    } catch (error, stackTrace) {
      // ignore-silent: _handleWatcherFailure logs once per folder via AppLogger
      _handleWatcherFailure(folder, error, stackTrace);
    }
  }

  void _handleEvent(LibraryFolder folder, FileSystemEvent event) {
    if (_disposed || !_enabled) return;
    final folderId = folder.id;
    if (folderId == null) return;

    final candidatePaths = <String>[event.path];
    if (event is FileSystemMoveEvent && event.destination != null) {
      candidatePaths.add(event.destination!);
    }

    for (final rawPath in candidatePaths) {
      if (!isRelevantAudioPath(rawPath)) {
        continue;
      }

      final isRemoval = event is FileSystemDeleteEvent ||
          (event is FileSystemMoveEvent && rawPath == event.path);
      if (isRemoval || event.type == FileSystemEvent.delete) {
        _stabilityTimers.remove('$folderId::$rawPath')?.cancel();
        _queueRelevantPath(folderId, rawPath);
      } else {
        _scheduleStabilityCheck(folderId, rawPath);
      }
    }
  }

  void _scheduleStabilityCheck(int folderId, String filePath) {
    final key = '$folderId::$filePath';
    _stabilityTimers.remove(key)?.cancel();

    final initialSize = fileSizeReader(filePath);
    if (initialSize == null) {
      // File may have been deleted before we read its size; let the next scan reconcile.
      _queueRelevantPath(folderId, filePath);
      return;
    }

    var previousSize = initialSize;
    var checks = 0;

    void scheduleNext() {
      if (_disposed || !_enabled) return;
      _stabilityTimers[key] = timerFactory(stabilityCheckInterval, () {
        _stabilityTimers.remove(key);
        if (_disposed || !_enabled) return;
        checks++;

        final currentSize = fileSizeReader(filePath);
        if (currentSize == null) {
          _queueRelevantPath(folderId, filePath);
          return;
        }

        if (currentSize == previousSize || checks >= _maxStabilityChecks) {
          _queueRelevantPath(folderId, filePath);
          return;
        }

        previousSize = currentSize;
        scheduleNext();
      });
    }

    scheduleNext();
  }

  void _queueRelevantPath(int folderId, String filePath) {
    if (_disposed || !_enabled) return;
    (_coalescedPaths[folderId] ??= <String>{}).add(filePath);
    _debounceTimers.remove(folderId)?.cancel();
    _debounceTimers[folderId] = timerFactory(debounceDuration, () {
      _debounceTimers.remove(folderId);
      _flushDebounce(folderId);
    });
  }

  void _flushDebounce(int folderId) {
    if (_disposed || !_enabled) return;
    if (!_watchedFolders.containsKey(folderId)) return;

    if (isScanRunning() || _processingFollowUp) {
      _pausedFollowUpFolders.add(folderId);
      return;
    }

    _coalescedPaths.remove(folderId);
    unawaited(_triggerRescan(folderId));
  }

  Future<void> _triggerRescan(int folderId) async {
    try {
      await rescanFolder(folderId);
    } catch (e, st) {
      AppLogger.instance.warn(
        'FolderWatcher',
        'Watcher-triggered rescan failed for folder $folderId',
        e,
        st,
      );
    }
  }

  void _handleWatcherFailure(
    LibraryFolder folder,
    Object error,
    StackTrace stackTrace,
  ) {
    final folderId = folder.id;
    if (_disposed || folderId == null) return;

    // Tear down subscription & timers without clearing the logged-once guard.
    _debounceTimers.remove(folderId)?.cancel();
    final sub = _subscriptions.remove(folderId);
    if (sub != null) {
      unawaited(sub.cancel());
    }

    if (_loggedFailureFolders.contains(folderId)) {
      return;
    }
    _loggedFailureFolders.add(folderId);

    AppLogger.instance.warn(
      'FolderWatcher',
      'Folder watcher error for "${folder.path}"; triggering fallback rescan',
      error,
      stackTrace,
    );

    if (!_enabled) return;

    if (isScanRunning() || _processingFollowUp) {
      _pausedFollowUpFolders.add(folderId);
    } else {
      unawaited(_triggerRescan(folderId));
    }
  }

  void _cancelAllWatches() {
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();

    for (final timer in _stabilityTimers.values) {
      timer.cancel();
    }
    _stabilityTimers.clear();

    for (final sub in _subscriptions.values) {
      unawaited(sub.cancel());
    }
    _subscriptions.clear();
    _watchedFolders.clear();
    _coalescedPaths.clear();
    _pausedFollowUpFolders.clear();
    _loggedFailureFolders.clear();
  }

  /// Cancels all active subscriptions and timers cleanly.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelAllWatches();
  }
}
