import '../../core/result.dart';

/// Maximum allowed characters for the greeting user name (matches legacy
/// `WelcomeView` and `SettingsView`).
const int kWelcomeMaxUserNameLength = 40;

/// Lifecycle phase rendered by `V2WelcomeScreen`.
enum WelcomePhase {
  /// First-run / zero library folders configured.
  noFolders,

  /// A folder scan or rescan is actively running in `ScanService`.
  scanning,

  /// Adding a folder or scanning failed with a typed [AppError].
  scanError,

  /// One or more folders are configured, scanning is idle, and zero tracks
  /// exist in the library index.
  emptyLibrary,

  /// One or more folders and tracks exist in the library index.
  ready,
}

/// Immutable read-only view-model snapshot exposed by `WelcomeController` to
/// `lib/ui_v2/screens/welcome/`.
class WelcomeState {
  /// Current lifecycle phase.
  final WelcomePhase phase;

  /// Number of configured library folders.
  final int folderCount;

  /// Number of indexed tracks in the library repository.
  final int trackCount;

  /// Persisted greeting user name from `SettingsStore`.
  final String savedUserName;

  /// Whether the first-run name input field should be displayed (true when
  /// [savedUserName] is empty, matching legacy `WelcomeView`).
  final bool showNameField;

  /// Whether a directory picker dialog is currently open.
  final bool isPickingFolder;

  /// Whether `ScanService` is currently scanning.
  final bool isScanning;

  /// Discovered audio files in the active scan.
  final int scanFound;

  /// Processed audio files in the active scan.
  final int scanProcessed;

  /// Skipped / errored audio files in the active scan.
  final int scanErrors;

  /// Most recent folder-add or scan error, if any.
  final AppError? lastError;

  /// Creates an immutable [WelcomeState].
  const WelcomeState({
    required this.phase,
    this.folderCount = 0,
    this.trackCount = 0,
    this.savedUserName = '',
    this.showNameField = true,
    this.isPickingFolder = false,
    this.isScanning = false,
    this.scanFound = 0,
    this.scanProcessed = 0,
    this.scanErrors = 0,
    this.lastError,
  });

  /// Whether active scan progress has a known total (`scanFound > 0`).
  bool get isDeterminateProgress => isScanning && scanFound > 0;

  /// Normalized scan progress in `[0.0, 1.0]`.
  double get scanProgressFraction {
    if (scanFound <= 0) return 0.0;
    return (scanProcessed / scanFound).clamp(0.0, 1.0);
  }

  /// Integer scan completion percentage in `0..100`.
  int get scanProgressPercent =>
      (scanProgressFraction * 100.0).round().clamp(0, 100);

  /// Whether the primary "Add folder" action is currently interactive.
  bool get canAddFolder => !isPickingFolder && !isScanning;

  /// Whether the "Rescan" action is currently interactive.
  bool get canRescan => folderCount > 0 && !isPickingFolder && !isScanning;

  /// Whether the library has folders and indexed tracks ready.
  bool get isReady => phase == WelcomePhase.ready;
}
