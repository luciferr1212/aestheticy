/// High-level playback controller: wires [AudioEngine] + [PlaybackQueue].
///
/// Pure Dart — depends only on the abstract [AudioEngine] and the
/// pure-Dart [PlaybackQueue]. No audio-package imports.
library;

import 'dart:async';
import 'dart:math' as math;

import '../diagnostics/app_logger.dart';
import 'audio_engine.dart';
import 'audio_models.dart';
import 'playback/playback_fade_handler.dart';
import 'playback/playback_gapless_preloader.dart';
import 'playback/playback_play_source_tracker.dart';
import 'playback/playback_queue_operations.dart';
import 'playback/playback_resume_state.dart';
import 'playback_queue.dart';

/// Coordinates the [AudioEngine] with a [PlaybackQueue]: auto-advances
/// tracks, preloads the next item for gapless transitions, skips
/// past errors without crashing, and manages smooth fade transitions.
class PlaybackController {
  /// Default timer cadence for fade gain envelopes (~60 Hz).
  static const Duration kDefaultFadeTickInterval = Duration(milliseconds: 16);

  /// Fade-in duration when starting a track from silence or after a switch.
  static const Duration kStartFadeInDuration = Duration(milliseconds: 250);

  /// Fade-in duration when resuming a paused track.
  static const Duration kResumeFadeInDuration = Duration(milliseconds: 120);

  /// Fade-out duration before a manual track switch while playing.
  static const Duration kSwitchFadeOutDuration = Duration(milliseconds: 120);

  /// Silent gap held at zero gain between outgoing fade-out and incoming open.
  static const Duration kSwitchGapDuration = Duration(milliseconds: 60);

  /// Fade-out duration before pausing an actively playing track.
  static const Duration kPauseFadeOutDuration = Duration(milliseconds: 100);

  /// Fade-out duration before stopping playback.
  static const Duration kStopFadeOutDuration = Duration(milliseconds: 100);

  /// Hard upper bound for stop/shutdown fade-out so exit stays responsive.
  static const Duration kStopMaxFadeOutDuration = Duration(milliseconds: 130);

  /// Allowed play-event origin sources stored in `play_events.source`.
  static const Set<String> allowedPlaySources =
      PlaybackPlaySourceTracker.allowedPlaySources;

  /// The underlying audio engine (real or fake).
  final AudioEngine engine;

  /// The playback queue.
  final PlaybackQueue queue;

  /// Timer cadence used for fade gain interpolation.
  final Duration fadeTickInterval;

  final List<StreamSubscription<dynamic>> _subs = [];

  final _stateCtrl = StreamController<PlaybackState>.broadcast();
  final _currentCtrl = StreamController<AudioSource?>.broadcast();
  final _errorCtrl = StreamController<AudioError>.broadcast();
  final _seekCtrl = StreamController<Duration>.broadcast();
  final _queueChangeCtrl = StreamController<void>.broadcast();
  final _deviceLossCtrl = StreamController<AudioDevice>.broadcast();
  final _stopAfterCtrl = StreamController<int?>.broadcast();

  /// Whether playback automatically pauses immediately if an explicitly
  /// selected output device disconnects or becomes unavailable.
  bool pauseOnDeviceLoss = true;

  PlaybackState _currentState = PlaybackState.idle;
  Duration _currentPosition = Duration.zero;
  String? _openedUri;
  int? _openedEntryId;
  String? _lastEmittedUri;
  int? _lastEmittedEntryId;
  int _consecutiveFatalErrors = 0;
  bool _isSwitchingTrack = false;
  bool _isOpeningEngine = false;
  bool _isAdvancing = false;
  bool _awaitingEngineOpenInAdvance = false;
  AudioError? _pendingAdvanceStreamError;
  bool _isHandlingDeviceLoss = false;
  bool _disposed = false;
  int? _stopAfterEntryId;

  late final PlaybackFadeHandler _fadeHandler;
  late final PlaybackGaplessPreloader _preloader;
  final PlaybackResumeState _resumeState = PlaybackResumeState();
  final PlaybackPlaySourceTracker _playSourceTracker =
      PlaybackPlaySourceTracker();
  late final PlaybackQueueOperations _queueOps;

