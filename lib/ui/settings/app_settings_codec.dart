part of 'app_settings.dart';

Map<String, Object?> _appSettingsToJson(AppSettings settings) {
  return {
    'language': settings.language,
    'userName': settings.userName,
    'glassQuality': settings.glassQuality.name,
    'reduceMotion': settings.reduceMotion,
    'reduceEffectsOnBattery': settings.reduceEffectsOnBattery,
    'sidebarCompact': settings.sidebarCompact,
    'libraryViewMode': settings.libraryViewMode,
    'artistsViewMode': settings.artistsViewMode,
    'playlistsViewMode': settings.playlistsViewMode,
    'albumSort': settings.albumSort,
    'albumsSortReversed': settings.albumsSortReversed,
    'trackSort': settings.trackSort,
    'tracksSortReversed': settings.tracksSortReversed,
    'artistsSort': settings.artistsSort,
    'artistsSortReversed': settings.artistsSortReversed,
    'playlistsSort': settings.playlistsSort,
    'playlistsSortReversed': settings.playlistsSortReversed,
    'favoritesSort': settings.favoritesSort,
    'favoritesSortReversed': settings.favoritesSortReversed,
    'recentlyPlayedSort': settings.recentlyPlayedSort,
    'recentlyPlayedSortReversed': settings.recentlyPlayedSortReversed,
    'artistDetailTrackSort': settings.artistDetailTrackSort,
    'artistDetailTrackSortReversed': settings.artistDetailTrackSortReversed,
    'albumsArtistChipsOrder': settings.albumsArtistChipsOrder,
    'fullScreenGlassShapes': settings.fullScreenGlassShapes,
    'showIntro': settings.showIntro,
    'arabicNumerals': settings.arabicNumerals,
    'textScale': settings.textScale,
    'uiFont': settings.uiFont,
    'artistNameMode': settings.artistNameMode,
    'outputDeviceId': settings.outputDeviceId,
    'pauseOnDeviceLoss': settings.pauseOnDeviceLoss,
    'exclusiveMode': settings.exclusiveMode,
    'replayGainMode': settings.replayGainMode,
    'replayGainPreampDb': settings.replayGainPreampDb,
    'resumeSession': settings.resumeSession,
    'volume': settings.volume,
    'mediaControls': settings.mediaControls,
    'preventSleepWhilePlaying': settings.preventSleepWhilePlaying,
    'closeBehavior': settings.closeBehavior,
    'lyricsSource': settings.lyricsSource,
    'lyricsHighlight': settings.lyricsHighlight,
    'showLyricsInFullScreen': settings.showLyricsInFullScreen,
    'seekStepSeconds': settings.seekStepSeconds,
    'miniPlayerShape': settings.miniPlayerShape,
    'miniPlayerPosition': settings.miniPlayerPosition,
    'miniPlayerAlwaysOnTop': settings.miniPlayerAlwaysOnTop,
    'miniPlayerLastX': settings.miniPlayerLastX,
    'miniPlayerLastY': settings.miniPlayerLastY,
    'miniPlayerShowLyrics': settings.miniPlayerShowLyrics,
    'transitionSmoothness': settings.transitionSmoothness,
    'smoothTransitions': settings.smoothTransitions,
    'sidePanelOpen': settings.sidePanelOpen,
    'sidePanelTab': settings.sidePanelTab,
    'openFilesBehavior': settings.openFilesBehavior,
    'startMinimized': settings.startMinimized,
    'watchLibraryFolders': settings.watchLibraryFolders,
    'repairLegacyTagEncoding': settings.repairLegacyTagEncoding,
    'ignoreLeadingArticles': settings.ignoreLeadingArticles,
    'sortScriptOrder': settings.sortScriptOrder,
    'shortcutOverrides': settings.shortcutOverrides,
    'updateAutoCheckEnabled': settings.updateAutoCheckEnabled,
    'updateLastCheckMs': settings.updateLastCheckMs,
    'updateSkippedVersion': settings.updateSkippedVersion,
    'themeId': settings.themeId,
    'homeSections': settings.homeSections,
    if (settings.featureFlags.isNotEmpty) 'featureFlags': settings.featureFlags,
  };
}

