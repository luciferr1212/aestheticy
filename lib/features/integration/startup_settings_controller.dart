import 'package:flutter/foundation.dart';

import '../../platform/startup_service.dart';

/// UI-facing controller wrapping [StartupService] so UI widgets never import
/// `lib/platform/`.
class StartupSettingsController extends ChangeNotifier {
  final StartupService startupService;

  bool _isEnabled = false;
  bool _isLoading = true;

  /// Creates a [StartupSettingsController].
  StartupSettingsController({
    required this.startupService,
  });

  /// Whether toggling autostart is supported in the current build & OS.
  bool get isSupported => startupService.isSupported;

  /// Whether autostart is disabled specifically because this is a debug build.
  bool get isBlockedInDebugMode => startupService.isBlockedInDebugMode;

  /// Current autostart status read from the OS registry.
  bool get isEnabled => _isEnabled;

  /// Whether the initial registry query is still running.
  bool get isLoading => _isLoading;

  /// Reads the current autostart state from [StartupService].
  Future<void> refresh() async {
    _isLoading = true;
    notifyListeners();
    try {
      _isEnabled = await startupService.isEnabled();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates autostart state in the OS and refreshes the cached value.
  Future<bool> setEnabled(bool enabled) async {
    if (!startupService.isSupported) return false;
    final ok = await startupService.setEnabled(enabled);
    _isEnabled = await startupService.isEnabled();
    notifyListeners();
    return ok;
  }
}