  /// Creates a controller wired to [engine] and [queue].
  ///
  /// Defaults [fadeProfile] to [FadeProfile.off] for zero-delay standalone callers;
  /// app startup synchronizes this flag from `AppSettings.fadeProfile`.
  /// Call [init] before using.
  PlaybackController({
    required this.engine,
    required this.queue,
    FadeProfile? fadeProfile,
    bool smoothTransitions = false,
    this.fadeTickInterval = kDefaultFadeTickInterval,
  }) {
    final initialProfile =
        fadeProfile ?? (smoothTransitions ? FadeProfile.soft : FadeProfile.off);
    _fadeHandler = PlaybackFadeHandler(
      engine: engine,
      fadeTickInterval: fadeTickInterval,
      isDisposed: () => _disposed,
      initialProfile: initialProfile,
    );
    _preloader = PlaybackGaplessPreloader(
      engine: engine,
      queue: queue,
      isDisposed: () => _disposed,
      emitError: _errorCtrl.add,
      isStopAfterArmed: () => isStopAfterCurrentArmed,
      hasCurrentTrack: () => _openedUri != null,
    );
    _queueOps = PlaybackQueueOperations(
      queue: queue,
      fadeHandler: _fadeHandler,
      preloader: _preloader,
      resumeState: _resumeState,
      playSourceTracker: _playSourceTracker,
      resetFatalErrors: () => _consecutiveFatalErrors = 0,
      resetCurrentPosition: _beginTrackSwitch,
      notifyQueueChanged: notifyQueueChanged,
      getOpenedUri: () => _openedUri,
      getPlaybackState: () => _currentState,
      emitCurrent: (source) => _emitCurrent(source),
      clearOpenedTrack: _clearOpenedState,
      switchTrackInternal: _switchTrackInternal,
      stopInternal: _stopInternal,
      stop: stop,
    );
  }

  /// The active transition fade profile.
  FadeProfile get fadeProfile => _fadeHandler.fadeProfile;

  /// Origin source label (`album`, `artist`, `playlist`, `favorites`,
  /// `search`, `queue`, `mini`, or `unknown`) for the current playback context.
  String get currentPlaySource => _playSourceTracker.currentPlaySource;

  /// Updates the active transition fade profile.
  ///
  /// Takes effect on the next transition, never in the middle of a running fade.
  set fadeProfile(FadeProfile value) {
    _fadeHandler.fadeProfile = value;
  }

  /// Whether smooth volume fade transitions are applied on transport actions.
  bool get smoothTransitions => _fadeHandler.smoothTransitions;

  /// Updates whether smooth volume fade transitions are enabled.
  set smoothTransitions(bool value) {
    _fadeHandler.smoothTransitions = value;
  }

  // ── Lifecycle ───────────────────────────────────────────────────────

  /// Initializes the controller and starts listening to engine events.
  Future<void> init() async {
    _subs.add(engine.playbackStateStream.listen(_onPlaybackState));
    _subs.add(engine.positionStream.listen((pos) {
      if (_isSwitchingTrack) {
        if (!_isOpeningEngine &&
            _currentState == PlaybackState.playing &&
            pos > Duration.zero &&
            _openedEntryId != null &&
            queue.currentEntry?.id == _openedEntryId) {
          _isSwitchingTrack = false;
        } else {
          return;
        }
      }
      _currentPosition = pos;
      if (pos > Duration.zero) _consecutiveFatalErrors = 0;
    }));
    _subs.add(engine.durationStream.listen(_checkArmedResume));
    _subs.add(engine.errorStream.listen(_onError));
    _subs.add(engine.deviceLossStream.listen(_onDeviceLost));
  }

  void _checkArmedResume([Duration? dur]) {
    _resumeState.checkArmedResume(
      dur: dur,
      engineDuration: engine.currentDuration,
      openedUri: _openedUri,
      currentQueueUri: queue.current?.uri,
      seekEngine: engine.seek,
    );
  }

  /// Tears down subscriptions and timers. Does **not** dispose the engine.
  Future<void> dispose() async {
    _disposed = true;
    _fadeHandler.dispose();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _stateCtrl.close();
    await _currentCtrl.close();
    await _errorCtrl.close();
    await _seekCtrl.close();
    await _queueChangeCtrl.close();
    await _deviceLossCtrl.close();
    await _stopAfterCtrl.close();
  }

  // ── Streams ─────────────────────────────────────────────────────────

  /// The playback state of the currently playing track.
  Stream<PlaybackState> get stateStream => _stateCtrl.stream;

