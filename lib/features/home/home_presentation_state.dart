import '../../library/models.dart';
import '../../ui/home/home_greeting.dart';
import '../smart_playlists/smart_playlist_models.dart';

/// Canonical UI v2 Home section identifiers matching `AppSettings.homeSectionKeys`.
enum HomeSectionId {
  /// Hero Continue listening / Now Playing card.
  continueListening('continueListening'),

  /// Recently played albums ("Jump back in").
  jumpBackIn('jumpBackIn'),

  /// Recently added albums ("Recently added").
  recentlyAdded('recentlyAdded'),

  /// Forgotten favorites ("Rediscover").
  rediscover('rediscover'),

  /// Smart playlists row ("Smart playlists").
  smartPlaylists('smartPlaylists');

  /// Persisted key stored inside `AppSettings.homeSections`.
  final String settingsKey;

  const HomeSectionId(this.settingsKey);

  /// Ordered row sections rendered below the Continue listening hero card.
  static const List<HomeSectionId> rowSections = [
    HomeSectionId.jumpBackIn,
    HomeSectionId.recentlyAdded,
    HomeSectionId.rediscover,
    HomeSectionId.smartPlaylists,
  ];
}

/// Loading / availability status for a single Home row section.
enum HomeSectionStatus {
  /// Initial read-only query in flight.
  loading,

  /// Query completed with one or more items.
  loaded,

  /// Query completed with zero items.
  empty,

  /// Query failed (logged via `AppLogger`).
  error,
}

/// Display mode of the Home Continue listening hero card.
enum HomeHeroMode {
  /// A track is actively loaded in `PlaybackController`.
  nowPlaying,

  /// No track is loaded, and a saved session can be resumed.
  resume,

  /// Saved session restore failed because all saved files are missing/unavailable.
  staleSession,

  /// No active track and no resumable saved session.
  idle,
}

/// Card kind rendered inside a Home horizontal row.
enum HomeCardKind {
  /// Square album card (`V2AlbumCard`).
  album,

  /// Square track card (`V2AlbumCard` with track metadata).
  track,

  /// Square manual playlist card (`V2PlaylistCard`).
  playlist,

  /// Square smart playlist card (`V2PlaylistCard(isSmart: true)`).
  smartPlaylist,

  /// Artist card (`V2ArtistCard`).
  artist,
}

/// Upcoming track preview displayed inside the hero card's "UP NEXT" well.
class HomeUpNextItem {
  /// Display title.
  final String title;

  /// Raw artist string (resolved through display translation in UI).
  final String? artist;

  /// Cover cache key, if known.
  final String? coverKey;

  /// Track duration in milliseconds (`0` when unknown).
  final int durationMs;

  /// Active playback queue index when backed by a live queue; `null` for saved sessions.
  final int? queueIndex;

