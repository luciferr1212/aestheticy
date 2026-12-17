import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' as mpv;

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/mpv_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';

class _FakeMpvPlayerStream implements mpv.PlayerStream {
  final playbackStateCtrl = StreamController<mpv.MpvPlaybackState>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration>.broadcast();
  final volumeCtrl = StreamController<double>.broadcast();
  final errorCtrl = StreamController<mpv.PlayerError>.broadcast();
  final audioDevicesCtrl = StreamController<List<mpv.Device>>.broadcast();
  final playlistCtrl = StreamController<mpv.Playlist>.broadcast();
  final audioDeviceCtrl = StreamController<mpv.Device>.broadcast();
  final audioParamsCtrl = StreamController<mpv.AudioParams>.broadcast();
  final audioBitrateCtrl = StreamController<double?>.broadcast();
  final fileFormatCtrl = StreamController<String>.broadcast();
  final currentAudioTrackCtrl = StreamController<mpv.MpvTrack?>.broadcast();

  @override
  Stream<mpv.MpvPlaybackState> get playbackState => playbackStateCtrl.stream;
  @override
  Stream<Duration> get position => positionCtrl.stream;
  @override
  Stream<Duration> get duration => durationCtrl.stream;
  @override
  Stream<double> get volume => volumeCtrl.stream;
  @override
  Stream<mpv.PlayerError> get error => errorCtrl.stream;
  @override
  Stream<List<mpv.Device>> get audioDevices => audioDevicesCtrl.stream;
  @override
  Stream<mpv.Playlist> get playlist => playlistCtrl.stream;
  @override
  Stream<mpv.Device> get audioDevice => audioDeviceCtrl.stream;
  @override
  Stream<mpv.AudioParams> get audioParams => audioParamsCtrl.stream;
  @override
  Stream<double?> get audioBitrate => audioBitrateCtrl.stream;
  @override
  Stream<String> get fileFormat => fileFormatCtrl.stream;
  @override
  Stream<mpv.MpvTrack?> get currentAudioTrack => currentAudioTrackCtrl.stream;