  /// Current playback state snapshot.
  PlaybackState get currentState => _currentState;

  /// Emits whenever the current track changes (including `null` when
  /// the queue ends).
  Stream<AudioSource?> get currentStream => _currentCtrl.stream;

  /// Errors that occurred during playback.
  Stream<AudioError> get errorStream => _errorCtrl.stream;

  /// Seeks that occurred on this controller.
  Stream<Duration> get seekStream => _seekCtrl.stream;

  /// Emits whenever the playback queue is modified.
  Stream<void> get queueChangeStream => _queueChangeCtrl.stream;

  /// Emits the lost [AudioDevice] when playback is paused because an
  /// explicitly selected output device disappeared or became unavailable.
  Stream<AudioDevice> get deviceLossStream => _deviceLossCtrl.stream;

  /// Emits the armed queue entry id for stop-after-current-track, or `null` when disarmed.
  Stream<int?> get stopAfterStream => _stopAfterCtrl.stream;

  /// Queue entry id currently armed for stop-after-current-track, or `null`.
  int? get stopAfterEntryId => _stopAfterEntryId;

  /// Whether stop-after-current-track is currently armed for [queue.currentEntry].
  bool get isStopAfterCurrentArmed =>
      _stopAfterEntryId != null && queue.currentEntry?.id == _stopAfterEntryId;

  /// Whether stop-after-current-track is armed specifically for queue [entryId].
  bool isStopAfterArmedFor(int entryId) =>
      _stopAfterEntryId != null && _stopAfterEntryId == entryId;

  /// Arms or disarms stop-after-current-track for the active queue entry,
  /// updating gapless preloading accordingly.
  Future<void> setStopAfterCurrent(bool armed) async {
    if (_disposed) return;
    if (armed) {
      final current = queue.currentEntry;
      if (current == null) return;
      if (_stopAfterEntryId == current.id) return;
      _stopAfterEntryId = current.id;
      _stopAfterCtrl.add(_stopAfterEntryId);
      await _preloader.preloadNext();
    } else {
      if (_stopAfterEntryId == null) return;
      _stopAfterEntryId = null;
      _stopAfterCtrl.add(null);
      await _preloader.preloadNext();
    }
  }

  /// Toggles stop-after-current-track for the active queue entry.
  Future<void> toggleStopAfterCurrent() =>
      setStopAfterCurrent(!isStopAfterCurrentArmed);

  void _clearStopAfterIfNeeded({bool onlyIfMismatch = false}) {
    final armedId = _stopAfterEntryId;
    if (armedId == null) return;
    if (onlyIfMismatch && queue.currentEntry?.id == armedId) return;
    _stopAfterEntryId = null;
    if (!_disposed) {
      _stopAfterCtrl.add(null);
    }
  }

  /// Notifies listeners that the queue has changed.
  void notifyQueueChanged() {
    _clearStopAfterIfNeeded(onlyIfMismatch: true);
    if (!_disposed) {
      _queueChangeCtrl.add(null);
    }
  }

  /// Restores a saved queue snapshot without re-shuffling and notifies listeners.
  void restoreQueueSnapshot({
    required List<QueueEntry> entries,
    int currentIndex = 0,
    bool shuffled = false,
    RepeatMode repeatMode = RepeatMode.off,
  }) {
    _resumeState.restoreQueueSnapshot(
      queue,
      entries: entries,
      currentIndex: currentIndex,
      shuffled: shuffled,
      repeatMode: repeatMode,
      notifyQueueChanged: notifyQueueChanged,
    );
  }

