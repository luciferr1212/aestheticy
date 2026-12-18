import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart' show KeyDownEvent;

import 'package:aestheticy/app/app_services.dart';
import 'package:aestheticy/app/open_files_coalescer.dart';
import 'package:aestheticy/app/window_lifecycle.dart';
import 'package:aestheticy/audio/audio_engine.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/history/play_recorder.dart';
import 'package:aestheticy/features/integration/app_shutdown.dart';
import 'package:aestheticy/features/integration/battery_effects_controller.dart';
import 'package:aestheticy/features/integration/file_drop_handler.dart';
import 'package:aestheticy/features/integration/media_session_controller.dart';
import 'package:aestheticy/features/integration/open_files_handler.dart';
import 'package:aestheticy/features/integration/sleep_controller.dart';
import 'package:aestheticy/features/integration/startup_settings_controller.dart';
import 'package:aestheticy/features/integration/tray_window_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_offset_store.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/session/session_saver.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/folder_watcher_service.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite/userdata_backup_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/startup_identity_reconciler.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/platform/file_drop_service.dart';
import 'package:aestheticy/platform/media_session_service.dart';
import 'package:aestheticy/platform/noop_platform_services.dart';
import 'package:aestheticy/platform/power_status_service.dart';
import 'package:aestheticy/platform/platform_services.dart';
import 'package:aestheticy/platform/single_instance_service.dart';
import 'package:aestheticy/platform/sleep_inhibitor.dart';
import 'package:aestheticy/platform/tray_service.dart';
import 'package:aestheticy/platform/window_service.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_scope.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/common/error_presenter.dart';
import 'package:aestheticy/ui/common/persistence_error_presenter.dart';
import 'package:aestheticy/ui/gallery/design_gallery_screen.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/intro/intro_overlay.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/l10n/locale_controller.dart';
import 'package:aestheticy/ui/library/folder_availability_scope.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/mini_player/mini_player_controller.dart';
import 'package:aestheticy/ui/mini_player/mini_player_view.dart';
import 'package:aestheticy/ui/quick_search/quick_search_overlay.dart';
import 'package:aestheticy/ui/settings/app_shortcuts.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import 'package:aestheticy/ui/shell/app_shell.dart';
import 'package:aestheticy/ui/shell/drop_overlay.dart';
import 'package:aestheticy/ui/shell/volume_hud.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';

/// Root widget for the Aestheticy music player.
class AestheticyApp extends StatefulWidget {
  final AudioEngine? engine;
  final PlaybackController? controller;
  final LibraryRepository? repository;
  final ScanService? scanService;
  final FolderAvailabilityService? folderAvailabilityService;
  final LibraryFolderWatcher? folderWatcher;
  final Future<String?> Function()? directoryPicker;
  final SettingsStore? settingsStore;
  final GlassController? glassController;
  final LocaleController? localeController;
  final AudioSettingsApplier? audioSettingsApplier;
  final ArtistNameStore? artistNameStore;
  final EqController? eqController;
  final UserCollections? userCollections;
  final PlayRecorder? playRecorder;
  final SessionStore? sessionStore;
  final SessionSaver? sessionSaver;
  final MediaSessionService? mediaSessionService;
  final SleepInhibitor? sleepInhibitor;
  final TrayService? trayService;
  final WindowService? windowService;
  final AppShutdownCoordinator? shutdownCoordinator;
  final MediaSessionController? mediaSessionController;
  final SleepController? sleepController;
  final TrayWindowController? trayWindowController;
  final LyricsController? lyricsController;
  final MiniPlayerController? miniPlayerController;
  final DatabaseStartupReport? startupReport;
  final UserDataBackupService? userDataBackupService;
  final VoidCallback? onOpenLogsFolder;
  final VoidCallback? onOpenBackupsFolder;
  final Future<void> Function(String path)? onOpenFolder;
  final SingleInstanceService? singleInstanceService;
  final StartupSettingsController? startupController;
  final OpenFilesHandler? openFilesHandler;
  final FileDropService? fileDropService;
  final PowerStatusService? powerStatusService;
  final BatteryEffectsController? batteryEffectsController;
  final PersistenceErrorPresenter? persistenceErrorPresenter;
  final List<String> initialOpenFilePaths;
  final bool startMinimized;

