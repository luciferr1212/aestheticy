import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/session/saved_session.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/home/home_controller.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

import '../../library/fake_library_repository.dart';

Track _track(int id, String title) => Track(
      id: id,
      folderId: 1,
      path: 'C:/Music/$title.mp3',
      durationMs: 180000,
      title: title,
      artist: 'Artist $id',
      album: 'Album $id',
      mtimeMs: 0,
      sizeBytes: 1000,
      addedAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  group('HomeController session resume & playback actions', () {
    test('resumeSavedSession restores session and starts playback', () async {
      final repo = FakeLibraryRepository();
      final cache = LibraryDataCache(repository: repo);
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await playback.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(resumeSession: true),
      );
      final sessionStore = SessionStore(
        initialSession: const SavedSession(
          queue: [
            SavedSessionItem(
              entryId: 10,
              uri: 'C:/Music/one.mp3',
              extras: {'title': 'One'},
            ),
            SavedSessionItem(
              entryId: 11,
              uri: 'C:/Music/two.mp3',
              extras: {'title': 'Two'},
            ),
          ],
          currentIndex: 1,
          currentEntryId: 11,
          currentUri: 'C:/Music/two.mp3',
          positionMs: 12000,
        ),
      );

      final home = HomeController(
        repository: repo,
        playbackController: playback,
        dataCache: cache,
        sessionStore: sessionStore,
        settingsStore: settingsStore,
        clock: () => DateTime.utc(2026, 6, 15, 10),
      );

      addTearDown(() async {
        home.dispose();
        sessionStore.dispose();
        settingsStore.dispose();
        cache.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      final result = await home.resumeSavedSession(
        fileExistsChecker: (_) async => true,
      );

      expect(result.restoredCount, 2);
      expect(result.restoredIndex, 1);
      expect(playback.queue.current?.uri, 'C:/Music/two.mp3');
      expect(playback.currentState, PlaybackState.playing);
    });

    test('resumeSavedSession returns empty when settingsStore or sessionStore missing', () async {
      final repo = FakeLibraryRepository();
      final cache = LibraryDataCache(repository: repo);
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await playback.init();
      final home = HomeController(
        repository: repo,
        playbackController: playback,
        dataCache: cache,
        clock: () => DateTime.utc(2026, 6, 15, 10),
      );

      addTearDown(() async {
        home.dispose();
        cache.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      final result = await home.resumeSavedSession();
      expect(result.restoredCount, 0);
      expect(playback.queue.isEmpty, isTrue);
    });

    test('playTrack and playTracks map tracks to AudioSources and start playback', () async {
      final repo = FakeLibraryRepository();
      final cache = LibraryDataCache(repository: repo);
      final engine = FakeAudioEngine();
      await engine.init();
      final playback = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await playback.init();
      final home = HomeController(
        repository: repo,
        playbackController: playback,
        dataCache: cache,
        clock: () => DateTime.utc(2026, 6, 15, 10),
      );

      addTearDown(() async {
        home.dispose();
        cache.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      final t1 = _track(1, 'First');
      final t2 = _track(2, 'Second');

      await home.playTrack(t1);
      expect(playback.queue.entries, hasLength(1));
      expect(playback.queue.current?.uri, t1.path);
      expect(playback.currentState, PlaybackState.playing);

      await home.playTracks([t1, t2], startIndex: 1, source: 'album');
      expect(
        playback.queue.entries.map((e) => e.source.uri).toList(),
        [t1.path, t2.path],
      );
      expect(playback.queue.current?.uri, t2.path);
      expect(playback.currentPlaySource, 'album');
    });
  });
}
