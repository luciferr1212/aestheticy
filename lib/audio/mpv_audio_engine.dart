/// Real [AudioEngine] implementation backed by `mpv_audio_kit`.
///
/// This is the **only** file in the project that imports the audio package.
/// Every mpv property or API used is annotated with a comment.
library;

import 'dart:async';

import 'package:mpv_audio_kit/mpv_audio_kit.dart' as mpv;

import '../diagnostics/app_logger.dart';
import 'audio_engine.dart';
import 'audio_models.dart';

/// Bit-depth heuristic: maps the mpv sample-format enum to an integer bit depth.
int? _bitDepthFromFormat(mpv.Format? format) => switch (format) {
      mpv.Format.u8 || mpv.Format.u8Planar => 8,
      mpv.Format.s16 || mpv.Format.s16Planar => 16,
      mpv.Format.s32 || mpv.Format.s32Planar => 32,
      mpv.Format.s64 || mpv.Format.s64Planar => 64,
      mpv.Format.float32 || mpv.Format.float32Planar => 32,
      mpv.Format.float64 || mpv.Format.float64Planar => 64,
      _ => null,
    };

/// Bit-depth parser from raw format name string (e.g. 's16', 's24', 's32', 'fltp').
int? _bitDepthFromFormatName(String? formatName) {
  if (formatName == null) return null;
  final f = formatName.toLowerCase();
  if (f.contains('16')) return 16;
  if (f.contains('24')) return 24;
  if (f.contains('32')) return 32;
  if (f.contains('64')) return 64;
  if (f.contains('8')) return 8;
  return null;
}

/// Cleans up raw container string from mpv.
///
/// For example, if mpv reports 'mov,mp4,m4a,3gp,3g2,mj2' and the file has extension
/// 'm4a', it returns 'm4a' instead of the long list.
String? _cleanContainer(String? rawFormat, String? pathOrUri) {
  if (rawFormat == null || rawFormat.trim().isEmpty) return null;

  String? ext;
  if (pathOrUri != null && pathOrUri.isNotEmpty) {
    final dot = pathOrUri.lastIndexOf('.');
    if (dot != -1 && dot < pathOrUri.length - 1) {
      ext = pathOrUri
          .substring(dot + 1)
          .toLowerCase()
          .split('?')
          .first
          .split('#')
          .first;
    }
  }

  final candidates = rawFormat
      .split(',')
      .map((s) => s.trim().toLowerCase())
      .where((s) => s.isNotEmpty)
      .toList();

  if (candidates.isEmpty) return null;
  if (candidates.length == 1) return candidates.first;

  if (ext != null) {
    if (candidates.contains(ext)) return ext;
    if (ext == 'm4a' || ext == 'alac') return 'm4a';
    if (ext == 'mp3') return 'mp3';
    if (ext == 'flac') return 'flac';
    if (ext == 'wav') return 'wav';
    if (ext == 'ogg') return 'ogg';
    if (ext == 'opus') return 'opus';
    if (ext == 'aac') return 'aac';
  }

  return candidates.first;
}

/// Lossless codec heuristic — checks the codec short name.
bool? _isLossless(String? codec) {
  if (codec == null || codec.isEmpty) return null;
  final lower = codec.toLowerCase();
  const lossless = [
    'flac',
    'alac',
    'ape',
    'wav',
    'pcm',
    'wavpack',
    'tta',
    'aiff',
    'dsd',
    'mlp',
    'truehd',
  ];
  for (final l in lossless) {
    if (lower.contains(l)) return true;
  }
  return false;
}

/// Audio engine backed by [mpv.Player] from the `mpv_audio_kit` package.
///
/// All interaction with libmpv goes through this class. Other code only
/// depends on [AudioEngine].
class MpvAudioEngine extends AudioEngine {
  /// Optional factory for injecting a fake [mpv.PlayerApi] in unit tests.
  final mpv.PlayerApi Function()? playerFactory;
  mpv.PlayerApi? _player;