  /// Optional override for the launch intro (`null` follows `AppSettings.showIntro`).
  final bool? introEnabled;

  /// Creates an [AestheticyApp].
  const AestheticyApp({
    super.key,
    this.engine,
    this.controller,
    this.repository,
    this.scanService,
    this.folderAvailabilityService,
    this.folderWatcher,
    this.directoryPicker,
    this.settingsStore,
    this.glassController,
    this.localeController,
    this.audioSettingsApplier,
    this.artistNameStore,
    this.eqController,
    this.userCollections,
    this.sessionStore,
    this.sessionSaver,
    this.playRecorder,
    this.mediaSessionService,
    this.sleepInhibitor,
    this.trayService,
    this.windowService,
    this.shutdownCoordinator,
    this.mediaSessionController,
    this.sleepController,
    this.trayWindowController,
    this.lyricsController,
    this.miniPlayerController,
    this.startupReport,
    this.userDataBackupService,
    this.onOpenLogsFolder,
    this.onOpenBackupsFolder,
    this.onOpenFolder,
    this.singleInstanceService,
    this.startupController,
    this.openFilesHandler,
    this.fileDropService,
    this.powerStatusService,
    this.batteryEffectsController,
    this.persistenceErrorPresenter,
    this.initialOpenFilePaths = const [],
    this.startMinimized = false,
    this.introEnabled,
  });

  /// Creates an [AestheticyApp] populated from a bootstrapped [AppServices] container.
  factory AestheticyApp.fromServices(
    AppServices services, {
    Key? key,
    bool? introEnabled,
  }) {
    return AestheticyApp(
      key: key,
      engine: services.engine,
      controller: services.controller,
      repository: services.repository,
      scanService: services.scanService,
      folderAvailabilityService: services.folderAvailabilityService,
      folderWatcher: services.folderWatcher,
      settingsStore: services.settingsStore,
      glassController: services.glassController,
      localeController: services.localeController,
      audioSettingsApplier: services.audioSettingsApplier,
      artistNameStore: services.artistNameStore,
      eqController: services.eqController,
      userCollections: services.userCollections,
      sessionStore: services.sessionStore,
      sessionSaver: services.sessionSaver,
      playRecorder: services.playRecorder,
      mediaSessionService: services.mediaSessionService,
      sleepInhibitor: services.sleepInhibitor,
      trayService: services.trayService,
      windowService: services.windowService,
      shutdownCoordinator: services.shutdownCoordinator,
      mediaSessionController: services.mediaSessionController,
      sleepController: services.sleepController,
      trayWindowController: services.trayWindowController,
      startupReport: services.startupReport,
      userDataBackupService: services.userDataBackupService,
      onOpenLogsFolder: services.onOpenLogsFolder,
      onOpenBackupsFolder: services.onOpenBackupsFolder,
      onOpenFolder: services.onOpenFolder,
      singleInstanceService: services.singleInstanceService,
      startupController: services.startupController,
      openFilesHandler: services.openFilesHandler,
      fileDropService: services.fileDropService,
      powerStatusService: services.powerStatusService,
      batteryEffectsController: services.batteryEffectsController,
      persistenceErrorPresenter: services.persistenceErrorPresenter,
      initialOpenFilePaths: services.initialOpenFilePaths,
      startMinimized: services.startMinimized,
      introEnabled: introEnabled,
    );
  }

  @override
  State<AestheticyApp> createState() => _AestheticyAppState();
}

