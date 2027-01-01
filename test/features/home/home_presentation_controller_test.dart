import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/home/home_presentation_controller.dart';
import 'package:aestheticy/features/home/home_presentation_state.dart';
import 'package:aestheticy/features/session/saved_session.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/home/home_greeting.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

import '../../library/fake_library_repository.dart';

class _ErrorInjectingRepo extends FakeLibraryRepository {
  bool failRecentAlbums = false;
  bool failRecentlyAdded = false;
  bool failForgottenFavorites = false;
  bool failSmartPlaylists = false;

  _ErrorInjectingRepo({super.clock});

  @override
  Future<List<AlbumSummary>> recentAlbumsPlayed({int limit = 8}) async {
    if (failRecentAlbums) throw StateError('recentAlbumsPlayed boom');
    return super.recentAlbumsPlayed(limit: limit);
  }

  @override
  Future<List<AlbumSummary>> recentlyAddedAlbums({int limit = 8}) async {
    if (failRecentlyAdded) throw StateError('recentlyAddedAlbums boom');
    return super.recentlyAddedAlbums(limit: limit);
  }

  @override
  Future<List<Track>> forgottenFavorites({
    required Duration olderThan,
    int limit = 8,
    DateTime? now,
  }) async {
    if (failForgottenFavorites) throw StateError('forgottenFavorites boom');
    return super.forgottenFavorites(
      olderThan: olderThan,
      limit: limit,
      now: now,
    );
  }

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({
    bool includeHidden = false,
  }) async {
    if (failSmartPlaylists) throw StateError('listSmartPlaylists boom');
    return super.listSmartPlaylists(includeHidden: includeHidden);
  }
}

Track _track({
  required String path,
  required String title,
  required String artist,
  required String album,
  required DateTime addedAt,
  int durationMs = 210000,
}) {
  return Track(
    folderId: 1,
    path: path,
    title: title,
    artist: artist,
    albumArtist: artist,
    album: album,
    durationMs: durationMs,
    mtimeMs: 1000,
    sizeBytes: 4096,
    addedAt: addedAt,
  );
}

