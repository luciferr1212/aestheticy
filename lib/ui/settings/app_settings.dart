import 'package:flutter/foundation.dart';

import '../../audio/audio_models.dart';
import '../../library/sort_key.dart';
import '../glass/glass_quality.dart';
import 'shortcut_registry.dart';

part 'app_settings_codec.dart';

/// Immutable model representing persistent user preferences and UI configuration.
class AppSettings {
  /// Valid UI v2 theme identifiers.
  static const List<String> validThemeIds = [
    'default',
    'dark',
    'light',
    'song',
    'vivid',
  ];

  /// Ordered section visibility keys for the UI v2 Home screen.
  static const List<String> homeSectionKeys = [
    'continueListening',
    'jumpBackIn',
    'recentlyAdded',
    'rediscover',
    'smartPlaylists',
  ];

  /// Default Home section visibility map (all enabled).
  static const Map<String, bool> defaultHomeSections = {
    'continueListening': true,
    'jumpBackIn': true,
    'recentlyAdded': true,
    'rediscover': true,
    'smartPlaylists': true,
  };

  /// Selected interface language ('en' or 'ar').
  final String language;

  /// User display name for personalized greetings.
  final String userName;

  /// Active glass rendering quality tier.
  final GlassQuality glassQuality;

  /// Whether animations and motion transitions are disabled.
  final bool reduceMotion;

  /// Whether visual effects automatically step down to Light on battery power.
  final bool reduceEffectsOnBattery;

  /// Whether the navigation sidebar renders in compact icon-only mode.
  final bool sidebarCompact;

  /// Music library grid/list layout mode ('square', 'wide', or 'list').
  final String libraryViewMode;

  /// Artists list layout mode ('circle', 'square', or 'list').
  final String artistsViewMode;

  /// Playlists list layout mode ('square', 'wide', or 'list').
  final String playlistsViewMode;

  /// Album tab sort key (e.g. 'recentlyAdded', 'title', 'artist').
  final String albumSort;

  /// Whether album list sorting is in reverse direction (e.g. descending).
  final bool albumsSortReversed;

  /// Track tab sort key (e.g. 'title', 'artist', 'recentlyAdded').
  final String trackSort;

  /// Whether track list sorting is in reverse direction.
  final bool tracksSortReversed;

  /// Artists tab sort key (e.g. 'name', 'mostSongs', 'mostAlbums', 'recentlyAdded').
  final String artistsSort;

  /// Whether artists list sorting is in reverse direction.
  final bool artistsSortReversed;

  /// Playlists tab sort key (e.g. 'name', 'trackCount', 'recentlyAdded').
  final String playlistsSort;

  /// Whether playlists list sorting is in reverse direction.
  final bool playlistsSortReversed;

  /// Favorites tab sort key (e.g. 'recentlyAdded', 'title', 'artist', 'album', 'duration').
  final String favoritesSort;

  /// Whether favorites list sorting is in reverse direction.
  final bool favoritesSortReversed;

  /// Recently played tab sort key (e.g. 'playedAt', 'title', 'artist', 'duration').
  final String recentlyPlayedSort;

  /// Whether recently played list sorting is in reverse direction.
  final bool recentlyPlayedSortReversed;

  /// Artist detail track list sort key (e.g. 'title', 'album', 'mostPlayed', 'recentlyAdded', 'duration').
  final String artistDetailTrackSort;

  /// Whether artist detail track list sorting is in reverse direction.
  final bool artistDetailTrackSortReversed;

  /// Custom ordered artist keys for Albums page artist chips.
  final List<String> albumsArtistChipsOrder;

  /// Whether floating decorative glass shapes appear in full-screen view.
  final bool fullScreenGlassShapes;

  /// Whether to show the welcome intro animation once on app launch.
  final bool showIntro;

  /// Whether Arabic-Indic digits (٠-٩) replace Western digits when language is 'ar'.
  final bool arabicNumerals;

  /// Interface text scaling tier ('small', 'normal', 'large').
  final String textScale;

  /// Chosen UI font family ('system' or a bundled family name).
  final String uiFont;

  /// Display mode for artist names ('asTagged', 'followLanguage', 'alwaysArabic').
  final String artistNameMode;

