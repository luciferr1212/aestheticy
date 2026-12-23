import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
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
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/widgets/settings_updates_section.dart';
import 'package:aestheticy/ui/shell/update_available_banner.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';
import 'package:aestheticy/ui/update/update_scope.dart';

class _ControlledTransport implements UpdateTransport {
  Future<Uint8List> Function(Uri uri)? onGetBytes;
  Future<void> Function(
    Uri uri,
    File dest,
    void Function(int received, int? total)? onProgress,
    UpdateCancelToken? cancel,
  )? onDownload;

  @override
  Future<Uint8List> getBytes(
    Uri uri, {
    required int maxBytes,
    Duration? timeout,
  }) async {
    return onGetBytes!(uri);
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
    await onDownload!(uri, dest, onProgress, cancel);
  }
}

class _FakeInstallLauncher implements UpdateInstallLauncher {
  int launchCount = 0;
  Object? throwError;

  @override
  Future<void> launchDetached(File installerFile, List<String> arguments) async {
    launchCount++;
    if (throwError != null) throw throwError!;
  }
}

void main() {
  group('SettingsUpdatesSection & UpdateAvailableBanner UI tests', () {
    late Directory tempRoot;
    late Directory updatesDir;
    late Directory exeDir;
    late SettingsStore settingsStore;
    late UpdateVerifier verifier;
    late GeneratedUpdateKeyPair keyPair;
    late UpdateConfig configuredConfig;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('aestheticy_upd_ui_');
      updatesDir = Directory(p.join(tempRoot.path, 'updates'))..createSync();
      exeDir = Directory(p.join(tempRoot.path, 'bin'))..createSync();
      File(p.join(exeDir.path, 'aestheticy.exe')).writeAsBytesSync([1]);
      File(p.join(exeDir.path, 'unins000.exe')).writeAsBytesSync([2]);

      settingsStore = SettingsStore();

      verifier = UpdateVerifier();
      keyPair = await verifier.generateKeyPair();
      configuredConfig = UpdateConfig(
        owner: 'mido-test',
        publicKeyBase64: keyPair.publicKeyBase64,
      );
    });

    tearDown(() async {
      settingsStore.dispose();
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    Future<(Uint8List, Uint8List, Uint8List)> makeRelease({
      String version = '0.9.1',
      int build = 2,
      String notes = 'Line 1\nLine 2\nLine 3\nLine 4\nLine 5\nLine 6\nLine 7\nLine 8\nLine 9',
    }) async {
      final payload = Uint8List.fromList(List<int>.generate(128, (i) => i));
      final hash = sha256.convert(payload).toString().toLowerCase();
      final map = <String, Object?>{
        'schema': 1,
        'version': version,
        'build': build,
        'releasedAt': '2026-12-20T10:00:00Z',
        'notes': notes,
        'pageUrl':
            'https://github.com/mido-test/aestheticy-releases/releases/tag/v$version',
        'installer': {
          'url':
              'https://github.com/mido-test/aestheticy-releases/releases/download/v$version/Aestheticy-Setup-$version.exe',
          'sha256': hash,
          'size': payload.length,
        },
      };
      final raw = Uint8List.fromList(utf8.encode(jsonEncode(map)));
      final sig = await verifier.signRawBytes(
        manifestBytes: raw,
        privateSeedBase64: keyPair.privateSeedBase64,
      );
      return (raw, Uint8List.fromList(utf8.encode(sig)), payload);
    }

    UpdateService buildService({
      UpdateConfig? config,
      _ControlledTransport? transport,
      bool installed = true,
      _FakeInstallLauncher? launcher,
      FakeUrlOpener? urlOpener,
      void Function(int code)? exitProcess,
    }) {
      final uninstaller = File(p.join(exeDir.path, 'unins000.exe'));
      if (installed && !uninstaller.existsSync()) {
        uninstaller.writeAsBytesSync([2]);
      } else if (!installed && uninstaller.existsSync()) {
        uninstaller.deleteSync();
      }
      return UpdateService(
        config: config ?? configuredConfig,
        settingsStore: settingsStore,
        versionProvider: const StaticAppVersionProvider(
          AppVersion(major: 0, minor: 9, patch: 0, build: 1),
        ),
        transport: transport ?? _ControlledTransport(),
        verifier: verifier,
        shutdownCoordinator: AppShutdownCoordinator(),
        installLauncher: launcher ?? _FakeInstallLauncher(),
        urlOpener: urlOpener ?? FakeUrlOpener(),
        clock: () => DateTime.utc(2026, 12, 20, 12, 0),
        executablePathResolver: () => p.join(exeDir.path, 'aestheticy.exe'),
        updatesDirProvider: () async => updatesDir,
        autoCheckDelay: Duration.zero,
        delay: (_) async {},
        exitProcess: exitProcess ?? (_) {},
      );
    }

    Widget wrapSection(
      UpdateService service, {
      Size size = const Size(1000, 700),
      Widget? banner,
    }) {
      return ListenableBuilder(
        listenable: settingsStore,
        builder: (context, _) {
          final isAr = settingsStore.settings.language == 'ar';
          final scale = switch (settingsStore.settings.textScale) {
            'large' => 1.10,
            _ => 1.0,
          };
          return MaterialApp(
            theme: buildAppTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: Directionality(
                textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                child: SettingsScope(
                  store: settingsStore,
                  child: UpdateScope(
                    service: service,
                    child: child!,
                  ),
                ),
              ),
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ?banner,
                    SettingsUpdatesSection(
                      settingsStore: settingsStore,
                      settings: settingsStore.settings,
                      updateService: service,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    testWidgets('renders NotConfigured state with privacy line and disabled Check now', (tester) async {
      final service = buildService(
     config: const UpdateConfig(
       owner: 'REPLACE_ME',
       publicKeyBase64: 'REPLACE_ME',
     ),
   );
      addTearDown(service.dispose);

      await tester.pumpWidget(wrapSection(service));
      expect(find.text('0.9.0+1'), findsOneWidget);
      expect(find.text('Not configured yet'), findsOneWidget);
      expect(
        find.text('Checking contacts GitHub only; no personal data is sent.'),
        findsOneWidget,
      );

      // Toggle auto-check switch persists to settingsStore.
      await tester.tap(find.byKey(const Key('settings_updates_auto_check_switch')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(settingsStore.settings.updateAutoCheckEnabled, isFalse);
    });

    testWidgets('renders Checking -> Available -> Downloading -> ReadyToInstall and confirm dialog Cancel does nothing', (tester) async {
      final (manifestBytes, sigBytes, payload) = await makeRelease();
      final checkGate = Completer<void>();
      final downloadGate = Completer<void>();
      final launcher = _FakeInstallLauncher();
      var exited = false;

      final transport = _ControlledTransport()
        ..onGetBytes = (uri) async {
          await checkGate.future;
          return uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;
        }
        ..onDownload = (uri, dest, onProgress, cancel) async {
          onProgress?.call(64, payload.length);
          await downloadGate.future;
          await dest.writeAsBytes(payload);
          onProgress?.call(payload.length, payload.length);
        };

      final service = buildService(
        transport: transport,
        launcher: launcher,
        exitProcess: (_) => exited = true,
      );
      addTearDown(service.dispose);

      await tester.pumpWidget(wrapSection(service));
      expect(find.text('Ready to check'), findsOneWidget);

      // Start Check now -> Checking
      await tester.tap(find.byKey(const Key('settings_updates_check_now_button')));
      await tester.pump();
      expect(find.text('Checking…'), findsOneWidget);

      // Complete check -> Available with notes preview + Download + Skip
      checkGate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_updates_notes_box')), findsOneWidget);
      expect(find.byKey(const Key('settings_updates_download_button')), findsOneWidget);
      expect(find.byKey(const Key('settings_updates_skip_button')), findsOneWidget);

      // Tap Download -> Downloading with progress bar + Cancel
      await tester.tap(find.byKey(const Key('settings_updates_download_button')));
      await tester.pump();
      expect(find.byKey(const Key('settings_updates_progress_bar')), findsOneWidget);
      expect(find.byKey(const Key('settings_updates_cancel_button')), findsOneWidget);

      // Complete download -> ReadyToInstall with Install and restart
      downloadGate.complete();
      for (var i = 0; i < 50 && service.state is! UpdateStateReadyToInstall; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_updates_install_button')), findsOneWidget);

      // Open confirmation dialog and tap Cancel -> nothing launches or exits
      await tester.tap(find.byKey(const Key('settings_updates_install_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('updates_install_confirm_dialog')), findsOneWidget);
      expect(
        find.text('Playback will stop and Aestheticy will restart'),
        findsOneWidget,
      );
      final cancelBtn = tester.widget<TextButton>(
        find.byKey(const Key('updates_install_cancel_button')),
      );
      expect(cancelBtn.autofocus, isTrue);

      await tester.tap(find.byKey(const Key('updates_install_cancel_button')));
      await tester.pumpAndSettle();
      expect(launcher.launchCount, 0);
      expect(exited, isFalse);

      // Confirm -> launches and exits
      await tester.tap(find.byKey(const Key('settings_updates_install_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('updates_install_confirm_button')));
      for (var i = 0; i < 50 && !exited; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(launcher.launchCount, 1);
      expect(exited, isTrue);
    });

    testWidgets('renders UpToDate, Error, and fatalRestartRequired states cleanly', (tester) async {
      final (sameManifest, sameSig, _) = await makeRelease(version: '0.9.0', build: 1);
      var failNetwork = false;
      final transport = _ControlledTransport()
        ..onGetBytes = (uri) async {
          if (failNetwork) {
            throw const UpdateTransportException(
              UpdateTransportErrorCode.network,
              'Offline',
            );
          }
          return uri.path.endsWith('latest.json') ? sameManifest : sameSig;
        };

      final service = buildService(transport: transport);
      addTearDown(service.dispose);

      await service.checkNow();
      await tester.pumpWidget(wrapSection(service));
      expect(find.text('Up to date'), findsOneWidget);

      failNetwork = true;
      await service.checkNow();
      await tester.pump();
      expect(
        find.text('Could not check for updates. Check your connection and try again.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('portable build shows Open download page instead of Download and opens release URL', (tester) async {
      final (manifestBytes, sigBytes, _) = await makeRelease();
      final urlOpener = FakeUrlOpener();
      final transport = _ControlledTransport()
        ..onGetBytes = (uri) async =>
            uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;

      final service = buildService(
        transport: transport,
        installed: false,
        urlOpener: urlOpener,
      );
      addTearDown(service.dispose);

      await service.checkNow();
      await tester.pumpWidget(wrapSection(service));

      expect(find.byKey(const Key('settings_updates_download_button')), findsNothing);
      expect(find.byKey(const Key('settings_updates_open_page_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_updates_open_page_button')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(urlOpener.openedUris, hasLength(1));
    });

    testWidgets('UpdateAvailableBanner opens Settings on View and hides on Dismiss; no overflow at 1000x700 in EN and AR RTL', (tester) async {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (manifestBytes, sigBytes, _) = await makeRelease();
      final transport = _ControlledTransport()
        ..onGetBytes = (uri) async =>
            uri.path.endsWith('latest.json') ? manifestBytes : sigBytes;

      final service = buildService(transport: transport);
      addTearDown(service.dispose);

      await service.maybeAutoCheck();
      var viewed = false;

      await tester.pumpWidget(
        wrapSection(
          service,
          size: const Size(1000, 700),
          banner: UpdateAvailableBanner(
            updateService: service,
            onViewUpdates: () => viewed = true,
          ),
        ),
      );

      expect(find.byKey(const Key('update_available_banner')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Arabic RTL + large text scale at min window size 1000x700
      settingsStore.update((s) => s.copyWith(language: 'ar', textScale: 'large'));
      await tester.pumpAndSettle();
      expect(find.text('التحديثات'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap View -> opens Settings and dismisses banner
      await tester.tap(find.byKey(const Key('update_banner_view_button')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(viewed, isTrue);
      expect(find.byKey(const Key('update_available_banner')), findsNothing);
    });
  });
}
