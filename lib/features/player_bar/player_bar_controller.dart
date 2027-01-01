import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/audio_models.dart';
import '../../audio/audio_quality_classifier.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../ui/now_playing/seek_bar_helper.dart';
import '../../ui/settings/settings_store.dart';
import '../collections/user_collections.dart';
import '../lyrics/lyrics_controller.dart';
import '../now_playing/cover_palette_controller.dart';
import 'player_bar_state.dart';

/// UI-agnostic view-model composing existing playback, collection, lyrics,
/// palette, and settings controllers into a read-only [PlayerBarState] for
/// `lib/ui_v2/player_bar/`.
///
/// Owns zero playback logic: every command forwards directly to the existing
/// services.
class PlayerBarController extends ChangeNotifier {
  /// Core playback coordinator.
  final PlaybackController playbackController;

  /// Optional user collections for favourite state & toggling.
  final UserCollections? userCollections;

  /// Optional lyrics controller for per-track sync offset badge state.
  final LyricsController? lyricsController;

  /// Optional cover palette controller for dynamic palette tinting.
  final CoverPaletteController? coverPaletteController;

  /// Optional settings store for persisting volume changes.
  final SettingsStore? settingsStore;

  /// Optional predicate indicating whether a track URI is currently unavailable.
  final bool Function(String uri)? isTrackUnavailable;

  /// Optional callback invoked when volume changes (e.g. to flash the Volume HUD).
  final ValueChanged<double>? onVolumeChanged;

  /// Optional callback when the user taps the track info area (opens Now Playing).
  final VoidCallback? onOpenNowPlaying;

  /// Optional callback to enter Mini Player mode.
  final VoidCallback? onEnterMiniPlayer;

  /// Optional callback to enter Full Screen mode.
  final VoidCallback? onOpenFullScreen;

  /// Optional callback to open Audio Panels / Equalizer page when no docked tab is used.
  final VoidCallback? onOpenAudioPanels;

  final List<StreamSubscription<Object?>> _subs = [];
  final ValueNotifier<Duration> _positionNotifier;

  late PlayerBarState _state;
  AudioError? _lastError;
  double? _mutedRestoreVolume;
  bool _disposed = false;

  /// Creates a [PlayerBarController].
  PlayerBarController({
    required this.playbackController,
    this.userCollections,
    this.lyricsController,
    this.coverPaletteController,
    this.settingsStore,
    this.isTrackUnavailable,
    this.onVolumeChanged,
    this.onOpenNowPlaying,
    this.onEnterMiniPlayer,
    this.onOpenFullScreen,
    this.onOpenAudioPanels,
  }) : _positionNotifier =
            ValueNotifier<Duration>(playbackController.currentPosition) {
    _state = _buildState();
    _subscribe();
  }

  /// Current read-only snapshot of player bar state.
  PlayerBarState get state => _state;

  /// High-frequency position listenable isolated from full bar rebuilds.
  ValueListenable<Duration> get positionListenable => _positionNotifier;

  void _subscribe() {
    final engine = playbackController.engine;

    _subs.add(playbackController.currentStream.listen((nextSource) {
      if (nextSource != null) {
        _lastError = null;
      }
      _recompute();
    }));
    _subs.add(playbackController.stateStream.listen((nextState) {
      if (nextState == PlaybackState.playing ||
          nextState == PlaybackState.loading) {
        _lastError = null;
      }
      _recompute();
    }));
    _subs.add(playbackController.errorStream.listen((err) {
      if (err.isFatal) {
        _lastError = err;
        _recompute();
      }
    }));
    _subs.add(playbackController.queueChangeStream.listen((_) => _recompute()));
    _subs.add(playbackController.stopAfterStream.listen((_) => _recompute()));
    _subs.add(playbackController.seekStream.listen((pos) {
      _updatePosition(pos);
      _recompute();
    }));
    _subs.add(engine.positionStream.listen(_updatePosition));
    _subs.add(engine.durationStream.listen((_) => _recompute()));
    _subs.add(engine.volumeStream.listen((_) => _recompute()));
    _subs.add(engine.streamInfoStream.listen((_) => _recompute()));
    _subs.add(engine.errorStream.listen((err) {
      if (err.isFatal) {
        _lastError = err;
        _recompute();
      }
    }));

    userCollections?.addListener(_recompute);
    lyricsController?.addListener(_recompute);
    coverPaletteController?.addListener(_recompute);
  }

