import '../../audio/audio_models.dart';
import '../../audio/audio_quality_classifier.dart';
import '../../audio/playback_queue.dart';
import '../../ui/now_playing/cover_palette.dart';

/// Presentation-ready playback status for the UI v2 player bar.
enum PlayerBarPlaybackStatus {
  /// No active playback or unloaded.
  idle,

  /// Opening or buffering audio.
  buffering,

  /// Audio is actively playing.
  playing,

  /// Playback is paused.
  paused,

  /// Current track reached natural completion.
  completed,

  /// Playback error occurred.
  error,
}

/// Immutable read-only snapshot exposed by [PlayerBarController] to UI v2
/// player bar widgets.
class PlayerBarState {
  /// Whether a current track is loaded in the queue.
  final bool hasTrack;

  /// URI/path of the current track, if any.
  final String? trackUri;

  /// Track title from metadata extras, or `null` when missing/empty.
  final String? title;

  /// Raw artist string from metadata extras, or `null` when missing/empty.
  final String? artist;

  /// Album title from metadata extras, or `null` when missing/empty.
  final String? album;

  /// Cover cache key from metadata extras, if any.
  final String? coverKey;

  /// Whether the current track was opened transiently (not in library).
  final bool isTransient;

  /// Whether the current track file is missing or unavailable.
  final bool isMissingFile;

  /// Whether the engine reported a playback error for the current track.
  final bool hasError;

  /// Optional engine error code when [hasError] is `true`.
  final AudioErrorCode? errorCode;

  /// Normalized playback lifecycle status.
  final PlayerBarPlaybackStatus status;

  /// Current playback position.
  final Duration position;

  /// Total duration of the current track.
  final Duration duration;

  /// Whether queue shuffle is active.
  final bool isShuffled;

  /// Current queue repeat mode (`off`, `all`, `one`).
  final RepeatMode repeatMode;

  /// Whether the current track is marked as a favourite.
  final bool isFavorite;

  /// Current normalized output volume (`0.0..1.0`).
  final double volume;

  /// Whether stop-after-current is armed for the active queue entry.
  final bool isStopAfterArmed;

  /// Active per-track lyrics sync offset in milliseconds.
  final int lyricsOffsetMs;

  /// Optional resolved cover palette from `CoverPaletteController`.
  final CoverPalette? coverPalette;

  /// Current decoded audio stream metadata from `AudioEngine`, if available.
  final AudioStreamInfo? streamInfo;

  /// Audio quality tier computed via [AudioQualityClassifier].
  final AudioQualityTier qualityTier;

  /// Creates a [PlayerBarState].
  const PlayerBarState({
    required this.hasTrack,
    this.trackUri,
    this.title,
    this.artist,
    this.album,
    this.coverKey,
    this.isTransient = false,
    this.isMissingFile = false,
    this.hasError = false,
    this.errorCode,
    this.status = PlayerBarPlaybackStatus.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.isShuffled = false,
    this.repeatMode = RepeatMode.off,
    this.isFavorite = false,
    this.volume = 1.0,
    this.isStopAfterArmed = false,
    this.lyricsOffsetMs = 0,
    this.coverPalette,
    this.streamInfo,
    this.qualityTier = AudioQualityTier.none,
  });

  /// Whether audio is currently playing.
  bool get isPlaying => status == PlayerBarPlaybackStatus.playing;

  /// Whether audio is currently loading/buffering.
  bool get isBuffering => status == PlayerBarPlaybackStatus.buffering;

  /// Whether playback controls are enabled (a non-missing track is loaded).
  bool get canControlPlayback => hasTrack && !isMissingFile;

  /// Whether the current track can be toggled as a favourite.
  bool get canFavorite => hasTrack && !isTransient && !isMissingFile;

  /// Whether output is currently muted (`volume <= 0.0`).
  bool get isMuted => volume <= 0.0;

  /// Integer volume percentage (`0..100`).
  int get volumePercent => (volume * 100.0).round().clamp(0, 100);

  /// Normalized seek progress in `[0.0, 1.0]`.
  double get progress {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  /// Whether the lyrics timing offset badge should be shown (only when non-zero).
  bool get showLyricsTimingBadge => hasTrack && lyricsOffsetMs != 0;

  /// Whether the player bar quality chip should be shown (lossless/hi-res/DSD).
  bool get showQualityChip =>
      hasTrack && !isMissingFile && qualityTier != AudioQualityTier.none;

  /// Maps a core [PlaybackState] to [PlayerBarPlaybackStatus].
  static PlayerBarPlaybackStatus statusFromPlaybackState(PlaybackState state) {
    return switch (state) {
      PlaybackState.idle => PlayerBarPlaybackStatus.idle,
      PlaybackState.loading => PlayerBarPlaybackStatus.buffering,
      PlaybackState.playing => PlayerBarPlaybackStatus.playing,
      PlaybackState.paused => PlayerBarPlaybackStatus.paused,
      PlaybackState.completed => PlayerBarPlaybackStatus.completed,
      PlaybackState.error => PlayerBarPlaybackStatus.error,
    };
  }
}
