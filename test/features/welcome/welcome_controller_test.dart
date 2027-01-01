import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/features/welcome/welcome_controller.dart';
import 'package:aestheticy/features/welcome/welcome_state.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import '../../library/fake_library_repository.dart';

class _ControlledWelcomeScanService extends ScanService {
  bool _fakeScanning = false;
  ScanProgress _fakeProgress = const ScanProgress();
  int _fakeVersion = 0;

  int addFolderCalls = 0;
  String? lastAddedPath;
  int rescanAllCalls = 0;
  int cancelCalls = 0;

  Future<Result<LibraryFolder>> Function(String path)? onAddFolderResult;
  Future<void> Function()? onRescanAll;

  _ControlledWelcomeScanService({required super.repository});

  @override
  bool get isScanning => _fakeScanning;

  @override
  ScanProgress get currentProgress => _fakeProgress;

  @override
  int get libraryVersion => _fakeVersion;

  void simulateScanning({
    required bool scanning,
    ScanProgress progress = const ScanProgress(),
    bool bumpVersion = false,
  }) {
    _fakeScanning = scanning;
    _fakeProgress = progress;
    if (bumpVersion) _fakeVersion++;
    notifyListeners();
  }

  @override
  Future<Result<LibraryFolder>> addFolderResult(String path) async {
    addFolderCalls++;
    lastAddedPath = path;
    if (onAddFolderResult != null) {
      return onAddFolderResult!(path);
    }
    final folder = await repository.addFolder(path);
    _fakeVersion++;
    notifyListeners();
    return Ok(folder);
  }

  @override
  Future<void> rescanAll({bool forceReindex = false}) async {
    rescanAllCalls++;
    if (onRescanAll != null) {
      await onRescanAll!();
      return;
    }
    _fakeVersion++;
    notifyListeners();
  }

  @override
  void cancel() {
    cancelCalls++;
    _fakeScanning = false;
    _fakeProgress = _fakeProgress.copyWith(done: true);
    notifyListeners();
  }
}