class _AestheticyAppState extends State<AestheticyApp> {
  late final AudioEngine _engine;
  bool _createdEngineLocally = false;
  late final PlaybackController _playbackController;
  bool _createdMiniPlayerControllerLocally = false;
  bool _createdPlaybackControllerLocally = false;
  late final LyricsController _lyricsController;
  bool _createdLyricsControllerLocally = false;
  LyricsOffsetStore? _lyricsOffsetStore;
  late final LibraryRepository _repository;
  late final ScanService _scanService;
  late final FolderAvailabilityService _folderAvailabilityService;
  bool _createdAvailabilityServiceLocally = false;
  late final LibraryFolderWatcher _folderWatcher;
  bool _createdFolderWatcherLocally = false;
  int _lastObservedLibraryVersion = -1;
  bool _lastWatchSetting = true;
  late final SettingsStore _settingsStore;
  late final GlassController _glassController;
  late final LocaleController _localeController;
  late final ArtistNameStore _artistNameStore;
  late final EqController _eqController;
  late final UserCollections _userCollections;
  late final AudioSettingsApplier _audioSettingsApplier;
  late final AppNavigator _navigator;
  late final SessionStore _sessionStore;
  late final AppShutdownCoordinator _shutdownCoordinator;
  late final MiniPlayerController _miniPlayerController;
  late final WindowLifecycleCoordinator _windowLifecycle;
  MediaSessionController? _mediaSessionController;
  SleepController? _sleepController;
  TrayWindowController? _trayWindowController;
  PlayRecorder? _playRecorder;
  SessionSaver? _sessionSaver;
  late final LibraryDataCache _dataCache;
  late final StartupIdentityReconciler _startupIdentityReconciler;
  late final OpenFilesHandler _openFilesHandler;
  late final OpenFilesCoalescer _openFilesCoalescer;
  late final FileDropService _fileDropService;
  bool _createdFileDropServiceLocally = false;
  late final FileDropHandler _fileDropHandler;
  BatteryEffectsController? _batteryEffectsController;
  bool _createdBatteryEffectsLocally = false;
  VoidCallback? _trayVisibilityListener;
  StreamSubscription<List<String>>? _incomingArgsSub;
  StreamSubscription<FileDropHoverEvent>? _dropHoverSub;
  StreamSubscription<List<String>>? _dropPathsSub;
  Timer? _dropExitDebounceTimer;
  bool _isDraggingFiles = false;
  bool _disposed = false;
  bool _startupReportHandled = false;
  final _ModalRouteObserver _modalRouteObserver = _ModalRouteObserver();
  bool _showIntro = false;
  late final VolumeHudController _volumeHudController;
  late final PersistenceErrorPresenter _errorPresenter;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _errorPresenter = widget.persistenceErrorPresenter ?? PersistenceErrorPresenter();
    _volumeHudController = VolumeHudController();
    _engine = widget.engine ?? FakeAudioEngine();
    _createdEngineLocally = widget.engine == null;
    if (widget.controller != null) {
      _playbackController = widget.controller!;
    } else {
      _playbackController = PlaybackController(
        engine: _engine,
        queue: PlaybackQueue(),
      );
      _createdPlaybackControllerLocally = true;
    }
    _repository = widget.repository ?? SqliteLibraryRepository.inMemory();
    final existingAvailability =
        widget.folderAvailabilityService ?? widget.scanService?.availabilityService;
    if (existingAvailability != null) {
      _folderAvailabilityService = existingAvailability;
    } else {
      _folderAvailabilityService = FolderAvailabilityService(
        loadFolders: _repository.listFolders,
      );
      _createdAvailabilityServiceLocally = true;
    }
    _scanService = widget.scanService ??
        ScanService(
          repository: _repository,
          availabilityService: _folderAvailabilityService,
        );
    if (_createdAvailabilityServiceLocally) {
      _folderAvailabilityService.updateCallbacks(
        onFolderBecameAvailable: (folder) async {
          final id = folder.id;
          if (!_disposed && id != null) {
            await _scanService.rescanFolder(id);
          }
        },
      );
    }
    _dataCache = LibraryDataCache(
      repository: _repository,
      scanService: _scanService,
    );
    unawaited(_dataCache.refresh());
    _startupIdentityReconciler = StartupIdentityReconciler(
      repository: _repository,
      waitForLibraryReady: _waitForLibraryCacheLoaded,
      isScanning: () => _scanService.isScanning,
      shouldAbort: () => _disposed || !mounted,
    );
    _settingsStore = widget.settingsStore ?? SettingsStore(onError: _errorPresenter.report);
    if (widget.scanService == null) {
      _scanService.repairLegacyTagEncodingProvider =
          () => _settingsStore.settings.repairLegacyTagEncoding;
    }
    _lastObservedLibraryVersion = _scanService.libraryVersion;
    _lastWatchSetting = _settingsStore.settings.watchLibraryFolders;
    if (widget.folderWatcher != null) {
      _folderWatcher = widget.folderWatcher!;
    } else {
      _folderWatcher = LibraryFolderWatcher(
        rescanFolder: _scanService.rescanFolder,
        isScanRunning: () => _scanService.isScanning,
        availabilityService: _folderAvailabilityService,
        enabled: _lastWatchSetting,
      );
      _createdFolderWatcherLocally = true;
    }
    _scanService.addListener(_onScanServiceChanged);
    _folderAvailabilityService.addListener(_onAvailabilityChanged);
    _glassController = widget.glassController ?? GlassController();
    _settingsStore.bindGlassController(_glassController);
    _syncPlaybackTransitionSetting();
    _settingsStore.addListener(_syncPlaybackTransitionSetting);
    _localeController = widget.localeController ??
        LocaleController(settingsStore: _settingsStore);
    _errorPresenter.attach(
      languageProvider: () => _localeController.locale.languageCode,
      onOpenLog: widget.onOpenLogsFolder,
    );
    _artistNameStore = widget.artistNameStore ?? ArtistNameStore(onError: _errorPresenter.report);
    _eqController = widget.eqController ?? EqController(engine: _engine, store: EqStore(onError: _errorPresenter.report));
    _userCollections = widget.userCollections ?? UserCollections(repository: _repository, onError: _errorPresenter.report);
    _userCollections.onError ??= _errorPresenter.report;
    _audioSettingsApplier = widget.audioSettingsApplier ?? AudioSettingsApplier(engine: _engine, settingsStore: _settingsStore);
    if (widget.lyricsController != null) {
      _lyricsController = widget.lyricsController!;
    } else {
      final offsetStore = LyricsOffsetStore(onError: _errorPresenter.report);
      _lyricsOffsetStore = offsetStore;
      unawaited(offsetStore.init());
      _lyricsController = LyricsController(
        playbackController: _playbackController,
        repository: LyricsRepository(),
        settingsStore: _settingsStore,
        offsetStore: offsetStore,
      );
      _createdLyricsControllerLocally = true;
    }
    _navigator = AppNavigator();
    _sessionStore = widget.sessionStore ?? SessionStore(onError: _errorPresenter.report);
    _sessionSaver = widget.sessionSaver;
    _playRecorder = widget.playRecorder;

