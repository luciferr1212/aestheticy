import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';

/// UI-agnostic controller for the UI v2 docked side panel Queue tab.
///
/// Extracts queue presentation, history ("earlier") toggle, selection,
/// reorder/remove/clear forwarding, and scroll-to-current signalling from
/// `lib/ui/queue/queue_content.dart` without modifying the legacy widget or
/// mutating [PlaybackQueue] directly.
class QueuePanelController extends ChangeNotifier {
  /// Core playback coordinator that owns all queue mutations.
  final PlaybackController playbackController;

  final List<StreamSubscription<Object?>> _subs = [];
  final ValueNotifier<int> _scrollToCurrentSignal = ValueNotifier<int>(0);
  final Set<int> _selectedEntryIds = <int>{};

  bool _showEarlier = false;
  int? _selectedEntryId;
  bool _disposed = false;

  /// Creates a [QueuePanelController].
  QueuePanelController({
    required this.playbackController,
    bool initialShowEarlier = false,
  }) : _showEarlier = initialShowEarlier {
    final initialId = playbackController.queue.currentEntry?.id;
    _selectedEntryId = initialId;
    if (initialId != null) {
      _selectedEntryIds.add(initialId);
    }

    _subs.add(playbackController.queueChangeStream.listen((_) {
      _pruneSelection();
      _notify();
    }));
    _subs.add(playbackController.currentStream.listen((_) {
      _pruneSelection();
      _scrollToCurrentSignal.value++;
      _notify();
    }));
    _subs.add(playbackController.stateStream.listen((_) => _notify()));
  }

  /// All entries in active playback order.
  List<QueueEntry> get entries => playbackController.queue.entries;

  /// Active queue index of the currently playing track, or `-1` when empty.
  int get currentIndex => playbackController.queue.currentIndex;

  /// Currently active queue entry, or `null` when empty.
  QueueEntry? get currentEntry => playbackController.queue.currentEntry;

  /// Entries played earlier in the current queue (before [currentIndex]).
  List<QueueEntry> get earlierEntries {
    final list = entries;
    final idx = currentIndex;
    if (idx <= 0 || list.isEmpty) return const [];
    return List.unmodifiable(list.sublist(0, idx.clamp(0, list.length)));
  }

  /// Upcoming entries after [currentIndex].
  List<QueueEntry> get upcomingEntries {
    final list = entries;
    final idx = currentIndex;
    if (list.isEmpty) return const [];
    final start = idx < 0 ? 0 : idx + 1;
    if (start >= list.length) return const [];
    return List.unmodifiable(list.sublist(start));
  }

  /// Whether there are earlier/history entries before [currentIndex].
  bool get hasEarlier => earlierEntries.isNotEmpty;

  /// Whether the earlier/history section is currently expanded.
  bool get showEarlier => _showEarlier;

  /// Whether the queue has no entries.
  bool get isEmpty => entries.isEmpty;

  /// Whether playback is currently active.
  bool get isPlaying =>
      playbackController.currentState == PlaybackState.playing;

  /// Monotonically increasing signal emitted when the list should scroll to
  /// [currentEntry].
  ValueListenable<int> get scrollToCurrentSignal => _scrollToCurrentSignal;

  /// Currently focused/selected entry ID, if any.
  int? get selectedEntryId => _selectedEntryId;

  /// Unmodifiable set of selected entry IDs.
  Set<int> get selectedEntryIds => Set.unmodifiable(_selectedEntryIds);

  /// Toggles visibility of earlier/history queue entries.
  void toggleEarlier() {
    if (_disposed) return;
    _showEarlier = !_showEarlier;
    if (!_showEarlier) {
      _pruneSelection();
    }
    _notify();
  }

  /// Explicitly requests the UI to scroll to the currently playing item.
  void requestScrollToCurrent() {
    if (_disposed) return;
    _scrollToCurrentSignal.value++;
  }

