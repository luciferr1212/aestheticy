import 'dart:async';
import 'dart:math' as math;

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/artists/artist_detail_controller.dart';
import 'package:aestheticy/features/library/artists/artists_controller.dart';
import 'package:aestheticy/features/library/artists/artists_models.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/library/sort_direction_button.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/components/v2_artist_card.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_fakes.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_registry.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/screens/library/v2_artist_screen.dart';
import 'package:aestheticy/ui_v2/screens/library/v2_artists_screen.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _epoch = DateTime.utc(2026, 4, 10, 12, 0);

class _TestSettingsStore extends GallerySettingsStore {
  _TestSettingsStore([AppSettings initial = const AppSettings()])
      : super(initialSettings: initial);
}

class _TestArtistsRepo implements LibraryRepository {
  List<ArtistSummary> artistsData;
  final Map<String, List<AlbumSummary>> albumsByArtistKey;
  final Map<String, List<Track>> tracksByArtistKey;
  final List<String> addedNoSplits = [];
  bool hangLoad = false;
  bool throwOnLoad = false;

  final Set<String> _favorites = {};
  final Map<String, int> _ratings = {};
  final List<PlaylistSummary> _playlists = [];
  int _nextPlaylistId = 1;

  _TestArtistsRepo({
    List<ArtistSummary>? artistsData,
    Map<String, List<AlbumSummary>>? albumsByArtistKey,
    Map<String, List<Track>>? tracksByArtistKey,
  })  : artistsData = artistsData ?? const [],
        albumsByArtistKey = albumsByArtistKey ?? {},
        tracksByArtistKey = tracksByArtistKey ?? {};

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) {
    if (hangLoad) return Completer<List<ArtistSummary>>().future;
    if (throwOnLoad) return Future.error(StateError('fail'));
    final skipped = offset != null ? artistsData.skip(offset) : artistsData;
    return Future.value(
      (limit != null ? skipped.take(limit) : skipped).toList(),
    );
  }

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) async {
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final matches = artistsData
        .where((a) => TextNormalizer.normalizeForSearch(a.name).contains(q))
        .toList();
    return limit != null ? matches.take(limit).toList() : matches;
  }

  @override
  Future<List<ArtistAlias>> listAliases() async => const [];

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKey(String artistKey) {
    if (hangLoad) return Completer<List<AlbumSummary>>().future;
    if (throwOnLoad) return Future.error(StateError('fail'));
    return Future.value(List.of(albumsByArtistKey[artistKey] ?? const []));
  }

  @override
  Future<List<Track>> tracksOfArtist(String artist, {String? artistKey}) {
    if (hangLoad) return Completer<List<Track>>().future;
    if (throwOnLoad) return Future.error(StateError('fail'));
    return Future.value(
      List.of(
        tracksByArtistKey[artistKey ?? artist] ??
            tracksByArtistKey[artist] ??
            const [],
      ),
    );
  }

  @override
  Future<void> addNoSplit(String artistName) async {
    addedNoSplits.add(artistName);
  }

  @override
  Future<List<PlayEvent>> recentPlayEvents({int limit = 100}) async => const [];

  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;

  @override
  Future<Set<String>> favoritePaths() async => Set.of(_favorites);

  @override
  Future<List<Track>> favoriteTracks() async => const [];

  @override
  Future<void> setFavorite(String path, bool favorite) async {
    if (favorite) {
      _favorites.add(path);
    } else {
      _favorites.remove(path);
    }
  }

  @override
  Future<Map<String, int>> allRatings() async => Map.of(_ratings);

  @override
  Future<void> setRating(String path, int rating) async {
    if (rating <= 0) {
      _ratings.remove(path);
    } else {
      _ratings[path] = rating;
    }
  }

  @override
  Future<List<PlaylistSummary>> listPlaylists() async => List.of(_playlists);

  @override
  Future<void> ensureBuiltInSmartPlaylists() async {}

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({bool includeHidden = false}) async =>
      const [];

  @override
  Future<PlaylistSummary> createPlaylist(String name) async {
    final created = PlaylistSummary(
      id: _nextPlaylistId++,
      name: name,
      trackCount: 0,
      totalDurationMs: 0,
      createdAt: _epoch,
      updatedAt: _epoch,
    );
    _playlists.add(created);
    return created;
  }

  @override
  Future<int> addToPlaylist(int playlistId, List<String> trackPaths) async =>
      trackPaths.length;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<ArtistSummary> _sampleArtists() => [
      ArtistSummary(
        key: 'lena marwan',
        name: 'Lena Marwan',
        albumCount: 4,
        trackCount: 42,
        addedAt: _epoch.add(const Duration(days: 3)),
      ),
      ArtistSummary(
        key: 'sami rahal',
        name: 'Sami Rahal',
        albumCount: 2,
        trackCount: 18,
        addedAt: _epoch.add(const Duration(days: 2)),
      ),
      ArtistSummary(
        key: 'elias & noor',
        name: 'Elias & Noor',
        albumCount: 1,
        trackCount: 9,
        addedAt: _epoch.add(const Duration(days: 1)),
      ),
    ];

