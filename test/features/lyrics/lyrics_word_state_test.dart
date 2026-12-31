import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_models.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _FakeLyricsRepository extends LyricsRepository {
  LyricsResult nextResult;

  _FakeLyricsRepository(this.nextResult);

  @override
  Future<LyricsResult> resolve({
    required String filePath,
    required String title,
    required String artist,
    String? album,
    required int durationMs,
    required String mode,
  }) async {
    return nextResult;
  }
}

void main() {
  group('LyricsController word state & cached ranges', () {
    const wordDoc = LyricsDocument(
      kind: LyricsKind.synced,
      source: LyricsSourceOrigin.local,
      hasWordTiming: true,
      lines: [
        LyricsLine(
          startMs: 1000,
          text: 'Hello world',
          words: [
            LyricsWord(startMs: 1000, endMs: 1500, text: 'Hello'),
            LyricsWord(startMs: 1500, endMs: 2500, text: 'world'),
          ],
        ),
        LyricsLine(
          startMs: 3000,
          text: 'Second line',
        ),
      ],
    );

    const plainDoc = LyricsDocument(
      kind: LyricsKind.plain,
      source: LyricsSourceOrigin.local,
      hasWordTiming: false,
      lines: [
        LyricsLine(startMs: 0, text: 'Unsynced line 1'),
        LyricsLine(startMs: 0, text: 'Unsynced line 2'),
      ],
    );

    test('computes and caches word ranges for synced, empty, and unsynced documents', () async {
      // Empty document
      expect(
        LyricsController.computeWordRangesForDocument(LyricsDocument.empty),
        isEmpty,
      );

      // Unsynced document
      final plainRanges = LyricsController.computeWordRangesForDocument(plainDoc);
      expect(plainRanges, hasLength(2));
      expect(plainRanges[0], isNull);
      expect(plainRanges[1], isNull);

      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(lyricsSource: 'localOnly'),
      );
      final repo = _FakeLyricsRepository(const LyricsResultFound(wordDoc));
      final lyrics = LyricsController(
        playbackController: controller,
        repository: repo,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        lyrics.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([
        const AudioSource('file:///music/song.mp3', extras: {'title': 'Song'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.retry();

      final firstRead = lyrics.wordRangesForCurrentDocument();
      final secondRead = lyrics.wordRangesForCurrentDocument();
      expect(identical(firstRead, secondRead), isTrue);
      expect(firstRead, hasLength(2));
      expect(firstRead[0], hasLength(2));
      expect(firstRead[0]![0].start, 0);
      expect(firstRead[0]![0].end, 5);
      expect(firstRead[0]![1].start, 6);
      expect(firstRead[0]![1].end, 11);
      expect(firstRead[1], isNull);
      expect(lyrics.wordRangesForLine(0), same(firstRead[0]));
      expect(lyrics.wordRangesForLine(99), isNull);

      // Switching document invalidates cache and yields null ranges for unsynced.
      repo.nextResult = const LyricsResultFound(plainDoc);
      await lyrics.retry();
      final plainCached = lyrics.wordRangesForCurrentDocument();
      expect(identical(plainCached, firstRead), isFalse);
      expect(plainCached, [null, null]);
    });

    test('detects seek jumps strictly greater than 1500 ms and updates wordProgressListenable', () async {
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(lyricsSource: 'localOnly'),
      );
      final repo = _FakeLyricsRepository(const LyricsResultFound(wordDoc));
      final lyrics = LyricsController(
        playbackController: controller,
        repository: repo,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        lyrics.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([
        const AudioSource('file:///music/song.mp3', extras: {'title': 'Song'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.retry();

      final progressEvents = <double>[];
      lyrics.wordProgressListenable.addListener(
        () => progressEvents.add(lyrics.wordProgressListenable.value),
      );

      // First update is never a jump.
      lyrics.updatePosition(const Duration(milliseconds: 1000));
      expect(lyrics.lastUpdateWasSeekJump, isFalse);
      expect(lyrics.activeWordListenable.value, 0);
      expect(lyrics.wordProgressListenable.value, 0.0);

      // Progress within the first word (1250ms of 1000..1500 => 0.5).
      lyrics.updatePosition(const Duration(milliseconds: 1250));
      expect(lyrics.lastUpdateWasSeekJump, isFalse);
      expect(lyrics.wordProgressListenable.value, closeTo(0.5, 0.001));
      expect(progressEvents, isNotEmpty);

      // Exactly 1500ms jump is NOT flagged (> 1500ms rule).
      lyrics.updatePosition(const Duration(milliseconds: 2750));
      expect(lyrics.lastUpdateWasSeekJump, isFalse);

      // 1501ms backward jump IS flagged.
      lyrics.updatePosition(const Duration(milliseconds: 1249));
      expect(lyrics.lastUpdateWasSeekJump, isTrue);

      // 1501ms forward jump IS flagged.
      lyrics.updatePosition(const Duration(milliseconds: 2750));
      expect(lyrics.lastUpdateWasSeekJump, isTrue);
    });

    test('nothing ticks and no listeners fire while paused without updatePosition', () async {
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(lyricsSource: 'localOnly'),
      );
      final repo = _FakeLyricsRepository(const LyricsResultFound(wordDoc));
      final lyrics = LyricsController(
        playbackController: controller,
        repository: repo,
        settingsStore: settingsStore,
      );

      addTearDown(() async {
        lyrics.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([
        const AudioSource('file:///music/song.mp3', extras: {'title': 'Song'}),
      ]);
      await Future<void>.delayed(Duration.zero);
      await lyrics.retry();
      await controller.pause();

      var notifications = 0;
      var wordNotifications = 0;
      var progressNotifications = 0;
      lyrics.addListener(() => notifications++);
      lyrics.activeWordListenable.addListener(() => wordNotifications++);
      lyrics.wordProgressListenable.addListener(() => progressNotifications++);

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(notifications, 0);
      expect(wordNotifications, 0);
      expect(progressNotifications, 0);
    });
  });
}
