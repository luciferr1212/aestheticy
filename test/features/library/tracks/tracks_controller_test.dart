import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/tracks/favourites_controller.dart';
import 'package:aestheticy/features/library/tracks/tracks_controller.dart';
import 'package:aestheticy/features/library/tracks/tracks_models.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

import '../../../library/fake_library_repository.dart';

class _TestTracksRepo extends FakeLibraryRepository {
  final Map<String, Completer<List<Track>>> searchCompleters = {};

  @override
  Future<List<Track>> search(String query) {
    final c = searchCompleters[query];
    if (c != null) return c.future;
    return super.search(query);
  }
}

Track _track({
  required int id,
  required String path,
  required String title,
  String artist = 'Artist',
  String album = 'Album',
  int durationMs = 180000,
  int folderId = 1,
  DateTime? addedAt,
}) {
  return Track(
    id: id,
    folderId: folderId,
    path: path,
    title: title,
    artist: artist,
    album: album,
    durationMs: durationMs,
    mtimeMs: 1000,
    sizeBytes: 2048,
    addedAt: addedAt ?? DateTime.utc(2026, 1, 1, 0, id),
  );
}

void main() {
  group('TracksController — sorting, Arabic/Latin ordering & stability', () {
    test('preserves insertion order (stability) for equal sort keys', () async {
      final repo = _TestTracksRepo();
      await repo.addFolder('C:/Music');
      await repo.upsertTracks([
        _track(id: 1, path: 'C:/Music/1.flac', title: 'Same', artist: 'A', durationMs: 200000),
        _track(id: 2, path: 'C:/Music/2.flac', title: 'Same', artist: 'B', durationMs: 200000),
        _track(id: 3, path: 'C:/Music/3.flac', title: 'Same', artist: 'C', durationMs: 200000),
      ]);

      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = SettingsStore(
        initialSettings: const AppSettings(trackSort: 'duration', tracksSortReversed: false),
      );
      final cache = LibraryDataCache(repository: repo)
        ..seed(
          tracks: [
            _track(id: 1, path: 'C:/Music/1.flac', title: 'Same', artist: 'A', durationMs: 200000),
            _track(id: 2, path: 'C:/Music/2.flac', title: 'Same', artist: 'B', durationMs: 200000),
            _track(id: 3, path: 'C:/Music/3.flac', title: 'Same', artist: 'C', durationMs: 200000),
          ],
        );

      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        dataCache: cache,
        autoLoad: false,
      );
      addTearDown(() async {
        ctrl.dispose();
        cache.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      expect(ctrl.tracks.map((t) => t.artist).toList(), ['A', 'B', 'C']);

      // Re-sorting by title (all equal) also stays stable.
      ctrl.setSortField(TrackSortField.title);
      expect(ctrl.tracks.map((t) => t.artist).toList(), ['A', 'B', 'C']);
    });

    test('orders Arabic/Latin titles matching SortKey & persists sort prefs', () async {
      final repo = _TestTracksRepo();
      await repo.addFolder('C:/Music');
      final items = [
        _track(id: 1, path: 'C:/Music/ar2.flac', title: 'بستان'),
        _track(id: 2, path: 'C:/Music/en2.flac', title: 'The Cedar'),
        _track(id: 3, path: 'C:/Music/en1.flac', title: 'Amber'),
        _track(id: 4, path: 'C:/Music/ar1.flac', title: 'أغنية'),
      ];
      await repo.upsertTracks(items);

      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = SettingsStore(
        initialSettings: const AppSettings(
          trackSort: 'title',
          tracksSortReversed: false,
          ignoreLeadingArticles: true,
          sortScriptOrder: 'latinFirst',
        ),
      );
      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
      );
      addTearDown(() async {
        ctrl.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      await ctrl.load();
      // Latin first, "The Cedar" ignores leading "The" -> Amber, The Cedar, أغنية, بستان
      expect(
        ctrl.tracks.map((t) => t.title).toList(),
        ['Amber', 'The Cedar', 'أغنية', 'بستان'],
      );

      // Switch script order to arabicFirst -> Arabic before Latin.
      settings.update((s) => s.copyWith(sortScriptOrder: 'arabicFirst'));
      expect(
        ctrl.tracks.map((t) => t.title).toList(),
        ['أغنية', 'بستان', 'Amber', 'The Cedar'],
      );

      // Column header tap on active column toggles direction and persists.
      ctrl.onColumnHeaderTap(TrackSortField.title);
      expect(ctrl.sortReversed, isTrue);
      expect(settings.settings.tracksSortReversed, isTrue);
      expect(
        ctrl.tracks.map((t) => t.title).toList(),
        ['The Cedar', 'Amber', 'بستان', 'أغنية'],
      );

      // Column header tap on different column switches field & resets ascending.
      ctrl.onColumnHeaderTap(TrackSortField.duration);
      expect(ctrl.sortField, TrackSortField.duration);
      expect(ctrl.sortReversed, isFalse);
      expect(settings.settings.trackSort, 'duration');
      expect(settings.settings.tracksSortReversed, isFalse);
    });

    test('in-view search discards stale out-of-order responses', () async {
      final repo = _TestTracksRepo();
      final slow = Completer<List<Track>>();
      final fast = Completer<List<Track>>();
      repo.searchCompleters['slow'] = slow;
      repo.searchCompleters['fast'] = fast;
      await repo.addFolder('C:/Music');
      await repo.upsertTracks([
        _track(id: 1, path: 'C:/Music/1.flac', title: 'Initial'),
      ]);

      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = SettingsStore();
      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
      );
      addTearDown(() async {
        ctrl.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      await ctrl.load();
      final slowFuture = ctrl.setSearchQuery('slow');
      final fastFuture = ctrl.setSearchQuery('fast');

      fast.complete([_track(id: 2, path: 'C:/Music/f.flac', title: 'Fast Track')]);
      await fastFuture;
      expect(ctrl.tracks.map((t) => t.title).toList(), ['Fast Track']);

      slow.complete([_track(id: 3, path: 'C:/Music/s.flac', title: 'Stale Track')]);
      await slowFuture;
      expect(ctrl.tracks.map((t) => t.title).toList(), ['Fast Track']);

      await ctrl.clearSearch();
      expect(ctrl.tracks.map((t) => t.title).toList(), ['Initial']);
    });
  });

  group('TracksController — selection, actions, missing files, favourites & ratings', () {
    test('supports single, Ctrl toggle, Shift range, selectAll, clear, and moveFocus', () async {
      final repo = _TestTracksRepo();
      final items = [
        for (var i = 0; i < 6; i++)
          _track(id: i + 1, path: 'C:/Music/$i.flac', title: 'Track $i'),
      ];
      final cache = LibraryDataCache(repository: repo)..seed(tracks: items);
      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = SettingsStore();
      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        dataCache: cache,
        autoLoad: false,
      );
      addTearDown(() async {
        ctrl.dispose();
        cache.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      ctrl.selectOnly(1);
      expect(ctrl.selectedIndices, {1});
      expect(ctrl.focusedIndex, 1);

      ctrl.toggleSelection(4);
      expect(ctrl.selectedIndices, {1, 4});
      expect(ctrl.anchorIndex, 4);

      ctrl.selectRangeTo(2);
      expect(ctrl.selectedIndices, {2, 3, 4});
      expect(ctrl.selectedTracks.map((t) => t.title).toList(), [
        'Track 2',
        'Track 3',
        'Track 4',
      ]);

      ctrl.selectAll();
      expect(ctrl.selectedCount, 6);

      ctrl.clearSelection();
      expect(ctrl.hasSelection, isFalse);

      // Focus remains at index 2 after clearing selection, so +1 advances to 3.
      ctrl.moveFocus(1);
      expect(ctrl.focusedIndex, 3);
      expect(ctrl.selectedIndices, {3});

      ctrl.moveFocus(1, extendSelection: true);
      expect(ctrl.selectedIndices, {3, 4});
    });

    test('forwards playback/queue/playlist/favourite/rating actions and guards missing rows', () async {
      final repo = _TestTracksRepo();
      await repo.addFolder('C:/Music');
      final t1 = _track(id: 1, path: 'C:/Music/a.flac', title: 'Alpha', folderId: 1);
      final t2 = _track(id: 2, path: 'C:/Music/b.flac', title: 'Beta', folderId: 2);
      final t3 = _track(id: 3, path: 'C:/Music/c.flac', title: 'Gamma', folderId: 1);
      await repo.upsertTracks([t1, t2, t3]);

      final collections = UserCollections(repository: repo);
      await collections.init();
      final playlist = await collections.createPlaylist('Late Night');

      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await engine.init();
      await playback.init();

      final settings = SettingsStore();
      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        isTrackUnavailable: (t) => t.folderId == 2,
      );
      addTearDown(() async {
        ctrl.dispose();
        collections.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      await ctrl.load();

      // Context actions for available vs unavailable rows.
      final availActions = ctrl.contextActionsFor(t1);
      expect(availActions.every((a) => a.enabled && a.visible), isTrue);

      final missingActions = ctrl.contextActionsFor(t2);
      final byId = {for (final a in missingActions) a.id: a};
      expect(byId[TrackContextActionId.play]!.enabled, isFalse);
      expect(byId[TrackContextActionId.playNext]!.enabled, isFalse);
      expect(byId[TrackContextActionId.addToQueue]!.enabled, isFalse);
      expect(byId[TrackContextActionId.addToPlaylist]!.visible, isFalse);
      expect(byId[TrackContextActionId.rate]!.visible, isFalse);
      expect(byId[TrackContextActionId.toggleFavorite]!.enabled, isTrue);

      // Playing missing row is a no-op.
      await ctrl.playAt(1);
      expect(playback.queue.current, isNull);

      // Playing row 2 (Gamma) skips missing Beta and maps startIndex accurately.
      await ctrl.playAt(2);
      expect(playback.queue.items.length, 2);
      expect(playback.queue.current?.uri, t3.path);

      // Play next & add to queue forward only playable tracks.
      await ctrl.playNextTracks([t1, t2]);
      expect(playback.queue.items.length, 3);
      await ctrl.addTracksToQueue([t2, t1]);
      expect(playback.queue.items.length, 4);

      // Shuffle all sets shuffled state and skips missing tracks.
      await playback.clearQueue();
      await ctrl.shuffleAll();
      expect(playback.queue.isShuffled, isTrue);
      expect(playback.queue.items.length, 2);
      expect(playback.queue.items.any((e) => e.uri == t2.path), isFalse);

      // Favourite toggle & rating set/clear reflect immediately.
      expect(ctrl.isFavorite(t1), isFalse);
      await ctrl.toggleFavorite(t1);
      expect(ctrl.isFavorite(t1), isTrue);
      expect(
        ctrl.contextActionsFor(t1).firstWhere((a) => a.id == TrackContextActionId.toggleFavorite).labelKey,
        'menu.removeFromFavorites',
      );

      await ctrl.setRating(t1, 4);
      expect(ctrl.ratingOf(t1), 4);
      await ctrl.setRating(t1, 0);
      expect(ctrl.ratingOf(t1), 0);

      // Rating unavailable track is ignored.
      await ctrl.setRating(t2, 5);
      expect(ctrl.ratingOf(t2), 0);

      // Add to existing playlist & create new playlist (with duplicate validation).
      final added = await ctrl.addTracksToPlaylist(playlist.id, [t1, t2]);
      expect(added, 1);
      expect(validateNewPlaylistName('late night', ctrl.playlists), 'playlist.nameDuplicate');
      expect(validateNewPlaylistName('   ', ctrl.playlists), 'playlist.nameEmpty');
      expect(validateNewPlaylistName('x' * 61, ctrl.playlists), 'playlist.nameTooLong');
      final created = await ctrl.createPlaylistAndAdd('Roadtrip', [t1, t3]);
      expect(created, isNotNull);
      expect((await repo.playlistEntries(created!.id)).length, 2);
    });

    test('FolderAvailabilityService marks tracks from unavailable folders', () async {
      final repo = _TestTracksRepo();
      final t1 = _track(id: 1, path: 'D:/Offline/a.flac', title: 'Offline Track', folderId: 7);
      final availability = FolderAvailabilityService(
        probe: (_) => false,
        now: () => DateTime.utc(2026, 1, 1),
      );
      await availability.checkFolder(
        const LibraryFolder(
          id: 7,
          path: 'D:/Offline',
        ),
      );

      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = SettingsStore();
      final cache = LibraryDataCache(repository: repo)..seed(tracks: [t1]);
      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        dataCache: cache,
        folderAvailability: availability,
        autoLoad: false,
      );
      addTearDown(() async {
        ctrl.dispose();
        cache.dispose();
        settings.dispose();
        availability.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      expect(ctrl.isUnavailable(t1), isTrue);
      expect(ctrl.unavailableFolderPath(t1), 'D:/Offline');
    });
  });

  group('FavouritesController', () {
    test('reflects live favourite toggles, sorts, counts, Play all and Shuffle', () async {
      final repo = _TestTracksRepo();
      await repo.addFolder('C:/Music');
      final t1 = _track(
        id: 1,
        path: 'C:/Music/1.flac',
        title: 'Zebra',
        durationMs: 120000,
        addedAt: DateTime.utc(2026, 1, 2),
      );
      final t2 = _track(
        id: 2,
        path: 'C:/Music/2.flac',
        title: 'Alpha',
        durationMs: 180000,
        addedAt: DateTime.utc(2026, 1, 5),
      );
      await repo.upsertTracks([t1, t2]);

      final collections = UserCollections(repository: repo);
      await collections.init();
      await collections.toggleFavorite(t1.path, track: t1);
      await collections.toggleFavorite(t2.path, track: t2);

      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await engine.init();
      await playback.init();
      final settings = SettingsStore(
        initialSettings: const AppSettings(favoritesSort: 'recentlyAdded'),
      );

      final favCtrl = FavouritesController(
        repository: repo,
        collections: collections,
        playbackController: playback,
        settingsStore: settings,
      );
      addTearDown(() async {
        favCtrl.dispose();
        collections.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      expect(favCtrl.isEmpty, isFalse);
      expect(favCtrl.trackCount, 2);
      expect(favCtrl.totalDurationMs, 300000);
      expect(favCtrl.tracks.map((t) => t.title).toList(), ['Alpha', 'Zebra']);

      // Play all & Shuffle use source: 'favorites'.
      await favCtrl.playAll();
      expect(playback.queue.current?.uri, t2.path);
      expect(playback.queue.isShuffled, isFalse);

      await favCtrl.shuffleAll();
      expect(playback.queue.isShuffled, isTrue);

      // Live unfavorite removes track immediately.
      await collections.toggleFavorite(t2.path, track: t2);
      expect(favCtrl.trackCount, 1);
      expect(favCtrl.tracks.first.path, t1.path);

      await collections.toggleFavorite(t1.path, track: t1);
      expect(favCtrl.isEmpty, isTrue);
    });
  });

  group('TracksController — 10,000 tracks performance & minimal recomputation', () {
    test('handles 10,000 tracks without re-sorting on selection, favourite, or rating changes', () async {
      final repo = _TestTracksRepo();
      final largeList = List<Track>.generate(
        10000,
        (i) => _track(
          id: i + 1,
          path: 'C:/Music/track_$i.flac',
          title: 'Track ${(10000 - i).toString().padLeft(5, '0')}',
          artist: 'Artist ${i % 200}',
          album: 'Album ${i % 500}',
          durationMs: 180000 + (i % 60) * 1000,
        ),
        growable: false,
      );

      final collections = UserCollections(repository: repo);
      await collections.init();
      final cache = LibraryDataCache(repository: repo)..seed(tracks: largeList);
      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = SettingsStore();

      final ctrl = TracksController(
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        collections: collections,
        dataCache: cache,
        autoLoad: false,
      );
      addTearDown(() async {
        ctrl.dispose();
        cache.dispose();
        collections.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      expect(ctrl.trackCount, 10000);
      expect(ctrl.trackAt(0).title, 'Track 00001');
      expect(ctrl.trackAt(9999).title, 'Track 10000');
      final initialRecomputes = ctrl.sortRecomputeCount;
      expect(initialRecomputes, 1);

      // Selection, favourite toggle, and rating change must NOT trigger a re-sort!
      ctrl.selectOnly(10);
      ctrl.selectRangeTo(250);
      await ctrl.toggleFavorite(ctrl.trackAt(10));
      await ctrl.setRating(ctrl.trackAt(10), 5);
      expect(ctrl.sortRecomputeCount, initialRecomputes);

      // Only changing the sort field triggers a single re-sort.
      ctrl.setSortField(TrackSortField.duration);
      expect(ctrl.sortRecomputeCount, initialRecomputes + 1);
    });
  });
}