  /// Creates an [MpvAudioEngine].
  MpvAudioEngine({this.playerFactory});

  // ── Cached state ────────────────────────────────────────────────────

  bool _eqEnabled = false;
  List<double> _eqGains = List<double>.filled(10, 0.0);
  double _preamp = 0.0;
  ReplayGainMode _replayGainMode = ReplayGainMode.off;
  double _replayGainPreamp = 0.0;
  bool _exclusiveMode = false;
  AudioDevice _currentDevice = AudioDevice.auto;
  String _selectedDeviceId = AudioDevice.auto.id;
  bool _wasSelectedDevicePresent = true;
  List<AudioDevice> _cachedDevices = const [AudioDevice.auto];
  AudioStreamInfo? _currentStreamInfo;
  double _volume = 1.0;
  double _fadeGain = 1.0;
  bool _ignoreMpvVolumeUpdates = false;
  Duration _currentPosition = Duration.zero;
  Duration _currentDuration = Duration.zero;
  String? _currentUri;
  int _lastMpvPlaylistIndex = 0;

  /// URI of the entry we appended right after mpv's current playlist entry
  /// (the prefetched "next" track), or `null` if there is none. We keep our
  /// own mirror instead of reading `player.state.playlist`, which can be
  /// stale right after `open()`.
  String? _preloadedUri;
  int _preloadGen = 0;
  Future<void>? _activePreload;

  // ── Stream controllers ──────────────────────────────────────────────

  final _playbackStateCtrl = StreamController<PlaybackState>.broadcast();
  final _positionCtrl = StreamController<Duration>.broadcast();
  final _durationCtrl = StreamController<Duration>.broadcast();
  final _volumeCtrl = StreamController<double>.broadcast();
  final _errorCtrl = StreamController<AudioError>.broadcast();
  final _devicesCtrl = StreamController<List<AudioDevice>>.broadcast();
  final _deviceLossCtrl = StreamController<AudioDevice>.broadcast();
  final _streamInfoCtrl = StreamController<AudioStreamInfo?>.broadcast();

  final List<StreamSubscription<dynamic>> _subs = [];

  // ── Lifecycle ───────────────────────────────────────────────────────

  @override
  Future<void> init() async {
    if (playerFactory != null) {
      _player = playerFactory!();
    } else {
      // MpvAudioKit.ensureInitialized() loads the native libmpv library.
      mpv.MpvAudioKit.ensureInitialized();

      _player = mpv.Player(
        configuration: const mpv.PlayerConfiguration(
          autoPlay: false,
          initialVolume: 100,
        ),
      );
    }

    // Disable automatic sidecar file loading (subtitles/.lrc and companion audio files).
    // This prevents mpv from failing when external .lrc lyrics or sidecar tracks are present.
    try {
      await _player!.setRawProperty('sub-auto', 'no');
    } catch (e, st) {
      // Fallback: the .lrc safety net filter in errorStream handles it if unsupported.
      AppLogger.instance.warn(
        'MpvAudioEngine',
        'Failed setting sub-auto=no',
        e,
        st,
      );
    }
    try {
      await _player!.setRawProperty('audio-file-auto', 'no');
    } catch (e, st) {
      // Fallback: safety net filter handles it.
      AppLogger.instance.warn(
        'MpvAudioEngine',
        'Failed setting audio-file-auto=no',
        e,
        st,
      );
    }

    // Cache initial devices synchronously from player state if already available
    final initial = _player!.state.audioDevices;
    if (initial.isNotEmpty) {
      _cachedDevices = initial
          .map((d) => AudioDevice(
                id: d.name,
                name: d.description.isNotEmpty ? d.description : d.name,
              ))
          .toList();
    }

    _listenToStreams();
  }