    _createdMiniPlayerControllerLocally = widget.miniPlayerController == null;
    _miniPlayerController = widget.miniPlayerController ??
        MiniPlayerController(
          windowService:
              widget.windowService ?? PlatformServices.createWindowService(),
          settingsStore: _settingsStore,
        );
    final introAllowed = widget.introEnabled ??
        (_settingsStore.settings.showIntro && !widget.startMinimized);
    _showIntro = introAllowed && !_miniPlayerController.isMini;
    _miniPlayerController.addListener(_onMiniPlayerModeChanged);

    _shutdownCoordinator = widget.shutdownCoordinator ??
        AppShutdownCoordinator(
          sessionSaver: _sessionSaver,
          playRecorder: _playRecorder,
          settingsStore: _settingsStore,
          mediaSessionService:
              widget.mediaSessionService ?? FakeMediaSessionService(),
          sleepInhibitor: widget.sleepInhibitor ?? FakeSleepInhibitor(),
          trayService: widget.trayService ?? FakeTrayService(),
          folderWatcher: _folderWatcher,
          folderAvailabilityService: _folderAvailabilityService,
        );

    _mediaSessionController = widget.mediaSessionController;
    _sleepController = widget.sleepController;
    _trayWindowController = widget.trayWindowController;
    if (widget.batteryEffectsController != null) {
      _batteryEffectsController = widget.batteryEffectsController;
    } else if (widget.powerStatusService != null) {
      final batteryCtrl = BatteryEffectsController(
        powerStatusService: widget.powerStatusService!,
        settingsStore: _settingsStore,
        glassController: _glassController,
        isWindowVisible: !widget.startMinimized,
      );
      _batteryEffectsController = batteryCtrl;
      _createdBatteryEffectsLocally = true;
      if (_trayWindowController != null) {
        void syncVisibility() {
          batteryCtrl.setWindowVisible(_trayWindowController!.isWindowVisible);
        }
        _trayVisibilityListener = syncVisibility;
        _trayWindowController!.windowVisibilityListenable
            .addListener(syncVisibility);
      }
    }
    _openFilesHandler = widget.openFilesHandler ??
        OpenFilesHandler(
          repository: _repository,
          controller: _playbackController,
          settingsStore: _settingsStore,
        );
    _openFilesCoalescer = OpenFilesCoalescer(
      onFlush: _flushOpenFiles,
    );
    _fileDropHandler = FileDropHandler(
      onOpenAudioFiles: _openFilesCoalescer.addDroppedPaths,
      scanService: _scanService,
      confirmAddFolder: _confirmDroppedFolder,
      onAddFolderError: (error) {
        final ctx = _navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          ErrorPresenter.show(ctx, error);
        }
      },
      onNothingUsable: _showNothingUsableDropped,
    );
    _fileDropService = widget.fileDropService ?? NoopFileDropService();
    _createdFileDropServiceLocally = widget.fileDropService == null;
    _fileDropService.setEnabled(!_miniPlayerController.isMini);
    _dropHoverSub = _fileDropService.hoverEvents.listen(_onDropHoverEvent);
    _dropPathsSub = _fileDropService.droppedPaths.listen(_onDroppedPaths);
    unawaited(_fileDropService.initialize());
    _incomingArgsSub =
        widget.singleInstanceService?.incomingArgs.listen(_onIncomingArgs);

    _windowLifecycle = WindowLifecycleCoordinator(
      miniPlayerController: _miniPlayerController,
      playbackController: _playbackController,
      settingsStore: _settingsStore,
      shutdownCoordinator: widget.shutdownCoordinator ?? _shutdownCoordinator,
      trayWindowController: _trayWindowController,
      trayService: widget.trayService,
      sessionSaver: _sessionSaver,
      onAppResumed: () {
        if (!_disposed) {
          unawaited(_folderAvailabilityService.checkAll());
        }
      },
      onWindowVisibilityChanged: (visible) {
        if (!_disposed) {
          _batteryEffectsController?.setWindowVisible(visible);
        }
      },
      isMounted: () => mounted,
    )..attach();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _disposed) return;
      unawaited(_startupIdentityReconciler.runOnce());
      unawaited(_syncInitialAvailabilityAndWatchers());
      if (widget.initialOpenFilePaths.isNotEmpty) {
        _openFilesCoalescer.addInitialPaths(widget.initialOpenFilePaths);
      }
      final backupService = widget.userDataBackupService;
      if (backupService == null) return;
      unawaited(
        backupService
            .runDailyBackup(accessMode: _repository.userDataAccessMode)
            .catchError((Object e, StackTrace st) {
          AppLogger.instance.warning(
            'Backup',
            'Daily userdata backup failed: $e',
            e,
            st,
          );
          return null;
        }),
      );
    });
  }

  void _onIncomingArgs(List<String> rawArgs) {
    if (!mounted || _disposed) return;
    _openFilesCoalescer.addRawArgs(rawArgs);
  }

  void _onDropHoverEvent(FileDropHoverEvent event) {
    if (!mounted || _disposed || _miniPlayerController.isMini) return;
    if (event == FileDropHoverEvent.entered) {
      _dropExitDebounceTimer?.cancel();
      _dropExitDebounceTimer = null;
      if (!_isDraggingFiles) {
        setState(() => _isDraggingFiles = true);
      }
    } else {
      _dropExitDebounceTimer?.cancel();
      _dropExitDebounceTimer = Timer(const Duration(milliseconds: 100), () {
        _dropExitDebounceTimer = null;
        if (!mounted || _disposed) return;
        if (_isDraggingFiles) {
          setState(() => _isDraggingFiles = false);
        }
      });
    }
  }

  void _onDroppedPaths(List<String> paths) {
    if (!mounted || _disposed || _miniPlayerController.isMini) return;
    _dropExitDebounceTimer?.cancel();
    _dropExitDebounceTimer = null;
    if (_isDraggingFiles) {
      setState(() => _isDraggingFiles = false);
    }
    unawaited(_fileDropHandler.handleDroppedPaths(paths));
  }

  Future<bool> _confirmDroppedFolder(
    String folderName,
    String folderPath,
  ) async {
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted || _disposed) return false;
    return DropOverlay.confirmAddFolder(ctx, folderName: folderName);
  }

  void _showNothingUsableDropped() {
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted || _disposed) return;
    final messenger = ScaffoldMessenger.maybeOf(ctx);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('drop_nothing_usable_snackbar'),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 96),
        duration: const Duration(seconds: 4),
        content: Text(ctx.t('drop.nothingUsable')),
      ),
    );
  }

  Future<void> _flushOpenFiles(
    List<String> paths, {
    required bool bringToFront,
  }) async {
    if (!mounted || _disposed) return;
    if (bringToFront) {
      try {
        final trayCtrl = _trayWindowController;
        if (trayCtrl != null) {
          await trayCtrl.showAndBringToFront();
        } else {
          final win = widget.windowService;
          if (win != null) {
            if (await win.isMinimized()) {
              await win.restore();
            }
            await win.show();
            await win.focus();
          }
        }
      } catch (e, st) {
        AppLogger.instance.warn(
          'SingleInstance',
          'Failed bringing window to front (${e.runtimeType})',
          e,
          st,
        );
      }
    }
    if (!mounted || _disposed || paths.isEmpty) return;
    await _waitForLibraryCacheLoaded();
    if (!mounted || _disposed) return;
    try {
      await _openFilesHandler.openPaths(paths);
    } catch (e, st) {
      AppLogger.instance.warn(
        'OpenFiles',
        'Failed opening launch files (${e.runtimeType})',
        e,
        st,
      );
    }
  }

  Future<void> _waitForLibraryCacheLoaded() async {
    if (_disposed || _dataCache.isLoaded) return;
    final completer = Completer<void>();
    void onCacheChanged() {
      if ((_disposed || _dataCache.isLoaded) && !completer.isCompleted) {
        completer.complete();
      }
    }

    _dataCache.addListener(onCacheChanged);
    try {
      await completer.future;
    } finally {
      _dataCache.removeListener(onCacheChanged);
    }
  }

  void _syncPlaybackTransitionSetting() {
    _playbackController.fadeProfile = _settingsStore.settings.fadeProfile;
    _playbackController.pauseOnDeviceLoss =
        _settingsStore.settings.pauseOnDeviceLoss;
    final watchEnabled = _settingsStore.settings.watchLibraryFolders;
    if (watchEnabled != _lastWatchSetting) {
      _lastWatchSetting = watchEnabled;
      _folderWatcher.setEnabled(watchEnabled);
      if (watchEnabled) {
        unawaited(_syncWatchers());
      }
    }
  }

  void _onScanServiceChanged() {
    if (_disposed) return;
    _folderWatcher.notifyScanStateChanged();
    if (_scanService.libraryVersion != _lastObservedLibraryVersion) {
      _lastObservedLibraryVersion = _scanService.libraryVersion;
      unawaited(_syncWatchers());
    }
  }

  void _onAvailabilityChanged() {
    if (_disposed) return;
    unawaited(_syncWatchers());
  }

  Future<void> _syncInitialAvailabilityAndWatchers() async {
    if (_disposed) return;
    if (!Platform.environment.containsKey('FLUTTER_TEST') ||
        widget.folderAvailabilityService != null) {
      await _folderAvailabilityService.checkAll();
    }
    await _syncWatchers();
  }

  Future<void> _syncWatchers() async {
    if (_disposed) return;
    if (Platform.environment.containsKey('FLUTTER_TEST') &&
        widget.folderWatcher == null) {
      return;
    }
    try {
      final folders = await _repository.listFolders();
      if (!_disposed) {
        _folderWatcher.syncFolders(folders);
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'FolderWatcher',
        'Failed syncing watched folders',
        e,
        st,
      );
    }
  }

  void _onMiniPlayerModeChanged() {
    _fileDropService.setEnabled(!_miniPlayerController.isMini);
    if (_miniPlayerController.isMini) {
      _dropExitDebounceTimer?.cancel();
      _dropExitDebounceTimer = null;
      if (_isDraggingFiles && mounted) {
        setState(() => _isDraggingFiles = false);
      }
      if (_showIntro) {
        _showIntro = false;
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _dropExitDebounceTimer?.cancel();
    _dropExitDebounceTimer = null;
    unawaited(_dropHoverSub?.cancel());
    _dropHoverSub = null;
    unawaited(_dropPathsSub?.cancel());
    _dropPathsSub = null;
    _fileDropHandler.dispose();
    if (_createdFileDropServiceLocally) {
      unawaited(_fileDropService.dispose());
    }
    if (_trayVisibilityListener != null && _trayWindowController != null) {
      _trayWindowController!.windowVisibilityListenable
          .removeListener(_trayVisibilityListener!);
      _trayVisibilityListener = null;
    }
    if (_createdBatteryEffectsLocally) {
      _batteryEffectsController?.dispose();
    }
    _openFilesCoalescer.dispose();
    unawaited(_incomingArgsSub?.cancel());
    _incomingArgsSub = null;
    _miniPlayerController.removeListener(_onMiniPlayerModeChanged);
    _scanService.removeListener(_onScanServiceChanged);
    _folderAvailabilityService.removeListener(_onAvailabilityChanged);
    if (_createdFolderWatcherLocally) {
      _folderWatcher.dispose();
    }
    if (_createdAvailabilityServiceLocally) {
      _folderAvailabilityService.dispose();
    }
    _dataCache.dispose();
    _settingsStore.removeListener(_syncPlaybackTransitionSetting);
    if (_createdLyricsControllerLocally) {
      _lyricsController.dispose();
    }
    _lyricsOffsetStore?.dispose();
    if (_createdPlaybackControllerLocally) {
      unawaited(_playbackController.dispose());
    }
    if (_createdEngineLocally) {
      unawaited(_engine.dispose());
    }
    if (_createdMiniPlayerControllerLocally) {
      _miniPlayerController.dispose();
    }
    _trayWindowController?.dispose();
    _windowLifecycle.dispose();
    _sleepController?.dispose();
    _mediaSessionController?.dispose();
    _playRecorder?.dispose();
    _sessionSaver?.dispose();
    _sessionStore.dispose();
    _volumeHudController.dispose();
    super.dispose();
  }

  void _openDesignGallery() {
    final nav = _navigatorKey.currentState;
    if (nav != null) {
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => DesignGalleryScreen(
            glassController: _glassController,
            localeController: _localeController,
            settingsStore: _settingsStore,
          ),
        ),
      );
    }
  }

  void _toggleQuickSearch() {
    final ctx = _navigatorKey.currentContext;
    if (ctx != null) {
      toggleQuickSearch(
        context: ctx,
        repository: _repository,
        controller: _playbackController,
        navigator: _navigator,
        settingsStore: _settingsStore,
        artistNameStore: _artistNameStore,
      );
    }
  }

  bool _isRootEditableTextFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    return focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _isModalRouteOpen() {
    if (_modalRouteObserver.hasPopupRoute) return true;
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    final route = ModalRoute.of(focusContext);
    return route is PopupRoute ||
        focusContext.findAncestorWidgetOfExactType<Dialog>() != null;
  }

  KeyEventResult _handleRootKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final registry = _settingsStore.shortcutRegistry;
    final isTextFocused = _isRootEditableTextFocused();

    if (!_miniPlayerController.isMini && !_isModalRouteOpen()) {
      final galleryBinding = registry.bindingFor('view.designGallery');
      if (galleryBinding != null &&
          !(isTextFocused && galleryBinding.isSingleKeyOrShiftOnly) &&
          registry.matches(event, 'view.designGallery')) {
        _openDesignGallery();
        return KeyEventResult.handled;
      }
    }

    if (!_miniPlayerController.isMini) {
      final searchBinding = registry.bindingFor('search.quick');
      if (searchBinding != null &&
          !(isTextFocused && searchBinding.isSingleKeyOrShiftOnly) &&
          registry.matches(event, 'search.quick')) {
        _toggleQuickSearch();
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveEngine = _engine;
    final effectiveController = _playbackController;
    final effectiveRepo = _repository;
    final effectiveScanService = _scanService;

    return ListenableBuilder(
      listenable: Listenable.merge([
        _settingsStore,
        _localeController,
        _glassController,
        _artistNameStore,
        _eqController,
        _miniPlayerController,
      ]),
      builder: (context, _) {
        final scaleFactor = switch (_settingsStore.settings.textScale) {
          'small' => 0.92,
          'large' => 1.10,
          _ => 1.0,
        };

        return GlassScope(
          controller: _glassController,
          child: CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              shortcutById(AppShortcutId.mediaPlayPause).activator:
                  effectiveController.togglePlayPause,
              shortcutById(AppShortcutId.mediaNext).activator:
                  effectiveController.skipNext,
              shortcutById(AppShortcutId.mediaPrevious).activator:
                  effectiveController.skipPrevious,
            },
            child: Focus(
              autofocus: true,
              onKeyEvent: _handleRootKeyEvent,
              child: MaterialApp(
                scaffoldMessengerKey: _errorPresenter.scaffoldMessengerKey,
                navigatorKey: _navigatorKey,
                navigatorObservers: [_modalRouteObserver],
                title: 'Aestheticy',
                debugShowCheckedModeBanner: false,
                locale: _localeController.locale,
                theme: buildAppTheme(uiFont: _settingsStore.settings.uiFont),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scaleFactor),
                  ),
                  child: Directionality(
                    textDirection: _localeController.textDirection,
                    child: SettingsScope(
                      store: _settingsStore,
                      child: VolumeHudScope(
                        controller: _volumeHudController,
                        child: ArtistNameScope(
                          store: _artistNameStore,
                          child: EqScope(
                            controller: _eqController,
                            child: UserCollectionsScope(
                              collections: _userCollections,
                              child: FolderAvailabilityScope(
                                service: _folderAvailabilityService,
                                child: VolumeHudOverlay(
                                  controller: _volumeHudController,
                                  engine: effectiveEngine,
                                  settingsStore: _settingsStore,
                                  child: child!,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                home: _miniPlayerController.isMini
                    ? MiniPlayerView(
                        controller: _miniPlayerController,
                        playbackController: effectiveController,
                        lyricsController: _lyricsController,
                        onCloseRequested:
                            _windowLifecycle.handleMiniCloseRequested,
                      )
                    : _fileDropService.wrapTarget(
                        enabled: !_miniPlayerController.isMini,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            AppShell(
                              engine: effectiveEngine,
                              controller: effectiveController,
                              repository: effectiveRepo,
                              scanService: effectiveScanService,
                              dataCache: _dataCache,
                              settingsStore: _settingsStore,
                              navigator: _navigator,
                              sessionStore: _sessionStore,
                              directoryPicker: widget.directoryPicker,
                              audioSettingsApplier: _audioSettingsApplier,
                              artistNameStore: _artistNameStore,
                              eqController: _eqController,
                              userCollections: _userCollections,
                              lyricsController: _lyricsController,
                              windowService: widget.windowService,
                              miniPlayerController: _miniPlayerController,
                              trayWindowController: _trayWindowController,
                              startupController: widget.startupController,
                              startupReport: widget.startupReport,
                              startupReportHandled: _startupReportHandled,
                              onStartupReportHandled: () {
                                _startupReportHandled = true;
                              },
                              onOpenLogsFolder: widget.onOpenLogsFolder,
                              onOpenBackupsFolder: widget.onOpenBackupsFolder,
                              onOpenFolder: widget.onOpenFolder,
                              folderAvailabilityService:
                                  _folderAvailabilityService,
                            ),
                            DropOverlay(
                              isDragging: _isDraggingFiles,
                              reduceMotion: _settingsStore.settings.reduceMotion,
                            ),
                            if (_showIntro)
                              IntroOverlay(
                                key: const Key('intro_overlay'),
                                userName: _settingsStore.settings.userName,
                                reduceMotion:
                                    _settingsStore.settings.reduceMotion,
                                onFinished: () {
                                  if (!mounted || !_showIntro) return;
                                  setState(() => _showIntro = false);
                                },
                              ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ModalRouteObserver extends NavigatorObserver {
  int _popupDepth = 0;
  bool get hasPopupRoute => _popupDepth > 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _popupDepth++;
  }
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && _popupDepth > 0) _popupDepth--;
  }
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && _popupDepth > 0) _popupDepth--;
  }
}