  /// Selected audio output device ID ('auto' for default).
  final String outputDeviceId;

  /// Whether playback automatically pauses immediately when an explicitly
  /// selected output device disconnects.
  final bool pauseOnDeviceLoss;

  /// Whether exclusive audio output mode is enabled.
  final bool exclusiveMode;

  /// ReplayGain normalization mode ('off', 'track', 'album').
  final String replayGainMode;

  /// ReplayGain pre-amplification in dB (-15.0 to +15.0).
  final double replayGainPreampDb;

  /// Whether to save and restore playback queue, position, and modes across app restarts.
  final bool resumeSession;

  /// Output playback volume (0.0 to 1.0).
  final double volume;

  /// Whether Windows System Media Transport Controls (SMTC) integration is enabled.
  final bool mediaControls;

  /// Whether to prevent system sleep while audio is actively playing.
  final bool preventSleepWhilePlaying;

  /// Window close button behavior ('quit' or 'tray').
  final String closeBehavior;

  /// Active lyrics retrieval strategy ('localThenOnline', 'onlineThenLocal', 'localOnly', 'onlineOnly', 'off').
  final String lyricsSource;

  /// Highlighting granularity ('line' or 'word').
  final String lyricsHighlight;

  /// Whether lyrics are shown in full-screen playback mode.
  final bool showLyricsInFullScreen;

  /// Step size in seconds for arrow-key seeking (1, 2, or 5).
  final int seekStepSeconds;

  /// Window shape in mini player mode ('wide' or 'square').
  final String miniPlayerShape;

  /// Default desktop placement position for mini player ('bottomRight', 'topCenter', or 'remember').
  final String miniPlayerPosition;

  /// Whether mini player window stays pinned always on top of other windows.
  final bool miniPlayerAlwaysOnTop;

  /// Last remembered X coordinate in logical pixels (used when position is 'remember').
  final double? miniPlayerLastX;

  /// Last remembered Y coordinate in logical pixels (used when position is 'remember').
  final double? miniPlayerLastY;

  /// Whether compact lyrics are displayed in the mini player window.
  final bool miniPlayerShowLyrics;

  /// Transition smoothness mode for audio playback ('off', 'soft', or 'smooth').
  final String transitionSmoothness;

  /// Whether the docked right side panel is open.
  final bool sidePanelOpen;

  /// Active tab in the docked right side panel ('queue' or 'lyrics').
  final String sidePanelTab;

  /// Behavior when audio files are opened from the OS ('replaceQueueAndPlay' or 'addToQueue').
  final String openFilesBehavior;

  /// Whether Aestheticy starts minimized / hidden to tray.
  final bool startMinimized;

  /// Whether Aestheticy watches available library folders for changes.
  final bool watchLibraryFolders;

  /// Whether garbled legacy tag encodings (CP1256 / UTF-8 mojibake) are repaired on scan.
  final bool repairLegacyTagEncoding;

  /// Whether leading articles (`the`, `a`, `an`, `"ال"`) are ignored in sorting.
  final bool ignoreLeadingArticles;

  /// Script priority when sorting mixed Latin and Arabic text
  /// (`'followLanguage'`, `'latinFirst'`, or `'arabicFirst'`).
  final String sortScriptOrder;

  /// Hidden feature flag overrides parsed from `ui_settings.json` (no UI).
  final Map<String, bool> featureFlags;

  /// Customized keyboard shortcut bindings keyed by stable action ID.
  /// Empty string (`''`) indicates an explicitly cleared (unbound) action.
  final Map<String, String> shortcutOverrides;

  /// Whether Aestheticy checks GitHub Releases automatically at most once every 24h.
  final bool updateAutoCheckEnabled;

  /// Epoch milliseconds (UTC) of the last completed update manifest check.
  final int updateLastCheckMs;

  /// Full version string skipped by the user (suppressed from auto-check notices).
  final String updateSkippedVersion;

  /// Active UI v2 theme identifier ('default', 'dark', 'light', 'song', or 'vivid').
  final String themeId;

  /// Visibility flags for UI v2 Home screen sections.
  final Map<String, bool> homeSections;

