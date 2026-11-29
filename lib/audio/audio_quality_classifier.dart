import 'audio_models.dart';

/// Audio quality tier displayed for decoded or tagged stream formats.
enum AudioQualityTier {
  /// Standard lossy, compressed, or unknown audio (no badge shown).
  none,

  /// Bit-exact lossless PCM / lossless compression (e.g. CD-quality FLAC/ALAC/WAV).
  lossless,

  /// High-resolution lossless (`sampleRate >= 88200` or `bitDepth >= 24 && sampleRate >= 48000`).
  hiRes,

  /// Direct Stream Digital (DSD / DSF / DFF).
  dsd,
}

/// Pure-Dart classifier mapping codec, sample rate, and bit depth into an
/// [AudioQualityTier].
abstract final class AudioQualityClassifier {
  static const Set<String> _dsdCodecs = {
    'dsd',
    'dsf',
    'dff',
    'dst',
  };

  static const Set<String> _losslessCodecs = {
    'flac',
    'alac',
    'wavpack',
    'wv',
    'ape',
    'mac',
    'tta',
    'tak',
    'als',
    'mp4als',
    'mlp',
    'truehd',
    'wav',
    'pcm',
    'lpcm',
    'aiff',
  };

  static const Set<String> _lossyCodecs = {
    'mp3',
    'mp2',
    'mp1',
    'aac',
    'mp4a',
    'm4a',
    'opus',
    'vorbis',
    'ogg',
    'wma',
    'wmav1',
    'wmav2',
    'wmapro',
    'ac3',
    'eac3',
    'dts',
    'dca',
    'amr',
    'amr_nb',
    'amr_wb',
    'speex',
    'sbc',
    'g722',
    'g726',
  };

  /// Classifies a stream/track into an [AudioQualityTier].
  ///
  /// Lossy and unknown codecs always yield [AudioQualityTier.none], even when
  /// decoded to 24/32-bit PCM or upsampled.
  static AudioQualityTier classify({
    String? codec,
    int? sampleRate,
    int? bitDepth,
    int? bitrate,
    bool? isLossless,
  }) {
    if (isLossless == false) {
      return AudioQualityTier.none;
    }
    final normalized = codec?.trim().toLowerCase() ?? '';
    if (normalized.isEmpty || normalized == 'unknown' || normalized == 'fake') {
      return AudioQualityTier.none;
    }

    if (_isDsd(normalized)) {
      return AudioQualityTier.dsd;
    }

    if (_isExplicitlyLossy(normalized)) {
      return AudioQualityTier.none;
    }

    if (!_isLosslessCodec(normalized)) {
      return AudioQualityTier.none;
    }

    final sr = sampleRate ?? 0;
    final bd = bitDepth ?? 0;
    if (sr >= 88200 || (bd >= 24 && sr >= 48000)) {
      return AudioQualityTier.hiRes;
    }
    return AudioQualityTier.lossless;
  }

  /// Classifies an [AudioStreamInfo] snapshot, returning [AudioQualityTier.none]
  /// when [info] is `null`.
  static AudioQualityTier classifyStreamInfo(AudioStreamInfo? info) {
    if (info == null) return AudioQualityTier.none;
    return classify(
      codec: info.codec,
      sampleRate: info.sampleRate,
      bitDepth: info.bitDepth,
      bitrate: info.bitrateKbps?.round(),
      isLossless: info.isLossless,
    );
  }

  static bool _isDsd(String c) =>
      _dsdCodecs.contains(c) || c.startsWith('dsd_') || c.startsWith('dsd-');

  static bool _isExplicitlyLossy(String c) {
    if (_lossyCodecs.contains(c)) return true;
    if (c.contains('adpcm') || c.contains('alaw') || c.contains('mulaw')) {
      return true;
    }
    return false;
  }

  static bool _isLosslessCodec(String c) {
    if (_losslessCodecs.contains(c)) return true;
    if (c.startsWith('pcm_')) {
      return !c.contains('adpcm') &&
          !c.contains('alaw') &&
          !c.contains('mulaw');
    }
    return false;
  }
}