  void _updatePosition(Duration pos) {
    if (_disposed) return;
    if (_positionNotifier.value != pos) {
      _positionNotifier.value = pos;
    }
    if (_state.position != pos) {
      _state = _buildState();
    }
  }

  void _recompute() {
    if (_disposed) return;
    final next = _buildState();
    _state = next;
    if (_positionNotifier.value != next.position) {
      _positionNotifier.value = next.position;
    }
    notifyListeners();
  }

  PlayerBarState _buildState() {
    final current = playbackController.queue.current;
    final hasTrack = current != null;
    final uri = current?.uri;
    final extras = current?.extras;
    final playbackState = playbackController.currentState;
    final engine = playbackController.engine;

    final rawTitle = extras?['title'];
    final title = (rawTitle != null && rawTitle.trim().isNotEmpty)
        ? rawTitle
        : null;
    final rawArtist = extras?['artist'];
    final artist = (rawArtist != null && rawArtist.trim().isNotEmpty)
        ? rawArtist
        : null;
    final rawAlbum = extras?['album'];
    final album = (rawAlbum != null && rawAlbum.trim().isNotEmpty)
        ? rawAlbum
        : null;
    final coverKey = extras?['coverKey'];

    final isMissingFromProvider =
        hasTrack && uri != null && (isTrackUnavailable?.call(uri) ?? false);
    final isMissingFromError = _lastError?.code == AudioErrorCode.fileNotFound;
    final isMissingFile = isMissingFromProvider || isMissingFromError;
    final hasError =
        playbackState == PlaybackState.error || _lastError != null;

    final position = playbackState == PlaybackState.idle
        ? playbackController.currentPosition
        : (engine.currentPosition != Duration.zero
            ? engine.currentPosition
            : playbackController.currentPosition);
    final duration = playbackState == PlaybackState.idle
        ? playbackController.currentDuration
        : (engine.currentDuration > Duration.zero
            ? engine.currentDuration
            : playbackController.currentDuration);

    final isFavorite = hasTrack &&
        uri != null &&
        !current.isTransient &&
        (userCollections?.isFavorite(uri) ?? false);

    final AudioStreamInfo? streamInfo =
        (hasTrack && !isMissingFile) ? engine.currentStreamInfo : null;
    final qualityTier = AudioQualityClassifier.classifyStreamInfo(streamInfo);

    return PlayerBarState(
      hasTrack: hasTrack,
      trackUri: uri,
      title: title,
      artist: artist,
      album: album,
      coverKey: coverKey,
      isTransient: current?.isTransient ?? false,
      isMissingFile: isMissingFile,
      hasError: hasError,
      errorCode: _lastError?.code,
      status: hasError
          ? PlayerBarPlaybackStatus.error
          : PlayerBarState.statusFromPlaybackState(playbackState),
      position: position,
      duration: duration,
      isShuffled: playbackController.queue.isShuffled,
      repeatMode: playbackController.queue.repeatMode,
      isFavorite: isFavorite,
      volume: engine.currentVolume.clamp(0.0, 1.0),
      isStopAfterArmed: hasTrack && playbackController.isStopAfterCurrentArmed,
      lyricsOffsetMs: lyricsController?.offsetMs ?? 0,
      coverPalette: coverPaletteController?.palette,
      streamInfo: streamInfo,
      qualityTier: qualityTier,
    );
  }