  /// Resolves the active [SortScriptOrder] from [sortScriptOrder] and [language].
  SortScriptOrder get effectiveSortScriptOrder => SortScriptOrder.resolve(
        settingValue: sortScriptOrder,
        language: language,
      );

  /// Whether smooth volume fade transitions are enabled around playback changes.
  bool get smoothTransitions => transitionSmoothness != 'off';

  /// Resolves the active [FadeProfile] for this configuration.
  FadeProfile get fadeProfile {
    switch (transitionSmoothness) {
      case 'off':
        return FadeProfile.off;
      case 'soft':
        return FadeProfile.soft;
      case 'smooth':
      default:
        return FadeProfile.smooth;
    }
  }

  /// Creates an [AppSettings] instance with strict defaults.
  const AppSettings({
    this.language = 'en',
    this.userName = '',
    this.glassQuality = GlassQuality.full,
    this.reduceMotion = false,
    this.reduceEffectsOnBattery = true,
    this.sidebarCompact = false,
    this.libraryViewMode = 'square',
    this.artistsViewMode = 'circle',
    this.playlistsViewMode = 'square',
    this.albumSort = 'recentlyAdded',
    this.albumsSortReversed = true,
    this.trackSort = 'title',
    this.tracksSortReversed = false,
    this.artistsSort = 'name',
    this.artistsSortReversed = false,
    this.playlistsSort = 'name',
    this.playlistsSortReversed = false,
    this.favoritesSort = 'recentlyAdded',
    this.favoritesSortReversed = false,
    this.recentlyPlayedSort = 'playedAt',
    this.recentlyPlayedSortReversed = false,
    this.artistDetailTrackSort = 'title',
    this.artistDetailTrackSortReversed = false,
    this.albumsArtistChipsOrder = const [],
    this.fullScreenGlassShapes = true,
    this.showIntro = true,
    this.arabicNumerals = false,
    this.textScale = 'normal',
    this.uiFont = 'system',
    this.artistNameMode = 'followLanguage',
    this.outputDeviceId = 'auto',
    this.pauseOnDeviceLoss = true,
    this.exclusiveMode = false,
    this.replayGainMode = 'off',
    double replayGainPreampDb = 0.0,
    this.resumeSession = true,
    double volume = 1.0,
    this.mediaControls = true,
    this.preventSleepWhilePlaying = true,
    String closeBehavior = 'quit',
    String lyricsSource = 'localThenOnline',
    String lyricsHighlight = 'word',
    this.showLyricsInFullScreen = true,
    int seekStepSeconds = 2,
    String miniPlayerShape = 'wide',
    String miniPlayerPosition = 'bottomRight',
    this.miniPlayerAlwaysOnTop = true,
    this.miniPlayerLastX,
    this.miniPlayerLastY,
    this.miniPlayerShowLyrics = false,
    String transitionSmoothness = 'smooth',
    bool? smoothTransitions,
    this.sidePanelOpen = false,
    String sidePanelTab = 'queue',
    String openFilesBehavior = 'replaceQueueAndPlay',
    this.startMinimized = false,
    this.watchLibraryFolders = true,
    this.repairLegacyTagEncoding = true,
    this.ignoreLeadingArticles = true,
    String sortScriptOrder = 'followLanguage',
    this.featureFlags = const {},
    this.shortcutOverrides = const {},
    this.updateAutoCheckEnabled = true,
    int updateLastCheckMs = 0,
    this.updateSkippedVersion = '',
    String themeId = 'default',
    this.homeSections = defaultHomeSections,
  }) : updateLastCheckMs = updateLastCheckMs < 0 ? 0 : updateLastCheckMs,
        themeId = (themeId == 'dark' ||
                themeId == 'light' ||
                themeId == 'song' ||
                themeId == 'vivid')
            ? themeId
            : 'default',
        replayGainPreampDb = replayGainPreampDb < -15.0
            ? -15.0
            : (replayGainPreampDb > 15.0 ? 15.0 : replayGainPreampDb),
        volume = volume < 0.0 ? 0.0 : (volume > 1.0 ? 1.0 : volume),
        closeBehavior = closeBehavior == 'tray' ? 'tray' : 'quit',
        lyricsSource = (lyricsSource == 'onlineThenLocal' ||
                lyricsSource == 'localOnly' ||
                lyricsSource == 'onlineOnly' ||
                lyricsSource == 'off')
            ? lyricsSource
            : 'localThenOnline',
        lyricsHighlight = lyricsHighlight == 'line' ? 'line' : 'word',
        seekStepSeconds =
            (seekStepSeconds == 1 || seekStepSeconds == 5) ? seekStepSeconds : 2,
        miniPlayerShape = (miniPlayerShape == 'square') ? 'square' : 'wide',
        miniPlayerPosition = (miniPlayerPosition == 'topCenter' ||
                miniPlayerPosition == 'remember')
            ? miniPlayerPosition
            : 'bottomRight',
        transitionSmoothness = (transitionSmoothness == 'off' ||
                transitionSmoothness == 'soft' ||
                transitionSmoothness == 'smooth')
            ? (smoothTransitions == false && transitionSmoothness == 'smooth'
                ? 'off'
                : transitionSmoothness)
            : 'smooth',
        sidePanelTab = (sidePanelTab == 'lyrics' || sidePanelTab == 'eq')
            ? sidePanelTab
            : 'queue',
        openFilesBehavior = openFilesBehavior == 'addToQueue'
            ? 'addToQueue'
            : 'replaceQueueAndPlay',
        sortScriptOrder = (sortScriptOrder == 'latinFirst' ||
                sortScriptOrder == 'arabicFirst')
            ? sortScriptOrder
            : 'followLanguage';

