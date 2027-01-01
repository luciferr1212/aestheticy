import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_offset_store.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/now_playing/cover_palette_controller.dart';
import 'package:aestheticy/features/player_bar/player_bar_controller.dart';
import 'package:aestheticy/features/player_bar/player_bar_state.dart';
import 'package:aestheticy/ui/now_playing/cover_palette.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import '../../library/fake_library_repository.dart';

void main() {
  group('PlayerBarController unit tests', () {
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late FakeLibraryRepository repo;
    late UserCollections collections;
    late Directory tempDir;
    late SettingsStore settingsStore;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_pbar_ctrl_');
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      repo = FakeLibraryRepository();
      collections = UserCollections(repository: repo);
      await collections.init();
      settingsStore = SettingsStore(directory: tempDir);
      await settingsStore.init();
    });

    tearDown(() async {
      await playback.dispose();
      await engine.dispose();
      collections.dispose();
      settingsStore.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('maps empty/no-track, playing, paused, buffering, missing-file, and error states', () async {
      var unavailable = false;
      final bar = PlayerBarController(
        playbackController: playback,
        userCollections: collections,
        settingsStore: settingsStore,
        isTrackUnavailable: (_) => unavailable,
      );
      addTearDown(bar.dispose);

      // Empty / no track
      expect(bar.state.hasTrack, isFalse);
      expect(bar.state.status, PlayerBarPlaybackStatus.idle);
      expect(bar.state.canControlPlayback, isFalse);

      // Playing
      const track = AudioSource(
        'C:/Music/slow_tide.flac',
        extras: {
          'title': 'Slow Tide',
          'artist': 'Lena Marwan',
          'album': 'Salt & Cedar',
        },
      );
      engine.fakeDuration = const Duration(minutes: 4, seconds: 12);
      await playback.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      expect(bar.state.hasTrack, isTrue);
      expect(bar.state.title, 'Slow Tide');
      expect(bar.state.artist, 'Lena Marwan');
      expect(bar.state.isPlaying, isTrue);
      expect(bar.state.canControlPlayback, isTrue);

      // Paused
      await bar.togglePlayPause();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.status, PlayerBarPlaybackStatus.paused);

      // Buffering / loading state mapping
      expect(
        PlayerBarState.statusFromPlaybackState(PlaybackState.loading),
        PlayerBarPlaybackStatus.buffering,
      );

      // Fatal error / missing file
      engine.simulateError(
        const AudioError(
          code: AudioErrorCode.fileNotFound,
          message: 'Missing file',
          isFatal: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.hasError, isTrue);
      expect(bar.state.isMissingFile, isTrue);
      expect(bar.state.status, PlayerBarPlaybackStatus.error);
      expect(bar.state.canControlPlayback, isFalse);

      // Unavailable via folder availability predicate
      unavailable = true;
      await playback.playQueue([track]);
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.isMissingFile, isTrue);
      expect(bar.state.canControlPlayback, isFalse);
    });

    test('forwards favourite toggle and blocks transient tracks', () async {
      final bar = PlayerBarController(
        playbackController: playback,
        userCollections: collections,
      );
      addTearDown(bar.dispose);

      const libTrack = AudioSource(
        'C:/Music/paper_sun.flac',
        extras: {'title': 'Paper Sun', 'artist': 'Sami Rahal'},
      );
      await playback.playQueue([libTrack]);
      await Future<void>.delayed(Duration.zero);

      expect(bar.state.canFavorite, isTrue);
      expect(bar.state.isFavorite, isFalse);

      await bar.toggleFavorite();
      expect(bar.state.isFavorite, isTrue);
      expect(collections.isFavorite(libTrack.uri), isTrue);

      await bar.toggleFavorite();
      expect(bar.state.isFavorite, isFalse);

      // Transient track cannot be favourited
      const transientTrack = AudioSource(
        'C:/Temp/preview.mp3',
        extras: {
          'title': 'Preview',
          AudioSource.kTransientExtraKey: 'true',
        },
      );
      await playback.playQueue([transientTrack]);
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.isTransient, isTrue);
      expect(bar.state.canFavorite, isFalse);

      await bar.toggleFavorite();
      expect(collections.isFavorite(transientTrack.uri), isFalse);
    });

    test('forwards seek, shuffle, repeat cycling, volume, and mute restore', () async {
      final hudUpdates = <double>[];
      final bar = PlayerBarController(
        playbackController: playback,
        settingsStore: settingsStore,
        onVolumeChanged: hudUpdates.add,
      );
      addTearDown(bar.dispose);

      const track = AudioSource(
        'C:/Music/track.flac',
        extras: {'title': 'Track'},
      );
      engine.fakeDuration = const Duration(seconds: 200);
      await playback.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Seek forwarding
      await bar.seekToFraction(0.5);
      await Future<void>.delayed(Duration.zero);
      expect(engine.currentPosition, const Duration(seconds: 100));

      // Shuffle toggle
      expect(bar.state.isShuffled, isFalse);
      await bar.toggleShuffle();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.isShuffled, isTrue);

      // Repeat cycling: off -> all -> one -> off
      expect(bar.state.repeatMode, RepeatMode.off);
      await bar.cycleRepeatMode();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.repeatMode, RepeatMode.all);
      await bar.cycleRepeatMode();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.repeatMode, RepeatMode.one);
      await bar.cycleRepeatMode();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.repeatMode, RepeatMode.off);

      // Volume change & mute/unmute restore
      await bar.setVolume(0.65);
      expect(bar.state.volume, closeTo(0.65, 0.001));
      expect(bar.state.volumePercent, 65);
      expect(settingsStore.settings.volume, closeTo(0.65, 0.001));
      expect(hudUpdates.last, closeTo(0.65, 0.001));

      await bar.toggleMute();
      expect(bar.state.isMuted, isTrue);
      expect(bar.state.volume, 0.0);

      await bar.toggleMute();
      expect(bar.state.isMuted, isFalse);
      expect(bar.state.volume, closeTo(0.65, 0.001));
    });

    test('exposes stop-after badge, lyrics timing badge (offset != 0 only), and cover palette', () async {
      settingsStore.update((s) => s.copyWith(lyricsSource: 'local'));
      final lyrics = LyricsController(
        playbackController: playback,
        repository: LyricsRepository(),
        settingsStore: settingsStore,
        offsetStore: LyricsOffsetStore(directory: tempDir),
      );
      addTearDown(lyrics.dispose);

      final paletteCtrl = CoverPaletteController(
        paletteLoader: (_) async => CoverPalette.fallback,
      );
      addTearDown(paletteCtrl.dispose);

      final bar = PlayerBarController(
        playbackController: playback,
        lyricsController: lyrics,
        coverPaletteController: paletteCtrl,
      );
      addTearDown(bar.dispose);

      const track = AudioSource(
        'C:/Music/badge_test.flac',
        extras: {'title': 'Badge Track', 'coverKey': 'k1'},
      );
      await playback.playQueue([track]);
      await Future<void>.delayed(Duration.zero);

      // Stop-after badge
      expect(bar.state.isStopAfterArmed, isFalse);
      await playback.toggleStopAfterCurrent();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.isStopAfterArmed, isTrue);

      await playback.toggleStopAfterCurrent();
      await Future<void>.delayed(Duration.zero);
      expect(bar.state.isStopAfterArmed, isFalse);

      // Lyrics timing badge only when offset != 0
      expect(bar.state.lyricsOffsetMs, 0);
      expect(bar.state.showLyricsTimingBadge, isFalse);

      await lyrics.setOffset(300);
      expect(bar.state.lyricsOffsetMs, 300);
      expect(bar.state.showLyricsTimingBadge, isTrue);

      await lyrics.resetOffset();
      expect(bar.state.lyricsOffsetMs, 0);
      expect(bar.state.showLyricsTimingBadge, isFalse);

      // Cover palette forwarded
      await paletteCtrl.setCoverKey('k1');
      expect(bar.state.coverPalette, CoverPalette.fallback);
    });
  });
}
