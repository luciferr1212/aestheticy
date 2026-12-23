import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/diagnostics/diagnostic_report.dart';
import 'package:aestheticy/features/update/app_version.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';

void main() {
  group('AppVersion parsing & comparison', () {
    test('parses major.minor.patch+build and major.minor.patch', () {
      final withBuild = AppVersion.parse('0.9.0+1');
      expect(withBuild.major, 0);
      expect(withBuild.minor, 9);
      expect(withBuild.patch, 0);
      expect(withBuild.build, 1);
      expect(withBuild.semanticVersion, '0.9.0');
      expect(withBuild.fullVersion, '0.9.0+1');

      final withoutBuild = AppVersion.parse('0.9.0');
      expect(withoutBuild.major, 0);
      expect(withoutBuild.minor, 9);
      expect(withoutBuild.patch, 0);
      expect(withoutBuild.build, 0);
      expect(withoutBuild.semanticVersion, '0.9.0');
      expect(withoutBuild.fullVersion, '0.9.0');
    });

    test('parses separate version and buildNumber parts', () {
      expect(
        AppVersion.tryParseParts('1.2.3', '45'),
        equals(const AppVersion(major: 1, minor: 2, patch: 3, build: 45)),
      );
      expect(
        AppVersion.tryParseParts('1.2.3', ''),
        equals(const AppVersion(major: 1, minor: 2, patch: 3, build: 0)),
      );
      expect(
        AppVersion.tryParseParts('1.2.3+7', '99'),
        equals(const AppVersion(major: 1, minor: 2, patch: 3, build: 7)),
      );
      expect(AppVersion.tryParseParts('', '1'), isNull);
    });

    test('rejects malformed version strings', () {
      for (final bad in [
        '',
        '   ',
        '1.0',
        '1',
        'v0.9.0',
        '0.9.0-beta.1',
        '0.9.0+',
        '0.9.0+abc',
        '-1.0.0',
        '0.9.0.1',
        '0.9.0+1+2',
      ]) {
        expect(AppVersion.tryParse(bad), isNull, reason: 'Should reject "$bad"');
        expect(() => AppVersion.parse(bad), throwsFormatException);
      }
    });

    test('compares major, minor, patch, then build strictly', () {
      const v090 = AppVersion(major: 0, minor: 9, patch: 0, build: 0);
      const v090b1 = AppVersion(major: 0, minor: 9, patch: 0, build: 1);
      const v090b2 = AppVersion(major: 0, minor: 9, patch: 0, build: 2);
      const v091 = AppVersion(major: 0, minor: 9, patch: 1, build: 0);
      const v0100 = AppVersion(major: 0, minor: 10, patch: 0, build: 0);
      const v100 = AppVersion(major: 1, minor: 0, patch: 0, build: 0);

      expect(v090 < v090b1, isTrue);
      expect(v090b1 < v090b2, isTrue);
      expect(v090b2 < v091, isTrue);
      expect(v091 < v0100, isTrue);
      expect(v0100 < v100, isTrue);

      expect(v090b1 == AppVersion.parse('0.9.0+1'), isTrue);
      expect(v090b1.compareTo(AppVersion.parse('0.9.0+1')), 0);
      expect(v091 > v090b2, isTrue);
      expect(v090b1 <= v090b1, isTrue);
      expect(v090b1 >= v090b1, isTrue);
    });
  });

  group('PackageInfoAppVersionProvider', () {
    test('reads and caches PackageInfo version and buildNumber', () async {
      var calls = 0;
      final provider = PackageInfoAppVersionProvider(
        packageInfoLoader: () async {
          calls++;
          return PackageInfo(
            appName: 'Aestheticy',
            packageName: 'com.aestheticy.aestheticy',
            version: '0.9.2',
            buildNumber: '4',
          );
        },
        fallbackVersion: '0.9.0+1',
      );

      expect(provider.cachedVersion, equals(AppVersion.parse('0.9.0+1')));

      final first = await provider.getCurrentVersion();
      final second = await provider.getCurrentVersion();

      expect(first, equals(AppVersion.parse('0.9.2+4')));
      expect(second, equals(first));
      expect(provider.cachedVersion, equals(first));
      expect(calls, 1);
    });

    test('falls back safely and logs warning when PackageInfo throws', () async {
      final logBuf = StringBuffer();
      final prev = AppLogger.instance;
      AppLogger.instance = AppLogger(customSink: logBuf);
      addTearDown(() => AppLogger.instance = prev);

      final provider = PackageInfoAppVersionProvider(
        packageInfoLoader: () async => throw StateError('No platform channel'),
        fallbackVersion: '0.9.0+1',
      );

      final resolved = await provider.getCurrentVersion();
      expect(resolved, equals(AppVersion.parse('0.9.0+1')));
      expect(logBuf.toString(), contains('Failed reading PackageInfo version'));
    });

    test('diagnostic report default appVersion matches fallback, not hard-coded 1.0.0', () {
      final report = buildDiagnosticReport(
        osVersion: 'Windows 11',
        dartVersion: '3.13.7',
        engineName: 'FakeAudioEngine',
        capabilities: const EngineCapabilities(
          exclusiveMode: false,
          gapless: true,
          equalizer: true,
          replayGain: true,
        ),
        outputDeviceName: 'Default',
        exclusiveMode: false,
        eqEnabled: false,
        replayGainMode: ReplayGainMode.off,
        glassQuality: GlassQuality.off,
        language: 'en',
        textScale: 'normal',
        trackCount: 0,
        albumCount: 0,
        artistCount: 0,
        folderCount: 0,
        schemaVersion: 7,
        playEventsCount: 0,
        logLines: const [],
      );

      expect(report, contains('App Version: $kAppVersionFallback'));
      expect(report, isNot(contains('App Version: 1.0.0')));
    });
  });
}
