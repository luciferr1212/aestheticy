/// Host power-source state used for battery-aware visual quality adjustments.
enum PowerSourceStatus {
  /// Connected to AC power, desktop without battery, or unknown/error fallback.
  pluggedIn,

  /// Actively running on battery power.
  onBattery,
}

/// Maps Win32 `SYSTEM_POWER_STATUS` fields (`ACLineStatus` and `BatteryFlag`)
/// to a [PowerSourceStatus].
///
/// Desktops without a battery (`BatteryFlag` bit `128` set) and unknown states
/// (`255`) are always treated as [PowerSourceStatus.pluggedIn].
PowerSourceStatus resolveWindowsPowerStatus({
  required int acLineStatus,
  required int batteryFlag,
}) {
  const int batteryFlagNoSystemBattery = 128;
  const int statusUnknown = 255;
  const int acLineOffline = 0;

  if (batteryFlag == statusUnknown ||
      (batteryFlag & batteryFlagNoSystemBattery) != 0) {
    return PowerSourceStatus.pluggedIn;
  }
  if (acLineStatus == acLineOffline) {
    return PowerSourceStatus.onBattery;
  }
  return PowerSourceStatus.pluggedIn;
}

/// Abstract OS power-status query service.
abstract class PowerStatusService {
  /// Queries the host OS power source.
  ///
  /// Any error, unknown status, or absence of a battery returns
  /// [PowerSourceStatus.pluggedIn].
  Future<PowerSourceStatus> getPowerStatus();
}