void main() {
  group('HomePresentationController', () {
    late DateTime fakeNow;
    late _ErrorInjectingRepo repo;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late LibraryDataCache dataCache;
    late SettingsStore settingsStore;

    setUp(() async {
      fakeNow = DateTime(2026, 12, 25, 19, 30);
      repo = _ErrorInjectingRepo(clock: () => fakeNow);
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      dataCache = LibraryDataCache(repository: repo);
      settingsStore = SettingsStore(
        initialSettings: const AppSettings(
          language: 'en',
          userName: 'Mido',
          resumeSession: true,
        ),
      );
    });

    tearDown(() async {
      settingsStore.dispose();
      dataCache.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    Future<void> seedRichLibrary() async {
      await repo.addFolder('fake://music');
      final t1 = _track(
        path: 'fake://music/slow_tide.flac',
        title: 'Slow Tide',
        artist: 'Lena Marwan',
        album: 'Salt & Cedar',
        addedAt: DateTime.utc(2026, 12, 23),
        durationMs: 252000,
      );
      final t2 = _track(
        path: 'fake://music/paper_sun.flac',
        title: 'Paper Sun',
        artist: 'Sami Rahal',
        album: 'Low Tide Radio',
        addedAt: DateTime.utc(2026, 12, 21),
        durationMs: 245000,
      );
      final t3 = _track(
        path: 'fake://music/night_ferries.flac',
        title: 'Night Ferries',
        artist: 'Elias & Noor',
        album: 'Quiet Gardens',
        addedAt: DateTime.utc(2026, 1, 10),
        durationMs: 311000,
      );
      await repo.upsertTracks([t1, t2, t3]);
      await repo.insertPlayEvent(
        PlayEvent(
          uri: t1.path,
          startedAt: DateTime.utc(2026, 12, 24, 18),
          listenedMs: 200000,
          counted: true,
          completed: true,
        ),
      );
      await repo.setFavorite(t3.path, true);
      await repo.insertPlayEvent(
        PlayEvent(
          uri: t3.path,
          startedAt: DateTime.utc(2026, 2, 10, 12),
          listenedMs: 240000,
          counted: true,
          completed: true,
        ),
      );
      await repo.ensureBuiltInSmartPlaylists();
    }

    test('exposes canonical section order and populates all backed sections', () async {
      await seedRichLibrary();
      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        clock: () => fakeNow,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.state.isInitialLoading, isTrue);
      expect(
        ctrl.state.sections.map((s) => s.id).toList(),
        [
          HomeSectionId.jumpBackIn,
          HomeSectionId.recentlyAdded,
          HomeSectionId.rediscover,
          HomeSectionId.smartPlaylists,
        ],
      );

      await ctrl.refresh();

      expect(ctrl.state.isInitialLoading, isFalse);
      expect(ctrl.state.isLibraryEmpty, isFalse);
      expect(
        ctrl.state.sectionById(HomeSectionId.jumpBackIn)?.status,
        HomeSectionStatus.loaded,
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.recentlyAdded)?.status,
        HomeSectionStatus.loaded,
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.rediscover)?.status,
        HomeSectionStatus.loaded,
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.smartPlaylists)?.status,
        HomeSectionStatus.loaded,
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.jumpBackIn)!.items.first.title,
        'Salt & Cedar',
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.rediscover)!.items.first.title,
        'Night Ferries',
      );
      expect(ctrl.state.continueState.hasLibraryTracks, isTrue);
    });

    test('reads, listens to, and updates settings.homeSections visibility toggles', () async {
      await seedRichLibrary();
      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        clock: () => fakeNow,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      expect(ctrl.state.continueListeningVisible, isTrue);
      expect(ctrl.state.visibleSections, hasLength(4));

      var notifications = 0;
      ctrl.addListener(() => notifications++);

      // Hide via controller setter
      ctrl.setSectionVisible(HomeSectionId.rediscover, false);
      expect(ctrl.isSectionVisible(HomeSectionId.rediscover), isFalse);
      expect(settingsStore.settings.homeSections['rediscover'], isFalse);
      expect(
        ctrl.state.visibleSections.map((s) => s.id).toList(),
        [
          HomeSectionId.jumpBackIn,
          HomeSectionId.recentlyAdded,
          HomeSectionId.smartPlaylists,
        ],
      );
      expect(notifications, greaterThan(0));

      // External SettingsStore mutation updates hero & rows live
      settingsStore.update(
        (s) => s.copyWith(
          homeSections: {
            ...s.homeSections,
            'continueListening': false,
            'smartPlaylists': false,
          },
        ),
      );
      expect(ctrl.state.continueListeningVisible, isFalse);
      expect(
        ctrl.state.visibleSections.map((s) => s.id).toList(),
        [
          HomeSectionId.jumpBackIn,
          HomeSectionId.recentlyAdded,
        ],
      );

      // Re-enable section
      ctrl.setSectionVisible(HomeSectionId.rediscover, true);
      expect(ctrl.isSectionVisible(HomeSectionId.rediscover), isTrue);
    });

    test('reports empty library and empty section statuses when library has no tracks', () async {
      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        clock: () => fakeNow,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.refresh();

      expect(ctrl.state.isInitialLoading, isFalse);
      expect(ctrl.state.isLibraryEmpty, isTrue);
      expect(ctrl.state.hasAllVisibleRowsEmpty, isTrue);
      expect(ctrl.state.continueState.mode, HomeHeroMode.idle);
      expect(ctrl.state.continueState.hasLibraryTracks, isFalse);
      for (final section in ctrl.state.sections) {
        expect(section.status, HomeSectionStatus.empty);
        expect(section.items, isEmpty);
      }
    });

    test('isolates section query errors and exposes total error when all fail', () async {
      await seedRichLibrary();
      repo.failForgottenFavorites = true;

      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        clock: () => fakeNow,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.refresh();

      // Partial failure: only rediscover errors; healthy sections still load
      expect(
        ctrl.state.sectionById(HomeSectionId.rediscover)?.status,
        HomeSectionStatus.error,
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.rediscover)?.errorMessageKey,
        'error.unexpected',
      );
      expect(
        ctrl.state.sectionById(HomeSectionId.recentlyAdded)?.status,
        HomeSectionStatus.loaded,
      );
      expect(ctrl.state.errorMessageKey, isNull);

      // Total failure across all 4 rows
      repo.failRecentAlbums = true;
      repo.failRecentlyAdded = true;
      repo.failSmartPlaylists = true;
      await ctrl.refresh();

      expect(ctrl.state.errorMessageKey, 'error.unexpected');
      for (final s in ctrl.state.sections) {
        expect(s.status, HomeSectionStatus.error);
      }
    });

    test('Continue listening handles resume available, resume unavailable, and Up Next', () async {
      await seedRichLibrary();
      final sessionStore = SessionStore(
        initialSession: const SavedSession(
          queue: [
            SavedSessionItem(
              entryId: 1,
              uri: 'fake://music/slow_tide.flac',
              extras: {
                'title': 'Slow Tide',
                'artist': 'Lena Marwan',
                'album': 'Salt & Cedar',
                'durationMs': '252000',
              },
            ),
            SavedSessionItem(
              entryId: 2,
              uri: 'fake://music/paper_sun.flac',
              extras: {
                'title': 'Paper Sun',
                'artist': 'Sami Rahal',
                'durationMs': '245000',
              },
            ),
            SavedSessionItem(
              entryId: 3,
              uri: 'fake://music/night_ferries.flac',
              extras: {
                'title': 'Night Ferries',
                'artist': 'Elias & Noor',
                'durationMs': '311000',
              },
            ),
          ],
          currentIndex: 0,
          currentEntryId: 1,
          currentUri: 'fake://music/slow_tide.flac',
          positionMs: 108000,
        ),
      );
      addTearDown(sessionStore.dispose);

      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        sessionStore: sessionStore,
        clock: () => fakeNow,
        fileExistsChecker: (_) async => true,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      // Resume available
      expect(ctrl.state.continueState.mode, HomeHeroMode.resume);
      expect(ctrl.state.continueState.canResume, isTrue);
      expect(ctrl.state.continueState.title, 'Slow Tide');
      expect(ctrl.state.continueState.positionMs, 108000);
      expect(ctrl.state.continueState.durationMs, 252000);
      expect(ctrl.state.continueState.upNext, hasLength(2));
      expect(ctrl.state.continueState.upNext[0].title, 'Paper Sun');
      expect(ctrl.state.continueState.upNext[1].title, 'Night Ferries');

      // Disabling resumeSession setting hides Resume and falls back to idle
      settingsStore.update((s) => s.copyWith(resumeSession: false));
      expect(ctrl.state.continueState.mode, HomeHeroMode.idle);
      expect(ctrl.state.continueState.canResume, isFalse);

      // Re-enable and invoke resumeSavedSession() -> switches to nowPlaying
      settingsStore.update((s) => s.copyWith(resumeSession: true));
      final res = await ctrl.resumeSavedSession();
      expect(res.restoredCount, 3);
      expect(ctrl.state.continueState.mode, HomeHeroMode.nowPlaying);
      expect(ctrl.state.continueState.isPlaying, isTrue);
      expect(ctrl.state.continueState.upNext, hasLength(2));
      expect(ctrl.state.continueState.upNext[0].queueIndex, 1);

      // Tapping an Up Next live item jumps queue to it
      await ctrl.playUpNextItem(ctrl.state.continueState.upNext[0]);
      expect(playback.queue.current?.uri, 'fake://music/paper_sun.flac');
    });

    test('detects stale saved session when all files are missing on restore or unavailable', () async {
      final sessionStore = SessionStore(
        initialSession: const SavedSession(
          queue: [
            SavedSessionItem(
              entryId: 10,
              uri: 'C:\\Missing\\gone_1.flac',
              extras: {'title': 'Gone Track', 'artist': 'Ghost'},
            ),
            SavedSessionItem(
              entryId: 11,
              uri: 'C:\\Missing\\gone_2.flac',
              extras: {'title': 'Gone Track 2', 'artist': 'Ghost'},
            ),
          ],
          currentIndex: 0,
          currentEntryId: 10,
          currentUri: 'C:\\Missing\\gone_1.flac',
        ),
      );
      addTearDown(sessionStore.dispose);

      // Case 1: missing files discovered on resumeSavedSession()
      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        sessionStore: sessionStore,
        clock: () => fakeNow,
        fileExistsChecker: (_) async => false,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.state.continueState.mode, HomeHeroMode.resume);
      final res = await ctrl.resumeSavedSession();
      expect(res.restoredCount, 0);
      expect(res.droppedCount, 2);
      expect(ctrl.state.continueState.mode, HomeHeroMode.staleSession);
      expect(ctrl.state.continueState.isStaleSession, isTrue);
      expect(ctrl.state.continueState.staleDroppedCount, 2);

      // Case 2: synchronous isTrackUnavailable predicate flags stale immediately
      final ctrl2 = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        sessionStore: sessionStore,
        clock: () => fakeNow,
        isTrackUnavailable: (path) => path.contains('Missing'),
        autoRefresh: false,
      );
      addTearDown(ctrl2.dispose);

      expect(ctrl2.state.continueState.mode, HomeHeroMode.staleSession);
      expect(ctrl2.state.continueState.canResume, isFalse);
    });

    test('plays album, track, smart playlist cards and shuffles library', () async {
      await seedRichLibrary();
      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        clock: () => fakeNow,
        shuffleRandom: math.Random(42),
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      // 1. Play album card from Jump back in
      final albumItem =
          ctrl.state.sectionById(HomeSectionId.jumpBackIn)!.items.first;
      await ctrl.playSectionItem(albumItem);
      expect(playback.queue.current?.uri, 'fake://music/slow_tide.flac');
      expect(playback.currentState, PlaybackState.playing);

      // 2. Play track card from Rediscover
      final trackItem =
          ctrl.state.sectionById(HomeSectionId.rediscover)!.items.first;
      await ctrl.playSectionItem(trackItem);
      expect(playback.queue.current?.uri, 'fake://music/night_ferries.flac');

      // 3. Play smart playlist card
      final smartItems =
          ctrl.state.sectionById(HomeSectionId.smartPlaylists)!.items;
      final favSmart = smartItems.firstWhere(
        (i) => i.smartPlaylist?.builtinKey == 'favorites',
      );
      await ctrl.playSectionItem(favSmart);
      expect(playback.queue.current?.uri, 'fake://music/night_ferries.flac');

      // 4. Shuffle library
      await ctrl.shuffleLibrary();
      expect(playback.queue.isShuffled, isTrue);
      expect(playback.queue.length, 3);
      expect(playback.currentState, PlaybackState.playing);
    });

    test('computes greeting deterministically from injectable fake clock and userName', () {
      var now = DateTime(2026, 12, 25, 8, 15);
      final ctrl = HomePresentationController(
        repository: repo,
        playbackController: playback,
        dataCache: dataCache,
        settingsStore: settingsStore,
        clock: () => now,
        autoRefresh: false,
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.state.greeting.period, HomeGreetingPeriod.morning);
      expect(ctrl.state.greeting.greetingKey, 'home.greeting.morningNamed');
      expect(ctrl.state.greeting.userName, 'Mido');

      now = DateTime(2026, 12, 25, 14, 0);
      ctrl.refreshGreeting();
      expect(ctrl.state.greeting.period, HomeGreetingPeriod.afternoon);
      expect(ctrl.state.greeting.greetingKey, 'home.greeting.afternoonNamed');

      now = DateTime(2026, 12, 25, 19, 0);
      ctrl.refreshGreeting();
      expect(ctrl.state.greeting.period, HomeGreetingPeriod.evening);
      expect(ctrl.state.greeting.greetingKey, 'home.greeting.eveningNamed');

      now = DateTime(2026, 12, 25, 23, 0);
      settingsStore.update((s) => s.copyWith(userName: '   '));
      expect(ctrl.state.greeting.period, HomeGreetingPeriod.night);
      expect(ctrl.state.greeting.greetingKey, 'home.greeting.night');
      expect(ctrl.state.greeting.hasName, isFalse);
    });
  });
}