AppSettings _appSettingsFromJson(Map<String, Object?>? json) {
  if (json == null) return const AppSettings();

  final rawLang = json['language'];
  final language =
      (rawLang is String && (rawLang == 'en' || rawLang == 'ar'))
          ? rawLang
          : 'en';

  final rawName = json['userName'];
  final userName = rawName is String ? rawName : '';

  final rawQuality = json['glassQuality'];
  final glassQuality = switch (rawQuality) {
    'full' => GlassQuality.full,
    'light' => GlassQuality.light,
    'off' => GlassQuality.off,
    _ => GlassQuality.full,
  };

  final rawMotion = json['reduceMotion'];
  final reduceMotion = rawMotion is bool ? rawMotion : false;

  final rawReduceBattery = json['reduceEffectsOnBattery'];
  final reduceEffectsOnBattery =
      rawReduceBattery is bool ? rawReduceBattery : true;

  final rawSidebar = json['sidebarCompact'];
  final sidebarCompact = rawSidebar is bool ? rawSidebar : false;

  final rawView = json['libraryViewMode'];
  final libraryViewMode = (rawView is String &&
          (rawView == 'square' || rawView == 'wide' || rawView == 'list'))
      ? rawView
      : 'square';

  final rawArtistsView = json['artistsViewMode'];
  final artistsViewMode = (rawArtistsView is String &&
          (rawArtistsView == 'circle' ||
              rawArtistsView == 'square' ||
              rawArtistsView == 'list'))
      ? rawArtistsView
      : 'circle';

  final rawPlaylistsView = json['playlistsViewMode'];
  final playlistsViewMode = (rawPlaylistsView is String &&
          (rawPlaylistsView == 'square' ||
              rawPlaylistsView == 'wide' ||
              rawPlaylistsView == 'list'))
      ? rawPlaylistsView
      : 'square';

  final rawAlbumSort = json['albumSort'];
  final albumSort = (rawAlbumSort is String &&
          (rawAlbumSort == 'recentlyAdded' ||
              rawAlbumSort == 'title' ||
              rawAlbumSort == 'artist' ||
              rawAlbumSort == 'year'))
      ? rawAlbumSort
      : 'recentlyAdded';

  final rawAlbumsReversed = json['albumsSortReversed'];
  final albumsSortReversed = rawAlbumsReversed is bool
      ? rawAlbumsReversed
      : (albumSort == 'recentlyAdded' || albumSort == 'year');

  final rawTrackSort = json['trackSort'];
  final trackSort = (rawTrackSort is String &&
          (rawTrackSort == 'title' ||
              rawTrackSort == 'artist' ||
              rawTrackSort == 'album' ||
              rawTrackSort == 'duration' ||
              rawTrackSort == 'recentlyAdded'))
      ? rawTrackSort
      : 'title';

  final rawTracksReversed = json['tracksSortReversed'];
  final tracksSortReversed =
      rawTracksReversed is bool ? rawTracksReversed : false;

  final rawArtistsSort = json['artistsSort'];
  final artistsSort = (rawArtistsSort is String &&
          (rawArtistsSort == 'name' ||
              rawArtistsSort == 'mostSongs' ||
              rawArtistsSort == 'mostAlbums' ||
              rawArtistsSort == 'recentlyAdded'))
      ? rawArtistsSort
      : 'name';

  final rawArtistsReversed = json['artistsSortReversed'];
  final artistsSortReversed =
      rawArtistsReversed is bool ? rawArtistsReversed : false;

  final rawPlaylistsSort = json['playlistsSort'];
  final playlistsSort = (rawPlaylistsSort is String &&
          (rawPlaylistsSort == 'name' ||
              rawPlaylistsSort == 'trackCount' ||
              rawPlaylistsSort == 'recentlyAdded'))
      ? rawPlaylistsSort
      : 'name';

  final rawPlaylistsReversed = json['playlistsSortReversed'];
  final playlistsSortReversed =
      rawPlaylistsReversed is bool ? rawPlaylistsReversed : false;

  final rawFavoritesSort = json['favoritesSort'];
  final favoritesSort = (rawFavoritesSort is String &&
          (rawFavoritesSort == 'recentlyAdded' ||
              rawFavoritesSort == 'title' ||
              rawFavoritesSort == 'artist' ||
              rawFavoritesSort == 'album' ||
              rawFavoritesSort == 'duration'))
      ? rawFavoritesSort
      : 'recentlyAdded';

  final rawFavoritesReversed = json['favoritesSortReversed'];
  final favoritesSortReversed =
      rawFavoritesReversed is bool ? rawFavoritesReversed : false;

  final rawRecentSort = json['recentlyPlayedSort'];
  final recentlyPlayedSort = (rawRecentSort is String &&
          (rawRecentSort == 'playedAt' ||
              rawRecentSort == 'title' ||
              rawRecentSort == 'artist' ||
              rawRecentSort == 'duration'))
      ? rawRecentSort
      : 'playedAt';

  final rawRecentReversed = json['recentlyPlayedSortReversed'];
  final recentlyPlayedSortReversed =
      rawRecentReversed is bool ? rawRecentReversed : false;

  final rawDetailTrackSort = json['artistDetailTrackSort'];
  final artistDetailTrackSort = (rawDetailTrackSort is String &&
          (rawDetailTrackSort == 'title' ||
              rawDetailTrackSort == 'album' ||
              rawDetailTrackSort == 'mostPlayed' ||
              rawDetailTrackSort == 'recentlyAdded' ||
              rawDetailTrackSort == 'duration'))
      ? rawDetailTrackSort
      : 'title';

  final rawDetailTrackReversed = json['artistDetailTrackSortReversed'];
  final artistDetailTrackSortReversed =
      rawDetailTrackReversed is bool ? rawDetailTrackReversed : false;

  final rawChips = json['albumsArtistChipsOrder'];
  final albumsArtistChipsOrder = (rawChips is List)
      ? rawChips.whereType<String>().toList()
      : const <String>[];

  final rawGlassShapes = json['fullScreenGlassShapes'];
  final fullScreenGlassShapes =
      rawGlassShapes is bool ? rawGlassShapes : true;

  final rawShowIntro = json['showIntro'];
  final showIntro = rawShowIntro is bool ? rawShowIntro : true;

  final rawArabicNumerals = json['arabicNumerals'];
  final arabicNumerals =
      rawArabicNumerals is bool ? rawArabicNumerals : false;

  final rawTextScale = json['textScale'];
  final textScale = (rawTextScale is String &&
          (rawTextScale == 'small' ||
              rawTextScale == 'normal' ||
              rawTextScale == 'large'))
      ? rawTextScale
      : 'normal';

  final rawUiFont = json['uiFont'];
  final uiFont =
      rawUiFont is String && rawUiFont.isNotEmpty ? rawUiFont : 'system';

  final rawArtistNameMode = json['artistNameMode'];
  final artistNameMode = (rawArtistNameMode is String &&
          (rawArtistNameMode == 'asTagged' ||
              rawArtistNameMode == 'followLanguage' ||
              rawArtistNameMode == 'alwaysArabic'))
      ? rawArtistNameMode
      : 'followLanguage';

  final rawOutputDeviceId = json['outputDeviceId'];
  final outputDeviceId =
      rawOutputDeviceId is String && rawOutputDeviceId.isNotEmpty
          ? rawOutputDeviceId
          : 'auto';

  final rawPauseOnDeviceLoss = json['pauseOnDeviceLoss'];
  final pauseOnDeviceLoss =
      rawPauseOnDeviceLoss is bool ? rawPauseOnDeviceLoss : true;

  final rawExclusive = json['exclusiveMode'];
  final exclusiveMode = rawExclusive is bool ? rawExclusive : false;

  final rawReplayGain = json['replayGainMode'];
  final replayGainMode = (rawReplayGain is String &&
          (rawReplayGain == 'off' ||
              rawReplayGain == 'track' ||
              rawReplayGain == 'album'))
      ? rawReplayGain
      : 'off';

  final rawPreamp = json['replayGainPreampDb'];
  final replayGainPreampDb =
      rawPreamp is num ? AppSettings._clampPreamp(rawPreamp) : 0.0;

  final rawResume = json['resumeSession'];
  final resumeSession = rawResume is bool ? rawResume : true;

  final rawVolume = json['volume'];
  final volume = rawVolume is num ? AppSettings._clampVolume(rawVolume) : 1.0;

  final rawMediaControls = json['mediaControls'];
  final mediaControls =
      rawMediaControls is bool ? rawMediaControls : true;

  final rawPreventSleep = json['preventSleepWhilePlaying'];
  final preventSleepWhilePlaying =
      rawPreventSleep is bool ? rawPreventSleep : true;

  final rawCloseBehavior = json['closeBehavior'];
  final closeBehavior =
      rawCloseBehavior == 'tray' ? 'tray' : 'quit';

  final rawLyricsSource = json['lyricsSource'];
  final lyricsSource = (rawLyricsSource == 'onlineThenLocal' ||
          rawLyricsSource == 'localOnly' ||
          rawLyricsSource == 'onlineOnly' ||
          rawLyricsSource == 'off')
      ? rawLyricsSource as String
      : 'localThenOnline';

  final rawLyricsHighlight = json['lyricsHighlight'];
  final lyricsHighlight =
      rawLyricsHighlight == 'line' ? 'line' : 'word';

  final rawShowLyricsInFS = json['showLyricsInFullScreen'];
  final showLyricsInFullScreen =
      rawShowLyricsInFS is bool ? rawShowLyricsInFS : true;

  final rawSeekStep = json['seekStepSeconds'];
  final seekStepSeconds =
      (rawSeekStep == 1 || rawSeekStep == 5) ? rawSeekStep as int : 2;

  final rawMiniShape = json['miniPlayerShape'];
  final miniPlayerShape = (rawMiniShape is String &&
          (rawMiniShape == 'wide' || rawMiniShape == 'square'))
      ? rawMiniShape
      : 'wide';

  final rawMiniPos = json['miniPlayerPosition'];
  final miniPlayerPosition = (rawMiniPos is String &&
          (rawMiniPos == 'bottomRight' ||
              rawMiniPos == 'topCenter' ||
              rawMiniPos == 'remember'))
      ? rawMiniPos
      : 'bottomRight';

  final rawMiniPin = json['miniPlayerAlwaysOnTop'];
  final miniPlayerAlwaysOnTop =
      rawMiniPin is bool ? rawMiniPin : true;

  final rawLastX = json['miniPlayerLastX'];
  final miniPlayerLastX =
      rawLastX is num ? rawLastX.toDouble() : null;

  final rawLastY = json['miniPlayerLastY'];
  final miniPlayerLastY =
      rawLastY is num ? rawLastY.toDouble() : null;

  final rawMiniLyrics = json['miniPlayerShowLyrics'];
  final miniPlayerShowLyrics = rawMiniLyrics is bool ? rawMiniLyrics : false;

  final rawTransitionSmoothness = json['transitionSmoothness'];
  final rawSmoothTransitions = json['smoothTransitions'];
  final String transitionSmoothness;
  if (rawTransitionSmoothness is String) {
    if (rawTransitionSmoothness == 'off' ||
        rawTransitionSmoothness == 'soft' ||
        rawTransitionSmoothness == 'smooth') {
      transitionSmoothness = rawTransitionSmoothness;
    } else {
      transitionSmoothness = 'smooth';
    }
  } else if (rawSmoothTransitions is bool) {
    transitionSmoothness = rawSmoothTransitions ? 'smooth' : 'off';
  } else {
    transitionSmoothness = 'smooth';
  }

  final rawSidePanelOpen = json['sidePanelOpen'];
  final sidePanelOpen = rawSidePanelOpen is bool ? rawSidePanelOpen : false;

  final rawSidePanelTab = json['sidePanelTab'];
  final sidePanelTab = (rawSidePanelTab == 'lyrics' || rawSidePanelTab == 'eq')
      ? rawSidePanelTab as String
      : 'queue';
  final rawOpenFiles = json['openFilesBehavior'];
  final openFilesBehavior = rawOpenFiles == 'addToQueue'
      ? 'addToQueue'
      : 'replaceQueueAndPlay';
  final rawStartMinimized = json['startMinimized'];
  final startMinimized =
      rawStartMinimized is bool ? rawStartMinimized : false;
  final rawWatchFolders = json['watchLibraryFolders'];
  final watchLibraryFolders =
      rawWatchFolders is bool ? rawWatchFolders : true;
  final rawRepairTags = json['repairLegacyTagEncoding'];
  final repairLegacyTagEncoding =
      rawRepairTags is bool ? rawRepairTags : true;
  final rawIgnoreArticles = json['ignoreLeadingArticles'];
  final ignoreLeadingArticles =
      rawIgnoreArticles is bool ? rawIgnoreArticles : true;
  final rawSortScriptOrder = json['sortScriptOrder'];
  final sortScriptOrder = (rawSortScriptOrder is String &&
          (rawSortScriptOrder == 'latinFirst' ||
              rawSortScriptOrder == 'arabicFirst' ||
              rawSortScriptOrder == 'followLanguage'))
      ? rawSortScriptOrder
      : 'followLanguage';

  final rawFeatureFlags = json['featureFlags'];
  final parsedFlags = <String, bool>{};
  if (rawFeatureFlags is Map) {
    for (final entry in rawFeatureFlags.entries) {
      if (entry.key is String && entry.value is bool) {
        parsedFlags[entry.key as String] = entry.value as bool;
      }
    }
  }

  final Map<String, String> shortcutOverrides;
  if (json.containsKey('shortcutOverrides')) {
    shortcutOverrides = ShortcutRegistry.sanitizeRawOverrides(
      json['shortcutOverrides'],
      logWarnings: true,
    );
  } else {
    shortcutOverrides = const {};
  }

  final rawUpdateAutoCheck = json['updateAutoCheckEnabled'];
  final updateAutoCheckEnabled =
      rawUpdateAutoCheck is bool ? rawUpdateAutoCheck : true;

  final rawUpdateLastCheckMs = json['updateLastCheckMs'];
  final updateLastCheckMs = (rawUpdateLastCheckMs is int &&
          rawUpdateLastCheckMs >= 0)
      ? rawUpdateLastCheckMs
      : 0;

  final rawUpdateSkipped = json['updateSkippedVersion'];
  final updateSkippedVersion =
      rawUpdateSkipped is String ? rawUpdateSkipped : '';

  final rawThemeId = json['themeId'];
  final themeId = (rawThemeId is String &&
          AppSettings.validThemeIds.contains(rawThemeId))
      ? rawThemeId
      : 'default';

  final rawHomeSections = json['homeSections'];
  final parsedHomeSections = <String, bool>{
    for (final key in AppSettings.homeSectionKeys) key: true,
  };
  if (rawHomeSections is Map) {
    for (final key in AppSettings.homeSectionKeys) {
      final value = rawHomeSections[key];
      if (value is bool) {
        parsedHomeSections[key] = value;
      }
    }
  }
  final homeSections = Map<String, bool>.unmodifiable(parsedHomeSections);

  return AppSettings(
    language: language,
    userName: userName,
    glassQuality: glassQuality,
    reduceMotion: reduceMotion,
    reduceEffectsOnBattery: reduceEffectsOnBattery,
    sidebarCompact: sidebarCompact,
    libraryViewMode: libraryViewMode,
    artistsViewMode: artistsViewMode,
    playlistsViewMode: playlistsViewMode,
    albumSort: albumSort,
    albumsSortReversed: albumsSortReversed,
    trackSort: trackSort,
    tracksSortReversed: tracksSortReversed,
    artistsSort: artistsSort,
    artistsSortReversed: artistsSortReversed,
    playlistsSort: playlistsSort,
    playlistsSortReversed: playlistsSortReversed,
    favoritesSort: favoritesSort,
    favoritesSortReversed: favoritesSortReversed,
    recentlyPlayedSort: recentlyPlayedSort,
    recentlyPlayedSortReversed: recentlyPlayedSortReversed,
    artistDetailTrackSort: artistDetailTrackSort,
    artistDetailTrackSortReversed: artistDetailTrackSortReversed,
    albumsArtistChipsOrder: albumsArtistChipsOrder,
    fullScreenGlassShapes: fullScreenGlassShapes,
    showIntro: showIntro,
    arabicNumerals: arabicNumerals,
    textScale: textScale,
    uiFont: uiFont,
    artistNameMode: artistNameMode,
    outputDeviceId: outputDeviceId,
    pauseOnDeviceLoss: pauseOnDeviceLoss,
    exclusiveMode: exclusiveMode,
    replayGainMode: replayGainMode,
    replayGainPreampDb: replayGainPreampDb,
    resumeSession: resumeSession,
    volume: volume,
    mediaControls: mediaControls,
    preventSleepWhilePlaying: preventSleepWhilePlaying,
    closeBehavior: closeBehavior,
    lyricsSource: lyricsSource,
    lyricsHighlight: lyricsHighlight,
    showLyricsInFullScreen: showLyricsInFullScreen,
    seekStepSeconds: seekStepSeconds,
    miniPlayerShape: miniPlayerShape,
    miniPlayerPosition: miniPlayerPosition,
    miniPlayerAlwaysOnTop: miniPlayerAlwaysOnTop,
    miniPlayerLastX: miniPlayerLastX,
    miniPlayerLastY: miniPlayerLastY,
    miniPlayerShowLyrics: miniPlayerShowLyrics,
    transitionSmoothness: transitionSmoothness,
    sidePanelOpen: sidePanelOpen,
    sidePanelTab: sidePanelTab,
    openFilesBehavior: openFilesBehavior,
    startMinimized: startMinimized,
    watchLibraryFolders: watchLibraryFolders,
    repairLegacyTagEncoding: repairLegacyTagEncoding,
    ignoreLeadingArticles: ignoreLeadingArticles,
    sortScriptOrder: sortScriptOrder,
    featureFlags: parsedFlags.isEmpty ? const {} : Map.unmodifiable(parsedFlags),
    shortcutOverrides: shortcutOverrides,
    updateAutoCheckEnabled: updateAutoCheckEnabled,
    updateLastCheckMs: updateLastCheckMs,
    updateSkippedVersion: updateSkippedVersion,
    themeId: themeId,
    homeSections: homeSections,
  );
}
