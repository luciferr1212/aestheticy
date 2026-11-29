/// Abstract contract for configuring OS login autostart ("Start with Windows").
abstract interface class StartupService {
  /// Whether toggling OS login autostart is currently permitted.
  bool get isSupported;

  /// Whether autostart registry writes are disabled because the app is running
  /// in debug mode.
  bool get isBlockedInDebugMode;

  /// Queries the OS for whether autostart is currently enabled.
  Future<bool> isEnabled();

  /// Enables or disables OS login autostart. Returns `true` on success.
  Future<bool> setEnabled(bool enabled);
}
