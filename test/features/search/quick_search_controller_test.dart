import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/search/quick_search_controller.dart';
import 'package:aestheticy/features/search/quick_search_models.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import '../../library/fake_library_repository.dart';

class _FakeTimer implements Timer {
  final Duration duration;
  final VoidCallback _callback;
  bool _active = true;

  _FakeTimer(this.duration, this._callback);

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() {
    _active = false;
  }

  void fire() {
    if (!_active) return;
    _active = false;
    _callback();
  }
}

class _ControllableSearchRepo extends FakeLibraryRepository {
  Completer<List<Track>>? trackCompleterForFirstQuery;
  bool shouldThrow = false;
  int searchCalls = 0;

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) async {
    if (shouldThrow) throw StateError('db error');
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final all = await listTracks();
    final seen = <String>{};
    final matches = <ArtistSummary>[];
    for (final t in all) {
      final name = t.artist ?? '';
      if (name.isEmpty) continue;
      if (TextNormalizer.normalizeForSearch(name).contains(q) &&
          seen.add(name)) {
        matches.add(ArtistSummary(name: name, albumCount: 1, trackCount: 1));
      }
    }
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) async {
    if (shouldThrow) throw StateError('db error');
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final all = await listTracks();
    final seen = <String>{};
    final matches = <AlbumSummary>[];
    for (final t in all) {
      final album = t.album ?? '';
      final artist = t.albumArtist ?? t.artist ?? '';
      if (album.isEmpty) continue;
      if ((TextNormalizer.normalizeForSearch(album).contains(q) ||
              TextNormalizer.normalizeForSearch(artist).contains(q)) &&
          seen.add(album)) {
        matches.add(
          AlbumSummary(album: album, albumArtist: artist, trackCount: 1),
        );
      }
    }
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  @override
  Future<List<Track>> search(String query) async {
    searchCalls++;
    if (shouldThrow) {
      throw StateError('db error');
    }
    if (trackCompleterForFirstQuery != null && searchCalls == 1) {
      return trackCompleterForFirstQuery!.future;
    }
    return super.search(query);
  }
}

Track _makeTrack({
  required String path,
  required String title,
  required String artist,
  required String album,
  int durationMs = 200000,
}) {
  return Track(
    path: path,
    folderId: 1,
    sizeBytes: 1024,
    mtimeMs: 1000,
    addedAt: DateTime.utc(2026, 1, 1),
    title: title,
    artist: artist,
    album: album,
    albumArtist: artist,
    durationMs: durationMs,
  );
}

