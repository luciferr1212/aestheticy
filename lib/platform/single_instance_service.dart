import 'dart:async';

/// Outcome of [SingleInstanceService.acquireOrForward].
sealed class SingleInstanceAcquireResult {
  const SingleInstanceAcquireResult();
}

/// This process acquired the primary single-instance lock and opened its
/// local IPC server on [port].
final class SingleInstancePrimary extends SingleInstanceAcquireResult {
  /// Loopback TCP port bound by the primary server.
  final int port;

  /// Creates a [SingleInstancePrimary] result.
  const SingleInstancePrimary({required this.port});
}

/// A running primary instance received and acknowledged the forwarded CLI args.
final class SingleInstanceSecondaryForwarded extends SingleInstanceAcquireResult {
  /// Creates a [SingleInstanceSecondaryForwarded] result.
  const SingleInstanceSecondaryForwarded();
}

/// Another instance holds the primary lock, and forwarding failed or timed out.
final class SingleInstanceSecondaryFailed extends SingleInstanceAcquireResult {
  /// Creates a [SingleInstanceSecondaryFailed] result.
  const SingleInstanceSecondaryFailed();
}

/// Primary initialization failed unexpectedly; the app continues starting
/// normally without single-instance protection.
final class SingleInstanceStandalone extends SingleInstanceAcquireResult {
  /// Creates a [SingleInstanceStandalone] result.
  const SingleInstanceStandalone();
}

/// Abstract contract for single-instance enforcement and secondary arg forwarding.
abstract interface class SingleInstanceService {
  /// Stream of raw argument lists forwarded by secondary launches.
  Stream<List<String>> get incomingArgs;

  /// Attempts to acquire primary ownership, or forwards [args] to the running
  /// primary instance if one already exists.
  Future<SingleInstanceAcquireResult> acquireOrForward(List<String> args);

  /// Releases lock, socket, and stream resources.
  Future<void> dispose();
}

/// No-op [SingleInstanceService] used in tests and non-desktop environments.
class NoopSingleInstanceService implements SingleInstanceService {
  final StreamController<List<String>> _controller =
      StreamController<List<String>>.broadcast();

  @override
  Stream<List<String>> get incomingArgs => _controller.stream;

  @override
  Future<SingleInstanceAcquireResult> acquireOrForward(
    List<String> args,
  ) async =>
      const SingleInstancePrimary(port: 0);

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
