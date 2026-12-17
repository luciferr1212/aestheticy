import 'dart:async';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'saved_session.dart';
import 'session_store.dart';

/// Monitors playback queue and state, saving snapshots to [SessionStore].
class SessionSaver {
  final PlaybackController controller;
  final SessionStore sessionStore;
  final SettingsStore settingsStore;
  final DateTime Function() clock;

  final List<StreamSubscription<dynamic>> _subs = [];
  Duration _lastPosition = Duration.zero;
  String? _lastPositionUri;
  int? _lastPositionEntryId;
  DateTime? _lastPositionSaveTime;
  bool _disposing = false;
  bool _disposed = false;
  Future<void>? _disposeFuture;

  /// Creates a [SessionSaver].
  SessionSaver({
    required this.controller,
    required this.sessionStore,
    required this.settingsStore,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now {
    _lastPositionSaveTime = this.clock();
    final armed = controller.armedResumePosition;
    if (armed != null) {
      _lastPosition = armed;
      _lastPositionUri = controller.queue.current?.uri;
      _lastPositionEntryId = controller.queue.currentEntry?.id;
    } else if (sessionStore.session.isNotEmpty &&
        sessionStore.session.positionMs > 0) {
      _lastPosition = Duration(milliseconds: sessionStore.session.positionMs);
      _lastPositionUri = sessionStore.session.currentUri;
      _lastPositionEntryId = sessionStore.session.currentEntryId;
    } else if (controller.engine.currentPosition > Duration.zero) {
      _lastPosition = controller.engine.currentPosition;
      _lastPositionUri = controller.queue.current?.uri;
      _lastPositionEntryId = controller.queue.currentEntry?.id;
    }

    _subs.add(controller.currentStream.listen((source) {
      if (_disposed || _disposing) return;
      final currentEntryId = controller.queue.currentEntry?.id;
      if (source != null &&
          (source.uri != _lastPositionUri ||
              (currentEntryId != null &&
                  currentEntryId != _lastPositionEntryId))) {
        if (controller.armedResumePosition != null &&
            source.uri == controller.queue.current?.uri &&
            controller.currentState == PlaybackState.idle) {
          _lastPosition = controller.armedResumePosition!;
        } else {
          _lastPosition = Duration.zero;
        }
        _lastPositionUri = source.uri;
        _lastPositionEntryId = currentEntryId;
      }
      saveSnapshot(debounce: false);
    }));

    _subs.add(controller.stateStream.listen((state) {
      if (state == PlaybackState.paused ||
          state == PlaybackState.idle ||
          state == PlaybackState.completed) {
        saveSnapshot(debounce: false);
      }
    }));

    _subs.add(controller.seekStream.listen((pos) {
      _lastPosition = pos;
      _lastPositionUri = controller.queue.current?.uri;
      _lastPositionEntryId = controller.queue.currentEntry?.id;
      saveSnapshot(debounce: false);
    }));

    _subs.add(controller.queueChangeStream.listen((_) {
      saveSnapshot(debounce: false);
    }));

    _subs.add(controller.engine.positionStream.listen(_onPosition));
  }

  void _onPosition(Duration pos) {
    if (_disposed || _disposing) return;
    if (pos == Duration.zero &&
        (controller.currentState == PlaybackState.idle ||
            controller.currentState == PlaybackState.completed)) {
      // Do not overwrite non-zero position with zero while idle or completed
      return;
    }

    final currentTrack = controller.queue.current;
    final currentEntryId = controller.queue.currentEntry?.id;
    final trackChanged = currentTrack != null &&
        (currentTrack.uri != _lastPositionUri ||
            (currentEntryId != null &&
                currentEntryId != _lastPositionEntryId));
    if (trackChanged && !controller.isCurrentTrackOpened) {
      // Ignore position ticks from the outgoing track while switching.
      return;
    }
    if (pos == Duration.zero &&
        currentTrack != null &&
        !trackChanged &&
        _lastPosition > Duration.zero) {
      // Do not overwrite non-zero position with zero for the same track
      return;
    }

    _lastPosition = pos;
    _lastPositionUri = currentTrack?.uri;
    _lastPositionEntryId = currentEntryId;

    if (controller.currentState == PlaybackState.playing) {
      final now = clock();
      if (_lastPositionSaveTime == null ||
          now.difference(_lastPositionSaveTime!).inSeconds >= 3) {
        _lastPositionSaveTime = now;
        saveSnapshot(debounce: true);
      }
    }
  }

  SavedSession _buildSessionSnapshot() {
    final currentTrack = controller.queue.current;
    final currentEntryId = controller.queue.currentEntry?.id;
    final syncPos = controller.engine.currentPosition;

    if (currentTrack != null) {
      final trackChanged = currentTrack.uri != _lastPositionUri ||
          (currentEntryId != null && currentEntryId != _lastPositionEntryId);
      if (trackChanged) {
        // Track changed: position belongs only to the new track (never outgoing).
        if (controller.armedResumePosition != null &&
            currentTrack.uri == controller.queue.current?.uri &&
            controller.currentState == PlaybackState.idle) {
          _lastPosition = controller.armedResumePosition!;
        } else if (controller.isCurrentTrackOpened &&
            syncPos > Duration.zero) {
          _lastPosition = syncPos;
        } else {
          _lastPosition = Duration.zero;
        }
        _lastPositionUri = currentTrack.uri;
        _lastPositionEntryId = currentEntryId;
      } else {
        // Same track: read synchronously from engine.currentPosition,
        // and never write a zero position over a non-zero one for the same track.
        if (controller.isCurrentTrackOpened && syncPos > Duration.zero) {
          _lastPosition = syncPos;
        } else if (syncPos > Duration.zero &&
            controller.openedUri == null &&
            controller.currentState != PlaybackState.idle) {
          _lastPosition = syncPos;
        } else if (_lastPosition == Duration.zero &&
            controller.armedResumePosition != null) {
          _lastPosition = controller.armedResumePosition!;
        }
      }
    } else {
      _lastPositionUri = null;
      _lastPositionEntryId = null;
      // Nothing is loaded: keep armed-resume position
      if (controller.armedResumePosition != null) {
        _lastPosition = controller.armedResumePosition!;
      }
    }

    final persistentEntries = controller.queue.entries
        .where((entry) => !entry.source.isTransient)
        .toList();

    if (persistentEntries.isEmpty) {
      return SavedSession(
        queue: const [],
        currentIndex: 0,
        currentEntryId: null,
        currentUri: null,
        positionMs: 0,
        shuffle: controller.queue.isShuffled,
        repeatMode: controller.queue.repeatMode.name,
        savedAt: clock().toUtc(),
      );
    }

    final currentEntry = controller.queue.currentEntry;
    final activePersistentIndex = currentEntry == null
        ? -1
        : persistentEntries.indexWhere((e) => e.id == currentEntry.id);
    final savedIndex =
        activePersistentIndex >= 0 ? activePersistentIndex : 0;
    final savedEntry = persistentEntries[savedIndex];
    final savedPosMs =
        activePersistentIndex >= 0 ? _lastPosition.inMilliseconds : 0;

    final queueItems = persistentEntries.map((entry) {
      return SavedSessionItem(
        entryId: entry.id,
        uri: entry.source.uri,
        extras: entry.source.extras,
        isUserQueued: entry.isUserQueued,
      );
    }).toList();

    return SavedSession(
      queue: queueItems,
      currentIndex: savedIndex,
      currentEntryId: savedEntry.id,
      currentUri: savedEntry.source.uri,
      positionMs: savedPosMs,
      shuffle: controller.queue.isShuffled,
      repeatMode: controller.queue.repeatMode.name,
      savedAt: clock().toUtc(),
    );
  }

  /// Takes a snapshot of active queue, position, and modes, then persists it.
  void saveSnapshot({bool debounce = true}) {
    if (_disposed || _disposing) return;
    if (!settingsStore.settings.resumeSession) return;

    final session = _buildSessionSnapshot();
    sessionStore.save(session, debounce: debounce);
  }

  /// Takes a snapshot and flushes it to disk synchronously.
  void saveSnapshotSync() {
    if (_disposed || _disposing) return;
    if (!settingsStore.settings.resumeSession) return;

    final session = _buildSessionSnapshot();
    sessionStore.saveSync(session);
  }

  /// Cancels all subscriptions and writes final snapshot to disk.
  Future<void> dispose() {
    if (_disposeFuture != null) return _disposeFuture!;
    final future = _disposeInternal();
    _disposeFuture = future;
    return future;
  }

  Future<void> _disposeInternal() async {
    if (_disposed || _disposing) return;
    _disposing = true;
    try {
      Future<void>? saveFuture;
      if (settingsStore.settings.resumeSession) {
        final session = _buildSessionSnapshot();
        saveFuture = sessionStore.saveAndFlush(session);
      }
      for (final s in _subs) {
        await s.cancel();
      }
      _subs.clear();
      if (saveFuture != null) {
        await saveFuture;
      }
    } finally {
      _disposed = true;
      _disposing = false;
    }
  }
}
