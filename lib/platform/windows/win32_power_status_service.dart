import 'dart:ffi';
import 'dart:io';

import 'package:win32/win32.dart';

import '../../diagnostics/app_logger.dart';
import '../power_status_service.dart';

/// Windows implementation of [PowerStatusService] using `GetSystemPowerStatus`.
class Win32PowerStatusService implements PowerStatusService {
  final AppLogger _logger;
  bool _loggedErrorOnce = false;

  /// Creates a [Win32PowerStatusService].
  Win32PowerStatusService({AppLogger? logger})
      : _logger = logger ?? AppLogger.instance;

  @override
  Future<PowerSourceStatus> getPowerStatus() async {
    if (!Platform.isWindows) {
      return PowerSourceStatus.pluggedIn;
    }

    try {
      final heapResult = GetProcessHeap();
      final heap = heapResult.value;
      if (heap.isNull) {
        _logOnce(
          'GetProcessHeap returned null (error=${heapResult.error})',
        );
        return PowerSourceStatus.pluggedIn;
      }

      final rawPtr = HeapAlloc(
        heap,
        HEAP_ZERO_MEMORY,
        sizeOf<SYSTEM_POWER_STATUS>(),
      );
      if (rawPtr == nullptr) {
        _logOnce('HeapAlloc returned nullptr for SYSTEM_POWER_STATUS');
        return PowerSourceStatus.pluggedIn;
      }

      final status = rawPtr.cast<SYSTEM_POWER_STATUS>();
      try {
        final result = GetSystemPowerStatus(status);
        if (!result.value) {
          _logOnce(
            'GetSystemPowerStatus returned false (error=${result.error})',
          );
          return PowerSourceStatus.pluggedIn;
        }
        return resolveWindowsPowerStatus(
          acLineStatus: status.ref.ACLineStatus,
          batteryFlag: status.ref.BatteryFlag,
        );
      } finally {
        HeapFree(heap, HEAP_NONE, rawPtr);
      }
    } catch (e, st) {
      if (!_loggedErrorOnce) {
        _loggedErrorOnce = true;
        _logger.warn(
          'PowerStatus',
          'GetSystemPowerStatus failed (${e.runtimeType})',
          e,
          st,
        );
      }
      return PowerSourceStatus.pluggedIn;
    }
  }

  void _logOnce(String message) {
    if (_loggedErrorOnce) return;
    _loggedErrorOnce = true;
    _logger.warn('PowerStatus', message);
  }
}
