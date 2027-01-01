import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../ui/settings/settings_store.dart';
import '../lyrics/lyrics_controller.dart';
import '../lyrics/lyrics_models.dart';

/// Normalized presentation state for the UI v2 side panel Lyrics tab.
enum LyricsPanelStatus {
  /// Resolving local/embedded/online lyrics.
  loading,

  /// Lyrics feature is disabled in settings.
  off,

  /// No lyrics were found for the current track.
  notFound,

  /// Track is marked instrumental.
  instrumental,

  /// Error occurred while fetching/loading lyrics.
  error,

  /// Time-synchronized lyrics (line-level or word-by-word) are available.
  synced,

  /// Unsynced plain-text lyrics are available.
  unsynced,
}

/// Factory signature for creating injectable one-shot timers in tests.
typedef PanelTimerFactory = Timer Function(
  Duration duration,
  VoidCallback callback,
);

/// UI-agnostic panel state controller wrapping [LyricsController] for the UI v2
/// docked side panel Lyrics tab.
///
/// Reuses [LyricsController]'s existing `activeLineListenable`,
/// `activeWordListenable`, and `wordProgressListenable` without rebuilding line
/// or word synchronization logic.
class LyricsPanelController extends ChangeNotifier {
  /// Auto-follow pause duration after manual user scroll (matches legacy
  /// `LyricsView._pauseAutoFollow` and `stage6-04` §4b).
  static const Duration kManualScrollPauseDuration = Duration(seconds: 4);

  /// Underlying lyrics state & timing controller.
  final LyricsController lyricsController;

  /// Playback controller for click-to-seek and play/pause ticker gating.
  final PlaybackController playbackController;

  /// Optional settings store for `reduceMotion` and `lyricsHighlight` flags.
  final SettingsStore? settingsStore;

  final PanelTimerFactory _timerFactory;
  final List<StreamSubscription<Object?>> _subs = [];
  final ValueNotifier<int> _scrollToActiveLineSignal = ValueNotifier<int>(0);

  bool _autoFollowEnabled = true;
  bool _isAutoFollowPaused = false;
  Timer? _resumeTimer;
  bool _disposed = false;

