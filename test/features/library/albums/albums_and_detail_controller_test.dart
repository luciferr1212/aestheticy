import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/albums/album_detail_controller.dart';
import 'package:aestheticy/features/library/albums/albums_controller.dart';
import 'package:aestheticy/features/library/albums/albums_models.dart';
import 'package:aestheticy/features/library/tracks/tracks_models.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

import '../../../library/fake_library_repository.dart';

final DateTime _fixedEpoch = DateTime.utc(2025, 3, 15, 12);

Track _makeTrack({
  required int id,
  required String path,
  required String title,
  String artist = 'Lena Marwan',
  String album = 'Slow Tide',
  String? albumArtist,
  int? trackNo,
  int? discNo,
  int? year = 2024,
  int durationMs = 180000,
  String? coverKey,
}) {
  return Track(
    id: id,
    path: path,
    folderId: 1,
    title: title,
    artist: artist,
    albumArtist: albumArtist ?? artist,
    album: album,
    trackNo: trackNo,
    discNo: discNo,
    year: year,
    durationMs: durationMs,
    mtimeMs: 1000,
    sizeBytes: 4096,
    coverKey: coverKey,
    addedAt: _fixedEpoch.add(Duration(minutes: id)),
  );
}

class _AlbumsFakeRepo extends FakeLibraryRepository {
  List<AlbumSummary> albumsData = const [];
  List<ArtistSummary> artistsData = const [];
  Map<String, List<AlbumSummary>> albumsByArtist = const {};
  Map<String, List<Track>> tracksByAlbumTitle = const {};
  List<ArtistAlias> aliasesData = const [];
  List<ArtistNoSplit> noSplitData = const [];
  bool throwOnListAlbums = false;
  bool throwOnTracksOfAlbum = false;
  Completer<List<AlbumSummary>>? pendingArtistCompleter;

  @override
  Future<List<AlbumSummary>> listAlbums({int? limit, int? offset}) async {
    if (throwOnListAlbums) throw StateError('simulated db failure');
    return albumsData;
  }

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) async {
    return artistsData;
  }

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKeys(
    List<String> artistKeys,
  ) async {
    if (pendingArtistCompleter != null) {
      final c = pendingArtistCompleter!;
      pendingArtistCompleter = null;
      return c.future;
    }
    final seen = <String>{};
    final out = <AlbumSummary>[];
    for (final key in artistKeys) {
      for (final a in albumsByArtist[key] ?? const <AlbumSummary>[]) {
        final id = a.identityKey ?? '${a.album}::${a.albumArtist}';
        if (seen.add(id)) out.add(a);
      }
    }
    return out;
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) async {
    final q = query.trim().toLowerCase();
    return albumsData
        .where(
          (a) =>
              a.album.toLowerCase().contains(q) ||
              (a.displayArtist ?? a.albumArtist ?? '')
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
  }

  @override
  Future<List<Track>> tracksOfAlbum(
    String album, {
    String? albumArtist,
    String? albumKey,
  }) async {
    if (throwOnTracksOfAlbum) throw StateError('simulated album track error');
    return tracksByAlbumTitle[album] ?? const [];
  }

  @override
  Future<List<ArtistAlias>> listAliases() async => aliasesData;

  @override
  Future<List<ArtistNoSplit>> listNoSplit() async => noSplitData;
}

