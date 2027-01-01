import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/result.dart';
import '../../features/welcome/welcome_controller.dart';
import '../../features/welcome/welcome_state.dart';
import '../../library/library_repository.dart';
import '../../library/library_scanner.dart';
import '../../library/models.dart';
import '../../library/scan_service.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/settings/app_settings.dart';
import '../components/v2_inputs.dart';
import '../screens/welcome/v2_welcome_screen.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'gallery_fakes.dart';
import 'v2_gallery_host.dart';

/// Debug-only gallery preview wrapper for [V2WelcomeScreen] with a state
/// switcher covering all Welcome phases (`noFolders`, `scanning`, `scanError`,
/// `emptyLibrary`) driven by fake in-memory services.
class V2WelcomeGalleryPreview extends StatefulWidget {
  /// Creates a [V2WelcomeGalleryPreview].
  const V2WelcomeGalleryPreview({super.key});

  @override
  State<V2WelcomeGalleryPreview> createState() =>
      _V2WelcomeGalleryPreviewState();
}

class _V2WelcomeGalleryPreviewState extends State<V2WelcomeGalleryPreview> {
  late _GalleryWelcomeRepo _repo;
  late _GalleryWelcomeScanService _scanService;
  late GallerySettingsStore _settingsStore;
  late WelcomeController _welcomeController;
  WelcomePhase _selectedPreview = WelcomePhase.noFolders;

  @override
  void initState() {
    super.initState();
    _repo = _GalleryWelcomeRepo();
    _scanService = _GalleryWelcomeScanService(repository: _repo);
    _settingsStore = GallerySettingsStore(
      initialSettings: const AppSettings(userName: ''),
    );
    _welcomeController = WelcomeController(
      repository: _repo,
      scanService: _scanService,
      settingsStore: _settingsStore,
      directoryPicker: () async => 'gallery://music_folder',
      autoRefresh: false,
    );
  }

  @override
  void dispose() {
    _welcomeController.dispose();
    _scanService.dispose();
    _settingsStore.dispose();
    super.dispose();
  }

  Future<void> _selectPhase(WelcomePhase phase) async {
    setState(() => _selectedPreview = phase);
    _welcomeController.clearError();
    _scanService.setPreviewState(scanning: false);

    switch (phase) {
      case WelcomePhase.noFolders:
        _repo.folders.clear();
        _repo.tracksCount = 0;
        _settingsStore.update((s) => s.copyWith(userName: ''));
        await _welcomeController.refresh();
      case WelcomePhase.scanning:
        _repo.folders
          ..clear()
          ..add(const LibraryFolder(id: 1, path: 'gallery://music'));
        _repo.tracksCount = 0;
        _scanService.setPreviewState(
          scanning: true,
          progress: const ScanProgress(found: 240, processed: 148, errors: 2),
        );
      case WelcomePhase.scanError:
        _repo.folders.clear();
        _repo.tracksCount = 0;
        _scanService.failNextAdd = const ValidationFailure(
          code: 'folder_duplicate',
          messageKey: 'error.folderAlreadyAdded',
        );
        await _welcomeController.addFolder();
        _scanService.failNextAdd = null;
      case WelcomePhase.emptyLibrary:
        _repo.folders
          ..clear()
          ..add(const LibraryFolder(id: 1, path: 'gallery://music'));
        _repo.tracksCount = 0;
        await _welcomeController.refresh();
      case WelcomePhase.ready:
        _repo.folders
          ..clear()
          ..add(const LibraryFolder(id: 1, path: 'gallery://music'));
        _repo.tracksCount = 42;
        await _welcomeController.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: V2SegmentedControl<WelcomePhase>(
            key: const Key('v2_welcome_gallery_state_switcher'),
            value: _selectedPreview,
            semanticLabel: context.t('welcome.title'),
            options: [
              V2SegmentedOption(
                value: WelcomePhase.noFolders,
                label: context.t('welcome.statePreviewNoFolders'),
              ),
              V2SegmentedOption(
                value: WelcomePhase.scanning,
                label: context.t('welcome.statePreviewScanning'),
              ),
              V2SegmentedOption(
                value: WelcomePhase.scanError,
                label: context.t('welcome.statePreviewError'),
              ),
              V2SegmentedOption(
                value: WelcomePhase.emptyLibrary,
                label: context.t('welcome.statePreviewEmpty'),
              ),
            ],
            onChanged: (next) => unawaited(_selectPhase(next)),
          ),
        ),
        const SizedBox(height: V2Space.s3),
        Expanded(
          child: V2WelcomeScreen(controller: _welcomeController),
        ),
      ],
    );
  }
}

class _GalleryWelcomeRepo implements LibraryRepository {
  final List<LibraryFolder> folders = [];
  int tracksCount = 0;

  @override
  Future<List<LibraryFolder>> listFolders() async =>
      List<LibraryFolder>.unmodifiable(folders);

  @override
  Future<int> trackCount() async => tracksCount;

  @override
  Future<LibraryFolder> addFolder(String path) async {
    final folder = LibraryFolder(id: folders.length + 1, path: path);
    folders.add(folder);
    return folder;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _GalleryWelcomeScanService extends ScanService {
  bool _previewScanning = false;
  ScanProgress _previewProgress = const ScanProgress();
  int _previewVersion = 0;
  AppError? failNextAdd;

  _GalleryWelcomeScanService({required super.repository});

  @override
  bool get isScanning => _previewScanning;

  @override
  ScanProgress get currentProgress => _previewProgress;

  @override
  int get libraryVersion => _previewVersion;

  void setPreviewState({
    required bool scanning,
    ScanProgress progress = const ScanProgress(),
  }) {
    _previewScanning = scanning;
    _previewProgress = progress;
    notifyListeners();
  }

  @override
  Future<Result<LibraryFolder>> addFolderResult(String path) async {
    if (failNextAdd != null) {
      return Err(failNextAdd!);
    }
    final folder = await repository.addFolder(path);
    _previewVersion++;
    notifyListeners();
    return Ok(folder);
  }

  @override
  Future<void> rescanAll({bool forceReindex = false}) async {
    _previewVersion++;
    notifyListeners();
  }

  @override
  void cancel() {
    _previewScanning = false;
    _previewProgress = _previewProgress.copyWith(done: true);
    notifyListeners();
  }
}