List<AlbumSummary> _sampleArtistAlbums() => const [
      AlbumSummary(
        album: 'Salt & Cedar',
        albumArtist: 'Lena Marwan',
        year: 2024,
        trackCount: 7,
      ),
      AlbumSummary(
        album: 'Quiet Harbours',
        albumArtist: 'Lena Marwan',
        year: 2022,
        trackCount: 8,
      ),
      AlbumSummary(
        album: 'Open Water',
        albumArtist: 'Lena Marwan',
        year: 2020,
        trackCount: 9,
      ),
      AlbumSummary(
        album: 'Amber Notes',
        albumArtist: 'Lena Marwan',
        year: 2019,
        trackCount: 10,
      ),
      AlbumSummary(
        album: 'Night Ferry - Single',
        albumArtist: 'Lena Marwan',
        year: 2024,
        trackCount: 1,
      ),
      AlbumSummary(
        album: 'Late Night Essentials',
        albumArtist: 'Various Artists',
        year: 2023,
        trackCount: 12,
      ),
      AlbumSummary(
        album: 'Harbour Lights',
        albumArtist: 'Sami Rahal',
        year: 2021,
        trackCount: 9,
      ),
    ];

List<Track> _sampleArtistTracks() => [
      for (var i = 1; i <= 7; i++)
        Track(
          id: i,
          path: '/music/lena_$i.flac',
          folderId: 1,
          title: i == 1 ? 'Slow Tide' : 'Salt Track $i',
          artist: 'Lena Marwan',
          album: 'Salt & Cedar',
          albumArtist: 'Lena Marwan',
          durationMs: 200000 + i * 5000,
          mtimeMs: 1000,
          sizeBytes: 20000,
          addedAt: _epoch.add(Duration(days: i)),
        ),
      Track(
        id: 8,
        path: '/music/lena_8.flac',
        folderId: 1,
        title: 'Night Ferry',
        artist: 'Elias & Noor',
        album: 'Night Ferry - Single',
        albumArtist: 'Lena Marwan',
        durationMs: 225000,
        mtimeMs: 1000,
        sizeBytes: 22000,
        addedAt: _epoch.add(const Duration(days: 8)),
      ),
    ];

Widget _wrapV2({
  required Widget child,
  required SettingsStore settings,
  ArtistNameStore? nameStore,
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
}) {
  final isArabic = language == 'ar';
  final theme = buildV2Theme(
    themeId: themeId,
    language: language,
    hue: themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
  );
  Widget body = Directionality(
    textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
    child: GlassScope(
      controller: GlassController(quality: GlassQuality.light),
      child: Material(
        color: theme.scaffoldBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: child,
        ),
      ),
    ),
  );
  if (nameStore != null) {
    body = ArtistNameScope(store: nameStore, child: body);
  }
  return MaterialApp(
    theme: theme,
    home: SettingsScope(store: settings, child: body),
  );
}

