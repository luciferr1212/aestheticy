import 'dart:async';

import 'package:flutter/foundation.dart';

import '../diagnostics/app_logger.dart';
import '../library/file_path_utils.dart';
import '../library/sort_key.dart';
import 'launch_args.dart';

/// Timer builder signature used by [OpenFilesCoalescer] (injectable in tests).
typedef CoalescerTimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

/// Callback invoked once per coalesced window with deduplicated, naturally
/// sorted file paths and whether any forwarded secondary launch requested
/// bringing the window to the front.
typedef OpenFilesFlushCallback = Future<void> Function(
  List<String> paths, {
  required bool bringToFront,
});

/// Coalesces cold-start `initialOpenFilePaths` and forwarded single-instance
/// launch argument batches inside a sliding quiet window ([defaultQuietWindow])
/// bounded by a hard maximum ([defaultMaxWindow]).
///
/// Explorer launches one process per selected file when using "Open with".
/// Collecting those bursts into one deduplicated, naturally sorted list lets
/// `OpenFilesHandler.openPaths` execute once and bring the window forward once,
/// while serializing any consecutive flushes so `openPaths` calls never overlap.
class OpenFilesCoalescer {
  /// Default quiet period after the latest incoming batch before flushing.
  static const Duration defaultQuietWindow = Duration(milliseconds: 700);

  /// Hard upper bound from the first batch in a window until flush.
  static const Duration defaultMaxWindow = Duration(seconds: 3);

  final OpenFilesFlushCallback onFlush;
  final Duration quietWindow;
  final Duration maxWindow;
  final DateTime Function() _clock;
  final CoalescerTimerFactory _timerFactory;
  final List<String> Function(List<String> rawArgs) _parseArgs;
  final AppLogger _logger;

  final List<String> _pendingPaths = [];
  final Set<String> _pendingKeys = {};
  bool _pendingBringToFront = false;
  DateTime? _windowStartedAt;
  Timer? _quietTimer;
  Future<void> _flushChain = Future<void>.value();
  bool _disposed = false;

  /// Creates an [OpenFilesCoalescer].
  OpenFilesCoalescer({
    required this.onFlush,
    this.quietWindow = defaultQuietWindow,
    this.maxWindow = defaultMaxWindow,
    DateTime Function()? clock,
    CoalescerTimerFactory? timerFactory,
    List<String> Function(List<String> rawArgs)? parseArgs,
    AppLogger? logger,
  })  : _clock = clock ?? DateTime.now,
        _timerFactory = timerFactory ?? Timer.new,
        _parseArgs = parseArgs ?? _defaultParseArgs,
        _logger = logger ?? AppLogger.instance;

  static List<String> _defaultParseArgs(List<String> rawArgs) {
    return LaunchArgs.parse(rawArgs).filePaths;
  }

  /// Future representing all queued serialized flushes so far (for testing).
  @visibleForTesting
  Future<void> get pendingFlush => _flushChain;

  /// Adds cold-start file paths parsed during initial startup.
  void addInitialPaths(List<String> paths) {
    if (_disposed || paths.isEmpty) return;
    _addUniquePaths(paths);
    if (_pendingPaths.isEmpty) return;
    _rescheduleTimer();
  }

  /// Adds validated audio file paths from a main-window drag-and-drop operation.
  ///
  /// Reuses the coalescer window so one drop triggers a single serialized
  /// `openPaths` call while respecting `openFilesBehavior`.
  void addDroppedPaths(List<String> paths) {
    if (_disposed || paths.isEmpty) return;
    _addUniquePaths(paths);
    if (_pendingPaths.isEmpty) return;
    _rescheduleTimer();
  }

  /// Adds raw CLI arguments forwarded from a secondary launch.
  void addRawArgs(List<String> rawArgs) {
    if (_disposed) return;
    final parsedPaths = _parseArgs(rawArgs);
    _addUniquePaths(parsedPaths);
    _pendingBringToFront = true;
    _rescheduleTimer();
  }

  void _addUniquePaths(List<String> paths) {
    for (final path in paths) {
      if (path.isEmpty) continue;
      final key = FilePathUtils.canonicalKey(path);
      if (key.isEmpty || !_pendingKeys.add(key)) {
        continue;
      }
      _pendingPaths.add(path);
    }
  }

  void _rescheduleTimer() {
    _quietTimer?.cancel();
    _quietTimer = null;

    final now = _clock();
    final start = _windowStartedAt ??= now;
    final elapsed = now.difference(start);
    final remainingMax = maxWindow - elapsed;
    if (remainingMax <= Duration.zero) {
      _triggerFlush();
      return;
    }

    final delay = quietWindow <= remainingMax ? quietWindow : remainingMax;
    _quietTimer = _timerFactory(delay, _triggerFlush);
  }

  void _triggerFlush() {
    if (_disposed) return;
    _quietTimer?.cancel();
    _quietTimer = null;

    final mergedPaths = List<String>.of(_pendingPaths);
    mergedPaths.sort(_comparePathsNaturally);
    final bringToFront = _pendingBringToFront;

    _pendingPaths.clear();
    _pendingKeys.clear();
    _pendingBringToFront = false;
    _windowStartedAt = null;

    if (mergedPaths.isEmpty && !bringToFront) {
      return;
    }

    final immutablePaths = List<String>.unmodifiable(mergedPaths);
    _flushChain = _flushChain.then((_) async {
      if (_disposed) return;
      try {
        await onFlush(immutablePaths, bringToFront: bringToFront);
      } catch (e, st) {
        _logger.warn(
          'OpenFiles',
          'Coalesced open-files flush failed (${e.runtimeType})',
          e,
          st,
        );
      }
    });
  }

  static int _comparePathsNaturally(String a, String b) {
    final keyA = FilePathUtils.canonicalKey(a);
    final keyB = FilePathUtils.canonicalKey(b);
    final cmp = SortKey.compare(
      keyA,
      keyB,
      ignoreLeadingArticles: false,
    );
    if (cmp != 0) return cmp;
    return a.compareTo(b);
  }

  /// Cancels any pending window timer and clears buffered paths.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _quietTimer?.cancel();
    _quietTimer = null;
    _pendingPaths.clear();
    _pendingKeys.clear();
    _pendingBringToFront = false;
    _windowStartedAt = null;
  }
}