void main() {
  group('QuickSearchController unit tests', () {
    late _ControllableSearchRepo repo;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late ShellController shell;
    late List<_FakeTimer> timers;

    setUp(() async {
      timers = <_FakeTimer>[];
      repo = _ControllableSearchRepo();
      await repo.upsertTracks([
        _makeTrack(
          path: 'C:/Music/slow_tide.flac',
          title: 'Slow Tide',
          artist: 'Lena Marwan',
          album: 'Salt & Cedar',
        ),
        _makeTrack(
          path: 'C:/Music/slow_motion.flac',
          title: 'Slow Motion',
          artist: 'Slowdive Sessions',
          album: 'Slow Rivers',
        ),
        _makeTrack(
          path: 'C:/Music/arabic.flac',
          title: 'ليالي القاهرة',
          artist: 'أم كلثوم',
          album: 'كلاسيكيات',
        ),
      ]);
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      shell = ShellController(initialSearchOpen: true);
    });

    tearDown(() async {
      shell.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    test('debounces queries, trims whitespace, groups Artists -> Albums -> Tracks, and handles empty/no-results', () async {
      final ctrl = QuickSearchController(
        repository: repo,
        playbackController: playback,
        shellController: shell,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.status, QuickSearchStatus.idle);
      expect(ctrl.flatItems, isEmpty);

      // Typing schedules a 120 ms debounce without querying yet
      ctrl.setQuery('  slow  ');
      expect(timers.length, 1);
      expect(timers.last.duration, QuickSearchController.kDebounceDuration);
      expect(repo.searchCalls, 0);

      // Firing the debounce runs search and groups Artists -> Albums -> Tracks
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.status, QuickSearchStatus.results);
      expect(ctrl.artists, isNotEmpty);
      expect(ctrl.albums, isNotEmpty);
      expect(ctrl.tracks, isNotEmpty);
      expect(ctrl.flatItems.first, isA<QuickSearchArtistItem>());
      expect(ctrl.flatItems.last, isA<QuickSearchTrackItem>());

      // No results query
      ctrl.setQuery('zzzz_nothing_matches');
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.status, QuickSearchStatus.empty);
      expect(ctrl.totalCount, 0);

      // Clearing returns to idle
      ctrl.clear();
      expect(ctrl.status, QuickSearchStatus.idle);
      expect(ctrl.query, '');
    });

    test('discards stale out-of-order results when a newer query completes first', () async {
      final firstCompleter = Completer<List<Track>>();
      repo.trackCompleterForFirstQuery = firstCompleter;

      final ctrl = QuickSearchController(
        repository: repo,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      // First query ("slow") stays pending
      ctrl.setQuery('slow');
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.isLoading, isTrue);

      // Second query ("cairo" / Arabic) completes immediately
      ctrl.setQuery('القاهرة');
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.status, QuickSearchStatus.results);
      expect(ctrl.tracks.single.title, 'ليالي القاهرة');

      // Now complete the stale first query -> must NOT overwrite newer results
      firstCompleter.complete([
        _makeTrack(
          path: 'C:/Music/stale.flac',
          title: 'Stale Track',
          artist: 'Stale',
          album: 'Stale',
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.tracks.single.title, 'ليالي القاهرة');
    });

    test('navigates across groups with clamped Up/Down and forwards activation per item type', () async {
      final openedArtists = <String>[];
      final openedAlbums = <String>[];
      final ctrl = QuickSearchController(
        repository: repo,
        playbackController: playback,
        shellController: shell,
        onOpenArtist: (a) => openedArtists.add(a.name),
        onOpenAlbum: (al) => openedAlbums.add(al.album),
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      ctrl.setQuery('slow');
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.selectedIndex, 0);
      ctrl.moveSelectionUp();
      expect(ctrl.selectedIndex, 0); // clamped at top

      // Activate artist (index 0)
      await ctrl.activateSelected();
      expect(openedArtists, ['Slowdive Sessions']);
      expect(shell.isSearchOpen, isFalse);

      // Navigate to album and activate
      shell.openSearch();
      ctrl.moveSelectionDown();
      expect(ctrl.selectedItem, isA<QuickSearchAlbumItem>());
      await ctrl.activateSelected();
      expect(openedAlbums, ['Slow Rivers']);

      // Navigate to last item (track) and clamp at bottom
      for (var i = 0; i < 20; i++) {
        ctrl.moveSelectionDown();
      }
      expect(ctrl.selectedIndex, ctrl.flatItems.length - 1);
      expect(ctrl.selectedItem, isA<QuickSearchTrackItem>());

      await ctrl.activateSelected();
      expect(playback.queue.current, isNotNull);
    });

    test('transitions to error state when repository throws and supports Arabic diacritics normalization', () async {
      final ctrl = QuickSearchController(
        repository: repo,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      // Arabic with diacritics matches normalized Arabic title
      ctrl.setQuery('لَيَالِي');
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.status, QuickSearchStatus.results);
      expect(ctrl.tracks.first.title, 'ليالي القاهرة');

      // Error state
      repo.shouldThrow = true;
      ctrl.setQuery('slow');
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.status, QuickSearchStatus.error);
    });

    test('splitQuickSearchHighlight splits matched prefix, middle, and non-matching text', () {
      final prefix = splitQuickSearchHighlight('Slow Tide', 'slow');
      expect(prefix.map((s) => (s.text, s.isMatch)).toList(), [
        ('Slow', true),
        (' Tide', false),
      ]);

      final middle = splitQuickSearchHighlight('Moving Slowly', 'slow');
      expect(middle.map((s) => (s.text, s.isMatch)).toList(), [
        ('Moving ', false),
        ('Slow', true),
        ('ly', false),
      ]);
    });
  });
}