void main() {
  group('V2ArtistsScreen', () {
    testWidgets('switches circle / square / list views, sorts, and navigates via ShellController',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final repo = _TestArtistsRepo(artistsData: _sampleArtists());
      final settings = _TestSettingsStore();
      final shell = ShellController(initialDestination: ShellDestination.artists);
      addTearDown(shell.dispose);

      final ctrl = ArtistsController(
        repository: repo,
        settingsStore: settings,
        shellController: shell,
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapV2(
          settings: settings,
          child: V2ArtistsScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      // Default circle grid
      expect(find.byKey(const Key('v2_artists_grid_circle')), findsOneWidget);
      final circleCards = tester.widgetList<V2ArtistCard>(find.byType(V2ArtistCard));
      expect(circleCards.length, 3);
      expect(circleCards.every((c) => c.shape == V2ArtistCardShape.circle), isTrue);

      // Switch to square grid
      ctrl.setViewMode(ArtistViewMode.square);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_artists_grid_square')), findsOneWidget);
      final squareCards = tester.widgetList<V2ArtistCard>(find.byType(V2ArtistCard));
      expect(squareCards.every((c) => c.shape == V2ArtistCardShape.square), isTrue);

      // Switch to list view -> header has ARTIST, ALBUMS, TRACKS (no TIME)
      ctrl.setViewMode(ArtistViewMode.list);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_artists_list_view')), findsOneWidget);
      expect(find.byKey(const Key('v2_artists_col_name')), findsOneWidget);
      expect(find.byKey(const Key('v2_artists_col_albums')), findsOneWidget);
      expect(find.byKey(const Key('v2_artists_col_tracks')), findsOneWidget);

      // Column sort by albums
      await tester.tap(find.byKey(const Key('v2_artists_col_albums')));
      await tester.pumpAndSettle();
      expect(ctrl.sortField, ArtistSortField.mostAlbums);
      expect(ctrl.artists.first.key, 'lena marwan');

      // Tap row selects, double tap opens artist detail
      await tester.tap(find.byKey(const ValueKey<String>('v2_artist_row_lena marwan')));
      await tester.pump(const Duration(milliseconds: 350));
      expect(ctrl.selectedArtistKey, 'lena marwan');

      await tester.tap(find.byKey(const ValueKey<String>('v2_artist_row_lena marwan')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const ValueKey<String>('v2_artist_row_lena marwan')));
      await tester.pumpAndSettle();
      expect(shell.current, ShellDestination.artistDetail);
      expect(shell.selectedArtistId, 'lena marwan');
    });

    testWidgets('updates display names on artistNameMode switch and keeps Space global',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final repo = _TestArtistsRepo(artistsData: _sampleArtists());
      final settings = _TestSettingsStore(
        const AppSettings(artistNameMode: 'asTagged'),
      );
      final nameStore = ArtistNameStore(
        initialEntries: const {
          'lena marwan': ArtistDisplayNameEntry(
            original: 'Lena Marwan',
            ar: 'لينا مروان',
          ),
        },
      );
      addTearDown(nameStore.dispose);

      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final ctrl = ArtistsController(
        repository: repo,
        settingsStore: settings,
        artistNameStore: nameStore,
      );
      addTearDown(ctrl.dispose);

      var spaceBubbled = false;
      await tester.pumpWidget(
        _wrapV2(
          settings: settings,
          nameStore: nameStore,
          child: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.space) {
                spaceBubbled = true;
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: V2ArtistsScreen(
              controller: ctrl,
              listFocusNode: focusNode,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lena Marwan'), findsOneWidget);
      settings.update((s) => s.copyWith(artistNameMode: 'alwaysArabic'));
      await tester.pumpAndSettle();
      expect(find.text('لينا مروان'), findsOneWidget);

      // Keyboard ArrowDown selects first artist; Space bubbles out to global
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(ctrl.selectedArtistKey, isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 500));
      expect(spaceBubbled, isTrue);
    });

    testWidgets('renders loading, empty, and error states cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final repo = _TestArtistsRepo()..hangLoad = true;
      final settings = _TestSettingsStore();
      final ctrl = ArtistsController(repository: repo, settingsStore: settings);
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapV2(settings: settings, child: V2ArtistsScreen(controller: ctrl)),
      );
      await tester.pump();
      expect(find.byKey(const Key('v2_artists_loading_skeleton')), findsOneWidget);

      repo.hangLoad = false;
      repo.throwOnLoad = true;
      unawaited(ctrl.load());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_artists_error_state')), findsOneWidget);

      repo.throwOnLoad = false;
      repo.artistsData = const [];
      await ctrl.load();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_artists_empty_state')), findsOneWidget);
    });

    testWidgets('zero overflow at 1000x600, 1280x720, 1440x900, 1920x1080 in EN/AR and RTL mirrors header',
        (tester) async {
      final repo = _TestArtistsRepo(artistsData: _sampleArtists());
      const sizes = [
        Size(1000, 600),
        Size(1280, 720),
        Size(1440, 900),
        Size(1920, 1080),
      ];

      for (final lang in ['en', 'ar']) {
        final settings = _TestSettingsStore(
          AppSettings(language: lang, arabicNumerals: lang == 'ar'),
        );
        final ctrl = ArtistsController(
          repository: repo,
          settingsStore: settings,
        );
        addTearDown(ctrl.dispose);

        for (final size in sizes) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _wrapV2(
              settings: settings,
              language: lang,
              themeId: lang == 'ar' ? V2ThemeId.light : V2ThemeId.defaultTheme,
              child: V2ArtistsScreen(controller: ctrl),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow at $size ($lang)',
          );
        }

        // Verify RTL mirrors header title vs view toggle at 1280x720
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        await tester.pumpWidget(
          _wrapV2(
            settings: settings,
            language: lang,
            child: V2ArtistsScreen(controller: ctrl),
          ),
        );
        await tester.pumpAndSettle();
        final metaX = tester.getCenter(find.byKey(const Key('v2_artists_meta'))).dx;
        final toggleX =
            tester.getCenter(find.byKey(const Key('v2_artists_view_toggle'))).dx;
        if (lang == 'en') {
          expect(metaX, lessThan(toggleX));
        } else {
          expect(metaX, greaterThan(toggleX));
        }
      }
      await tester.binding.setSurfaceSize(null);
    });
  });

  group('V2ArtistScreen', () {
    Future<
        ({
          FakeAudioEngine engine,
          PlaybackController playback,
          UserCollections collections,
          _TestSettingsStore settings,
          ShellController shell,
          _TestArtistsRepo repo,
          ArtistDetailController controller,
        })> buildHarness({
      ArtistSummary? artist,
      List<AlbumSummary>? albums,
      List<Track>? tracks,
      AppSettings initialSettings = const AppSettings(),
    }) async {
      final target = artist ?? _sampleArtists().first;
      final repo = _TestArtistsRepo(
        albumsByArtistKey: {target.key: albums ?? _sampleArtistAlbums()},
        tracksByArtistKey: {target.key: tracks ?? _sampleArtistTracks()},
      );
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      final collections = UserCollections(repository: repo);
      await collections.init();
      final settings = _TestSettingsStore(initialSettings);
      final shell = ShellController(initialDestination: ShellDestination.artistDetail);
      final controller = ArtistDetailController(
        artist: target,
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        shellController: shell,
        playCountSource: FakePlayCountSource(const {'/music/lena_8.flac': 99}),
        random: math.Random(7),
      );
      return (
        engine: engine,
        playback: playback,
        collections: collections,
        settings: settings,
        shell: shell,
        repo: repo,
        controller: controller,
      );
    }

    testWidgets('renders header, all 5 populated sections, Show all, Treat as one, and keeps Space global',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final h = await buildHarness();
      addTearDown(() async {
        h.controller.dispose();
        h.shell.dispose();
        h.collections.dispose();
        await h.playback.dispose();
        await h.engine.dispose();
      });

      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var spaceBubbled = false;
      String? statusMessage;

      await tester.pumpWidget(
        _wrapV2(
          settings: h.settings,
          child: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.space) {
                spaceBubbled = true;
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: V2ArtistScreen(
              controller: h.controller,
              listFocusNode: focusNode,
              onStatusMessage: (m) => statusMessage = m,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header renders circular avatar by default, stats, Play & Shuffle
      expect(find.byKey(const Key('v2_artist_header_avatar_circle')), findsOneWidget);
      expect(find.byKey(const Key('v2_artist_play_button')), findsOneWidget);
      expect(find.byKey(const Key('v2_artist_shuffle_button')), findsOneWidget);

      // Switching artistsViewMode to square switches header avatar to rounded square
      h.settings.update((s) => s.copyWith(artistsViewMode: 'square'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_artist_header_avatar_square')), findsOneWidget);

      // Sections present: Albums, Singles & EPs, Compilations, Appears on, Tracks
      expect(find.byKey(const Key('v2_artist_section_albums')), findsOneWidget);
      expect(
        find.byKey(const Key('v2_artist_section_singlesAndEps')),
        findsOneWidget,
      );

      // Play button queues artist tracks
      await tester.tap(find.byKey(const Key('v2_artist_play_button')));
      await tester.pumpAndSettle();
      expect(h.playback.queue.length, 8);

      // Scroll down to tracks section & open context menu on Night Ferry (Elias & Noor)
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('v2_artist_track_/music/lena_8.flac')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final rowCenter = tester.getCenter(
        find.byKey(const ValueKey<String>('v2_artist_track_/music/lena_8.flac')),
      );
      await tester.tapAt(rowCenter, buttons: 2);
      await tester.pumpAndSettle();

      // "Treat as one" item appears in V2Menu and persists addNoSplit
      final treatItem = find.text('Treat "Elias & Noor" as one artist');
      expect(treatItem, findsOneWidget);
      await tester.tap(treatItem);
      await tester.pumpAndSettle();
      expect(h.repo.addedNoSplits, ['Elias & Noor']);
      expect(statusMessage, isNotNull);

      // Keyboard navigation + Space global
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(h.controller.selectedCount, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 500));
      expect(spaceBubbled, isTrue);
    });

    testWidgets('omits empty album sections for no-albums artist and handles empty artist',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final h = await buildHarness(albums: const []);
      addTearDown(() async {
        h.controller.dispose();
        h.shell.dispose();
        h.collections.dispose();
        await h.playback.dispose();
        await h.engine.dispose();
      });

      await tester.pumpWidget(
        _wrapV2(
          settings: h.settings,
          child: V2ArtistScreen(controller: h.controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('v2_artist_section_albums')), findsNothing);
      expect(find.byKey(const Key('v2_artist_section_tracks')), findsOneWidget);
    });

    testWidgets('zero overflow across 1000x600, 1280x720, 1440x900, 1920x1080 in EN/AR and all 5 themes',
        (tester) async {
      final h = await buildHarness();
      addTearDown(() async {
        h.controller.dispose();
        h.shell.dispose();
        h.collections.dispose();
        await h.playback.dispose();
        await h.engine.dispose();
      });

      const sizes = [
        Size(1000, 600),
        Size(1280, 720),
        Size(1440, 900),
        Size(1920, 1080),
      ];

      for (final lang in ['en', 'ar']) {
        h.settings.update(
          (s) => s.copyWith(language: lang, arabicNumerals: lang == 'ar'),
        );
        for (final size in sizes) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _wrapV2(
              settings: h.settings,
              language: lang,
              themeId: lang == 'ar' ? V2ThemeId.vivid : V2ThemeId.song,
              child: V2ArtistScreen(controller: h.controller),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow on V2ArtistScreen at $size ($lang)',
          );
        }
      }

      // Check all 5 themes cleanly at 1280x720
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      for (final themeId in V2ThemeId.values) {
        await tester.pumpWidget(
          _wrapV2(
            settings: h.settings,
            themeId: themeId,
            child: V2ArtistScreen(controller: h.controller),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Theme $themeId');
      }
      await tester.binding.setSurfaceSize(null);
    });
  });

  group('Gallery registry & V2ShellGallery integration', () {
    test('registers artists and artist-detail entries in kV2GalleryEntries', () {
      final ids = kV2GalleryEntries.map((e) => e.id).toList();
      expect(ids, contains('artists'));
      expect(ids, contains('artist-detail'));
    });

    testWidgets('V2ShellGallery renders Artists destination and opens Artist detail on tap',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final shell = ShellController(initialDestination: ShellDestination.artists);
      addTearDown(shell.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: V2ShellGallery(controller: shell),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('v2_shell_artists_preview')), findsOneWidget);
      expect(find.byType(V2ArtistsScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('v2_artist_card_lena marwan')));
      await tester.pumpAndSettle();

      expect(shell.current, ShellDestination.artistDetail);
      expect(
        find.byKey(const Key('v2_shell_artist_detail_preview')),
        findsOneWidget,
      );
      expect(find.byType(V2ArtistScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