  /// Forwards play/pause toggle to [PlaybackController].
  Future<void> togglePlayPause() async {
    if (_disposed || !_state.canControlPlayback) return;
    try {
      await playbackController.togglePlayPause();
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'togglePlayPause failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Forwards skip-next to [PlaybackController].
  Future<void> skipNext() async {
    if (_disposed || !_state.hasTrack) return;
    try {
      await playbackController.skipNext();
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'skipNext failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Forwards skip-previous to [PlaybackController].
  Future<void> skipPrevious() async {
    if (_disposed || !_state.hasTrack) return;
    try {
      await playbackController.skipPrevious();
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'skipPrevious failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Forwards shuffle toggle to [PlaybackController].
  Future<void> toggleShuffle() async {
    if (_disposed) return;
    try {
      await playbackController.setShuffle(!_state.isShuffled);
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'toggleShuffle failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Forwards repeat mode cycling (`off -> all -> one -> off`) to [PlaybackController].
  Future<void> cycleRepeatMode() async {
    if (_disposed) return;
    try {
      await playbackController.cycleRepeatMode();
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'cycleRepeatMode failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Forwards a direct seek position to [PlaybackController] with end-guard clamping.
  Future<void> seekTo(Duration target) async {
    if (_disposed || !_state.canControlPlayback) return;
    final clamped = clampSeekTarget(
      target,
      _state.duration,
      endGuard: kSeekEndGuard,
    );
    try {
      await playbackController.seek(clamped);
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'seekTo failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Forwards a normalized `[0.0, 1.0]` seek fraction to [PlaybackController].
  Future<void> seekToFraction(double fraction) async {
    if (_disposed || !_state.canControlPlayback) return;
    final totalMs = _state.duration.inMilliseconds;
    if (totalMs <= 0) return;
    final targetMs = (fraction.clamp(0.0, 1.0) * totalMs).round();
    await seekTo(Duration(milliseconds: targetMs));
  }

  /// Forwards favourite toggle to [UserCollections] (no-op for transient tracks).
  Future<void> toggleFavorite() async {
    if (_disposed || !_state.canFavorite) return;
    final uri = _state.trackUri;
    final collections = userCollections;
    if (uri == null || collections == null) return;
    try {
      await collections.toggleFavorite(uri);
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'toggleFavorite failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Sets output volume (`0.0..1.0`), persists via [SettingsStore], and notifies HUD.
  Future<void> setVolume(double volume) async {
    if (_disposed) return;
    _mutedRestoreVolume = null;
    final clamped = volume.clamp(0.0, 1.0);
    final rounded = (clamped * 100.0).round() / 100.0;
    try {
      await playbackController.engine.setVolume(rounded);
      settingsStore?.update((s) => s.copyWith(volume: rounded));
      onVolumeChanged?.call(rounded);
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'setVolume failed: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Adjusts output volume by [delta] (e.g. `+/- 0.05`).
  Future<void> adjustVolume(double delta) => setVolume(_state.volume + delta);

  /// Toggles mute in memory, restoring previous non-zero volume or `0.5`.
  Future<void> toggleMute() async {
    if (_disposed) return;
    final current = _state.volume.clamp(0.0, 1.0);
    final double target;
    if (current > 0.0) {
      _mutedRestoreVolume = current;
      target = 0.0;
    } else {
      final backup = _mutedRestoreVolume;
      target = (backup != null && backup > 0.0) ? backup : 0.5;
      _mutedRestoreVolume = null;
    }
    try {
      await playbackController.engine.setVolume(target);
      settingsStore?.update((s) => s.copyWith(volume: target));
      onVolumeChanged?.call(target);
      _recompute();
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlayerBarController',
        'toggleMute failed: ${e.runtimeType}',
        e,
        st,
      );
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
    userCollections?.removeListener(_recompute);
    lyricsController?.removeListener(_recompute);
    coverPaletteController?.removeListener(_recompute);
    _positionNotifier.dispose();
    super.dispose();
  }
}