  /// Creates a [LyricsPanelController].
  LyricsPanelController({
    required this.lyricsController,
    required this.playbackController,
    this.settingsStore,
    PanelTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new {
    lyricsController.addListener(_onDependencyChanged);
    settingsStore?.addListener(_onDependencyChanged);
    _subs.add(playbackController.stateStream.listen((_) => _notify()));
    _subs.add(playbackController.seekStream.listen((_) {
      if (_autoFollowEnabled) {
        resumeAutoFollow();
      }
    }));
  }

  /// Active line index notifier directly reused from [LyricsController].
  ValueListenable<int> get activeLineListenable =>
      lyricsController.activeLineListenable;

  /// Active word index notifier directly reused from [LyricsController].
  ValueListenable<int> get activeWordListenable =>
      lyricsController.activeWordListenable;

  /// Normalized active word progress notifier directly reused from [LyricsController].
  ValueListenable<double> get wordProgressListenable =>
      lyricsController.wordProgressListenable;

  /// Monotonically increasing signal emitted when the UI should scroll back to
  /// the active synced line (e.g. on manual resume or seek).
  ValueListenable<int> get scrollToActiveLineSignal =>
      _scrollToActiveLineSignal;

  /// Current resolved [LyricsDocument], if any.
  LyricsDocument? get document => lyricsController.document;

  /// Normalized panel status mapped from [LyricsController.state].
  LyricsPanelStatus get status {
    final s = lyricsController.state;
    return switch (s) {
      LyricsStateLoading() => LyricsPanelStatus.loading,
      LyricsStateOff() => LyricsPanelStatus.off,
      LyricsStateNotFound() => LyricsPanelStatus.notFound,
      LyricsStateError() => LyricsPanelStatus.error,
      LyricsStateFound(:final document) => switch (document.kind) {
          LyricsKind.synced => LyricsPanelStatus.synced,
          LyricsKind.plain => LyricsPanelStatus.unsynced,
          LyricsKind.instrumental => LyricsPanelStatus.instrumental,
        },
    };
  }

  /// Source of the active lyrics document (`local`, `embedded`, `lrclib`), if any.
  LyricsSourceOrigin? get source => document?.source;

  /// Whether the active synced document carries word-by-word timing spans.
  bool get hasWordTiming => document?.hasWordTiming ?? false;

  /// Whether word-level highlighting is enabled in settings.
  bool get isWordHighlightEnabled =>
      (settingsStore?.settings.lyricsHighlight ?? 'word') == 'word';

  /// Whether reduced motion is active in settings.
  bool get reduceMotion => settingsStore?.settings.reduceMotion ?? false;

  /// Whether playback is currently active.
  bool get isPlaying =>
      playbackController.currentState == PlaybackState.playing;

  /// Whether a high-frequency word-progress ticker is allowed to run.
  /// Strictly `false` while paused or when reduced motion is enabled.
  bool get shouldRunWordTicker =>
      isPlaying &&
      !reduceMotion &&
      status == LyricsPanelStatus.synced &&
      hasWordTiming &&
      isWordHighlightEnabled;

  /// Whether auto-follow scrolling is enabled overall.
  bool get autoFollowEnabled => _autoFollowEnabled;

  /// Whether auto-follow is temporarily paused due to manual user scrolling.
  bool get isAutoFollowPaused => _isAutoFollowPaused;

  /// Effective auto-follow state (true only when enabled and not paused).
  bool get isActivelyFollowing => _autoFollowEnabled && !_isAutoFollowPaused;

  /// Current per-track lyrics sync offset in milliseconds.
  int get offsetMs => lyricsController.offsetMs;

  /// Whether the timing offset badge should be displayed (`offsetMs != 0`).
  bool get showTimingOffsetBadge => offsetMs != 0;

  /// Enables or disables auto-follow scrolling.
  void setAutoFollowEnabled(bool enabled) {
    if (_disposed || _autoFollowEnabled == enabled) return;
    _autoFollowEnabled = enabled;
    if (!enabled) {
      _resumeTimer?.cancel();
      _resumeTimer = null;
      _isAutoFollowPaused = false;
    } else if (_isAutoFollowPaused) {
      resumeAutoFollow();
      return;
    }
    _notify();
  }

  /// Pauses auto-follow on manual user scroll and schedules automatic resume
  /// after [kManualScrollPauseDuration] (4 s), resetting the timer on repeated
  /// scroll gestures.
  void onUserScroll() {
    if (_disposed || !_autoFollowEnabled) return;
    final wasPaused = _isAutoFollowPaused;
    _isAutoFollowPaused = true;
    _resumeTimer?.cancel();
    _resumeTimer = _timerFactory(kManualScrollPauseDuration, () {
      if (_disposed) return;
      _resumeTimer = null;
      _isAutoFollowPaused = false;
      _scrollToActiveLineSignal.value++;
      _notify();
    });
    if (!wasPaused) {
      _notify();
    }
  }

  /// Immediately resumes auto-follow (e.g. tapping the "Sync" chip) and
  /// triggers a scroll back to the active line.
  void resumeAutoFollow() {
    if (_disposed) return;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _autoFollowEnabled = true;
    _isAutoFollowPaused = false;
    _scrollToActiveLineSignal.value++;
    _notify();
  }

  /// Seeks playback to [line]'s timestamp when synced.
  Future<void> seekToLine(LyricsLine line) async {
    if (_disposed || status != LyricsPanelStatus.synced) return;
    final target = Duration(milliseconds: line.startMs.clamp(0, 1 << 30));
    try {
      await playbackController.seek(target);
      if (_autoFollowEnabled) {
        resumeAutoFollow();
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'LyricsPanelController',
        'seekToLine failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Retries lyrics lookup via [LyricsController].
  void retry() {
    if (_disposed) return;
    lyricsController.retry();
  }

  void _onDependencyChanged() {
    _notify();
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
    _resumeTimer?.cancel();
    _resumeTimer = null;
    lyricsController.removeListener(_onDependencyChanged);
    settingsStore?.removeListener(_onDependencyChanged);
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    _scrollToActiveLineSignal.dispose();
    super.dispose();
  }
}
