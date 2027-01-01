import 'package:flutter/foundation.dart';

import '../../diagnostics/app_logger.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../features/wrapped/recap.dart';
import '../../library/models.dart';
import '../../ui/settings/settings_store.dart';
import 'shell_destination.dart';

/// UI-agnostic controller coordinating UI v2 shell navigation history,
/// sidebar compact preference, docked side-panel state, and search overlay.
///
/// Mirrors the legacy `AppNavigator` history rules and `SidePanelController`
/// persistence semantics without importing Flutter widgets.
class ShellController extends ChangeNotifier {
  /// Maximum number of entries retained in the navigation history stack.
  static const int kMaxHistory = 50;

  final SettingsStore? _settingsStore;
  final List<ShellNavEntry> _history = [];
  int _historyIndex = 0;
  int _idSeq = 0;

  bool _sidebarCompact;
  bool _sidePanelOpen;
  ShellSidePanelTab _sidePanelTab;
  bool _isSearchOpen;
  bool _syncingSettings = false;

  /// Optional callback invoked to capture active view state before navigating.
  void Function(Map<String, Object?>)? onCaptureViewState;

  /// Creates a [ShellController].
  ///
  /// When [settingsStore] is provided, initial `sidebarCompact`,
  /// `sidePanelOpen`, and `sidePanelTab` are hydrated from settings and
  /// kept in sync bidirectionally.
  ShellController({
    SettingsStore? settingsStore,
    ShellDestination initialDestination = ShellDestination.home,
    bool initialSidebarCompact = false,
    bool initialSidePanelOpen = false,
    ShellSidePanelTab initialSidePanelTab = ShellSidePanelTab.queue,
    bool initialSearchOpen = false,
  })  : _settingsStore = settingsStore,
        _sidebarCompact =
            settingsStore?.settings.sidebarCompact ?? initialSidebarCompact,
        _sidePanelOpen =
            settingsStore?.settings.sidePanelOpen ?? initialSidePanelOpen,
        _sidePanelTab = settingsStore != null
            ? ShellSidePanelTab.fromName(settingsStore.settings.sidePanelTab)
            : initialSidePanelTab,
        _isSearchOpen = initialSearchOpen {
    _history.add(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: initialDestination,
      ),
    );
    _historyIndex = 0;
    _settingsStore?.addListener(_onSettingsChanged);
  }

  /// Current active navigation entry.
  ShellNavEntry get currentEntry => _history[_historyIndex];

  /// Current active destination.
  ShellDestination get current => currentEntry.destination;

  /// Previous destination in the history stack, or `null` when at root.
  ShellDestination? get previousDestination =>
      _historyIndex > 0 ? _history[_historyIndex - 1].destination : null;

  /// Selected album ID when [current] is [ShellDestination.albumDetail].
  String? get selectedAlbumId => currentEntry.albumId;

  /// Selected album model when available.
  AlbumSummary? get selectedAlbum => currentEntry.album;

  /// Selected artist ID when [current] is [ShellDestination.artistDetail].
  String? get selectedArtistId => currentEntry.artistId;

  /// Selected artist model when available.
  ArtistSummary? get selectedArtist => currentEntry.artist;

  /// Selected playlist ID when [current] is [ShellDestination.playlistDetail].
  int? get selectedPlaylistId => currentEntry.playlistId;

  /// Selected playlist model when available.
  PlaylistSummary? get selectedPlaylist => currentEntry.playlist;

  /// Selected smart playlist ID when [current] is
  /// [ShellDestination.smartPlaylistDetail].
  String? get selectedSmartPlaylistId => currentEntry.smartPlaylistId;

  /// Selected smart playlist model when available.
  SmartPlaylist? get selectedSmartPlaylist => currentEntry.smartPlaylist;

  /// Whether navigating back is possible.
  bool get canGoBack => _historyIndex > 0;

  /// Whether navigating forward is possible.
  bool get canGoForward => _historyIndex < _history.length - 1;

  /// Unmodifiable view of the navigation history stack.
  List<ShellNavEntry> get history => List.unmodifiable(_history);

  /// Current index within [history].
  int get historyIndex => _historyIndex;

  /// Persisted preference for whether the sidebar is collapsed to icons.
  bool get sidebarCompact => _sidebarCompact;

  /// Persisted preference for whether the docked side panel is open.
  bool get sidePanelOpen => _sidePanelOpen;

  /// Active tab inside the docked side panel (`queue`, `lyrics`, or `eq`).
  ShellSidePanelTab get sidePanelTab => _sidePanelTab;

  /// Whether the quick-search overlay is currently open.
  bool get isSearchOpen => _isSearchOpen;

  /// Whether the current destination permits toggling the docked side panel.
  bool get canShowSidePanelForDestination =>
      current != ShellDestination.fullScreen &&
      current != ShellDestination.nowPlaying &&
      current != ShellDestination.lyrics;

  void _captureViewState() {
    try {
      onCaptureViewState?.call(currentEntry.viewState);
    } catch (e, st) {
      AppLogger.instance.warn(
        'ShellController',
        'Failed capturing view state on navigation',
        e,
        st,
      );
    }
  }

  void _pushEntry(ShellNavEntry entry) {
    // 1. Pushing an entry equal to the current one is a no-op.
    if (currentEntry.matches(
      destination: entry.destination,
      albumId: entry.albumId,
      albumIdentityKey: entry.album?.identityKey,
      artistId: entry.artistId,
      playlistId: entry.playlistId,
      smartPlaylistId: entry.smartPlaylistId,
      wrappedKind: entry.wrappedKind,
      wrappedYear: entry.wrappedYear,
      wrappedMonth: entry.wrappedMonth,
    )) {
      return;
    }

    // 2. Pushing an entry equal to the previous entry acts as goBack (toggle-back).
    if (_historyIndex > 0) {
      final prev = _history[_historyIndex - 1];
      if (prev.matches(
        destination: entry.destination,
        albumId: entry.albumId,
        albumIdentityKey: entry.album?.identityKey,
        artistId: entry.artistId,
        playlistId: entry.playlistId,
        smartPlaylistId: entry.smartPlaylistId,
        wrappedKind: entry.wrappedKind,
        wrappedYear: entry.wrappedYear,
        wrappedMonth: entry.wrappedMonth,
      )) {
        goBack();
        return;
      }
    }

    _captureViewState();

    // 3. Drop forward entries when pushing after going back.
    if (_historyIndex < _history.length - 1) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }

    _history.add(entry);
    _historyIndex = _history.length - 1;

    // 4. Cap history length at kMaxHistory.
    if (_history.length > kMaxHistory) {
      _history.removeAt(0);
      _historyIndex--;
    }

    notifyListeners();
  }

  /// Navigates to [destination].
  void navigateTo(ShellDestination destination) {
    _pushEntry(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: destination,
      ),
    );
  }

  /// Navigates to the detail screen for [albumId] and optional [album].
  void openAlbumDetail(String albumId, {AlbumSummary? album}) {
    _pushEntry(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: ShellDestination.albumDetail,
        albumId: albumId,
        album: album,
      ),
    );
  }

  /// Navigates to the detail screen for [artistId] and optional [artist].
  void openArtistDetail(String artistId, {ArtistSummary? artist}) {
    _pushEntry(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: ShellDestination.artistDetail,
        artistId: artistId,
        artist: artist,
      ),
    );
  }

  /// Navigates to the detail screen for playlist [id] and optional [playlist].
  void openPlaylistDetail(int id, {PlaylistSummary? playlist}) {
    _pushEntry(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: ShellDestination.playlistDetail,
        playlistId: id,
        playlist: playlist,
      ),
    );
  }

  /// Navigates to the detail screen for smart playlist [id].
  void openSmartPlaylistDetail(String id, {SmartPlaylist? smartPlaylist}) {
    _pushEntry(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: ShellDestination.smartPlaylistDetail,
        smartPlaylistId: id,
        smartPlaylist: smartPlaylist,
      ),
    );
  }

  /// Navigates to Wrapped / Weekly Recap with optional period arguments.
  void openWrapped({
    RecapPeriodKind kind = RecapPeriodKind.monthly,
    int? year,
    int? month,
  }) {
    _pushEntry(
      ShellNavEntry(
        id: 'nav_${_idSeq++}',
        destination: ShellDestination.wrapped,
        wrappedKind: kind,
        wrappedYear: year,
        wrappedMonth: month,
      ),
    );
  }

  /// Convenience navigation helpers matching legacy `AppNavigator`.
  void openHome() => navigateTo(ShellDestination.home);
  void openAlbums() => navigateTo(ShellDestination.albums);
  void openArtists() => navigateTo(ShellDestination.artists);
  void openTracks() => navigateTo(ShellDestination.tracks);
  void openStats() => navigateTo(ShellDestination.stats);
  void openAudioLab() => navigateTo(ShellDestination.audioLab);
  void openFolders() => navigateTo(ShellDestination.folders);
  void openNowPlaying() => navigateTo(ShellDestination.nowPlaying);
  void openFullScreen() => navigateTo(ShellDestination.fullScreen);
  void openSettings() => navigateTo(ShellDestination.settings);
  void openAudioPanels() => navigateTo(ShellDestination.audioPanels);
  void openPlaylists() => navigateTo(ShellDestination.playlists);
  void openFavorites() => navigateTo(ShellDestination.favorites);
  void openRecentlyPlayed() => navigateTo(ShellDestination.recentlyPlayed);
  void openLyrics() => navigateTo(ShellDestination.lyrics);
  void openQueue() => navigateTo(ShellDestination.queue);

  /// Toggles between [ShellDestination.fullScreen] and the previous entry.
  void toggleFullScreen() {
    if (current == ShellDestination.fullScreen) {
      goBack();
    } else {
      openFullScreen();
    }
  }

  /// Navigates back to the previous entry. Returns `true` if popped.
  bool goBack() {
    if (!canGoBack) return false;
    _captureViewState();
    _historyIndex--;
    notifyListeners();
    return true;
  }

  /// Navigates forward to the next entry. Returns `true` if moved forward.
  bool goForward() {
    if (!canGoForward) return false;
    _captureViewState();
    _historyIndex++;
    notifyListeners();
    return true;
  }

  /// Handles `Esc` following legacy `AppShell` rules: closes search if open,
  /// otherwise pops `fullScreen`/`nowPlaying`/`lyrics`/`queue`.
  bool handleEscape() {
    if (_isSearchOpen) {
      closeSearch();
      return true;
    }
    if (current == ShellDestination.fullScreen ||
        current == ShellDestination.nowPlaying ||
        current == ShellDestination.lyrics ||
        current == ShellDestination.queue) {
      return goBack();
    }
    return false;
  }

  /// Sets the persisted sidebar compact preference.
  void setSidebarCompact(bool compact) {
    if (_sidebarCompact == compact) return;
    _sidebarCompact = compact;
    _persistSettings();
    notifyListeners();
  }

  /// Toggles the persisted sidebar compact preference.
  void toggleSidebarCompact() => setSidebarCompact(!_sidebarCompact);

  /// Opens the docked side panel, optionally switching to [tab].
  void openSidePanel({ShellSidePanelTab? tab}) {
    final nextTab = tab ?? _sidePanelTab;
    if (_sidePanelOpen && _sidePanelTab == nextTab) return;
    _sidePanelOpen = true;
    _sidePanelTab = nextTab;
    _persistSettings();
    notifyListeners();
  }

  /// Closes the docked side panel while preserving [sidePanelTab].
  void closeSidePanel() {
    if (!_sidePanelOpen) return;
    _sidePanelOpen = false;
    _persistSettings();
    notifyListeners();
  }

  /// Switches the active docked side panel tab without changing open state.
  void setSidePanelTab(ShellSidePanelTab tab) {
    if (_sidePanelTab == tab) return;
    _sidePanelTab = tab;
    _persistSettings();
    notifyListeners();
  }

  /// Toggles the docked side panel for [tab]: closes if already open on [tab],
  /// otherwise opens (or switches) to [tab].
  ///
  /// When [respectDestinationGuard] is `true`, toggling is ignored on
  /// `fullScreen`, `nowPlaying`, and `lyrics` (matching legacy `AppShell`).
  void toggleSidePanelTab(
    ShellSidePanelTab tab, {
    bool respectDestinationGuard = false,
  }) {
    if (respectDestinationGuard && !canShowSidePanelForDestination) {
      return;
    }
    if (_sidePanelOpen && _sidePanelTab == tab) {
      closeSidePanel();
      return;
    }
    _sidePanelOpen = true;
    _sidePanelTab = tab;
    _persistSettings();
    notifyListeners();
  }

  /// Opens the quick-search overlay.
  void openSearch() {
    if (_isSearchOpen) return;
    _isSearchOpen = true;
    notifyListeners();
  }

  /// Closes the quick-search overlay.
  void closeSearch() {
    if (!_isSearchOpen) return;
    _isSearchOpen = false;
    notifyListeners();
  }

  /// Toggles the quick-search overlay open/closed.
  void toggleSearch() {
    _isSearchOpen = !_isSearchOpen;
    notifyListeners();
  }

  void _persistSettings() {
    final store = _settingsStore;
    if (store == null) return;
    _syncingSettings = true;
    try {
      store.update(
        (s) => s.copyWith(
          sidebarCompact: _sidebarCompact,
          sidePanelOpen: _sidePanelOpen,
          sidePanelTab: _sidePanelTab.persistedName,
        ),
      );
    } finally {
      _syncingSettings = false;
    }
  }

  void _onSettingsChanged() {
    if (_syncingSettings) return;
    final store = _settingsStore;
    if (store == null) return;
    final nextCompact = store.settings.sidebarCompact;
    final nextOpen = store.settings.sidePanelOpen;
    final nextTab =
        ShellSidePanelTab.fromName(store.settings.sidePanelTab);
    if (nextCompact != _sidebarCompact ||
        nextOpen != _sidePanelOpen ||
        nextTab != _sidePanelTab) {
      _sidebarCompact = nextCompact;
      _sidePanelOpen = nextOpen;
      _sidePanelTab = nextTab;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _settingsStore?.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