void main() {
  group('AlbumsController unit tests', () {
    late _AlbumsFakeRepo repo;
    late SettingsStore settings;
    late ShellController shell;
    late FakeAudioEngine engine;
    late PlaybackController playback;

    setUp(() async {
      repo = _AlbumsFakeRepo();
      settings = SettingsStore(
        initialSettings: const AppSettings(
          albumSort: 'title',
          albumsSortReversed: false,
          libraryViewMode: 'square',
        ),
      );
      shell = ShellController();
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
    });

    tearDown(() async {
      shell.dispose();
      settings.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    test('each sort (title, artist, year, recentlyAdded) + direction toggle + view-mode persistence', () async {
      final a1 = AlbumSummary(
        identityKey: 'k1',
        album: 'Slow Tide',
        albumArtist: 'Lena Marwan',
        displayArtist: 'Lena Marwan',
        year: 2024,
        trackCount: 12,
        addedAt: DateTime.utc(2025, 1, 10),
      );
      final a2 = AlbumSummary(
        identityKey: 'k2',
        album: 'Amber Hours',
        albumArtist: 'Dahab',
        displayArtist: 'Dahab',
        year: 2022,
        trackCount: 9,
        addedAt: DateTime.utc(2025, 3, 1),
      );
      final a3 = AlbumSummary(
        identityKey: 'k3',
        album: 'ليالي القاهرة',
        albumArtist: 'أم كلثوم',
        displayArtist: 'أم كلثوم',
        year: null,
        trackCount: 6,
        addedAt: DateTime.utc(2025, 2, 1),
      );
      repo.albumsData = [a1, a2, a3];

      final ctrl = AlbumsController(
        repository: repo,
        settingsStore: settings,
        shellController: shell,
        playbackController: playback,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();

      // Totals line: 3 albums, 27 tracks.
      expect(ctrl.albumCount, 3);
      expect(ctrl.totalTrackCount, 27);

      // Sort: Title ascending (Latin first).
      expect(ctrl.sortField, AlbumSortField.title);
      expect(ctrl.albums.map((a) => a.album).toList(), [
        'Amber Hours',
        'Slow Tide',
        'ليالي القاهرة',
      ]);

      // Toggle direction -> descending.
      ctrl.toggleSortDirection();
      expect(ctrl.sortReversed, isTrue);
      expect(settings.settings.albumsSortReversed, isTrue);
      expect(ctrl.albums.first.album, 'ليالي القاهرة');

      // Sort: Artist ascending.
      ctrl.setSortField(AlbumSortField.artist);
      expect(ctrl.sortField, AlbumSortField.artist);
      expect(ctrl.sortReversed, isFalse);
      expect(settings.settings.albumSort, 'artist');
      expect(ctrl.albums.map((a) => a.albumArtist).toList(), [
        'Dahab',
        'Lena Marwan',
        'أم كلثوم',
      ]);

      // Sort: Recently added (defaults to descending / newest first).
      ctrl.setSortField(AlbumSortField.recentlyAdded);
      expect(ctrl.sortReversed, isTrue);
      expect(ctrl.albums.map((a) => a.album).toList(), [
        'Amber Hours',
        'ليالي القاهرة',
        'Slow Tide',
      ]);

      // Sort: Year (defaults to descending / newest first, unknown year last).
      ctrl.setSortField(AlbumSortField.year);
      expect(ctrl.isGroupedByYear, isTrue);
      expect(ctrl.sortReversed, isTrue);
      expect(ctrl.yearGroups.map((g) => g.year).toList(), [2024, 2022, null]);

      // Toggle year direction -> oldest first, unknown year still last.
      ctrl.toggleSortDirection();
      expect(ctrl.sortReversed, isFalse);
      expect(ctrl.yearGroups.map((g) => g.year).toList(), [2022, 2024, null]);

      // View mode persistence across square / wide / list.
      expect(ctrl.viewMode, AlbumViewMode.square);
      ctrl.setViewMode(AlbumViewMode.wide);
      expect(ctrl.viewMode, AlbumViewMode.wide);
      expect(settings.settings.libraryViewMode, 'wide');
      ctrl.setViewMode(AlbumViewMode.list);
      expect(ctrl.viewMode, AlbumViewMode.list);
      expect(settings.settings.libraryViewMode, 'list');
    });

    test('year grouping handles null, 0, and negative years in trailing Unknown year group with artist->title tie-break', () {
      const albums = [
        AlbumSummary(album: 'No Year', albumArtist: 'Beta', year: null, trackCount: 4),
        AlbumSummary(album: 'Zero Year', albumArtist: 'Alpha', year: 0, trackCount: 2),
        AlbumSummary(album: 'Neg Year', albumArtist: 'Alpha', year: -1, trackCount: 1),
        AlbumSummary(album: 'Zebra', albumArtist: 'Artist B', year: 2023, trackCount: 8),
        AlbumSummary(album: 'Beta Song', albumArtist: 'Artist A', year: 2023, trackCount: 5),
        AlbumSummary(album: 'Alpha Song', albumArtist: 'Artist A', year: 2023, trackCount: 6),
        AlbumSummary(album: 'Latest', albumArtist: 'Artist C', year: 2024, trackCount: 10),
      ];

      final desc = groupAlbumsByYearV2(albums, descending: true);
      expect(desc.map((g) => g.year).toList(), [2024, 2023, null]);
      expect(
        desc[1].albums.map((a) => '${a.albumArtist}:${a.album}').toList(),
        ['Artist A:Alpha Song', 'Artist A:Beta Song', 'Artist B:Zebra'],
      );
      expect(
        desc[2].albums.map((a) => a.album).toList(),
        ['Neg Year', 'Zero Year', 'No Year'],
      );

      final asc = groupAlbumsByYearV2(albums, descending: false);
      expect(asc.map((g) => g.year).toList(), [2023, 2024, null]);
    });

    test('artist filter chips, top-12 + extra selected float, reorder persistence, Reset order, and stale response guard', () async {
      final artists = [
        for (var i = 1; i <= 15; i++)
          ArtistSummary(
            key: 'artist_$i',
            name: 'Artist $i',
            albumCount: 1,
            trackCount: 100 - i,
          ),
      ];
      const a1 = AlbumSummary(
        identityKey: 'k1',
        album: 'Slow Tide',
        albumArtist: 'Artist 1',
        displayArtist: 'Artist 1',
        year: 2024,
        trackCount: 10,
      );
      const a14 = AlbumSummary(
        identityKey: 'k14',
        album: 'Deep Cut',
        albumArtist: 'Artist 14',
        displayArtist: 'Artist 14',
        year: 2021,
        trackCount: 7,
      );
      repo.artistsData = artists;
      repo.albumsData = [a1, a14];
      repo.albumsByArtist = {
        'artist_1': [a1],
        'artist_14': [a14],
      };

      final ctrl = AlbumsController(
        repository: repo,
        settingsStore: settings,
        shellController: shell,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.allArtists.length, 15);
      expect(ctrl.displayedArtistChips.length, 12);
      expect(ctrl.displayedArtistChips.first.key, 'artist_1');

      // Selecting an artist outside top-12 floats it into displayedArtistChips.
      await ctrl.setSelectedArtistKeys({'artist_14'});
      expect(ctrl.selectedArtistCount, 1);
      expect(ctrl.albums.map((a) => a.album).toList(), ['Deep Cut']);
      expect(ctrl.displayedArtistChips.first.key, 'artist_14');
      expect(ctrl.displayedArtistChips.length, 13);

      // Stale artist filter request is discarded when cleared mid-flight.
      final stale = Completer<List<AlbumSummary>>();
      repo.pendingArtistCompleter = stale;
      final slowSelect = ctrl.setSelectedArtistKeys({'artist_1'});
      await ctrl.clearArtistFilter();
      stale.complete([a1]);
      await slowSelect;
      expect(ctrl.hasArtistFilter, isFalse);
      expect(ctrl.albumCount, 2);

      // Reorder persists in SettingsStore and Reset clears it.
      ctrl.reorderArtistChips(0, 2);
      expect(ctrl.hasCustomChipOrder, isTrue);
      expect(settings.settings.albumsArtistChipsOrder[2], 'artist_1');
      expect(ctrl.displayedArtistChips[2].key, 'artist_1');

      ctrl.resetArtistChipsOrder();
      expect(ctrl.hasCustomChipOrder, isFalse);
      expect(settings.settings.albumsArtistChipsOrder, isEmpty);
      expect(ctrl.displayedArtistChips.first.key, 'artist_1');
    });

    test('empty library, error state, ShellController navigation, and Play all / Shuffle forwarding', () async {
      final ctrl = AlbumsController(
        repository: repo,
        settingsStore: settings,
        shellController: shell,
        playbackController: playback,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      // Empty library
      await ctrl.load();
      expect(ctrl.isLoading, isFalse);
      expect(ctrl.isEmpty, isTrue);
      expect(ctrl.albumCount, 0);
      expect(ctrl.totalTrackCount, 0);

      // Error state
      repo.throwOnListAlbums = true;
      await ctrl.load();
      expect(ctrl.errorMessageKey, 'error.libraryLoadFailed');
      repo.throwOnListAlbums = false;

      // Populated + navigation + Play all / Shuffle
      const a1 = AlbumSummary(
        identityKey: 'k1',
        album: 'Slow Tide',
        albumArtist: 'Lena Marwan',
        displayArtist: 'Lena Marwan',
        year: 2024,
        trackCount: 2,
      );
      final t1 = _makeTrack(id: 1, path: 'C:/Music/1.flac', title: 'Track 1', trackNo: 1);
      final t2 = _makeTrack(id: 2, path: 'C:/Music/2.flac', title: 'Track 2', trackNo: 2);
      repo.albumsData = [a1];
      repo.tracksByAlbumTitle = {'Slow Tide': [t1, t2]};

      await ctrl.load();
      expect(ctrl.errorMessageKey, isNull);
      ctrl.openAlbum(a1);
      expect(shell.current, ShellDestination.albumDetail);
      expect(shell.selectedAlbum, a1);

      await ctrl.playAll();
      expect(playback.queue.length, 2);
      expect(playback.queue.current?.uri, t1.path);
      expect(playback.queue.isShuffled, isFalse);

      await ctrl.shuffleAll();
      expect(playback.queue.isShuffled, isTrue);
    });
  });

  group('AlbumDetailController unit tests', () {
    late _AlbumsFakeRepo repo;
    late SettingsStore settings;
    late ShellController shell;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late UserCollections collections;

    setUp(() async {
      repo = _AlbumsFakeRepo();
      settings = SettingsStore();
      shell = ShellController();
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      collections = UserCollections(repository: repo);
      await collections.init();
    });

    tearDown(() async {
      collections.dispose();
      shell.dispose();
      settings.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    test('hydrates album summary, groups multi-disc tracks (Track.discNo), computes totals, and keeps single-disc flat', () async {
      final d1t1 = _makeTrack(
        id: 1,
        path: 'C:/Music/d1t1.flac',
        title: 'Opening',
        artist: 'Lena Marwan',
        album: 'Double Album',
        trackNo: 1,
        discNo: 1,
        year: 2023,
        durationMs: 200000,
        coverKey: 'cov_double',
      );
      final d1t2 = _makeTrack(
        id: 2,
        path: 'C:/Music/d1t2.flac',
        title: 'Second',
        artist: 'Lena Marwan',
        album: 'Double Album',
        trackNo: 2,
        discNo: 1,
        year: 2023,
        durationMs: 240000,
      );
      final d2t1 = _makeTrack(
        id: 3,
        path: 'C:/Music/d2t1.flac',
        title: 'Disc Two Opener',
        artist: 'Lena Marwan',
        album: 'Double Album',
        trackNo: 1,
        discNo: 2,
        year: 2023,
        durationMs: 300000,
      );

      repo.tracksByAlbumTitle = {
        'Double Album': [d1t1, d1t2, d2t1],
        'Single Disc': [
          _makeTrack(
            id: 4,
            path: 'C:/Music/s1.flac',
            title: 'Only One',
            album: 'Single Disc',
            discNo: 1,
            durationMs: 120000,
          ),
        ],
      };

      // Start with minimal summary to verify metadata hydration.
      const minimalAlbum = AlbumSummary(album: 'Double Album', trackCount: 0);
      final ctrl = AlbumDetailController(
        album: minimalAlbum,
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        shellController: shell,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();
      expect(ctrl.isLoading, isFalse);
      expect(ctrl.album.albumArtist, 'Lena Marwan');
      expect(ctrl.album.year, 2023);
      expect(ctrl.album.coverKey, 'cov_double');
      expect(ctrl.trackCount, 3);
      expect(ctrl.totalDurationMs, 740000);

      // Multi-disc grouping active with accurate flat startIndex.
      expect(ctrl.hasMultipleDiscs, isTrue);
      expect(ctrl.discGroups.length, 2);
      expect(ctrl.discGroups[0].discNumber, 1);
      expect(ctrl.discGroups[0].startIndex, 0);
      expect(ctrl.discGroups[0].tracks.length, 2);
      expect(ctrl.discGroups[1].discNumber, 2);
      expect(ctrl.discGroups[1].startIndex, 2);
      expect(ctrl.discGroups[1].tracks.length, 1);

      // Switching to a single-disc album keeps it flat (`hasMultipleDiscs == false`).
      ctrl.setAlbum(const AlbumSummary(album: 'Single Disc', trackCount: 1));
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.hasMultipleDiscs, isFalse);
      expect(ctrl.discGroups.length, 1);
      expect(ctrl.trackCount, 1);
      expect(ctrl.totalDurationMs, 120000);
    });

    test('forwards Play, Shuffle, Add to queue, TrackActionsHost mutations, unavailable guards, and Artist link navigation', () async {
      final t1 = _makeTrack(id: 1, path: 'C:/Music/a.flac', title: 'Track A', trackNo: 1);
      final t2 = _makeTrack(id: 2, path: 'C:/Music/missing.flac', title: 'Missing', trackNo: 2);
      final t3 = _makeTrack(id: 3, path: 'C:/Music/c.flac', title: 'Track C', trackNo: 3);
      await repo.upsertTracks([t1, t2, t3]);
      repo.tracksByAlbumTitle = {'Slow Tide': [t1, t2, t3]};
      repo.aliasesData = const [
        ArtistAlias(
          aliasKey: 'lena m',
          canonicalKey: 'lena marwan',
          canonicalName: 'Lena Marwan',
        ),
      ];

      final ctrl = AlbumDetailController(
        album: const AlbumSummary(
          album: 'Slow Tide',
          albumArtist: 'Lena M',
          displayArtist: 'Lena M',
          year: 2024,
          trackCount: 3,
        ),
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        shellController: shell,
        isTrackUnavailable: (t) => t.path == t2.path,
        autoLoad: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.load();

      // Play album skips unavailable t2 and maps startIndex accurately.
      await ctrl.playAt(2);
      expect(playback.queue.length, 2);
      expect(playback.queue.current?.uri, t3.path);

      await ctrl.shuffleAlbum();
      expect(playback.queue.isShuffled, isTrue);

      final beforeLen = playback.queue.length;
      await ctrl.addAlbumToQueue();
      expect(playback.queue.length, beforeLen + 2);

      // Context actions disable playback/playlist for unavailable row.
      final missingActions = ctrl.contextActionsFor(t2);
      expect(
        missingActions.firstWhere((a) => a.id == TrackContextActionId.play).enabled,
        isFalse,
      );
      expect(
        missingActions.firstWhere((a) => a.id == TrackContextActionId.addToPlaylist).enabled,
        isFalse,
      );

      // Favorite, rating, and playlist creation via TrackActionsHost.
      await ctrl.toggleFavorite(t1);
      expect(ctrl.isFavorite(t1), isTrue);
      await ctrl.setRating(t1, 5);
      expect(ctrl.ratingOf(t1), 5);
      final created = await ctrl.createPlaylistAndAdd('Night Mix', [t1]);
      expect(created, isNotNull);
      expect(ctrl.playlists.length, 1);

      // Artist link resolves alias and navigates via ShellController.
      final targets = await ctrl.openArtistIfSingle();
      expect(targets.length, 1);
      expect(targets.first.key, 'lena marwan');
      expect(shell.current, ShellDestination.artistDetail);
      expect(shell.selectedArtistId, 'lena marwan');
    });
  });
}
