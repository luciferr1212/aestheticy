import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/audio_quality_classifier.dart';

void main() {
  group('AudioQualityClassifier', () {
    test('classifies every supported lossless codec at standard rates as lossless', () {
      const losslessCodecs = [
        'flac',
        'alac',
        'wavpack',
        'wv',
        'ape',
        'tta',
        'wav',
        'pcm',
        'pcm_s16le',
        'pcm_s24be',
        'aiff',
        'lpcm',
        ' FLAC ',
      ];
      for (final codec in losslessCodecs) {
        expect(
          AudioQualityClassifier.classify(
            codec: codec,
            sampleRate: 44100,
            bitDepth: 16,
          ),
          AudioQualityTier.lossless,
          reason: 'Expected lossless for $codec 44.1kHz/16-bit',
        );
      }
    });

    test('applies Hi-Res boundary rules accurately', () {
      // sampleRate >= 88200 qualifies regardless of bitDepth
      expect(
        AudioQualityClassifier.classify(
          codec: 'flac',
          sampleRate: 88200,
          bitDepth: 16,
        ),
        AudioQualityTier.hiRes,
      );
      expect(
        AudioQualityClassifier.classify(
          codec: 'flac',
          sampleRate: 96000,
        ),
        AudioQualityTier.hiRes,
      );

      // bitDepth >= 24 AND sampleRate >= 48000 qualifies
      expect(
        AudioQualityClassifier.classify(
          codec: 'alac',
          sampleRate: 48000,
          bitDepth: 24,
        ),
        AudioQualityTier.hiRes,
      );
      expect(
        AudioQualityClassifier.classify(
          codec: 'pcm_s32le',
          sampleRate: 48000,
          bitDepth: 32,
        ),
        AudioQualityTier.hiRes,
      );

      // Just below boundaries stay lossless (not Hi-Res)
      expect(
        AudioQualityClassifier.classify(
          codec: 'flac',
          sampleRate: 48000,
          bitDepth: 16,
        ),
        AudioQualityTier.lossless,
      );
      expect(
        AudioQualityClassifier.classify(
          codec: 'flac',
          sampleRate: 44100,
          bitDepth: 24,
        ),
        AudioQualityTier.lossless,
      );
      expect(
        AudioQualityClassifier.classify(codec: 'flac'),
        AudioQualityTier.lossless,
      );
    });

    test('classifies DSD variants as dsd', () {
      const dsdCodecs = [
        'dsd',
        'dsd_lsbf',
        'dsd_msbf',
        'dsd_lsbf_planar',
        'dsd_msbf_planar',
        'dsf',
        'dff',
        'DSD_LSBF',
      ];
      for (final codec in dsdCodecs) {
        expect(
          AudioQualityClassifier.classify(
            codec: codec,
            sampleRate: 2822400,
            bitDepth: 1,
          ),
          AudioQualityTier.dsd,
          reason: 'Expected dsd for $codec',
        );
      }
    });

    test('never labels lossy codecs even when decoded as 32-bit or high sample rate', () {
      const lossyCodecs = [
        'mp3',
        'aac',
        'mp4a',
        'opus',
        'vorbis',
        'ogg',
        'wma',
        'wmapro',
        'ac3',
        'eac3',
        'dts',
        'adpcm_ima_wav',
        'pcm_alaw',
        'pcm_mulaw',
      ];
      for (final codec in lossyCodecs) {
        expect(
          AudioQualityClassifier.classify(
            codec: codec,
            sampleRate: 96000,
            bitDepth: 32,
            bitrate: 320,
          ),
          AudioQualityTier.none,
          reason: 'Lossy codec $codec must never receive a lossless/hiRes badge',
        );
      }
    });

    test('returns none for unknown, empty, null, or explicitly non-lossless streams', () {
      expect(
        AudioQualityClassifier.classify(
          codec: null,
          sampleRate: 96000,
          bitDepth: 24,
        ),
        AudioQualityTier.none,
      );
      expect(
        AudioQualityClassifier.classify(
          codec: '',
          sampleRate: 96000,
          bitDepth: 24,
        ),
        AudioQualityTier.none,
      );
      expect(
        AudioQualityClassifier.classify(
          codec: 'unknown',
          sampleRate: 96000,
          bitDepth: 24,
        ),
        AudioQualityTier.none,
      );
      expect(
        AudioQualityClassifier.classify(
          codec: 'flac',
          sampleRate: 96000,
          bitDepth: 24,
          isLossless: false,
        ),
        AudioQualityTier.none,
      );
      expect(
        AudioQualityClassifier.classifyStreamInfo(null),
        AudioQualityTier.none,
      );
      expect(
        AudioQualityClassifier.classifyStreamInfo(
          const AudioStreamInfo(
            codec: 'dsd_lsbf_planar',
            sampleRate: 2822400,
            bitDepth: 1,
            isLossless: true,
          ),
        ),
        AudioQualityTier.dsd,
      );
    });
  });
}