  /// Creates a [HomeUpNextItem].
  const HomeUpNextItem({
    required this.title,
    this.artist,
    this.coverKey,
    this.durationMs = 0,
    this.queueIndex,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeUpNextItem &&
          runtimeType == other.runtimeType &&
          title == other.title &&
          artist == other.artist &&
          coverKey == other.coverKey &&
          durationMs == other.durationMs &&
          queueIndex == other.queueIndex;

  @override
  int get hashCode =>
      Object.hash(title, artist, coverKey, durationMs, queueIndex);
}

/// Immutable view-model for the Home Continue listening hero card.
class HomeContinueState {
  /// Current hero card mode.
  final HomeHeroMode mode;

  /// Active or saved track title (empty in [HomeHeroMode.idle]).
  final String title;

  /// Raw artist name, if known.
  final String? artist;

  /// Album title, if known.
  final String? album;

  /// Cover cache key, if known.
  final String? coverKey;

  /// Whether playback is currently active.
  final bool isPlaying;

  /// Current or saved playback position in milliseconds.
  final int positionMs;

  /// Track duration in milliseconds (`0` when unknown).
  final int durationMs;

  /// Number of tracks in the saved session when [mode] is [HomeHeroMode.resume].
  final int savedTrackCount;

  /// Up to 2 upcoming tracks from the active queue or saved session.
  final List<HomeUpNextItem> upNext;

  /// Whether the library currently has playable tracks (enables Shuffle library).
  final bool hasLibraryTracks;

  /// Number of missing files dropped when [mode] is [HomeHeroMode.staleSession].
  final int staleDroppedCount;

  /// Creates a [HomeContinueState].
  const HomeContinueState({
    required this.mode,
    this.title = '',
    this.artist,
    this.album,
    this.coverKey,
    this.isPlaying = false,
    this.positionMs = 0,
    this.durationMs = 0,
    this.savedTrackCount = 0,
    this.upNext = const [],
    this.hasLibraryTracks = false,
    this.staleDroppedCount = 0,
  });

  /// Empty idle hero state.
  static const HomeContinueState idle = HomeContinueState(
    mode: HomeHeroMode.idle,
  );

  /// Whether a saved session is ready to resume.
  bool get canResume => mode == HomeHeroMode.resume;

  /// Whether a track is actively loaded in the player.
  bool get isNowPlaying => mode == HomeHeroMode.nowPlaying;

  /// Whether the saved session was detected as stale (missing files).
  bool get isStaleSession => mode == HomeHeroMode.staleSession;

  /// Normalized progress in `0.0..1.0`, or `0.0` when duration is unknown.
  double get progress =>
      durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0.0;
}

/// Immutable item displayed inside a Home row section.
class HomeSectionItem {
  /// Stable item identifier within its section.
  final String id;

  /// Visual card kind.
  final HomeCardKind kind;

  /// Primary card title.
  final String title;

  /// Optional raw subtitle (artist, album, or secondary label).
  final String? subtitle;

  /// Optional single cover cache key.
  final String? coverKey;

  /// Optional mosaic cover keys for playlist/smart-playlist cards.
  final List<String> mosaicCoverKeys;

  /// Optional track count for playlists or albums.
  final int? trackCount;

  /// Optional added timestamp (e.g. `AlbumSummary.addedAt`).
  final DateTime? addedAt;

  /// Whether the backing file/folder is currently unavailable.
  final bool unavailable;

  /// Backing album summary when [kind] is [HomeCardKind.album].
  final AlbumSummary? album;

  /// Backing track when [kind] is [HomeCardKind.track].
  final Track? track;

  /// Backing manual playlist when [kind] is [HomeCardKind.playlist].
  final PlaylistSummary? playlist;

  /// Backing smart playlist when [kind] is [HomeCardKind.smartPlaylist].
  final SmartPlaylist? smartPlaylist;

  /// Backing artist summary when [kind] is [HomeCardKind.artist].
  final ArtistSummary? artist;

  /// Creates a [HomeSectionItem].
  const HomeSectionItem({
    required this.id,
    required this.kind,
    required this.title,
    this.subtitle,
    this.coverKey,
    this.mosaicCoverKeys = const [],
    this.trackCount,
    this.addedAt,
    this.unavailable = false,
    this.album,
    this.track,
    this.playlist,
    this.smartPlaylist,
    this.artist,
  });
}

/// Immutable state for a single Home row section.
class HomeSectionState {
  /// Canonical section identifier.
  final HomeSectionId id;

  /// Whether this section is enabled in `settings.homeSections`.
  final bool visible;

  /// Loading/loaded/empty/error status.
  final HomeSectionStatus status;

  /// Items to render in this row.
  final List<HomeSectionItem> items;

  /// Optional `AppStrings` key describing a query failure when [status] is error.
  final String? errorMessageKey;

  /// Creates a [HomeSectionState].
  const HomeSectionState({
    required this.id,
    required this.visible,
    required this.status,
    this.items = const [],
    this.errorMessageKey,
  });

  /// Whether this section has at least one item ready to render.
  bool get hasItems => items.isNotEmpty;
}

/// Clock-derived greeting and date metadata for the Home header.
class HomeGreetingData {
  /// Local timestamp from the injected clock.
  final DateTime now;

  /// Time-of-day bucket derived from [now].
  final HomeGreetingPeriod period;

  /// `AppStrings` localization key for the greeting headline.
  final String greetingKey;

  /// Trimmed display user name (empty if unset).
  final String userName;

  /// Creates a [HomeGreetingData].
  const HomeGreetingData({
    required this.now,
    required this.period,
    required this.greetingKey,
    required this.userName,
  });

  /// Whether a personalized user name is configured.
  bool get hasName => userName.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeGreetingData &&
          runtimeType == other.runtimeType &&
          now.year == other.now.year &&
          now.month == other.now.month &&
          now.day == other.now.day &&
          period == other.period &&
          greetingKey == other.greetingKey &&
          userName == other.userName;

  @override
  int get hashCode =>
      Object.hash(now.year, now.month, now.day, period, greetingKey, userName);
}

/// Complete immutable view-model exposed by `HomePresentationController`.
class HomePresentationState {
  /// Clock-derived greeting and date eyebrow data.
  final HomeGreetingData greeting;

  /// Whether the Continue listening hero card is visible in `settings.homeSections`.
  final bool continueListeningVisible;

  /// Hero card view-model.
  final HomeContinueState continueState;

  /// Ordered row sections (`jumpBackIn`, `recentlyAdded`, `rediscover`, `smartPlaylists`).
  final List<HomeSectionState> sections;

  /// Full section visibility map keyed by [HomeSectionId].
  final Map<HomeSectionId, bool> sectionVisibility;

  /// Whether the first load has not yet completed.
  final bool isInitialLoading;

  /// Whether the library currently contains zero tracks after initial load.
  final bool isLibraryEmpty;

  /// Non-null when every section query failed on load.
  final String? errorMessageKey;

  /// Creates a [HomePresentationState].
  const HomePresentationState({
    required this.greeting,
    required this.continueListeningVisible,
    required this.continueState,
    required this.sections,
    required this.sectionVisibility,
    required this.isInitialLoading,
    required this.isLibraryEmpty,
    this.errorMessageKey,
  });

  /// Visible row sections in canonical order.
  List<HomeSectionState> get visibleSections => [
        for (final section in sections)
          if (section.visible) section,
      ];

  /// Looks up a row section by [id].
  HomeSectionState? sectionById(HomeSectionId id) {
    for (final section in sections) {
      if (section.id == id) return section;
    }
    return null;
  }

  /// Whether any visible row section currently contains items.
  bool get hasAnyVisibleRowItems =>
      visibleSections.any((section) => section.hasItems);

  /// Whether initial load completed and every visible row is empty (with no errors).
  bool get hasAllVisibleRowsEmpty =>
      !isInitialLoading &&
      visibleSections.isNotEmpty &&
      visibleSections.every(
        (section) => section.status == HomeSectionStatus.empty,
      );
}