void main() {
  group('WelcomeController unit tests', () {
    late FakeLibraryRepository repo;
    late _ControlledWelcomeScanService scanService;
    late SettingsStore settingsStore;

    setUp(() {
      repo = FakeLibraryRepository();
      scanService = _ControlledWelcomeScanService(repository: repo);
      settingsStore = SettingsStore(
        initialSettings: const AppSettings(userName: ''),
      );
    });

    tearDown(() async {
      scanService.dispose();
      await settingsStore.flush();
      settingsStore.dispose();
    });

    test('starts in noFolders with name field visible when userName is empty', () async {
      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
      );
      addTearDown(ctrl.dispose);

      await ctrl.refresh();
      expect(ctrl.state.phase, WelcomePhase.noFolders);
      expect(ctrl.state.folderCount, 0);
      expect(ctrl.state.trackCount, 0);
      expect(ctrl.state.showNameField, isTrue);
      expect(ctrl.state.canAddFolder, isTrue);
      expect(ctrl.state.canRescan, isFalse);
    });

    test('hides name field when userName is already saved and clamps saved name to 40 chars', () async {
      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
      );
      addTearDown(ctrl.dispose);

      // Whitespace-only is ignored
      expect(ctrl.saveUserName('   '), isNull);
      expect(settingsStore.settings.userName, '');
      expect(ctrl.state.showNameField, isTrue);

      // Over 40 chars is clamped cleanly
      final longName = '  ${'A' * 55}  ';
      final saved = ctrl.saveUserName(longName);
      expect(saved, 'A' * kWelcomeMaxUserNameLength);
      expect(settingsStore.settings.userName, 'A' * kWelcomeMaxUserNameLength);
      expect(ctrl.state.showNameField, isFalse);
    });

    test('addFolder saves pending userName, forwards path to ScanService, and transitions to emptyLibrary when folder has 0 tracks', () async {
      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        directoryPicker: () async => r'D:\Music',
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      final result = await ctrl.addFolder(pendingUserName: '  Mido  ');
      expect(result, isA<Ok<LibraryFolder>>());
      expect(settingsStore.settings.userName, 'Mido');
      expect(scanService.addFolderCalls, 1);
      expect(scanService.lastAddedPath, r'D:\Music');
      expect(ctrl.state.phase, WelcomePhase.emptyLibrary);
      expect(ctrl.state.folderCount, 1);
      expect(ctrl.state.trackCount, 0);
      expect(ctrl.state.canRescan, isTrue);
    });

    test('cancelled directory picker leaves state in noFolders without error', () async {
      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        directoryPicker: () async => null,
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      final result = await ctrl.addFolder();
      expect(result, isNull);
      expect(scanService.addFolderCalls, 0);
      expect(ctrl.state.phase, WelcomePhase.noFolders);
      expect(ctrl.state.lastError, isNull);
    });

    test('tracks live scanning progress (indeterminate -> determinate -> cancel)', () async {
      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      // Indeterminate scanning (found == 0)
      scanService.simulateScanning(
        scanning: true,
        progress: const ScanProgress(found: 0, processed: 0, errors: 0),
      );
      expect(ctrl.state.phase, WelcomePhase.scanning);
      expect(ctrl.state.isScanning, isTrue);
      expect(ctrl.state.isDeterminateProgress, isFalse);
      expect(ctrl.state.canAddFolder, isFalse);

      // Determinate progress (50 / 100, 2 skipped)
      scanService.simulateScanning(
        scanning: true,
        progress: const ScanProgress(found: 100, processed: 50, errors: 2),
      );
      expect(ctrl.state.isDeterminateProgress, isTrue);
      expect(ctrl.state.scanProgressPercent, 50);
      expect(ctrl.state.scanFound, 100);
      expect(ctrl.state.scanErrors, 2);

      // Cancel forwards directly to ScanService
      ctrl.cancelScan();
      expect(scanService.cancelCalls, 1);
      expect(ctrl.state.phase, WelcomePhase.noFolders);
    });

    test('scan / folder-add error transitions to scanError and clearError restores phase', () async {
      scanService.onAddFolderResult = (_) async => const Err(
            ValidationFailure(
              code: 'folder_duplicate',
              messageKey: 'error.folderAlreadyAdded',
            ),
          );

      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        directoryPicker: () async => r'D:\Music',
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      final result = await ctrl.addFolder();
      expect(result, isA<Err<LibraryFolder>>());
      expect(ctrl.state.phase, WelcomePhase.scanError);
      expect(ctrl.state.lastError?.messageKey, 'error.folderAlreadyAdded');

      ctrl.clearError();
      expect(ctrl.state.phase, WelcomePhase.noFolders);
      expect(ctrl.state.lastError, isNull);
    });

    test('directoryPicker exception surfaces typed error cleanly', () async {
      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        directoryPicker: () async => throw StateError('picker unavailable'),
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      final result = await ctrl.addFolder();
      expect(result, isA<Err<LibraryFolder>>());
      expect(ctrl.state.phase, WelcomePhase.scanError);
      expect(ctrl.state.lastError?.messageKey, 'error.folderAddFailed');
    });

    test('rescan forwards to ScanService.rescanAll and fires onLibraryReady when tracks appear', () async {
      final folder = await repo.addFolder(r'D:\Music');
      var readyCalls = 0;

      scanService.onRescanAll = () async {
        await repo.upsertTracks([
          Track(
            path: r'D:\Music\slow_tide.flac',
            folderId: folder.id!,
            title: 'Slow Tide',
            artist: 'Lena Marwan',
            album: 'Salt & Cedar',
            durationMs: 252000,
            mtimeMs: 0,
            sizeBytes: 40055603,
            addedAt: DateTime.utc(2026, 1, 1),
          ),
        ]);
      };

      final ctrl = WelcomeController(
        repository: repo,
        scanService: scanService,
        settingsStore: settingsStore,
        onLibraryReady: () => readyCalls++,
      );
      addTearDown(ctrl.dispose);
      await ctrl.refresh();

      expect(ctrl.state.phase, WelcomePhase.emptyLibrary);
      expect(readyCalls, 0);

      await ctrl.rescan();
      expect(scanService.rescanAllCalls, 1);
      expect(ctrl.state.phase, WelcomePhase.ready);
      expect(ctrl.state.isReady, isTrue);
      expect(ctrl.state.trackCount, 1);
      expect(readyCalls, 1);
    });
  });
}