  void _listenToStreams() {
    final p = _player!;

    // playbackState  →  derived from mpv.MpvPlaybackState
    _subs.add(p.stream.playbackState.listen((s) {
      final state = switch (s) {
        mpv.MpvPlaybackState.idle => PlaybackState.idle,
        mpv.MpvPlaybackState.loading => PlaybackState.loading,
        mpv.MpvPlaybackState.playing => PlaybackState.playing,
        mpv.MpvPlaybackState.paused => PlaybackState.paused,
        mpv.MpvPlaybackState.buffering => PlaybackState.loading,
        mpv.MpvPlaybackState.completed => PlaybackState.completed,
      };
      _playbackStateCtrl.add(state);

      // Refresh stream info once playback starts or resumes
      if (s == mpv.MpvPlaybackState.playing || s == mpv.MpvPlaybackState.paused) {
        _rebuildStreamInfo();
      }
    }));

    // position  →  mpv property `time-pos`
    _subs.add(p.stream.position.listen((pos) {
      _currentPosition = pos;
      _positionCtrl.add(pos);
    }));

    // duration  →  mpv property `duration`
    _subs.add(p.stream.duration.listen((dur) {
      _currentDuration = dur;
      _durationCtrl.add(dur);
    }));

    // volume  →  mpv property `volume` (0–100 → 0.0–1.0)
    _subs.add(p.stream.volume.listen((v) {
      if (_ignoreMpvVolumeUpdates || (_fadeGain - 1.0).abs() > 1e-6) {
        return;
      }
      _volume = (v / 100.0).clamp(0.0, 1.0);
      _volumeCtrl.add(_volume);
    }));

    // errors  →  mpv error stream (EndFileError | LogError)
    _subs.add(p.stream.error.listen((e) {
      final msg = e.message;
      final AudioErrorCode code;
      switch (e) {
        case mpv.EndFileError():
          code = e.isLoadingError
              ? AudioErrorCode.fileNotFound
              : e.isFormatError
                  ? AudioErrorCode.unsupportedFormat
                  : e.isAudioOutputError
                      ? AudioErrorCode.deviceUnavailable
                      : AudioErrorCode.engineFailure;
          _errorCtrl.add(AudioError(code: code, message: msg, isFatal: true));
        case mpv.LogError():
          final lower = msg.toLowerCase();
          final isLyricsOrSubError = lower.contains('.lrc') ||
              lower.contains('external file') ||
              lower.contains('subtitles') ||
              lower.contains('sub track');
          // Internal mpv log warnings are non-fatal diagnostics.
          _errorCtrl.add(AudioError(
            code: AudioErrorCode.engineFailure,
            message:
                isLyricsOrSubError ? 'Lyrics file failed to load: $msg' : msg,
            isFatal: false,
          ));
      }
    }));

    // devices  →  mpv property `audio-device-list`
    _subs.add(p.stream.audioDevices.listen((list) {
      final mapped = list
          .map((d) => AudioDevice(
                id: d.name,
                name: d.description.isNotEmpty ? d.description : d.name,
              ))
          .toList();
      _updateDevices(mapped);
    }));

    // playlist  →  detects when mpv moves to the next preloaded playlist entry (gapless)
    _subs.add(p.stream.playlist.listen((playlist) {
      if (playlist.index >= 0 && playlist.index > _lastMpvPlaylistIndex) {
        _lastMpvPlaylistIndex = playlist.index;
        // The preloaded entry has been consumed: it is the current one now.
        _preloadedUri = null;
        _currentPosition = Duration.zero;
        // Previous track reached EOF and mpv transitioned to the next entry.
        _playbackStateCtrl.add(PlaybackState.completed);
      }
    }));

    // audio device  →  mpv property `audio-device`
    _subs.add(p.stream.audioDevice.listen((d) {
      if (_selectedDeviceId == AudioDevice.auto.id ||
          d.name == _selectedDeviceId) {
        _currentDevice = AudioDevice(
          id: d.name,
          name: d.description.isNotEmpty ? d.description : d.name,
        );
      }
    }));

    // stream info  →  combined from audioParams, audioBitrate, fileFormat, currentAudioTrack
    _subs.add(p.stream.audioParams.listen((params) {
      _rebuildStreamInfo(params: params);
    }));
    _subs.add(p.stream.audioBitrate.listen((bps) {
      _rebuildStreamInfo(bitrateOverride: bps);
    }));
    _subs.add(p.stream.fileFormat.listen((fmt) {
      _rebuildStreamInfo(containerOverride: fmt);
    }));
    _subs.add(p.stream.currentAudioTrack.listen((track) {
      _rebuildStreamInfo(trackOverride: track);
    }));
  }

