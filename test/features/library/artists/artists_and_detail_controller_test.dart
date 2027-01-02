import 'dart:async';
import 'dart:math' as math;

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/artists/artist_detail_controller.dart';
import 'package:aestheticy/features/library/artists/artists_controller.dart';
import 'package:aestheticy/features/library/artists/artists_models.dart';
import 'package:aestheticy/features/library_view/artist_page_model.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/library/sort_direction_button.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_fakes.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _epoch = DateTime.utc(2026, 3, 15, 12, 0);

class _InMemorySettingsStore extends GallerySettingsStore {
  _InMemorySettingsStore([AppSettings initial = const AppSettings()])
      : super(initialSettings: initial);
}

class _FakeArtistsRepository implements LibraryRepository {
  List<ArtistSummary> artistsData;
  List<ArtistAlias> aliasesData;
  final Map<String, List<AlbumSummary>> albumsByArtistKey;
  final Map<String, List<Track>> tracksByArtistKey;
  final List<String> addedNoSplits = [];
  bool readOnlyNoSplit = false;
  bool throwOnLoad = false;

  final Set<String> _favorites = {};
  final Map<String, int> _ratings = {};
  final List<PlaylistSummary> _playlists = [];
  final Map<int, List<String>> _playlistTracks = {};
  int _nextPlaylistId = 1;

  Completer<List<ArtistSummary>>? pendingSearch;

