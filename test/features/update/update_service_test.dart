import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/features/integration/app_shutdown.dart';
import 'package:aestheticy/features/update/app_version.dart';
import 'package:aestheticy/features/update/update_config.dart';
import 'package:aestheticy/features/update/update_install_launcher.dart';
import 'package:aestheticy/features/update/update_service.dart';
import 'package:aestheticy/features/update/update_transport.dart';
import 'package:aestheticy/features/update/update_verifier.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _FakeTransport implements UpdateTransport {
  final List<Uri> getBytesCalls = [];
  final List<Uri> downloadCalls = [];

  Future<Uint8List> Function(Uri uri, int maxBytes)? onGetBytes;
  Future<void> Function(
    Uri uri,
    File dest,
    int maxBytes,
    int? expectedBytes,
    void Function(int received, int? total)? onProgress,
    UpdateCancelToken? cancel,
  )? onDownload;

  @override
  Future<Uint8List> getBytes(
    Uri uri, {
    required int maxBytes,
    Duration? timeout,
  }) async {
    getBytesCalls.add(uri);
    final handler = onGetBytes;
    if (handler == null) {
      throw const UpdateTransportException(
        UpdateTransportErrorCode.network,
        'No getBytes handler configured',
      );
    }
    return handler(uri, maxBytes);
  }

  @override
  Future<void> download(
    Uri uri,
    File dest, {
    required int maxBytes,
    int? expectedBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    UpdateCancelToken? cancel,
  }) async {
    downloadCalls.add(uri);
    final handler = onDownload;
    if (handler == null) {
      throw const UpdateTransportException(
        UpdateTransportErrorCode.network,
        'No download handler configured',
      );
    }
    await handler(uri, dest, maxBytes, expectedBytes, onProgress, cancel);
  }
}

class _RecordingInstallLauncher implements UpdateInstallLauncher {
  final List<String> orderLog;
  final List<(File, List<String>)> calls = [];
  Object? throwError;

  _RecordingInstallLauncher(this.orderLog);

  @override
  Future<void> launchDetached(File installerFile, List<String> arguments) async {
    orderLog.add('launch');
    calls.add((installerFile, List<String>.unmodifiable(arguments)));
    if (throwError != null) {
      throw throwError!;
    }
  }
}

class _RecordingShutdownCoordinator extends AppShutdownCoordinator {
  final List<String> orderLog;
  int shutdownCalls = 0;

  _RecordingShutdownCoordinator(this.orderLog);

  @override
  Future<void> shutdown() async {
    shutdownCalls++;
    orderLog.add('shutdown');
    await super.shutdown();
  }
}