  /// Merges the latest values into [_currentStreamInfo] and emits on [_streamInfoCtrl].
  void _rebuildStreamInfo({
    mpv.AudioParams? params,
    double? bitrateOverride,
    String? containerOverride,
    mpv.MpvTrack? trackOverride,
  }) {
    final p = _player;
    if (p == null) return;

    final ap = params ?? p.state.audioParams;
    final track = trackOverride ?? p.state.currentAudioTrack;

    final codec = ap.codec ?? ap.codecName ?? track?.codec ?? track?.codecDesc;
    final rawContainer = containerOverride ?? p.state.fileFormat;
    final container = _cleanContainer(rawContainer, _currentUri ?? p.state.path);

    final bitrate = bitrateOverride ??
        (p.state.audioBitrate != null && p.state.audioBitrate! > 0
            ? p.state.audioBitrate
            : track?.demuxBitrate);

    final sampleRate = ap.sampleRate ?? track?.sampleRate;
    final channels = ap.channelCount ?? track?.channelCount;
    final bitDepth =
        _bitDepthFromFormat(ap.format) ?? _bitDepthFromFormatName(track?.formatName);

    _currentStreamInfo = AudioStreamInfo(
      codec: (codec != null && codec.isNotEmpty) ? codec : null,
      container: container,
      sampleRate: sampleRate,
      bitDepth: bitDepth,
      channels: channels,
      bitrateKbps: bitrate != null && bitrate > 0 ? bitrate / 1000.0 : null,
      isLossless: _isLossless(codec),
    );

    _streamInfoCtrl.add(_currentStreamInfo);
  }

  @override
  Future<void> dispose() async {
    _preloadGen++;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _player?.dispose();
    _player = null;
    await _playbackStateCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _volumeCtrl.close();
    await _errorCtrl.close();
    await _devicesCtrl.close();
    await _deviceLossCtrl.close();
    await _streamInfoCtrl.close();
  }