  static double _clampPreamp(num? value) {
    if (value == null) return 0.0;
    final d = value.toDouble();
    if (d.isNaN) return 0.0;
    return d.clamp(-15.0, 15.0);
  }

  static double _clampVolume(num? value) {
    if (value == null) return 1.0;
    final d = value.toDouble();
    if (d.isNaN) return 1.0;
    return d.clamp(0.0, 1.0);
  }

  static Map<String, bool> _normalizeHomeSections(Map<String, bool> raw) {
    final normalized = <String, bool>{
      for (final key in homeSectionKeys) key: raw[key] ?? true,
    };
    return Map.unmodifiable(normalized);
  }

  /// Creates a copy of this settings instance with updated fields.
  AppSettings copyWith({
    String? language,
    String? userName,
    GlassQuality? glassQuality,
    bool? reduceMotion,
    bool? reduceEffectsOnBattery,
    bool? sidebarCompact,
    String? libraryViewMode,
    String? artistsViewMode,
    String? playlistsViewMode,
    String? albumSort,
    bool? albumsSortReversed,
    String? trackSort,
    bool? tracksSortReversed,
    String? artistsSort,
    bool? artistsSortReversed,
    String? playlistsSort,
    bool? playlistsSortReversed,
    String? favoritesSort,
    bool? favoritesSortReversed,
    String? recentlyPlayedSort,
    bool? recentlyPlayedSortReversed,
    String? artistDetailTrackSort,
    bool? artistDetailTrackSortReversed,
    List<String>? albumsArtistChipsOrder,
    bool? fullScreenGlassShapes,
    bool? showIntro,
    bool? arabicNumerals,
    String? textScale,
    String? uiFont,
    String? artistNameMode,
    String? outputDeviceId,
    bool? pauseOnDeviceLoss,
    bool? exclusiveMode,
    String? replayGainMode,
    double? replayGainPreampDb,
    bool? resumeSession,
    double? volume,
    bool? mediaControls,
    bool? preventSleepWhilePlaying,
    String? closeBehavior,
    String? lyricsSource,
    String? lyricsHighlight,
    bool? showLyricsInFullScreen,
    int? seekStepSeconds,
    String? miniPlayerShape,
    String? miniPlayerPosition,
    bool? miniPlayerAlwaysOnTop,
    double? miniPlayerLastX,
    double? miniPlayerLastY,
    bool? miniPlayerShowLyrics,
    String? transitionSmoothness,
    bool? smoothTransitions,
    bool? sidePanelOpen,
    String? sidePanelTab,
    String? openFilesBehavior,
    bool? startMinimized,
    bool? watchLibraryFolders,
    bool? repairLegacyTagEncoding,
    bool? ignoreLeadingArticles,
    String? sortScriptOrder,
    Map<String, bool>? featureFlags,
    Map<String, String>? shortcutOverrides,
    bool? updateAutoCheckEnabled,
    int? updateLastCheckMs,
    String? updateSkippedVersion,
    String? themeId,
    Map<String, bool>? homeSections,
  }) {
    String resolvedSmoothness = this.transitionSmoothness;
    if (transitionSmoothness != null) {
      resolvedSmoothness = (transitionSmoothness == 'off' ||
              transitionSmoothness == 'soft' ||
              transitionSmoothness == 'smooth')
          ? transitionSmoothness
          : 'smooth';
    } else if (smoothTransitions != null) {
      resolvedSmoothness = smoothTransitions ? 'smooth' : 'off';
    }
    return AppSettings(
      language: language ?? this.language,
      userName: userName ?? this.userName,
      glassQuality: glassQuality ?? this.glassQuality,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      reduceEffectsOnBattery:
          reduceEffectsOnBattery ?? this.reduceEffectsOnBattery,
      sidebarCompact: sidebarCompact ?? this.sidebarCompact,
      libraryViewMode: libraryViewMode ?? this.libraryViewMode,
      artistsViewMode: artistsViewMode ?? this.artistsViewMode,
      playlistsViewMode: playlistsViewMode ?? this.playlistsViewMode,
      albumSort: albumSort ?? this.albumSort,
      albumsSortReversed: albumsSortReversed ?? this.albumsSortReversed,
      trackSort: trackSort ?? this.trackSort,
      tracksSortReversed: tracksSortReversed ?? this.tracksSortReversed,
      artistsSort: artistsSort ?? this.artistsSort,
      artistsSortReversed: artistsSortReversed ?? this.artistsSortReversed,
      playlistsSort: playlistsSort ?? this.playlistsSort,
      playlistsSortReversed: playlistsSortReversed ?? this.playlistsSortReversed,
      favoritesSort: favoritesSort ?? this.favoritesSort,
      favoritesSortReversed: favoritesSortReversed ?? this.favoritesSortReversed,
      recentlyPlayedSort: recentlyPlayedSort ?? this.recentlyPlayedSort,
      recentlyPlayedSortReversed:
          recentlyPlayedSortReversed ?? this.recentlyPlayedSortReversed,
      artistDetailTrackSort:
          artistDetailTrackSort ?? this.artistDetailTrackSort,
      artistDetailTrackSortReversed:
          artistDetailTrackSortReversed ?? this.artistDetailTrackSortReversed,
      albumsArtistChipsOrder:
          albumsArtistChipsOrder ?? this.albumsArtistChipsOrder,
      fullScreenGlassShapes:
          fullScreenGlassShapes ?? this.fullScreenGlassShapes,
      showIntro: showIntro ?? this.showIntro,
      arabicNumerals: arabicNumerals ?? this.arabicNumerals,
      textScale: textScale ?? this.textScale,
      uiFont: uiFont ?? this.uiFont,
      artistNameMode: artistNameMode ?? this.artistNameMode,
      outputDeviceId: outputDeviceId ?? this.outputDeviceId,
      pauseOnDeviceLoss: pauseOnDeviceLoss ?? this.pauseOnDeviceLoss,
      exclusiveMode: exclusiveMode ?? this.exclusiveMode,
      replayGainMode: replayGainMode ?? this.replayGainMode,
      replayGainPreampDb: replayGainPreampDb != null
          ? _clampPreamp(replayGainPreampDb)
          : this.replayGainPreampDb,
      resumeSession: resumeSession ?? this.resumeSession,
      volume: volume != null ? _clampVolume(volume) : this.volume,
      mediaControls: mediaControls ?? this.mediaControls,
      preventSleepWhilePlaying:
          preventSleepWhilePlaying ?? this.preventSleepWhilePlaying,
      closeBehavior: closeBehavior ?? this.closeBehavior,
      lyricsSource: lyricsSource ?? this.lyricsSource,
      lyricsHighlight: lyricsHighlight ?? this.lyricsHighlight,
      showLyricsInFullScreen:
          showLyricsInFullScreen ?? this.showLyricsInFullScreen,
      seekStepSeconds: seekStepSeconds ?? this.seekStepSeconds,
      miniPlayerShape: miniPlayerShape ?? this.miniPlayerShape,
      miniPlayerPosition: miniPlayerPosition ?? this.miniPlayerPosition,
      miniPlayerAlwaysOnTop:
          miniPlayerAlwaysOnTop ?? this.miniPlayerAlwaysOnTop,
      miniPlayerLastX: miniPlayerLastX ?? this.miniPlayerLastX,
      miniPlayerLastY: miniPlayerLastY ?? this.miniPlayerLastY,
      miniPlayerShowLyrics: miniPlayerShowLyrics ?? this.miniPlayerShowLyrics,
      transitionSmoothness: resolvedSmoothness,
      sidePanelOpen: sidePanelOpen ?? this.sidePanelOpen,
      sidePanelTab: sidePanelTab == null
          ? this.sidePanelTab
          : ((sidePanelTab == 'lyrics' || sidePanelTab == 'eq')
              ? sidePanelTab
              : 'queue'),
      openFilesBehavior: openFilesBehavior == null
          ? this.openFilesBehavior
          : (openFilesBehavior == 'addToQueue'
              ? 'addToQueue'
              : 'replaceQueueAndPlay'),
      startMinimized: startMinimized ?? this.startMinimized,
      watchLibraryFolders: watchLibraryFolders ?? this.watchLibraryFolders,
      repairLegacyTagEncoding:
          repairLegacyTagEncoding ?? this.repairLegacyTagEncoding,
      ignoreLeadingArticles:
          ignoreLeadingArticles ?? this.ignoreLeadingArticles,
      sortScriptOrder: sortScriptOrder == null
          ? this.sortScriptOrder
          : ((sortScriptOrder == 'latinFirst' ||
                  sortScriptOrder == 'arabicFirst')
              ? sortScriptOrder
              : 'followLanguage'),
      featureFlags: featureFlags ?? this.featureFlags,
      shortcutOverrides: shortcutOverrides ?? this.shortcutOverrides,
      updateAutoCheckEnabled:
          updateAutoCheckEnabled ?? this.updateAutoCheckEnabled,
      updateLastCheckMs: updateLastCheckMs ?? this.updateLastCheckMs,
      updateSkippedVersion: updateSkippedVersion ?? this.updateSkippedVersion,
      themeId: themeId ?? this.themeId,
      homeSections: homeSections == null
          ? this.homeSections
          : _normalizeHomeSections(homeSections),
    );
  }