void main() {
  group('UpdateService', () {
    late Directory tempRoot;
    late Directory settingsDir;
    late Directory updatesDir;
    late Directory exeDir;
    late SettingsStore settingsStore;
    late UpdateVerifier verifier;
    late GeneratedUpdateKeyPair keyPair;
    late UpdateConfig configuredConfig;
    late DateTime fakeNow;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('aestheticy_upd_svc_');
      settingsDir = Directory(p.join(tempRoot.path, 'settings'))..createSync();
      updatesDir = Directory(p.join(tempRoot.path, 'updates'))..createSync();
      exeDir = Directory(p.join(tempRoot.path, 'app_bin'))..createSync();
      File(p.join(exeDir.path, 'aestheticy.exe')).writeAsBytesSync([1, 2, 3]);
      File(p.join(exeDir.path, 'unins000.exe')).writeAsBytesSync([4, 5, 6]);

      settingsStore = SettingsStore(directory: settingsDir);
      await settingsStore.init();

      verifier = UpdateVerifier();
      keyPair = await verifier.generateKeyPair();
      configuredConfig = UpdateConfig(
        owner: 'mido-test',
        publicKeyBase64: keyPair.publicKeyBase64,
      );
      fakeNow = DateTime.utc(2026, 12, 20, 12, 0, 0);
    });

    tearDown(() async {
      settingsStore.dispose();
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    Future<(Uint8List manifestBytes, Uint8List sigBytes, Uint8List installerBytes)>
        buildSignedRelease({
      String version = '0.9.1',
      int build = 2,
      int schema = 1,
      Uint8List? installerPayload,
    }) async {
      final payload = installerPayload ??
          Uint8List.fromList(List<int>.generate(256, (i) => i));
      final hash = sha256.convert(payload).toString().toLowerCase();
      final map = <String, Object?>{
        'schema': schema,
        'version': version,
        'build': build,
        'releasedAt': '2026-12-20T10:00:00Z',
        'notes': 'Release notes for $version',
        'pageUrl':
            'https://github.com/mido-test/aestheticy-releases/releases/tag/v$version',
        'installer': {
          'url':
              'https://github.com/mido-test/aestheticy-releases/releases/download/v$version/Aestheticy-Setup-$version.exe',
          'sha256': hash,
          'size': payload.length,
        },
      };
      final manifestBytes = Uint8List.fromList(utf8.encode(jsonEncode(map)));
      final sigBase64 = await verifier.signRawBytes(
        manifestBytes: manifestBytes,
        privateSeedBase64: keyPair.privateSeedBase64,
      );
      return (manifestBytes, Uint8List.fromList(utf8.encode(sigBase64)), payload);
    }

    UpdateService createService({
      UpdateConfig? config,
      _FakeTransport? transport,
      AppVersion currentVersion = const AppVersion(major: 0, minor: 9, patch: 0, build: 1),
      bool installed = true,
      List<String>? orderLog,
      _RecordingInstallLauncher? launcher,
      _RecordingShutdownCoordinator? shutdown,
      FakeUrlOpener? urlOpener,
      UpdateExitCallback? exitProcess,
      Duration autoCheckDelay = Duration.zero,
    }) {
      final log = orderLog ?? <String>[];
      final uninstaller = File(p.join(exeDir.path, 'unins000.exe'));
      if (installed && !uninstaller.existsSync()) {
        uninstaller.writeAsBytesSync([4, 5, 6]);
      } else if (!installed && uninstaller.existsSync()) {
        uninstaller.deleteSync();
      }
      return UpdateService(
        config: config ?? configuredConfig,
        settingsStore: settingsStore,
        versionProvider: StaticAppVersionProvider(currentVersion),
        transport: transport ?? _FakeTransport(),
        verifier: verifier,
        shutdownCoordinator: shutdown ?? _RecordingShutdownCoordinator(log),
        installLauncher: launcher ?? _RecordingInstallLauncher(log),
        urlOpener: urlOpener ?? FakeUrlOpener(),
        clock: () => fakeNow,
        executablePathResolver: () => p.join(exeDir.path, 'aestheticy.exe'),
        updatesDirProvider: () async => updatesDir,
        autoCheckDelay: autoCheckDelay,
        delay: (_) async {},
        exitProcess: exitProcess ?? (code) => log.add('exit:$code'),
      );
    }

    test('NotConfigured stays disabled and performs zero transport calls', () async {
      final transport = _FakeTransport();
      final service = createService(
        config: const UpdateConfig(
       owner: 'REPLACE_ME',
       publicKeyBase64: 'REPLACE_ME',
     ),
        transport: transport,
      );
      addTearDown(service.dispose);

      expect(service.state, isA<UpdateStateNotConfigured>());
      await service.maybeAutoCheck();
      await service.checkNow();
      await service.downloadAndVerify();
      expect(await service.installAndRestart(), isFalse);

      expect(service.state, isA<UpdateStateNotConfigured>());
      expect(transport.getBytesCalls, isEmpty);
      expect(transport.downloadCalls, isEmpty);
    });

    test('manual check transitions Idle -> Checking -> UpToDate and Available', () async {
      final (manifestSame, sigSame, _) =
          await buildSignedRelease(version: '0.9.0', build: 1);
      final (manifestNew, sigNew, _) =
          await buildSignedRelease(version: '0.9.1', build: 2);

      var serveNew = false;
      final transport = _FakeTransport()
        ..onGetBytes = (uri, _) async {
          if (uri.path.endsWith('latest.json')) {
            return serveNew ? manifestNew : manifestSame;
          }
          return serveNew ? sigNew : sigSame;
        };

      final service = createService(transport: transport);
      addTearDown(service.dispose);

      final states = <Type>[];
      service.addListener(() => states.add(service.state.runtimeType));

      await service.checkNow();
      expect(service.state, isA<UpdateStateUpToDate>());
      expect(states, [UpdateStateChecking, UpdateStateUpToDate]);

      serveNew = true;
      await service.checkNow();
      expect(service.state, isA<UpdateStateAvailable>());
      final available = service.state as UpdateStateAvailable;
      expect(available.manifest.version, '0.9.1');
      expect(available.fromAutoCheck, isFalse);
      expect(service.shouldShowUpdateNotice, isFalse);
    });

    test('24 h auto-check throttle with fake clock and leftover updates cleanup', () async {
      // Seed leftover file inside updatesDir and a sibling outside updatesDir.
      final leftover = File(p.join(updatesDir.path, 'old-setup.exe'))
        ..writeAsBytesSync([9, 9, 9]);
      final outsideFile = File(p.join(tempRoot.path, 'do_not_touch.txt'))
        ..writeAsStringSync('safe');

      final (manifestBytes, sigBytes, _) = await buildSignedRelease();
      final transport = _FakeTransport()
        ..onGetBytes = (uri, _) async =>
            uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;

      // First run -> performs check & cleans leftover file inside updatesDir.
      final service1 = createService(transport: transport);
      await service1.maybeAutoCheck();
      expect(leftover.existsSync(), isFalse);
      expect(outsideFile.existsSync(), isTrue);
      expect(transport.getBytesCalls, hasLength(2));
      expect(service1.state, isA<UpdateStateAvailable>());
      expect(service1.shouldShowUpdateNotice, isTrue);
      expect(
        settingsStore.settings.updateLastCheckMs,
        fakeNow.millisecondsSinceEpoch,
      );
      service1.dispose();

      // 23h 59m later -> throttled (zero new network calls).
      fakeNow = fakeNow.add(const Duration(hours: 23, minutes: 59));
      final service2 = createService(transport: transport);
      await service2.maybeAutoCheck();
      expect(transport.getBytesCalls, hasLength(2));
      expect(service2.state, isA<UpdateStateIdle>());
      service2.dispose();

      // 24h 01m after initial check -> runs again.
      fakeNow = fakeNow.add(const Duration(minutes: 2));
      final service3 = createService(transport: transport);
      await service3.maybeAutoCheck();
      expect(transport.getBytesCalls, hasLength(4));
      expect(service3.state, isA<UpdateStateAvailable>());
      service3.dispose();
    });

    test('skipped version is suppressed from auto-check while newer version is announced', () async {
      final (m1, s1, _) = await buildSignedRelease(version: '0.9.1', build: 2);
      final (m2, s2, _) = await buildSignedRelease(version: '0.9.2', build: 1);

      var serveV2 = false;
      final transport = _FakeTransport()
        ..onGetBytes = (uri, _) async {
          if (uri.path.endsWith('latest.json')) {
            return serveV2 ? m2 : m1;
          }
          return serveV2 ? s2 : s1;
        };

      final service1 = createService(transport: transport);
      await service1.maybeAutoCheck();
      expect(service1.state, isA<UpdateStateAvailable>());
      service1.skipVersion('0.9.1+2');
      expect(service1.state, isA<UpdateStateIdle>());
      expect(settingsStore.settings.updateSkippedVersion, '0.9.1+2');
      service1.dispose();

      // Next day: 0.9.1+2 is still latest -> NOT announced.
      fakeNow = fakeNow.add(const Duration(hours: 25));
      final service2 = createService(transport: transport);
      await service2.maybeAutoCheck();
      expect(service2.state, isA<UpdateStateIdle>());
      expect(service2.shouldShowUpdateNotice, isFalse);
      service2.dispose();

      // Next day: 0.9.2+1 released -> IS announced.
      serveV2 = true;
      fakeNow = fakeNow.add(const Duration(hours: 25));
      final service3 = createService(transport: transport);
      await service3.maybeAutoCheck();
      expect(service3.state, isA<UpdateStateAvailable>());
      expect(service3.shouldShowUpdateNotice, isTrue);
      expect((service3.state as UpdateStateAvailable).manifest.version, '0.9.2');
      service3.dispose();
    });

    test('portable build shows Available, refuses install, and opens release page', () async {
      final (manifestBytes, sigBytes, _) = await buildSignedRelease();
      final transport = _FakeTransport()
        ..onGetBytes = (uri, _) async =>
            uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
      final urlOpener = FakeUrlOpener();

      final service = createService(
        transport: transport,
        installed: false,
        urlOpener: urlOpener,
      );
      addTearDown(service.dispose);

      expect(service.isInstalledBuild, isFalse);
      await service.checkNow();
      expect(service.state, isA<UpdateStateAvailable>());

      // Open download page works.
      expect(await service.openDownloadPage(), isTrue);
      expect(urlOpener.openedUris, hasLength(1));
      expect(
        urlOpener.openedUris.first.toString(),
        'https://github.com/mido-test/aestheticy-releases/releases/tag/v0.9.1',
      );

      // In-app download is refused on portable builds.
      await service.downloadAndVerify();
      expect(service.state, isA<UpdateStateError>());
      expect(
        (service.state as UpdateStateError).code,
        UpdateErrorCode.notInstalledBuild,
      );
      expect(transport.downloadCalls, isEmpty);
    });

    test('tampered download fails hash check, transitions to Error, and removes file', () async {
      final (manifestBytes, sigBytes, validPayload) = await buildSignedRelease();
      final tampered = Uint8List.fromList(validPayload)..[0] ^= 0xFF;

      final transport = _FakeTransport();
      transport.onGetBytes = (uri, _) async =>
          uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
      transport.onDownload = (uri, dest, maxBytes, expectedBytes, onProgress, cancel) async {
        await dest.writeAsBytes(tampered);
        onProgress?.call(tampered.length, tampered.length);
      };

      final service = createService(transport: transport);
      addTearDown(service.dispose);

      await service.checkNow();
      await service.downloadAndVerify();

      expect(service.state, isA<UpdateStateError>());
      expect(
        (service.state as UpdateStateError).code,
        UpdateErrorCode.hashMismatch,
      );
      expect(updatesDir.listSync(), isEmpty);
    });

    test('installAndRestart runs shutdown -> launch (exact args) -> exit(0) in strict order', () async {
      final (manifestBytes, sigBytes, validPayload) = await buildSignedRelease();
      final orderLog = <String>[];
      final shutdown = _RecordingShutdownCoordinator(orderLog);
      final launcher = _RecordingInstallLauncher(orderLog);

      final transport = _FakeTransport();
      transport.onGetBytes = (uri, _) async =>
          uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
      transport.onDownload = (uri, dest, maxBytes, expectedBytes, onProgress, cancel) async {
        await dest.writeAsBytes(validPayload);
        onProgress?.call(validPayload.length, validPayload.length);
      };

      final service = createService(
        transport: transport,
        orderLog: orderLog,
        shutdown: shutdown,
        launcher: launcher,
      );
      addTearDown(service.dispose);

      await service.checkNow();
      await service.downloadAndVerify();
      expect(service.state, isA<UpdateStateReadyToInstall>());

      final ok = await service.installAndRestart();
      expect(ok, isTrue);
      expect(orderLog, equals(['shutdown', 'launch', 'exit:0']));
      expect(shutdown.shutdownCalls, 1);
      expect(launcher.calls, hasLength(1));
      expect(
        launcher.calls.single.$2,
        equals([
          '/SILENT',
          '/SUPPRESSMSGBOXES',
          '/NORESTART',
          '/CLOSEAPPLICATIONS',
          '/RELAUNCH=1',
        ]),
      );
    });

    test('re-verification before launch aborts if file was tampered after download', () async {
      final (manifestBytes, sigBytes, validPayload) = await buildSignedRelease();
      final orderLog = <String>[];
      final shutdown = _RecordingShutdownCoordinator(orderLog);
      final launcher = _RecordingInstallLauncher(orderLog);

      final transport = _FakeTransport();
      transport.onGetBytes = (uri, _) async =>
          uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
      transport.onDownload = (uri, dest, maxBytes, expectedBytes, onProgress, cancel) async {
        await dest.writeAsBytes(validPayload);
      };

      final service = createService(
        transport: transport,
        orderLog: orderLog,
        shutdown: shutdown,
        launcher: launcher,
      );
      addTearDown(service.dispose);

      await service.checkNow();
      await service.downloadAndVerify();
      final ready = service.state as UpdateStateReadyToInstall;

      // Tamper with the downloaded file on disk after ReadyToInstall.
      final modified = Uint8List.fromList(validPayload)..[10] ^= 0xAA;
      await ready.installerFile.writeAsBytes(modified);

      expect(await service.installAndRestart(), isFalse);
      expect(orderLog, isEmpty);
      expect(ready.installerFile.existsSync(), isFalse);
      expect(service.state, isA<UpdateStateError>());
      expect(
        (service.state as UpdateStateError).code,
        UpdateErrorCode.hashMismatch,
      );
    });

    test('launch failure after shutdown surfaces fatalRestartRequired error and does NOT exit', () async {
      final (manifestBytes, sigBytes, validPayload) = await buildSignedRelease();
      final orderLog = <String>[];
      final shutdown = _RecordingShutdownCoordinator(orderLog);
      final launcher = _RecordingInstallLauncher(orderLog)
        ..throwError = const ProcessException('setup.exe', [], 'Access denied');

      final transport = _FakeTransport();
      transport.onGetBytes = (uri, _) async =>
          uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
      transport.onDownload = (uri, dest, maxBytes, expectedBytes, onProgress, cancel) async {
        await dest.writeAsBytes(validPayload);
      };

      final service = createService(
        transport: transport,
        orderLog: orderLog,
        shutdown: shutdown,
        launcher: launcher,
      );
      addTearDown(service.dispose);

      await service.checkNow();
      await service.downloadAndVerify();

      expect(await service.installAndRestart(), isFalse);
      expect(orderLog, equals(['shutdown', 'launch']));
      expect(service.state, isA<UpdateStateError>());
      final err = service.state as UpdateStateError;
      expect(err.code, UpdateErrorCode.installLaunchFailed);
      expect(err.fatalRestartRequired, isTrue);
    });

    test('cancelDownload mid-download returns cleanly to Available', () async {
      final (manifestBytes, sigBytes, _) = await buildSignedRelease();
      final started = Completer<void>();

      final transport = _FakeTransport();
      transport.onGetBytes = (uri, _) async =>
          uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
      transport.onDownload = (uri, dest, maxBytes, expectedBytes, onProgress, cancel) async {
        onProgress?.call(32, 256);
        started.complete();
        final cancelled = Completer<void>();
        cancel?.addListener(() {
          if (!cancelled.isCompleted) cancelled.complete();
        });
        await cancelled.future;
        throw const UpdateTransportException(
          UpdateTransportErrorCode.cancelled,
          'Cancelled',
        );
      };

      final service = createService(transport: transport);
      addTearDown(service.dispose);

      await service.checkNow();
      final dlFuture = service.downloadAndVerify();
      await started.future;
      expect(service.state, isA<UpdateStateDownloading>());

      service.cancelDownload();
      await dlFuture;
      expect(service.state, isA<UpdateStateAvailable>());
      expect(updatesDir.listSync(), isEmpty);
    });

    test('auto-check network error is silent in UI while manual check surfaces error', () async {
      final transport = _FakeTransport()
        ..onGetBytes = (_, _) async => throw const UpdateTransportException(
              UpdateTransportErrorCode.network,
              'Offline',
            );

      final service = createService(transport: transport);
      addTearDown(service.dispose);

      await service.maybeAutoCheck();
      expect(service.state, isA<UpdateStateIdle>());

      await service.checkNow();
      expect(service.state, isA<UpdateStateError>());
      expect(
        (service.state as UpdateStateError).code,
        UpdateErrorCode.networkError,
      );
    });

    test('auto-check respects updateAutoCheckEnabled=false', () async {
      settingsStore.update((s) => s.copyWith(updateAutoCheckEnabled: false));
      final transport = _FakeTransport();
      final service = createService(transport: transport);
      addTearDown(service.dispose);

      await service.maybeAutoCheck();
      expect(transport.getBytesCalls, isEmpty);
      expect(service.state, isA<UpdateStateIdle>());
    });
  });
}