  Future<void> closeAll() async {
    await playbackStateCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await volumeCtrl.close();
    await errorCtrl.close();
    await audioDevicesCtrl.close();
    await playlistCtrl.close();
    await audioDeviceCtrl.close();
    await audioParamsCtrl.close();
    await audioBitrateCtrl.close();
    await fileFormatCtrl.close();
    await currentAudioTrackCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMpvPlayer implements mpv.PlayerApi {
  mpv.PlayerState _state = const mpv.PlayerState(
    audioDevices: [
      mpv.Device.auto,
      mpv.Device(name: 'dac1', description: 'USB DAC'),
    ],
  );
  final _FakeMpvPlayerStream _stream = _FakeMpvPlayerStream();

  final List<String> playlistUris = [];
  final List<String> calls = [];
  int openCalls = 0;
  int seekCalls = 0;

  Completer<void>? addGate;
  bool throwOnSeek = false;
  bool throwOnVolume = false;
  bool throwOnMute = false;
  bool throwOnRate = false;
  bool throwOnDevice = false;
  bool throwOnExclusive = false;
  bool throwOnAudioEffects = false;
  bool throwOnVolumeGain = false;
  bool throwOnReplayGain = false;

  @override
  mpv.PlayerState get state => _state;

  @override
  mpv.PlayerStream get stream => _stream;

  void setState(mpv.PlayerState next) {
    _state = next;
  }

  void emitPlaylistAdvance(int index) {
    final uri = playlistUris[index];
    final medias = playlistUris.map((u) => mpv.Media(u)).toList();
    final pl = mpv.Playlist(medias, index: index);
    _state = _state.copyWith(
      playing: true,
      path: uri,
      playlist: pl,
    );
    _stream.playlistCtrl.add(pl);
  }

  @override
  Future<void> setRawProperty(String name, String value) async {}

  @override
  Future<Object?> getRawPropertyNode(String name) async => null;

  @override
  Future<void> open(mpv.Media media, {bool? play}) async {
    openCalls++;
    calls.add('open:${media.uri}:$play');
    playlistUris
      ..clear()
      ..add(media.uri);
    final isPlaying = play ?? true;
    _state = _state.copyWith(
      playing: isPlaying,
      path: media.uri,
      playlist: mpv.Playlist([media], index: 0),
    );
    _stream.playbackStateCtrl.add(
      isPlaying ? mpv.MpvPlaybackState.playing : mpv.MpvPlaybackState.paused,
    );
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _state = _state.copyWith(playing: true);
    _stream.playbackStateCtrl.add(mpv.MpvPlaybackState.playing);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _state = _state.copyWith(playing: false);
    _stream.playbackStateCtrl.add(mpv.MpvPlaybackState.paused);
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    playlistUris.clear();
    _state = _state.copyWith(
      playing: false,
      path: '',
      playlist: mpv.Playlist.empty,
    );
    _stream.playbackStateCtrl.add(mpv.MpvPlaybackState.idle);
  }

  @override
  Future<void> seek(
    Duration position, {
    bool relative = false,
    bool exact = false,
  }) async {
    seekCalls++;
    if (throwOnSeek) throw StateError('Native seek failed');
    calls.add('seek:${position.inMilliseconds}');
  }

  @override
  Future<void> setVolume(double volume) async {
    if (throwOnVolume) throw StateError('Native volume failed');
    calls.add('volume:${volume.toStringAsFixed(1)}');
  }

  @override
  Future<void> setMute(bool mute) async {
    if (throwOnMute) throw StateError('Native mute failed');
    calls.add('mute:$mute');
  }

  @override
  Future<void> setRate(double rate) async {
    if (throwOnRate) throw StateError('Native rate failed');
    calls.add('rate:$rate');
  }

  @override
  Future<void> add(mpv.Media media) async {
    calls.add('add:${media.uri}');
    if (addGate != null) {
      await addGate!.future;
    }
    playlistUris.add(media.uri);
  }

  @override
  Future<void> replace(int index, mpv.Media media) async {
    calls.add('replace:$index:${media.uri}');
    playlistUris[index] = media.uri;
  }

  @override
  Future<void> remove(int index) async {
    calls.add('remove:$index');
    playlistUris.removeAt(index);
  }

  @override
  Future<void> setPrefetchPlaylist(bool enabled) async {
    calls.add('prefetch:$enabled');
  }

  @override
  Future<void> setAudioDevice(mpv.Device device) async {
    if (throwOnDevice) throw StateError('Native setAudioDevice failed');
    calls.add('device:${device.name}');
  }

  @override
  Future<void> setAudioExclusive(bool exclusive) async {
    if (throwOnExclusive) throw StateError('Native setAudioExclusive failed');
    calls.add('exclusive:$exclusive');
  }

  @override
  Future<void> setAudioEffects(List<mpv.AudioEffect> effects) async {
    if (throwOnAudioEffects) throw StateError('Native setAudioEffects failed');
    calls.add('effects:${effects.length}');
  }

  @override
  Future<void> setVolumeGain(double gainDb) async {
    if (throwOnVolumeGain) throw StateError('Native setVolumeGain failed');
    calls.add('volumeGain:$gainDb');
  }

  @override
  Future<void> setReplayGain(mpv.ReplayGainSettings settings) async {
    if (throwOnReplayGain) throw StateError('Native setReplayGain failed');
    calls.add('replayGain:${settings.mode.name}:${settings.preamp}');
  }

  @override
  Future<void> dispose() async {
    await _stream.closeAll();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('MpvAudioEngine unit & integration fixes', () {
    late _FakeMpvPlayer player;
    late MpvAudioEngine engine;

    setUp(() async {
      player = _FakeMpvPlayer();
      engine = MpvAudioEngine(playerFactory: () => player);
      await engine.init();
    });

    tearDown(() async {
      await engine.dispose();
    });

    test(
      'A1: real MpvAudioEngine + PlaybackController advances 3-track album gaplessly and togglePlayPause pauses',
      () async {
        final queue = PlaybackQueue();
        final controller = PlaybackController(engine: engine, queue: queue);
        await controller.init();

        const t1 = AudioSource('file:///album/01.flac');
        const t2 = AudioSource('file:///album/02.flac');
        const t3 = AudioSource('file:///album/03.flac');

        await controller.playQueue([t1, t2, t3]);
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.playing);
        expect(player.openCalls, 1);
        expect(player.playlistUris, [t1.uri, t2.uri]);

        // Track 1 -> Track 2 gapless transition
        player.emitPlaylistAdvance(1);
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.playing);
        expect(queue.currentIndex, 1);
        expect(queue.current?.uri, t2.uri);
        expect(player.openCalls, 1);
        expect(player.playlistUris, [t1.uri, t2.uri, t3.uri]);

        // Pause works immediately after gapless advance
        await controller.togglePlayPause();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.paused);
        await controller.togglePlayPause();
        await Future<void>.delayed(Duration.zero);
        expect(controller.currentState, PlaybackState.playing);

        // Track 2 -> Track 3 gapless transition
        player.emitPlaylistAdvance(2);
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentState, PlaybackState.playing);
        expect(queue.currentIndex, 2);
        expect(queue.current?.uri, t3.uri);
        expect(player.openCalls, 1);

        await controller.dispose();
      },
    );

    test(
      'A4 & A10: seek and preloadNext are no-ops when no track is loaded, and rapid preloadNext serializes latest-wins',
      () async {
        // Idle seek & idle preloadNext must not call native player
        await engine.seek(const Duration(seconds: 20));
        await engine.preloadNext(const AudioSource('file:///next.flac'));
        expect(player.seekCalls, 0);
        expect(player.calls, isEmpty);

        // Open track A, then race two preloadNext calls while the first blocks
        await engine.open(const AudioSource('file:///a.flac'), autoPlay: true);
        player.calls.clear();

        final gate = Completer<void>();
        player.addGate = gate;

        final p1 = engine.preloadNext(const AudioSource('file:///b.flac'));
        final p2 = engine.preloadNext(const AudioSource('file:///c.flac'));

        // Release first add; second call must replace with c.flac cleanly
        gate.complete();
        await Future.wait([p1, p2]);

        expect(player.playlistUris, ['file:///a.flac', 'file:///c.flac']);

        // Cancel preload via null
        await engine.preloadNext(null);
        expect(player.playlistUris, ['file:///a.flac']);
        expect(player.calls.last, 'prefetch:false');
      },
    );

    test(
      'A11: cached fields remain unchanged and errors are logged when native player calls throw',
      () async {
        final logBuffer = StringBuffer();
        final prevLogger = AppLogger.instance;
        AppLogger.instance = AppLogger(customSink: logBuffer);
        addTearDown(() => AppLogger.instance = prevLogger);

        await engine.open(const AudioSource('file:///a.flac'), autoPlay: true);
        await engine.setVolume(0.75);
        await engine.selectDevice('dac1');
        await engine.setExclusiveMode(true);
        await engine.setEqEnabled(true);
        await engine.setReplayGainMode(ReplayGainMode.track);

        // Now make native calls fail
        player.throwOnVolume = true;
        await expectLater(engine.setVolume(0.25), throwsStateError);
        expect(engine.currentVolume, closeTo(0.75, 1e-6));

        await expectLater(engine.setFadeGain(0.1), throwsStateError);
        expect(engine.currentFadeGain, closeTo(1.0, 1e-6));

        player.throwOnDevice = true;
        await expectLater(engine.selectDevice('auto'), throwsStateError);
        expect(engine.currentDevice.id, 'dac1');

        player.throwOnExclusive = true;
        await expectLater(engine.setExclusiveMode(false), throwsStateError);
        expect(engine.isExclusiveMode, isTrue);

        player.throwOnAudioEffects = true;
        await expectLater(engine.setEqEnabled(false), throwsStateError);
        expect(engine.isEqEnabled, isTrue);

        final badGains = List<double>.filled(10, 4.0);
        await expectLater(engine.setEqGains(badGains), throwsStateError);
        expect(engine.eqGains, List<double>.filled(10, 0.0));

        player.throwOnVolumeGain = true;
        await expectLater(engine.setPreamp(-6.0), throwsStateError);
        expect(engine.preamp, 0.0);

        player.throwOnReplayGain = true;
        await expectLater(
          engine.setReplayGainMode(ReplayGainMode.album),
          throwsStateError,
        );
        expect(engine.replayGainMode, ReplayGainMode.track);

        await expectLater(engine.setReplayGainPreamp(3.0), throwsStateError);
        expect(engine.replayGainPreamp, 0.0);

        player.throwOnSeek = true;
        await expectLater(
          engine.seek(const Duration(seconds: 30)),
          throwsStateError,
        );
        expect(engine.currentPosition, Duration.zero);

        expect(logBuffer.toString(), isNotEmpty);
      },
    );

    test(
      'A19: only LogError downgrades .lrc/subtitles/external file messages; EndFileError stays fatal',
      () async {
        final errors = <AudioError>[];
        final sub = engine.errorStream.listen(errors.add);

        // 1. LogError with .lrc / subtitles -> non-fatal
        player._stream.errorCtrl.add(
          const mpv.LogError(
            prefix: 'cplayer',
            level: mpv.LogLevel.error,
            text: 'Can not open external file song.lrc',
          ),
        );

        // 2. EndFileError whose path/message mentions subtitles / .lrc -> MUST stay fatal
        player._stream.errorCtrl.add(
          const mpv.EndFileError(
            reason: mpv.MpvEndFileReason.error,
            code: mpv.MpvError.mpvErrorLoadingFailed,
            message: r'Failed to open C:\Music\subtitles\song.lrc.flac',
          ),
        );

        await Future<void>.delayed(Duration.zero);

        expect(errors, hasLength(2));
        expect(errors[0].isFatal, isFalse);
        expect(errors[0].message, contains('Lyrics file failed to load'));
        expect(errors[1].isFatal, isTrue);
        expect(errors[1].code, AudioErrorCode.fileNotFound);

        await sub.cancel();
      },
    );
  });
}