  /// Serializes this instance to a JSON-compatible map.
  Map<String, Object?> toJson() => _appSettingsToJson(this);

  /// Deserializes an [AppSettings] instance from a JSON map with tolerant fallback.
  factory AppSettings.fromJson(Map<String, Object?>? json) =>
      _appSettingsFromJson(json);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          runtimeType == other.runtimeType &&
          language == other.language &&
          userName == other.userName &&
          glassQuality == other.glassQuality &&
          reduceMotion == other.reduceMotion &&
          reduceEffectsOnBattery == other.reduceEffectsOnBattery &&
          sidebarCompact == other.sidebarCompact &&
          libraryViewMode == other.libraryViewMode &&
          artistsViewMode == other.artistsViewMode &&
          playlistsViewMode == other.playlistsViewMode &&
          albumSort == other.albumSort &&
          albumsSortReversed == other.albumsSortReversed &&
          trackSort == other.trackSort &&
          tracksSortReversed == other.tracksSortReversed &&
          artistsSort == other.artistsSort &&
          artistsSortReversed == other.artistsSortReversed &&
          playlistsSort == other.playlistsSort &&
          playlistsSortReversed == other.playlistsSortReversed &&
          favoritesSort == other.favoritesSort &&
          favoritesSortReversed == other.favoritesSortReversed &&
          recentlyPlayedSort == other.recentlyPlayedSort &&
          recentlyPlayedSortReversed == other.recentlyPlayedSortReversed &&
          artistDetailTrackSort == other.artistDetailTrackSort &&
          artistDetailTrackSortReversed ==
              other.artistDetailTrackSortReversed &&
          listEquals(albumsArtistChipsOrder, other.albumsArtistChipsOrder) &&
          fullScreenGlassShapes == other.fullScreenGlassShapes &&
          showIntro == other.showIntro &&
          arabicNumerals == other.arabicNumerals &&
          textScale == other.textScale &&
          uiFont == other.uiFont &&
          artistNameMode == other.artistNameMode &&
          outputDeviceId == other.outputDeviceId &&
          pauseOnDeviceLoss == other.pauseOnDeviceLoss &&
          exclusiveMode == other.exclusiveMode &&
          replayGainMode == other.replayGainMode &&
          replayGainPreampDb == other.replayGainPreampDb &&
          resumeSession == other.resumeSession &&
          volume == other.volume &&
          mediaControls == other.mediaControls &&
          preventSleepWhilePlaying == other.preventSleepWhilePlaying &&
          closeBehavior == other.closeBehavior &&
          lyricsSource == other.lyricsSource &&
          lyricsHighlight == other.lyricsHighlight &&
          showLyricsInFullScreen == other.showLyricsInFullScreen &&
          seekStepSeconds == other.seekStepSeconds &&
          miniPlayerShape == other.miniPlayerShape &&
          miniPlayerPosition == other.miniPlayerPosition &&
          miniPlayerAlwaysOnTop == other.miniPlayerAlwaysOnTop &&
          miniPlayerLastX == other.miniPlayerLastX &&
          miniPlayerLastY == other.miniPlayerLastY &&
          miniPlayerShowLyrics == other.miniPlayerShowLyrics &&
          transitionSmoothness == other.transitionSmoothness &&
          sidePanelOpen == other.sidePanelOpen &&
          sidePanelTab == other.sidePanelTab &&
          openFilesBehavior == other.openFilesBehavior &&
          startMinimized == other.startMinimized &&
          watchLibraryFolders == other.watchLibraryFolders &&
          repairLegacyTagEncoding == other.repairLegacyTagEncoding &&
          ignoreLeadingArticles == other.ignoreLeadingArticles &&
          sortScriptOrder == other.sortScriptOrder &&
          mapEquals(featureFlags, other.featureFlags) &&
          mapEquals(shortcutOverrides, other.shortcutOverrides) &&
          updateAutoCheckEnabled == other.updateAutoCheckEnabled &&
          updateLastCheckMs == other.updateLastCheckMs &&
          updateSkippedVersion == other.updateSkippedVersion &&
          themeId == other.themeId &&
          mapEquals(homeSections, other.homeSections);