  /// Seeks to [position] within the current track.
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    final hasLoadedTrack =
        _openedUri != null && _currentState != PlaybackState.idle;
    if (!hasLoadedTrack) {
      if (queue.current == null) {
        AppLogger.instance.debug('PlaybackController', 'Ignoring seek($position): no track loaded');
        return;
      }
      _currentPosition = position;
      armResume(position);
      AppLogger.instance.debug('PlaybackController', 'Armed lazy seek($position) while idle');
      if (!_disposed) _seekCtrl.add(position);
      return;
    }
    final previousPosition = _currentPosition;
    _currentPosition = position;
    try {
      await engine.seek(position);
    } catch (e, st) {
      _currentPosition = engine.currentPosition != Duration.zero
          ? engine.currentPosition
          : previousPosition;
      AppLogger.instance.warn('PlaybackController', 'Seek to $position failed (state=$_currentState)', e, st);
      return;
    }
    if (!_disposed) _seekCtrl.add(position);
  }

  /// Arms a lazy seek to [position] when the current track is next opened.
  void armResume(Duration position) {
    _resumeState.armResume(position, currentUri: queue.current?.uri);
  }

  /// The currently armed lazy seek position, if any.
  Duration? get armedResumePosition => _resumeState.armedResumePosition;

  void _beginTrackSwitch() {
    _currentPosition = Duration.zero;
    _isSwitchingTrack = true;
  }

  void _clearOpenedState() {
    _openedUri = null;
    _openedEntryId = null;
    _isSwitchingTrack = false;
  }

  /// URI most recently opened in [engine], or `null` when stopped/idle.
  String? get openedUri => _openedUri;

  /// Whether [engine] currently holds [queue.currentEntry] (false mid-switch).
  bool get isCurrentTrackOpened {
    final entry = queue.currentEntry;
    if (entry == null || _isSwitchingTrack) return false;
    return _openedUri == entry.source.uri && _openedEntryId == entry.id;
  }

  /// The current playback position, or the armed resume position when nothing is loaded.
  Duration get currentPosition {
    if ((_currentState == PlaybackState.idle ||
            _currentState == PlaybackState.paused) &&
        _resumeState.armedResumePosition != null) {
      return _resumeState.armedResumePosition!;
    }
    return engine.currentPosition;
  }

  /// The current track duration, or [Duration.zero] if none.
  Duration get currentDuration {
    final engineDur = engine.currentDuration;
    if (engineDur > Duration.zero) return engineDur;
    final extras = queue.current?.extras;
    if (extras != null && extras.containsKey('durationMs')) {
      final ms = int.tryParse(extras['durationMs'] ?? '');
      if (ms != null && ms > 0) return Duration(milliseconds: ms);
    }
    return Duration.zero;
  }

  /// The current software volume.
  double get currentVolume => engine.currentVolume;

  // ── Transport ───────────────────────────────────────────────────────

  /// Starts playback from the current queue position, or resumes if paused.
  Future<void> play() {
    _consecutiveFatalErrors = 0;
    final source = queue.current;
    if (source == null) return Future<void>.value();
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    return _fadeHandler
        .enqueueTransition(() => _playOrResumeInternal(source, gen, profile));
  }

  Future<void> _playOrResumeInternal(
    AudioSource source,
    int gen,
    FadeProfile profile,
  ) async {
    if (_fadeHandler.isStale(gen)) return;

    // When paused on the same track entry, resume playback without re-opening.
    final currentEntryId = queue.currentEntry?.id;
    if (_currentState == PlaybackState.paused &&
        _openedUri == source.uri &&
        _openedEntryId == currentEntryId) {
      _isSwitchingTrack = false;
      if (!profile.isOff && profile.resumeFadeIn > Duration.zero) {
        await _fadeHandler.setFadeGain(0.0);
        if (_fadeHandler.isStale(gen)) return;
        final played = await _playEngineSafe(gen);
        if (!played || _fadeHandler.isStale(gen)) return;
        _fadeHandler.startFadeIn(profile.resumeFadeIn, gen, profile);
      } else {
        await _fadeHandler.ensureUnityFadeGain();
        if (_fadeHandler.isStale(gen)) return;
        await _playEngineSafe(gen);
      }
      return;
    }

    // Resuming while already playing the same track entry (e.g. aborted pause fade).
    if (_currentState == PlaybackState.playing &&
        _openedUri == source.uri &&
        _openedEntryId == currentEntryId) {
      _isSwitchingTrack = false;
      if (!profile.isOff && profile.resumeFadeIn > Duration.zero) {
        _fadeHandler.startFadeIn(profile.resumeFadeIn, gen, profile);
      } else {
        await _fadeHandler.ensureUnityFadeGain();
      }
      return;
    }

    await _switchTrackInternal(source, gen, profile);
  }

  /// Toggles between play and pause.
  Future<void> togglePlayPause() async {
    if (_currentState == PlaybackState.playing) {
      await pause();
    } else {
      await play();
    }
  }

  /// Starts the queue from scratch at index 0.
  Future<void> playFromStart() async {
    _consecutiveFatalErrors = 0;
    if (queue.isEmpty) return;
    queue.jumpTo(0);
    if (queue.currentEntry?.id != _openedEntryId) _beginTrackSwitch();
    _clearStopAfterIfNeeded(onlyIfMismatch: true);
    await play();
  }

  /// Jumps to track at [index] in active playback order and starts playback.
  Future<void> playTrack(int index) {
    _consecutiveFatalErrors = 0;
    if (index < 0 || index >= queue.length) return Future<void>.value();
    _resumeState.clearIfDifferentUri(queue.items[index].uri);
    queue.jumpTo(index);
    _clearStopAfterIfNeeded();
    final source = queue.current;
    if (source == null) {
      _isSwitchingTrack = false;
      return Future<void>.value();
    }
    _beginTrackSwitch();
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    return _fadeHandler
        .enqueueTransition(() => _switchTrackInternal(source, gen, profile));
  }

  // ── Queue Operations (delegated) ────────────────────────────────────

  /// Replaces the queue with [sources], starts playback at [startIndex],
  /// resets preload state, and preloads the next track for gapless transitions.
  Future<void> playQueue(
    List<AudioSource> sources, {
    int startIndex = 0,
    String? source,
  }) =>
      _queueOps.playQueue(sources, startIndex: startIndex, source: source);

  /// Replaces the queue with [sources], enables shuffle mode, starts playback on
  /// a randomly selected item, notifies queue listeners, and preloads the next track.
  Future<void> playShuffled(
    List<AudioSource> sources, {
    math.Random? random,
    String? source,
  }) =>
      _queueOps.playShuffled(sources, random: random, source: source);

  /// Stops playback, clears the entire queue, notifies listeners, and clears preload.
  Future<void> clearQueue() => _queueOps.clearQueue();

  /// Removes upcoming items from the queue while keeping the currently
  /// playing track active without restart.
  Future<void> clearUpcoming() => _queueOps.clearUpcoming();

  /// Inserts [sources] immediately after the currently playing track.
  Future<void> playNext(List<AudioSource> sources) =>
      _queueOps.playNext(sources);

  /// Appends [sources] to the playback queue after the current track and after any
  /// upcoming user-queued tracks.
  Future<void> addToQueue(List<AudioSource> sources) =>
      _queueOps.addToQueue(sources);

  /// Reorders the item at [from] to [to] in active playback order.
  Future<void> moveInQueue(int from, int to) => _queueOps.moveInQueue(from, to);

  /// Enables or disables shuffle mode, notifies queue listeners, and refreshes
  /// the gapless preload target.
  Future<void> setShuffle(bool enabled) => _queueOps.setShuffle(enabled);

  /// Cycles repeat mode (`off` -> `all` -> `one` -> `off`), notifies queue
  /// listeners, and refreshes the gapless preload target.
  Future<void> cycleRepeatMode() => _queueOps.cycleRepeatMode();

  /// Safely removes the entry identified by [entryId] from the queue.
  Future<void> removeEntryFromQueue(int entryId) =>
      _queueOps.removeEntryFromQueue(entryId);

  /// Safely removes all entries matching [entryIds] in a single operation.
  Future<void> removeEntriesFromQueue(Iterable<int> entryIds) =>
      _queueOps.removeEntriesFromQueue(entryIds);

  /// Safely removes the track at [index] in active playback order.
  Future<void> removeFromQueue(int index) => _queueOps.removeFromQueue(index);

  /// Moves the item at [index] in active playback order to directly after the current track.
  Future<void> playNextFromQueue(int index) =>
      _queueOps.playNextFromQueue(index);

  /// Pauses playback.
  Future<void> pause() {
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    return _fadeHandler.enqueueTransition(() => _pauseInternal(gen, profile));
  }

  /// Pauses playback immediately with no fade transition (e.g. device loss).
  Future<void> pauseImmediately() async {
    if (_disposed) return;
    _fadeHandler.beginTransition();
    _isSwitchingTrack = false;
    await _fadeHandler.ensureUnityFadeGain();
    try {
      await engine.pause();
    } catch (e, st) {
      AppLogger.instance.warn('PlaybackController', 'Failed pausing engine immediately on device loss', e, st);
    }
    if (!_disposed && _currentState == PlaybackState.playing) {
      _currentState = PlaybackState.paused;
      _stateCtrl.add(PlaybackState.paused);
    }
  }

  Future<void> _pauseInternal(int gen, FadeProfile profile) async {
    if (_fadeHandler.isStale(gen)) return;
    _isSwitchingTrack = false;
    if (!profile.isOff &&
        profile.pauseFadeOut > Duration.zero &&
        _currentState == PlaybackState.playing) {
      await _fadeHandler.rampOut(profile.pauseFadeOut, gen);
      if (_fadeHandler.isStale(gen)) return;
      await engine.pause();
      if (!_disposed && !_fadeHandler.isStale(gen)) {
        await _fadeHandler.setFadeGain(1.0);
      }
      return;
    }

    await _fadeHandler.ensureUnityFadeGain();
    if (_fadeHandler.isStale(gen)) return;
    await engine.pause();
  }

  /// Stops playback and clears the active track.
  Future<void> stop() {
    _beginTrackSwitch();
    _resumeState.clearArmedResume();
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    return _fadeHandler
        .enqueueTransition(() => _stopInternal(gen, profile: profile));
  }

  Future<void> _stopInternal(
    int gen, {
    bool clearResume = true,
    required FadeProfile profile,
  }) async {
    if (_fadeHandler.isStale(gen)) return;
    _currentPosition = Duration.zero;
    if (clearResume) {
      _resumeState.clearArmedResume();
    }
    _clearStopAfterIfNeeded();
    if (!profile.isOff &&
        profile.stopFadeOut > Duration.zero &&
        _currentState == PlaybackState.playing) {
      final stopMax = Duration(
        milliseconds: (profile.stopFadeOut.inMilliseconds * 1.3)
            .round()
            .clamp(10, 10000),
      );
      await _fadeHandler.rampOut(
        profile.stopFadeOut,
        gen,
        maxDuration: stopMax,
      );
      if (_fadeHandler.isStale(gen)) return;
    }
    _openedUri = null;
    _openedEntryId = null;
    try {
      await engine.stop();
    } finally {
      _isSwitchingTrack = false;
    }
    if (!_disposed) {
      _emitCurrent(null);
    }
    if (!_disposed && !_fadeHandler.isStale(gen)) {
      await _fadeHandler.setFadeGain(1.0);
    }
  }

  /// Skips to the next track.
  Future<void> skipNext() {
    _consecutiveFatalErrors = 0;
    _beginTrackSwitch();
    _resumeState.clearArmedResume();
    _clearStopAfterIfNeeded();
    final next = queue.next();
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    if (next == null) {
      return _fadeHandler
          .enqueueTransition(() => _stopInternal(gen, profile: profile));
    }
    return _fadeHandler
        .enqueueTransition(() => _switchTrackInternal(next, gen, profile));
  }

  /// Skips to the previous track, or restarts current track if played past 3 seconds.
  Future<void> skipPrevious() async {
    _consecutiveFatalErrors = 0;
    _resumeState.clearArmedResume();
    if (_currentPosition > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }

    final prev = queue.previous();
    if (prev == null) {
      if (queue.current == null) return;
      await _fadeHandler.restoreUnityFadeGain();
      await seek(Duration.zero);
      return;
    }
    _clearStopAfterIfNeeded();
    _beginTrackSwitch();
    final gen = _fadeHandler.beginTransition();
    final profile = _fadeHandler.fadeProfile;
    await _fadeHandler
        .enqueueTransition(() => _switchTrackInternal(prev, gen, profile));
  }

  // ── Internal track switching & engine listeners ─────────────────────

  Future<void> _switchTrackInternal(
    AudioSource source,
    int gen,
    FadeProfile profile, {
    bool autoPlay = true,
  }) async {
    if (_fadeHandler.isStale(gen)) return;

    final wasPlaying = _currentState == PlaybackState.playing;
    if (autoPlay) {
      if (!profile.isOff || (_fadeHandler.currentFadeGain - 1.0).abs() > 1e-6) {
        await _fadeHandler.prepareForTrackSwitch(
          wasPlaying: wasPlaying,
          gen: gen,
          profile: profile,
        );
        if (_fadeHandler.isStale(gen)) return;
      }
    } else {
      await _fadeHandler.ensureUnityFadeGain();
      if (_fadeHandler.isStale(gen)) return;
    }

    _currentPosition = Duration.zero;
    final entryId = queue.currentEntry?.id;
    _openedUri = source.uri;
    _openedEntryId = entryId;
    _isOpeningEngine = true;
    try {
      await engine.open(source, autoPlay: autoPlay);
      _isSwitchingTrack = false;
    } catch (e, st) {
      _clearOpenedState();
      AppLogger.instance.error('PlaybackController', 'Failed opening track in playback path', e, st);
      if (!_disposed && !_fadeHandler.isStale(gen)) {
        await _fadeHandler.setFadeGain(1.0);
        final error = _buildOpenFailureError(e);
        // Schedule asynchronously outside enqueueTransition so _onError
        // can safely advance past the broken track without deadlocking.
        Timer.run(() {
          if (!_disposed) unawaited(_onError(error));
        });
      }
      return;
    } finally {
      _isOpeningEngine = false;
    }
    if (_fadeHandler.isStale(gen)) return;

    _checkArmedResume();
    _emitCurrent(source, entryId: entryId);
    unawaited(_preloader.preloadNext());
    if (autoPlay) {
      final fadeInDuration =
          wasPlaying ? profile.switchFadeIn : profile.startFadeIn;
      _fadeHandler.startFadeIn(fadeInDuration, gen, profile);
    }
  }

  void _onPlaybackState(PlaybackState state) {
    if (_disposed) return;
    // Deduplicate rapid identical state emissions.
    if (_currentState == state) return;
    _currentState = state;
    _stateCtrl.add(state);

    if (state == PlaybackState.completed) {
      // Ignore a second completed event if an advance is already in progress.
      if (_isAdvancing) return;
      unawaited(_autoAdvance());
    }
  }

  AudioError _buildOpenFailureError(Object error) {
    final selected = engine.currentDevice;
    final isMissingDevice = selected.id != AudioDevice.auto.id &&
        !engine.devices.any((d) => d.id == selected.id);
    return AudioError(
      code: isMissingDevice
          ? AudioErrorCode.deviceUnavailable
          : AudioErrorCode.engineFailure,
      message: 'Failed opening track: $error',
      isFatal: true,
    );
  }

  Future<void> _onError(AudioError error) async {
    if (_disposed) return;
    _errorCtrl.add(error);
    if (error.code == AudioErrorCode.deviceUnavailable) {
      await _handleDeviceUnavailable();
      return;
    }
    // Do not skip track for non-fatal errors (e.g. lyrics/subtitle file errors).
    if (!error.isFatal) {
      return;
    }
    // Ignore a duplicate error event for the outgoing track while advancing,
    // except a fatal error emitted for the newly opening track.
    if (_isAdvancing) {
      if (_awaitingEngineOpenInAdvance) {
        _pendingAdvanceStreamError ??= error;
      }
      return;
    }

    await _handleFatalErrorAfterEmit();
  }

  Future<void> _handleFatalErrorAfterEmit() async {
    if (_disposed) return;
    _consecutiveFatalErrors++;
    if (_consecutiveFatalErrors > queue.length ||
        _consecutiveFatalErrors >= 3) {
      await stop();
      if (!_disposed) {
        _errorCtrl.add(AudioError(
          code: AudioErrorCode.engineFailure,
          message:
              'Playback stopped after $_consecutiveFatalErrors consecutive fatal errors.',
          isFatal: true,
        ));
      }
      return;
    }

    await _autoAdvance();
  }

  Future<bool> _playEngineSafe(int gen) async {
    try {
      await engine.play();
      return true;
    } catch (e, st) {
      AppLogger.instance.error('PlaybackController', 'Engine play failed', e, st);
      if (!_disposed && !_fadeHandler.isStale(gen)) {
        await _fadeHandler.setFadeGain(1.0);
        final selected = engine.currentDevice;
        final isMissingDevice = selected.id != AudioDevice.auto.id &&
            !engine.devices.any((d) => d.id == selected.id);
        final err = AudioError(
          code: isMissingDevice ? AudioErrorCode.deviceUnavailable : AudioErrorCode.engineFailure,
          message: 'Playback failed: $e',
          isFatal: true,
        );
        Timer.run(() {
          if (!_disposed) unawaited(_onError(err));
        });
      }
      return false;
    }
  }

  Future<void> _onDeviceLost(AudioDevice device) async {
    if (_disposed || !pauseOnDeviceLoss || _isHandlingDeviceLoss) return;
    if (_currentState != PlaybackState.playing) return;
    _isHandlingDeviceLoss = true;
    try {
      await pauseImmediately();
      if (!_disposed) _deviceLossCtrl.add(device);
    } finally {
      _isHandlingDeviceLoss = false;
    }
  }

  Future<void> _handleDeviceUnavailable() async {
    if (_disposed || _isHandlingDeviceLoss) return;
    _isHandlingDeviceLoss = true;
    try {
      await pauseImmediately();
      if (!_disposed) _deviceLossCtrl.add(engine.currentDevice);
    } finally {
      _isHandlingDeviceLoss = false;
    }
  }

  Future<void> _autoAdvance() async {
    if (_disposed || _isAdvancing) return;
    _isAdvancing = true;
    _pendingAdvanceStreamError = null;
    AudioError? deferredOpenError;
    try {
      _beginTrackSwitch();
      final shouldStopAfter = isStopAfterCurrentArmed;
      final AudioSource? next;
      if (shouldStopAfter) {
        _clearStopAfterIfNeeded();
        if (queue.repeatMode == RepeatMode.one) {
          final curIdx = queue.currentIndex;
          if (curIdx >= 0 && curIdx + 1 < queue.length) {
            queue.jumpTo(curIdx + 1);
            next = queue.current;
          } else {
            next = null;
          }
        } else {
          next = queue.advance();
        }
      } else {
        next = queue.advance();
      }
      final entryId = queue.currentEntry?.id;
      final gen = _fadeHandler.beginTransition();
      await _fadeHandler.enqueueTransition(() async {
        if (_fadeHandler.isStale(gen)) return;
        await _fadeHandler.ensureUnityFadeGain();
        if (_fadeHandler.isStale(gen)) return;
        if (next == null) {
          _openedUri = null;
          _openedEntryId = null;
          _emitCurrent(null);
          try {
            await engine.stop();
          } finally {
            _isSwitchingTrack = false;
          }
          return;
        }
        _openedUri = next.uri;
        _openedEntryId = entryId;
        // continuingGapless: if the engine already moved on to this track by
        // itself, it only confirms the switch instead of reloading the file.
        _awaitingEngineOpenInAdvance = true;
        _isOpeningEngine = true;
        try {
          await engine.open(
            next,
            autoPlay: !shouldStopAfter,
            continuingGapless: !shouldStopAfter,
          );
          _isSwitchingTrack = false;
        } catch (e, st) {
          AppLogger.instance.error('PlaybackController', 'Failed opening track during auto-advance', e, st);
          _clearOpenedState();
          if (!_disposed && !_fadeHandler.isStale(gen)) {
            await _fadeHandler.ensureUnityFadeGain();
            if (shouldStopAfter) {
              try {
                await engine.stop();
              } catch (stopErr, stopSt) {
                AppLogger.instance.warn('PlaybackController', 'Failed stopping engine after stop-after-current open failure', stopErr, stopSt);
              }
              _emitCurrent(null);
              _errorCtrl.add(_buildOpenFailureError(e));
            } else {
              deferredOpenError = _buildOpenFailureError(e);
            }
          }
          return;
        } finally {
          _isOpeningEngine = false;
          _awaitingEngineOpenInAdvance = false;
        }
        if (_fadeHandler.isStale(gen)) return;
        _emitCurrent(next, entryId: entryId);
        if (shouldStopAfter) notifyQueueChanged();
        unawaited(_preloader.preloadNext());
      });
    } finally {
      _awaitingEngineOpenInAdvance = false;
      _isAdvancing = false;
    }

    final pendingStreamError = _pendingAdvanceStreamError;
    _pendingAdvanceStreamError = null;
    if (deferredOpenError != null && !_disposed) {
      await _onError(deferredOpenError!);
    } else if (pendingStreamError != null && !_disposed) {
      await _handleFatalErrorAfterEmit();
    }
  }

  void _emitCurrent(AudioSource? source, {int? entryId}) {
    final effectiveEntryId =
        source == null ? null : (entryId ?? queue.currentEntry?.id);
    if (source != null) {
      if (effectiveEntryId != null && _lastEmittedEntryId == effectiveEntryId) {
        return;
      }
      if (effectiveEntryId == null && _lastEmittedUri == source.uri) {
        return;
      }
    }
    _lastEmittedEntryId = effectiveEntryId;
    _lastEmittedUri = source?.uri;
    _currentCtrl.add(source);
  }
}