  /// Selects a single queue entry by [entryId].
  void selectEntry(int entryId) {
    if (_disposed) return;
    _selectedEntryId = entryId;
    _selectedEntryIds
      ..clear()
      ..add(entryId);
    _notify();
  }

  /// Clears all selected entry IDs.
  void clearSelection() {
    if (_disposed) return;
    _selectedEntryId = null;
    _selectedEntryIds.clear();
    _notify();
  }

  /// Jumps playback to the track at active [queueIndex].
  Future<void> jumpToIndex(int queueIndex) async {
    if (_disposed || queueIndex < 0 || queueIndex >= entries.length) return;
    try {
      await playbackController.playTrack(queueIndex);
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QueuePanelController',
        'jumpToIndex failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Reorders an item within [upcomingEntries] from [oldUpcomingIndex] to
  /// [newUpcomingIndex]. When [alreadyAdjusted] is `false` (legacy `onReorder`
  /// convention), [newUpcomingIndex] is decremented when moving downward.
  Future<void> reorderUpcoming(
    int oldUpcomingIndex,
    int newUpcomingIndex, {
    bool alreadyAdjusted = false,
  }) async {
    if (_disposed) return;
    final upcoming = upcomingEntries;
    if (oldUpcomingIndex < 0 || oldUpcomingIndex >= upcoming.length) return;

    var adjustedNew = newUpcomingIndex;
    if (!alreadyAdjusted && adjustedNew > oldUpcomingIndex) {
      adjustedNew -= 1;
    }
    adjustedNew = adjustedNew.clamp(0, upcoming.length - 1);
    if (oldUpcomingIndex == adjustedNew) return;

    final baseOffset = currentIndex < 0 ? 0 : currentIndex + 1;
    final fromQueueIndex = baseOffset + oldUpcomingIndex;
    final toQueueIndex = baseOffset + adjustedNew;

    try {
      await playbackController.moveInQueue(fromQueueIndex, toQueueIndex);
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QueuePanelController',
        'reorderUpcoming failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Removes a single entry by its stable [entryId].
  Future<void> removeEntry(int entryId) async {
    if (_disposed) return;
    try {
      await playbackController.removeEntryFromQueue(entryId);
      _pruneSelection();
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QueuePanelController',
        'removeEntry failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Removes all currently selected entries.
  Future<void> removeSelected() async {
    if (_disposed || _selectedEntryIds.isEmpty) return;
    final targets = Set<int>.of(_selectedEntryIds);
    try {
      await playbackController.removeEntriesFromQueue(targets);
      _pruneSelection();
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QueuePanelController',
        'removeSelected failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Clears all upcoming tracks while keeping the currently playing track active.
  Future<void> clearUpcoming() async {
    if (_disposed) return;
    try {
      await playbackController.clearUpcoming();
      _pruneSelection();
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QueuePanelController',
        'clearUpcoming failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Stops playback and clears the entire queue.
  Future<void> clearAll() async {
    if (_disposed) return;
    try {
      await playbackController.clearQueue();
      _pruneSelection();
      _notify();
    } catch (e, st) {
      AppLogger.instance.warn(
        'QueuePanelController',
        'clearAll failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  void _pruneSelection() {
    final list = entries;
    final idx = currentIndex;
    final minVisible = (list.isEmpty || idx <= 0 || _showEarlier)
        ? 0
        : idx.clamp(0, list.length - 1);
    final visibleIds = <int>{
      for (var i = minVisible; i < list.length; i++) list[i].id,
    };

    _selectedEntryIds.removeWhere((id) => !visibleIds.contains(id));
    if (_selectedEntryId != null && !visibleIds.contains(_selectedEntryId)) {
      _selectedEntryId =
          _selectedEntryIds.isNotEmpty ? _selectedEntryIds.first : null;
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    _scrollToCurrentSignal.dispose();
    super.dispose();
  }
}