  _FakeArtistsRepository({
    List<ArtistSummary>? artistsData,
    List<ArtistAlias>? aliasesData,
    Map<String, List<AlbumSummary>>? albumsByArtistKey,
    Map<String, List<Track>>? tracksByArtistKey,
  })  : artistsData = artistsData ?? const [],
        aliasesData = aliasesData ?? const [],
        albumsByArtistKey = albumsByArtistKey ?? {},
        tracksByArtistKey = tracksByArtistKey ?? {};

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) async {
    if (throwOnLoad) throw StateError('simulated artists load failure');
    final skipped = offset != null ? artistsData.skip(offset) : artistsData;
    return (limit != null ? skipped.take(limit) : skipped).toList();
  }

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) async {
    if (pendingSearch != null) {
      return pendingSearch!.future;
    }
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final matches = artistsData
        .where((a) => TextNormalizer.normalizeForSearch(a.name).contains(q))
        .toList();
    return limit != null ? matches.take(limit).toList() : matches;
  }

  @override
  Future<List<ArtistAlias>> listAliases() async => List.of(aliasesData);

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKey(String artistKey) async {
    if (throwOnLoad) throw StateError('simulated detail load failure');
    return List.of(albumsByArtistKey[artistKey] ?? const []);
  }

  @override
  Future<List<Track>> tracksOfArtist(String artist, {String? artistKey}) async {
    if (throwOnLoad) throw StateError('simulated tracks load failure');
    return List.of(
      tracksByArtistKey[artistKey ?? artist] ??
          tracksByArtistKey[artist] ??
          const [],
    );
  }

  @override
  Future<void> addNoSplit(String artistName) async {
    if (readOnlyNoSplit) {
      throw const UserDataReadOnlyException('readOnly.blocked');
    }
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
  Future<int> addToPlaylist(int playlistId, List<String> trackPaths) async {
    _playlistTracks.putIfAbsent(playlistId, () => []).addAll(trackPaths);
    return trackPaths.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Track _track(
  int id, {
  required String title,
  required String artist,
  String? album,
  String? albumArtist,
  int durationMs = 200000,
  int dayOffset = 0,
  int folderId = 1,
}) {
  return Track(
    id: id,
    path: '/music/$id.flac',
    folderId: folderId,
    title: title,
    artist: artist,
    album: album,
    albumArtist: albumArtist,
    durationMs: durationMs,
    mtimeMs: 1000,
    sizeBytes: 10000,
    addedAt: _epoch.add(Duration(days: dayOffset)),
  );
}

void main() {
  group('ArtistsController', () {
    test('supports all 4 sort fields, direction toggles, and stable equal-key ties', () async {
      final repo = _FakeArtistsRepository(
        artistsData: [
          ArtistSummary(
            key: 'alpha',
            name: 'Alpha',
            albumCount: 2,
            trackCount: 20,
            addedAt: _epoch.add(const Duration(days: 1)),
          ),
          ArtistSummary(
            key: 'beta',
            name: 'Beta',
            albumCount: 5,
            trackCount: 10,
            addedAt: _epoch.add(const Duration(days: 3)),
          ),
          ArtistSummary(
            key: 'gamma',
            name: 'Gamma',
            albumCount: 5,
            trackCount: 20,
            addedAt: _epoch.add(const Duration(days: 2)),
          ),
        ],
      );
      final settings = _InMemorySettingsStore();
      final ctrl = ArtistsController(
        repository: repo,
        settingsStore: settings,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.artistCount, 3);
      expect(ctrl.artists.map((a) => a.key), ['alpha', 'beta', 'gamma']);

      // Most songs defaults descending; ties break by name (descending reverses tie-break too, matching legacy)
      ctrl.setSortField(ArtistSortField.mostSongs);
      expect(ctrl.sortReversed, isTrue);
      expect(settings.settings.artistsSort, 'mostSongs');
      expect(settings.settings.artistsSortReversed, isTrue);
      expect(ctrl.artists.map((a) => a.key), ['gamma', 'alpha', 'beta']);

      // Toggle direction -> ascending (10, 20 Alpha, 20 Gamma)
      ctrl.toggleSortDirection();
      expect(ctrl.sortReversed, isFalse);
      expect(ctrl.artists.map((a) => a.key), ['beta', 'alpha', 'gamma']);

      // Most albums defaults descending
      ctrl.setSortField(ArtistSortField.mostAlbums);
      expect(ctrl.sortReversed, isTrue);
      expect(ctrl.artists.map((a) => a.key), ['gamma', 'beta', 'alpha']);

      // Recently added defaults descending
      ctrl.setSortField(ArtistSortField.recentlyAdded);
      expect(ctrl.sortReversed, isTrue);
      expect(ctrl.artists.map((a) => a.key), ['beta', 'gamma', 'alpha']);

      // Column header tap on active field toggles direction; tap on new field switches
      ctrl.onColumnHeaderTap(ArtistSortField.recentlyAdded);
      expect(ctrl.sortReversed, isFalse);
      expect(ctrl.artists.map((a) => a.key), ['alpha', 'gamma', 'beta']);

      ctrl.onColumnHeaderTap(ArtistSortField.name);
      expect(ctrl.sortField, ArtistSortField.name);
      expect(ctrl.sortReversed, isFalse);
      expect(ctrl.artists.map((a) => a.key), ['alpha', 'beta', 'gamma']);
    });

    test('artistNameMode switching resolves display names and updates sort order', () async {
      final repo = _FakeArtistsRepository(
        artistsData: const [
          ArtistSummary(key: 'umm', name: 'Umm Kulthum', albumCount: 4, trackCount: 40),
          ArtistSummary(key: 'fairuz', name: 'Fairuz', albumCount: 6, trackCount: 60),
        ],
      );
      final nameStore = ArtistNameStore(
        initialEntries: const {
          'umm kulthum': ArtistDisplayNameEntry(
            original: 'Umm Kulthum',
            ar: 'أم كلثوم',
            en: 'Oum Kalthoum',
          ),
          'fairuz': ArtistDisplayNameEntry(
            original: 'Fairuz',
            ar: 'فيروز',
            en: 'Fayrouz',
          ),
        },
      );
      addTearDown(nameStore.dispose);

      final settings = _InMemorySettingsStore(
        const AppSettings(language: 'en', artistNameMode: 'asTagged'),
      );
      final ctrl = ArtistsController(
        repository: repo,
        settingsStore: settings,
        artistNameStore: nameStore,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.displayNameFor(ctrl.artists[0]), 'Fairuz');
      expect(ctrl.displayNameFor(ctrl.artists[1]), 'Umm Kulthum');

      // Switch to alwaysArabic: أم كلثوم (أ) comes before فيروز (ف)!
      settings.update((s) => s.copyWith(artistNameMode: 'alwaysArabic'));
      expect(ctrl.artistNameMode, 'alwaysArabic');
      expect(ctrl.artists.map((a) => ctrl.displayNameFor(a)), ['أم كلثوم', 'فيروز']);

      // Switch to followLanguage with English -> Fayrouz, Oum Kalthoum
      settings.update(
        (s) => s.copyWith(artistNameMode: 'followLanguage', language: 'en'),
      );
      expect(
        ctrl.artists.map((a) => ctrl.displayNameFor(a)),
        ['Fayrouz', 'Oum Kalthoum'],
      );

      // Switch language to Arabic -> أم كلثوم, فيروز
      settings.update((s) => s.copyWith(language: 'ar'));
      expect(
        ctrl.artists.map((a) => ctrl.displayNameFor(a)),
        ['أم كلثوم', 'فيروز'],
      );
    });

    test('Arabic and Latin ordering matches legacy SortKey rules (script order & articles)', () async {
      final repo = _FakeArtistsRepository(
        artistsData: const [
          ArtistSummary(key: 'the_rooms', name: 'The Rooms', albumCount: 1, trackCount: 8),
          ArtistSummary(key: 'beta', name: 'Beta', albumCount: 1, trackCount: 8),
          ArtistSummary(key: 'arabic_al', name: 'الهدوء', albumCount: 1, trackCount: 8),
          ArtistSummary(key: 'arabic_b', name: 'بدر', albumCount: 1, trackCount: 8),
        ],
      );
      final settings = _InMemorySettingsStore(
        const AppSettings(
          language: 'en',
          ignoreLeadingArticles: true,
          sortScriptOrder: 'latinFirst',
        ),
      );
      final ctrl = ArtistsController(
        repository: repo,
        settingsStore: settings,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      // Latin first: Beta < The Rooms (Rooms), then Arabic: بدر < الهدوء (هدوء)
      expect(
        ctrl.artists.map((a) => a.name),
        ['Beta', 'The Rooms', 'بدر', 'الهدوء'],
      );

      // Arabic first: Arabic artists come before Latin
      settings.update((s) => s.copyWith(sortScriptOrder: 'arabicFirst'));
      expect(
        ctrl.artists.map((a) => a.name),
        ['بدر', 'الهدوء', 'Beta', 'The Rooms'],
      );

      // Disable ignoreLeadingArticles: الهدوء (أ) comes before بدر (ب), and Beta < The Rooms
      settings.update((s) => s.copyWith(ignoreLeadingArticles: false));
      expect(
        ctrl.artists.map((a) => a.name),
        ['الهدوء', 'بدر', 'Beta', 'The Rooms'],
      );
    });

    test('handles view mode persistence, zero-album artists, empty library, search, and navigation', () async {
      final repo = _FakeArtistsRepository(
        artistsData: const [
          ArtistSummary(key: 'no_albums', name: 'Single Only', albumCount: 0, trackCount: 2),
          ArtistSummary(key: 'one_album', name: 'Solo Debut', albumCount: 1, trackCount: 9),
        ],
        aliasesData: const [
          ArtistAlias(
            aliasKey: 'solo debut alt',
            canonicalKey: 'one_album',
            canonicalName: 'Solo Debut',
          ),
        ],
      );
      final settings = _InMemorySettingsStore();
      final shell = ShellController(initialDestination: ShellDestination.artists);
      addTearDown(shell.dispose);

      final ctrl = ArtistsController(
        repository: repo,
        settingsStore: settings,
        shellController: shell,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.artists.firstWhere((a) => a.key == 'no_albums').albumCount, 0);
      expect(ctrl.isMerged(ctrl.artists.firstWhere((a) => a.key == 'one_album')), isTrue);
      expect(ctrl.isMerged(ctrl.artists.firstWhere((a) => a.key == 'no_albums')), isFalse);

      // View mode persistence across all 3 modes
      expect(ctrl.viewMode, ArtistViewMode.circle);
      ctrl.setViewMode(ArtistViewMode.square);
      expect(settings.settings.artistsViewMode, 'square');
      ctrl.setViewMode(ArtistViewMode.list);
      expect(settings.settings.artistsViewMode, 'list');

      // Search & clear
      await ctrl.setSearchQuery('solo');
      expect(ctrl.artistCount, 1);
      expect(ctrl.artists.single.key, 'one_album');
      await ctrl.clearSearch();
      expect(ctrl.artistCount, 2);

      // Selection & navigation through ShellController
      ctrl.moveSelection(1);
      expect(ctrl.selectedArtistKey, 'no_albums');
      ctrl.openSelectedArtist();
      expect(shell.current, ShellDestination.artistDetail);
      expect(shell.selectedArtistId, 'no_albums');
      expect(shell.selectedArtist?.name, 'Single Only');

      // Empty library
      repo.artistsData = const [];
      await ctrl.load();
      expect(ctrl.isEmpty, isTrue);
      expect(ctrl.artistCount, 0);
    });
  });

  group('ArtistDetailController', () {
    Future<(FakeAudioEngine, PlaybackController, UserCollections)> buildDeps(
      _FakeArtistsRepository repo,
    ) async {
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      final collections = UserCollections(repository: repo);
      await collections.init();
      return (engine, playback, collections);
    }

    test('computes section visibility rules (albums, singles & EPs, compilations, appears on, tracks)', () async {
      const artist = ArtistSummary(
        key: 'lena marwan',
        name: 'Lena Marwan',
        albumCount: 4,
        trackCount: 10,
      );
      final tracks = [
        for (var i = 1; i <= 7; i++)
          _track(
            i,
            title: 'LP Track $i',
            artist: 'Lena Marwan',
            album: 'Salt & Cedar',
            albumArtist: 'Lena Marwan',
            durationMs: 180000,
          ),
        _track(
          8,
          title: 'Night Ferry',
          artist: 'Lena Marwan',
          album: 'Night Ferry - Single',
          albumArtist: 'Lena Marwan',
          durationMs: 210000,
        ),
        _track(
          9,
          title: 'Comp Cut',
          artist: 'Lena Marwan',
          album: 'Late Night Essentials',
          albumArtist: 'Various Artists',
          durationMs: 195000,
        ),
        _track(
          10,
          title: 'Guest Verse',
          artist: 'Sami Rahal feat. Lena Marwan',
          album: 'Harbour Lights',
          albumArtist: 'Sami Rahal',
          durationMs: 205000,
        ),
      ];
      const albums = [
        AlbumSummary(
          album: 'Salt & Cedar',
          albumArtist: 'Lena Marwan',
          year: 2024,
          trackCount: 7,
        ),
        AlbumSummary(
          album: 'Night Ferry - Single',
          albumArtist: 'Lena Marwan',
          year: 2023,
          trackCount: 1,
        ),
        AlbumSummary(
          album: 'Late Night Essentials',
          albumArtist: 'Various Artists',
          year: 2022,
          trackCount: 12,
        ),
        AlbumSummary(
          album: 'Harbour Lights',
          albumArtist: 'Sami Rahal',
          year: 2021,
          trackCount: 9,
        ),
      ];

      final repo = _FakeArtistsRepository(
        albumsByArtistKey: {'lena marwan': albums},
        tracksByArtistKey: {'lena marwan': tracks},
      );
      final (engine, playback, collections) = await buildDeps(repo);
      addTearDown(() async {
        collections.dispose();
        await playback.dispose();
        await engine.dispose();
      });
      final settings = _InMemorySettingsStore();
      final ctrl = ArtistDetailController(
        artist: artist,
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        playCountSource: FakePlayCountSource(const {'/music/8.flac': 42}),
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.visibleSections, [
        ArtistPageSectionKind.albums,
        ArtistPageSectionKind.singlesAndEps,
        ArtistPageSectionKind.compilations,
        ArtistPageSectionKind.appearsOn,
        ArtistPageSectionKind.tracks,
      ]);
      expect(ctrl.albumCount, 4);
      expect(ctrl.trackCount, 10);
      expect(ctrl.totalDurationMs, 7 * 180000 + 210000 + 195000 + 205000);

      // Expand/collapse section
      expect(ctrl.isSectionExpanded(ArtistPageSectionKind.albums), isFalse);
      ctrl.toggleSectionExpanded(ArtistPageSectionKind.albums);
      expect(ctrl.isSectionExpanded(ArtistPageSectionKind.albums), isTrue);

      // Sort tracks by mostPlayed -> Night Ferry (42 plays) comes first
      ctrl.setTrackSortField(ArtistDetailTrackSortField.mostPlayed);
      expect(ctrl.visibleTracks.first.title, 'Night Ferry');
      expect(settings.settings.artistDetailTrackSort, 'mostPlayed');
      expect(settings.settings.artistDetailTrackSortReversed, isTrue);

      // Search tracks
      ctrl.setTrackSearchQuery('ferry');
      expect(ctrl.visibleTracks.map((t) => t.title), ['Night Ferry']);
      ctrl.clearTrackSearch();
      expect(ctrl.visibleTracks.length, 10);
    });

    test('handles artist with no albums, single-album artist, and empty artist', () async {
      const noAlbumsArtist = ArtistSummary(
        key: 'loose',
        name: 'Loose Singles',
        albumCount: 0,
        trackCount: 2,
      );
      const singleAlbumArtist = ArtistSummary(
        key: 'single_lp',
        name: 'One LP',
        albumCount: 1,
        trackCount: 7,
      );
      const emptyArtist = ArtistSummary(
        key: 'ghost',
        name: 'Empty Artist',
        albumCount: 0,
        trackCount: 0,
      );

      final repo = _FakeArtistsRepository(
        albumsByArtistKey: {
          'loose': const [],
          'single_lp': const [
            AlbumSummary(
              album: 'Only Record',
              albumArtist: 'One LP',
              year: 2025,
              trackCount: 7,
            ),
          ],
          'ghost': const [],
        },
        tracksByArtistKey: {
          'loose': [
            _track(1, title: 'Loose 1', artist: 'Loose Singles'),
            _track(2, title: 'Loose 2', artist: 'Loose Singles'),
          ],
          'single_lp': [
            for (var i = 1; i <= 7; i++)
              _track(
                10 + i,
                title: 'Cut $i',
                artist: 'One LP',
                album: 'Only Record',
                albumArtist: 'One LP',
              ),
          ],
          'ghost': const [],
        },
      );
      final (engine, playback, collections) = await buildDeps(repo);
      addTearDown(() async {
        collections.dispose();
        await playback.dispose();
        await engine.dispose();
      });
      final settings = _InMemorySettingsStore();
      final ctrl = ArtistDetailController(
        artist: noAlbumsArtist,
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      // Artist with no albums -> only Tracks section visible
      await ctrl.load();
      expect(ctrl.albumSections, isEmpty);
      expect(ctrl.visibleSections, [ArtistPageSectionKind.tracks]);
      expect(ctrl.isEmpty, isFalse);

      // Single-album artist -> Albums + Tracks only (no Singles/Compilations/Appears on)
      await ctrl.setArtist(singleAlbumArtist);
      expect(ctrl.visibleSections, [
        ArtistPageSectionKind.albums,
        ArtistPageSectionKind.tracks,
      ]);

      // Empty artist -> isEmpty is true, no sections
      await ctrl.setArtist(emptyArtist);
      expect(ctrl.isEmpty, isTrue);
      expect(ctrl.visibleSections, isEmpty);
    });

    test('forwards Play, Shuffle, addNoSplit, track actions, and album navigation', () async {
      const artist = ArtistSummary(
        key: 'duo',
        name: 'Elias & Noor',
        albumCount: 1,
        trackCount: 3,
      );
      final tracks = [
        _track(1, title: 'Alpha', artist: 'Elias & Noor', album: 'Dusk', albumArtist: 'Elias & Noor'),
        _track(2, title: 'Beta', artist: 'Elias & Noor', album: 'Dusk', albumArtist: 'Elias & Noor'),
        _track(3, title: 'Gamma', artist: 'Elias & Noor', album: 'Dusk', albumArtist: 'Elias & Noor'),
      ];
      const album = AlbumSummary(
        album: 'Dusk',
        albumArtist: 'Elias & Noor',
        year: 2024,
        trackCount: 3,
      );
      final repo = _FakeArtistsRepository(
        albumsByArtistKey: {'duo': const [album]},
        tracksByArtistKey: {'duo': tracks},
      );
      final (engine, playback, collections) = await buildDeps(repo);
      addTearDown(() async {
        collections.dispose();
        await playback.dispose();
        await engine.dispose();
      });
      final settings = _InMemorySettingsStore(
        const AppSettings(artistsViewMode: 'square'),
      );
      final shell = ShellController(initialDestination: ShellDestination.artistDetail);
      addTearDown(shell.dispose);

      final ctrl = ArtistDetailController(
        artist: artist,
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        shellController: shell,
        random: math.Random(42),
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.usesSquareHeaderAvatar, isTrue);

      // Play all & Shuffle
      await ctrl.playAll();
      expect(playback.queue.length, 3);
      expect(playback.queue.current?.uri, '/music/1.flac');

      await ctrl.shuffleAll();
      expect(playback.queue.length, 3);

      // TrackActionsHost: favorite, rating, playlist
      await ctrl.toggleFavorite(tracks[0]);
      expect(ctrl.isFavorite(tracks[0]), isTrue);
      await ctrl.setRating(tracks[0], 5);
      expect(ctrl.ratingOf(tracks[0]), 5);
      final pl = await ctrl.createPlaylistAndAdd('Evening', [tracks[0]]);
      expect(pl?.name, 'Evening');

      // "Treat as one" (addNoSplit)
      expect(ctrl.canTreatAsOne(tracks[0]), isTrue);
      final res = await ctrl.treatTrackArtistAsOne(tracks[0]);
      expect(res, ArtistTreatAsOneResult.success);
      expect(repo.addedNoSplits, ['Elias & Noor']);

      // Read-only guard on addNoSplit
      repo.readOnlyNoSplit = true;
      final roRes = await ctrl.treatTrackArtistAsOne(tracks[0]);
      expect(roRes, ArtistTreatAsOneResult.readOnly);

      // Album navigation through ShellController
      ctrl.openAlbum(album);
      expect(shell.current, ShellDestination.albumDetail);
      expect(shell.selectedAlbum?.album, 'Dusk');
    });
  });
}