  @override
  int get hashCode => Object.hashAll([
        language,
        userName,
        glassQuality,
        reduceMotion,
        reduceEffectsOnBattery,
        sidebarCompact,
        libraryViewMode,
        artistsViewMode,
        playlistsViewMode,
        albumSort,
        albumsSortReversed,
        trackSort,
        tracksSortReversed,
        artistsSort,
        artistsSortReversed,
        playlistsSort,
        playlistsSortReversed,
        favoritesSort,
        favoritesSortReversed,
        recentlyPlayedSort,
        recentlyPlayedSortReversed,
        artistDetailTrackSort,
        artistDetailTrackSortReversed,
        Object.hashAll(albumsArtistChipsOrder),
        fullScreenGlassShapes,
        showIntro,
        arabicNumerals,
        textScale,
        uiFont,
        artistNameMode,
        outputDeviceId,
        pauseOnDeviceLoss,
        exclusiveMode,
        replayGainMode,
        replayGainPreampDb,
        resumeSession,
        volume,
        mediaControls,
        preventSleepWhilePlaying,
        closeBehavior,
        lyricsSource,
        lyricsHighlight,
        showLyricsInFullScreen,
        seekStepSeconds,
        miniPlayerShape,
        miniPlayerPosition,
        miniPlayerAlwaysOnTop,
        miniPlayerLastX,
        miniPlayerLastY,
        miniPlayerShowLyrics,
        transitionSmoothness,
        sidePanelOpen,
        sidePanelTab,
        openFilesBehavior,
        startMinimized,
        watchLibraryFolders,
        repairLegacyTagEncoding,
        ignoreLeadingArticles,
        sortScriptOrder,
        Object.hashAllUnordered(
          featureFlags.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          shortcutOverrides.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        updateAutoCheckEnabled,
        updateLastCheckMs,
        updateSkippedVersion,
        themeId,
        Object.hashAllUnordered(
          homeSections.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      ]);
}