  // ── Capabilities ────────────────────────────────────────────────────

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
        exclusiveMode: true, // mpv property: audio-exclusive
        gapless: true, // mpv property: gapless-audio
        equalizer: true, // EqualizerEffect chain
        replayGain: true, // mpv property: replaygain
      );

  // ── Transport ───────────────────────────────────────────────────────

  @override
  Future<void> open(
    AudioSource source, {
    bool autoPlay = false,
    bool continuingGapless = false,
  }) async {
    final prevUri = _currentUri;
    _currentUri = source.uri;

    final p = _player;
    // Only a gapless confirmation may skip the reload. Manual opens (tapping
    // the playing track, Next, Previous) must always restart the file.
    if (continuingGapless && p != null) {
      final currentMpvPath = p.state.path;
      final playlist = p.state.playlist;
      // If mpv is already actively playing this track (it moved on by itself
      // through the prefetched playlist entry), do not re-open the file: that
      // would kill the seamless transition.
      if (p.state.playing &&
          (currentMpvPath == source.uri ||
              (playlist.index >= 0 &&
                  playlist.index < playlist.items.length &&
                  playlist.items[playlist.index].uri == source.uri))) {
        _currentPosition = Duration.zero;
        _rebuildStreamInfo();
        if (!_playbackStateCtrl.isClosed) {
          _playbackStateCtrl.add(PlaybackState.playing);
        }
        return;
      }
    }

    // A normal open replaces mpv's playlist with this single entry.
    _preloadGen++;
    _lastMpvPlaylistIndex = 0;
    _preloadedUri = null;
    final player = _player!;
    final shouldLoadPausedFirst = autoPlay && !player.state.playing;
    try {
      if (shouldLoadPausedFirst) {
        // Open paused first so mpv_audio_kit never sends pause=no before
        // loadfile replace completes while an outgoing track was paused.
        await player.open(
          mpv.Media(source.uri, extras: source.extras),
          play: false,
        );
        if (_currentUri == source.uri) {
          await player.play();
        }
      } else {
        // player.open()  →  mpv command `loadfile`
        await player.open(
          mpv.Media(source.uri, extras: source.extras),
          play: autoPlay,
        );
      }
    } catch (e, st) {
      if (_currentUri == source.uri) {
        _currentUri = prevUri;
      }
      AppLogger.instance.warn(
        'MpvAudioEngine',
        'Failed opening source ${source.uri}',
        e,
        st,
      );
      rethrow;
    }
  }

  @override
  Future<void> play() async {
    // player.play()  →  sets mpv property `pause=no`
    await _player!.play();
  }

  @override
  Future<void> pause() async {
    // player.pause()  →  sets mpv property `pause=yes`
    await _player!.pause();
  }

  @override
  Future<void> stop() async {
    _preloadGen++;
    _currentUri = null;
    _currentStreamInfo = null;
    _currentPosition = Duration.zero;
    _currentDuration = Duration.zero;
    _lastMpvPlaylistIndex = 0;
    _preloadedUri = null;
    _streamInfoCtrl.add(null);
    // player.stop()  →  mpv command `stop`
    await _player!.stop();
  }

  Future<T> _runNative<T>(String action, Future<T> Function() op) async {
    try {
      return await op();
    } catch (e, st) {
      AppLogger.instance.warn('MpvAudioEngine', 'Failed $action', e, st);
      rethrow;
    }
  }

  @override
  Future<void> seek(Duration position) async {
    final p = _player;
    if (p == null || _currentUri == null) {
      AppLogger.instance.debug(
        'MpvAudioEngine',
        'Ignoring seek($position): no track loaded',
      );
      return;
    }
    // player.seek()  →  mpv command `seek <seconds> absolute`
    await _runNative('seeking to $position', () async {
      await p.seek(position);
      _currentPosition = position;
    });
  }

  @override
  double get currentFadeGain => _fadeGain;

  @override
  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    final prevIgnore = _ignoreMpvVolumeUpdates;
    _ignoreMpvVolumeUpdates = true;
    try {
      // player.setVolume()  →  mpv property `volume` (0–100 scale)
      await _player!.setVolume((clamped * _fadeGain).clamp(0.0, 1.0) * 100.0);
      _volume = clamped;
      if (!_volumeCtrl.isClosed) _volumeCtrl.add(_volume);
    } catch (e, st) {
      _ignoreMpvVolumeUpdates = prevIgnore;
      AppLogger.instance.warn('MpvAudioEngine', 'Failed setting volume to $clamped', e, st);
      rethrow;
    }
  }

  @override
  Future<void> setFadeGain(double gain) async {
    final clamped = gain.clamp(0.0, 1.0);
    final p = _player;
    if (p == null) {
      _fadeGain = clamped;
      return;
    }
    final prevIgnore = _ignoreMpvVolumeUpdates;
    _ignoreMpvVolumeUpdates = true;
    try {
      await p.setVolume((_volume * clamped).clamp(0.0, 1.0) * 100.0);
      _fadeGain = clamped;
    } catch (e, st) {
      _ignoreMpvVolumeUpdates = prevIgnore;
      AppLogger.instance.warn('MpvAudioEngine', 'Failed setting fade gain to $clamped', e, st);
      rethrow;
    }
  }

  @override
  Future<void> setMuted(bool muted) =>
      // player.setMute()  →  mpv property `mute`
      _runNative('setting muted=$muted', () => _player!.setMute(muted));

  @override
  Future<void> setSpeed(double speed) =>
      // player.setRate()  →  mpv property `speed`
      _runNative('setting speed=$speed', () => _player!.setRate(speed));

  // ── Gapless ─────────────────────────────────────────────────────────

  @override
  Future<void> preloadNext(AudioSource? next) {
    final gen = ++_preloadGen;
    final prev = _activePreload;
    final run = prev == null
        ? _runPreloadNext(next, gen)
        : prev.catchError((Object e, StackTrace st) {
            AppLogger.instance.warn(
              'MpvAudioEngine',
              'Previous preload failed in serialization chain',
              e,
              st,
            );
          }).then((_) => _runPreloadNext(next, gen));
    late final Future<void> tracked;
    tracked = run.whenComplete(() {
      if (identical(_activePreload, tracked)) {
        _activePreload = null;
      }
    });
    _activePreload = tracked;
    return tracked;
  }

  Future<void> _runPreloadNext(AudioSource? next, int gen) async {
    if (gen != _preloadGen) return;
    final p = _player;
    if (p == null || _currentUri == null) return;

    try {
      if (next == null) {
        if (_preloadedUri != null) {
          await p.remove(_lastMpvPlaylistIndex + 1);
          _preloadedUri = null;
        }
        if (gen != _preloadGen) return;
        // Disable prefetch  →  mpv property `prefetch-playlist=no`
        await p.setPrefetchPlaylist(false);
        return;
      }

      // Already queued right after the current entry: nothing to do.
      if (_preloadedUri == next.uri) return;

      // We track the position of mpv's current entry ourselves
      // ([_lastMpvPlaylistIndex]) and whether a "next" entry already exists
      // ([_preloadedUri]). Reading `player.state.playlist` here could return
      // a stale list right after open().
      if (_preloadedUri != null) {
        // Replace the existing "next" entry.
        await p.replace(_lastMpvPlaylistIndex + 1, mpv.Media(next.uri));
      } else {
        // Append the "next" entry.
        await p.add(mpv.Media(next.uri));
      }
      _preloadedUri = next.uri;

      if (gen != _preloadGen) return;
      // Enable prefetch  →  mpv property `prefetch-playlist=yes`
      await p.setPrefetchPlaylist(true);
    } catch (e, st) {
      // The real state of mpv's playlist is unknown now; forget our mirror
      // and report a non-fatal error instead of losing it silently.
      AppLogger.instance.warn(
        'MpvAudioEngine',
        'Failed preloading next track',
        e,
        st,
      );
      _preloadedUri = null;
      if (!_errorCtrl.isClosed) {
        _errorCtrl.add(AudioError(
          code: AudioErrorCode.engineFailure,
          message: 'Could not preload the next track: $e',
          isFatal: false,
        ));
      }
    }
  }

  // ── State streams ───────────────────────────────────────────────────

  @override
  Stream<PlaybackState> get playbackStateStream => _playbackStateCtrl.stream;

  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;

  @override
  Stream<Duration> get durationStream => _durationCtrl.stream;

  @override
  Duration get currentDuration => _currentDuration;

  @override
  Duration get currentPosition => _currentPosition;

  @override
  Stream<double> get volumeStream => _volumeCtrl.stream;

  @override
  double get currentVolume => _volume;

  @override
  Stream<AudioError> get errorStream => _errorCtrl.stream;

  // ── Output devices ──────────────────────────────────────────────────

  @override
  Stream<List<AudioDevice>> get devicesStream async* {
    yield devices;
    yield* _devicesCtrl.stream;
  }

  @override
  Stream<AudioDevice> get deviceLossStream => _deviceLossCtrl.stream;

  void _updateDevices(List<AudioDevice> next) {
    final prevCurrent = _currentDevice;
    _cachedDevices = next.isNotEmpty ? next : const [AudioDevice.auto];
    _devicesCtrl.add(_cachedDevices);

    if (_selectedDeviceId == AudioDevice.auto.id) {
      return;
    }
    final match =
        _cachedDevices.where((d) => d.id == _selectedDeviceId).firstOrNull;
    final isPresent = match != null;
    if (_wasSelectedDevicePresent && !isPresent) {
      final lost = prevCurrent.id == _selectedDeviceId
          ? prevCurrent
          : AudioDevice(id: _selectedDeviceId, name: _selectedDeviceId);
      _deviceLossCtrl.add(lost);
    } else if (!_wasSelectedDevicePresent && isPresent) {
      // Device reconnected: re-bind silently so the next Play uses it,
      // without ever auto-resuming playback.
      _currentDevice = match;
      final p = _player;
      if (p != null) {
        unawaited(
          p
              .setAudioDevice(
                  mpv.Device(name: match.id, description: match.name))
              .catchError((Object e, StackTrace st) {
            AppLogger.instance.warn(
              'MpvAudioEngine',
              'Failed restoring reconnected audio device',
              e,
              st,
            );
          }),
        );
      }
    }
    _wasSelectedDevicePresent = isPresent;
  }

  @override
  List<AudioDevice> get devices => List<AudioDevice>.unmodifiable(_cachedDevices);

  @override
  Future<void> refreshDevices() async {
    final p = _player;
    if (p == null) return;

    try {
      final raw = await p.getRawPropertyNode('audio-device-list');
      if (raw is List) {
        final list = raw.map((entry) {
          final m = entry is Map ? entry : const <String, dynamic>{};
          final id = m['name'] as String? ?? 'auto';
          final desc = m['description'] as String? ?? '';
          return AudioDevice(id: id, name: desc.isNotEmpty ? desc : id);
        }).toList();
        if (list.isNotEmpty) {
          _updateDevices(list);
          return;
        }
      }
    } catch (e, st) {
      // Fall back to state.audioDevices if raw node query fails
      AppLogger.instance.warn(
        'MpvAudioEngine',
        'audio-device-list query failed, using player state fallback',
        e,
        st,
      );
    }

    final stateDevices = p.state.audioDevices;
    final mapped = stateDevices
        .map((d) => AudioDevice(
              id: d.name,
              name: d.description.isNotEmpty ? d.description : d.name,
            ))
        .toList();
    _updateDevices(mapped);
  }

  @override
  AudioDevice get currentDevice => _currentDevice;

  @override
  Future<void> selectDevice(String id) async {
    final match = _cachedDevices.where((d) => d.id == id).firstOrNull;
    await _runNative('selecting audio device $id', () async {
      // player.setAudioDevice()  →  mpv property `audio-device`
      await _player!.setAudioDevice(mpv.Device(name: id, description: ''));
      _selectedDeviceId = id;
      _wasSelectedDevicePresent = id == AudioDevice.auto.id || match != null;
      _currentDevice = match ?? AudioDevice(id: id, name: id);
    });
  }

  @override
  Future<void> setExclusiveMode(bool enabled) =>
      _runNative('setting exclusiveMode=$enabled', () async {
        // player.setAudioExclusive()  →  mpv property `audio-exclusive`
        await _player!.setAudioExclusive(enabled);
        _exclusiveMode = enabled;
      });

  @override
  bool get isExclusiveMode => _exclusiveMode;

  // ── DSP: Equalizer ──────────────────────────────────────────────────

  @override
  Future<void> setEqEnabled(bool enabled) =>
      _runNative('setting eqEnabled=$enabled', () async {
        await _applyEq(enabled: enabled, gains: _eqGains, preamp: _preamp);
        _eqEnabled = enabled;
      });

  @override
  bool get isEqEnabled => _eqEnabled;

  @override
  Future<void> setEqGains(List<double> gains) async {
    if (gains.length != 10) {
      throw ArgumentError('Expected exactly 10 EQ gains, got ${gains.length}');
    }
    final clamped = gains.map((g) => g.clamp(-12.0, 12.0)).toList();
    if (_eqEnabled) {
      await _runNative(
        'setting EQ gains',
        () => _applyEq(enabled: true, gains: clamped, preamp: _preamp),
      );
    }
    _eqGains = clamped;
  }

  @override
  List<double> get eqGains => List<double>.unmodifiable(_eqGains);

  @override
  Future<void> setPreamp(double preampDb) async {
    final clamped = preampDb.clamp(-12.0, 12.0);
    if (_eqEnabled) {
      await _runNative(
        'setting EQ preamp=$clamped',
        () => _applyEq(enabled: true, gains: _eqGains, preamp: clamped),
      );
    }
    _preamp = clamped;
  }

  @override
  double get preamp => _preamp;

  /// Builds a chain of 10 [mpv.EqualizerEffect] instances (one per band)
  /// plus an optional volume-gain for the preamp, and applies them
  /// atomically via [mpv.Player.setAudioEffects].
  ///
  /// Auto-protection against digital clipping:
  /// When positive band gains are used, reduces the preamp automatically so that
  /// the peak sum (preamp + maxPositiveGain) does not exceed 0.0 dBFS, avoiding
  /// digital distortion. When the EQ is disabled, volume gain is reset to 0.0 dB.
  Future<void> _applyEq({
    required bool enabled,
    required List<double> gains,
    required double preamp,
  }) async {
    if (!enabled) {
      // Remove all audio effects and reset preamp volume gain to 0
      await _player!.setAudioEffects([]);
      await _player!.setVolumeGain(0.0);
      return;
    }

    final effects = <mpv.AudioEffect>[];

    // Auto-protection against clipping:
    // If positive band gains are present, lower the preamp so (effectivePreamp + maxPositiveGain) <= 0.0 dB.
    final maxPositiveGain = gains.fold(0.0, (max, g) => g > max ? g : max);
    final double effectivePreamp;
    if (maxPositiveGain > 0.0 && (preamp + maxPositiveGain > 0.0)) {
      effectivePreamp = -maxPositiveGain;
    } else {
      effectivePreamp = preamp;
    }

    await _player!.setVolumeGain(effectivePreamp);

    // 10-band EQ: each band is a separate EqualizerEffect instance.
    for (var i = 0; i < 10; i++) {
      effects.add(mpv.EqualizerEffect(
        frequency: AudioEngine.eqFrequencies[i].toDouble(),
        gain: gains[i],
        width: 1.0, // ~1 octave Q factor
      ));
    }

    await _player!.setAudioEffects(effects);
  }

  // ── DSP: ReplayGain ─────────────────────────────────────────────────

  mpv.ReplayGain _toMpvReplayGain(ReplayGainMode mode) => switch (mode) {
        ReplayGainMode.off => mpv.ReplayGain.no,
        ReplayGainMode.track => mpv.ReplayGain.track,
        ReplayGainMode.album => mpv.ReplayGain.album,
      };

  @override
  Future<void> setReplayGainMode(ReplayGainMode mode) =>
      _runNative('setting ReplayGain mode=$mode', () async {
        await _player!.setReplayGain(mpv.ReplayGainSettings(
          mode: _toMpvReplayGain(mode),
          preamp: _replayGainPreamp,
        ));
        _replayGainMode = mode;
      });

  @override
  ReplayGainMode get replayGainMode => _replayGainMode;

  @override
  Future<void> setReplayGainPreamp(double preampDb) async {
    final clamped = preampDb.clamp(-24.0, 24.0);
    if (_replayGainMode != ReplayGainMode.off) {
      await _runNative(
        'setting ReplayGain preamp=$clamped',
        () => _player!.setReplayGain(mpv.ReplayGainSettings(
          mode: _toMpvReplayGain(_replayGainMode),
          preamp: clamped,
        )),
      );
    }
    _replayGainPreamp = clamped;
  }

  @override
  double get replayGainPreamp => _replayGainPreamp;

  // ── Stream info ─────────────────────────────────────────────────────

  @override
  AudioStreamInfo? get currentStreamInfo => _currentStreamInfo;

  @override
  Stream<AudioStreamInfo?> get streamInfoStream => _streamInfoCtrl.stream;
}
