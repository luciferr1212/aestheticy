import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../features/wrapped/recap.dart';
import '../../library/models.dart';

/// Every existing top-level and detail navigation destination in Aestheticy.
///
/// Matches the legacy `AppDestination` enum 1:1 without inventing new screens.
enum ShellDestination {
  /// Calm Home landing screen.
  home,

  /// Albums grid or list screen.
  albums,

  /// Artists grid screen.
  artists,

  /// Tracks tabular screen.
  tracks,

  /// Calm listening statistics screen.
  stats,

  /// Monthly Wrapped and weekly listening recap screen.
  wrapped,

  /// Detail view for a specific album.
  albumDetail,

  /// Detail view for a specific artist.
  artistDetail,

  /// Audio engine inspection and diagnostics screen.
  audioLab,

  /// Music library folder management screen.
  folders,

  /// Full Now Playing screen.
  nowPlaying,

  /// Immersive in-app full screen view.
  fullScreen,

  /// Application settings and preferences screen.
  settings,

  /// Equalizer and Signal Path audio panels screen.
  audioPanels,

  /// User playlists library screen.
  playlists,

  /// Detail view for a specific playlist.
  playlistDetail,

  /// Detail view for a specific rule-based smart playlist.
  smartPlaylistDetail,

  /// Favorites library screen.
  favorites,

  /// Recently played tracks screen.
  recentlyPlayed,

  /// Synchronized and plain lyrics screen.
  lyrics,

  /// Interactive playback queue screen.
  queue,
}

/// Active tab inside the docked side panel.
enum ShellSidePanelTab {
  /// Playback queue tab (`'queue'`).
  queue,

  /// Synchronized or plain lyrics tab (`'lyrics'`).
  lyrics,

  /// Equalizer tab (`'eq'`).
  eq;

  /// Converts a persisted tab name to [ShellSidePanelTab], defaulting to [queue].
  static ShellSidePanelTab fromName(String? name) {
    return switch (name) {
      'lyrics' => ShellSidePanelTab.lyrics,
      'eq' => ShellSidePanelTab.eq,
      _ => ShellSidePanelTab.queue,
    };
  }

  /// Converts this tab to its persisted settings string key.
  String get persistedName => name;
}

/// Represents a distinct entry in the shell navigation history stack.
class ShellNavEntry {
  /// Unique sequential identifier for this history entry.
  final String id;

  /// The destination screen.
  final ShellDestination destination;

  /// Selected album ID when [destination] is [ShellDestination.albumDetail].
  final String? albumId;

  /// Selected album model when available.
  final AlbumSummary? album;

  /// Selected artist ID when [destination] is [ShellDestination.artistDetail].
  final String? artistId;

  /// Selected artist model when available.
  final ArtistSummary? artist;

  /// Selected playlist ID when [destination] is [ShellDestination.playlistDetail].
  final int? playlistId;

  /// Selected playlist model when available.
  final PlaylistSummary? playlist;

  /// Selected smart playlist ID when [destination] is
  /// [ShellDestination.smartPlaylistDetail].
  final String? smartPlaylistId;

  /// Selected smart playlist model when available.
  final SmartPlaylist? smartPlaylist;

  /// Selected recap period kind when [destination] is [ShellDestination.wrapped].
  final RecapPeriodKind? wrappedKind;

  /// Selected calendar year when [destination] is [ShellDestination.wrapped].
  final int? wrappedYear;

  /// Selected calendar month when [destination] is [ShellDestination.wrapped].
  final int? wrappedMonth;

  /// Preserved view state (e.g. scroll offset) across navigation.
  final Map<String, Object?> viewState;

  /// Creates a [ShellNavEntry].
  ShellNavEntry({
    required this.id,
    required this.destination,
    this.albumId,
    this.album,
    this.artistId,
    this.artist,
    this.playlistId,
    this.playlist,
    this.smartPlaylistId,
    this.smartPlaylist,
    this.wrappedKind,
    this.wrappedYear,
    this.wrappedMonth,
    Map<String, Object?>? viewState,
  }) : viewState = viewState ?? <String, Object?>{};

  /// Checks whether this entry matches [destination] and all detail arguments.
  bool matches({
    required ShellDestination destination,
    String? albumId,
    String? albumIdentityKey,
    String? artistId,
    int? playlistId,
    String? smartPlaylistId,
    RecapPeriodKind? wrappedKind,
    int? wrappedYear,
    int? wrappedMonth,
  }) {
    if (this.destination != destination) return false;
    if (destination == ShellDestination.albumDetail) {
      if (this.albumId != albumId) return false;
      if (album?.identityKey != albumIdentityKey) return false;
    }
    if (destination == ShellDestination.artistDetail &&
        this.artistId != artistId) {
      return false;
    }
    if (destination == ShellDestination.playlistDetail &&
        this.playlistId != playlistId) {
      return false;
    }
    if (destination == ShellDestination.smartPlaylistDetail &&
        this.smartPlaylistId != smartPlaylistId) {
      return false;
    }
    if (destination == ShellDestination.wrapped &&
        (this.wrappedKind != wrappedKind ||
            this.wrappedYear != wrappedYear ||
            this.wrappedMonth != wrappedMonth)) {
      return false;
    }
    return true;
  }
}
