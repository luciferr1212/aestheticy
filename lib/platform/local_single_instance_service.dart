import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../diagnostics/app_logger.dart';
import 'single_instance_service.dart';

/// Factory for binding the primary loopback [ServerSocket] (injectable in tests).
typedef SingleInstanceServerFactory = Future<ServerSocket> Function(
  InternetAddress address,
  int port,
);

/// File-lock + loopback-socket single-instance coordinator.
///
/// Primary ownership is decided solely by a non-blocking OS exclusive lock on
/// `<dir>/instance.lock` held for the lifetime of the process. The primary
/// binds an ephemeral loopback TCP server (`127.0.0.1:0`) and atomically writes
/// `<dir>/instance.json` (`{pid, port, token}`).
class LocalSingleInstanceService implements SingleInstanceService {
  /// Default maximum incoming/outgoing JSON message size in bytes (64 KB).
  static const int defaultMaxMessageBytes = 64 * 1024;

  /// Default maximum buffered arg batches retained before the first listener attaches.
  static const int defaultMaxBufferedBatches = 200;

  /// Default maximum total buffered paths retained before the first listener attaches.
  static const int defaultMaxBufferedPaths = 2000;

  static const String _lockFileName = 'instance.lock';
  static const String _infoFileName = 'instance.json';

  final Directory? _explicitDirectory;
  final Future<Directory> Function()? directoryProvider;
  final Duration secondaryRetryTimeout;
  final Duration secondaryRetryInterval;
  final Duration clientTimeout;
  final Duration serverClientTimeout;
  final int maxMessageBytes;
  final int maxBufferedBatches;
  final int maxBufferedPaths;
  final SingleInstanceServerFactory _serverFactory;
  final AppLogger _logger;

  late final StreamController<List<String>> _incomingArgsController =
      StreamController<List<String>>.broadcast(
    onListen: _onIncomingArgsListen,
  );
  final List<List<String>> _pendingArgBatches = [];
  int _pendingArgPaths = 0;
  bool _firstListenerAttached = false;
  bool _flushScheduled = false;

  Directory? _directory;
  RandomAccessFile? _lockFile;
  ServerSocket? _server;
  String? _token;
  bool _disposed = false;

  /// Creates a [LocalSingleInstanceService] with optional injected
  /// [directory] or [directoryProvider] (for isolated tests).
  LocalSingleInstanceService({
    Directory? directory,
    this.directoryProvider,
    this.secondaryRetryTimeout = const Duration(seconds: 3),
    this.secondaryRetryInterval = const Duration(milliseconds: 100),
    this.clientTimeout = const Duration(seconds: 2),
    this.serverClientTimeout = const Duration(seconds: 2),
    this.maxMessageBytes = defaultMaxMessageBytes,
    this.maxBufferedBatches = defaultMaxBufferedBatches,
    this.maxBufferedPaths = defaultMaxBufferedPaths,
    SingleInstanceServerFactory? serverFactory,
    AppLogger? logger,
  })  : _explicitDirectory = directory,
        _serverFactory = serverFactory ?? ServerSocket.bind,
        _logger = logger ?? AppLogger.instance;

  @override
  Stream<List<String>> get incomingArgs => _incomingArgsController.stream;

  /// Bound loopback port if this instance is the active primary, else `null`.
  int? get boundPort => _server?.port;

  Future<Directory> _resolveDirectory() async {
    if (_directory != null) return _directory!;
    if (_explicitDirectory != null) {
      _directory = _explicitDirectory;
    } else if (directoryProvider != null) {
      _directory = await directoryProvider!();
    } else {
      final supportDir = await getApplicationSupportDirectory();
      _directory = Directory(p.join(supportDir.path, 'Aestheticy'));
    }
    if (!_directory!.existsSync()) {
      _directory!.createSync(recursive: true);
    }
    return _directory!;
  }

  @override
  Future<SingleInstanceAcquireResult> acquireOrForward(
    List<String> args,
  ) async {
    if (_disposed) return const SingleInstanceSecondaryFailed();

    final dir = await _resolveDirectory();
    if (_tryAcquireLock(dir)) {
      return _becomePrimary(dir);
    }

    final deadline = DateTime.now().add(secondaryRetryTimeout);
    while (!_disposed) {
      final info = _readInstanceInfo(dir);
      if (info != null) {
        final forwarded = await _forwardToPrimary(info.port, info.token, args);
        if (forwarded) {
          return const SingleInstanceSecondaryForwarded();
        }
      }

      // If primary exited or instance.json was stale, try taking over ownership.
      if (_tryAcquireLock(dir)) {
        return _becomePrimary(dir);
      }

      if (!DateTime.now().isBefore(deadline)) {
        break;
      }
      await Future<void>.delayed(secondaryRetryInterval);
    }

    if (!_disposed && _tryAcquireLock(dir)) {
      return _becomePrimary(dir);
    }

    _logger.warn(
      'SingleInstance',
      'Secondary launch could not reach primary instance; exiting quietly',
    );
    return const SingleInstanceSecondaryFailed();
  }

  bool _tryAcquireLock(Directory dir) {
    if (_lockFile != null) return true;
    final lockFile = File(p.join(dir.path, _lockFileName));
    RandomAccessFile? raf;
    try {
      raf = lockFile.openSync(mode: FileMode.append);
      raf.lockSync(FileLock.exclusive);
      _lockFile = raf;
      return true;
    } catch (e, st) {
      _logger.debug(
        'SingleInstance',
        'Lock currently held by another instance (${e.runtimeType})',
        e,
        st,
      );
      if (raf != null) {
        try {
          raf.closeSync();
        } catch (closeErr, closeSt) {
          _logger.debug(
            'SingleInstance',
            'Failed closing unacquired lock handle (${closeErr.runtimeType})',
            closeErr,
            closeSt,
          );
        }
      }
      return false;
    }
  }

  Future<SingleInstanceAcquireResult> _becomePrimary(Directory dir) async {
    ServerSocket? server;
    try {
      server = await _serverFactory(InternetAddress.loopbackIPv4, 0);
      final token = _generateToken();
      _server = server;
      _token = token;

      server.listen(
        (socket) => unawaited(_handleClient(socket)),
        onError: (Object error, StackTrace st) {
          _logger.warn(
            'SingleInstance',
            'Server socket error: ${error.runtimeType}',
            error,
            st,
          );
        },
      );

      _writeInstanceInfoAtomically(
        dir,
        pid: pid,
        port: server.port,
        token: token,
      );
      _logger.info(
        'SingleInstance',
        'Acquired primary instance lock (port=${server.port})',
      );
      return SingleInstancePrimary(port: server.port);
    } catch (e, st) {
      _logger.error(
        'SingleInstance',
        'Failed initializing primary single-instance server; continuing standalone (${e.runtimeType})',
        e,
        st,
      );
      await _cleanupFailedPrimary(dir, server);
      return const SingleInstanceStandalone();
    }
  }

  Future<void> _cleanupFailedPrimary(Directory dir, ServerSocket? server) async {
    final activeServer = _server ?? server;
    _server = null;
    _token = null;
    if (activeServer != null) {
      try {
        await activeServer.close();
      } catch (e, st) {
        _logger.debug(
          'SingleInstance',
          'Error closing server socket during primary rollback (${e.runtimeType})',
          e,
          st,
        );
      }
    }

    final infoFile = File(p.join(dir.path, _infoFileName));
    try {
      if (infoFile.existsSync()) {
        infoFile.deleteSync();
      }
    } catch (e, st) {
      _logger.debug(
        'SingleInstance',
        'Could not delete partial instance.json during primary rollback (${e.runtimeType})',
        e,
        st,
      );
    }

    final lockFile = _lockFile;
    _lockFile = null;
    if (lockFile != null) {
      try {
        lockFile.unlockSync();
      } catch (e, st) {
        _logger.debug(
          'SingleInstance',
          'Failed unlocking instance.lock during primary rollback (${e.runtimeType})',
          e,
          st,
        );
      }
      try {
        lockFile.closeSync();
      } catch (e, st) {
        _logger.debug(
          'SingleInstance',
          'Failed closing instance.lock during primary rollback (${e.runtimeType})',
          e,
          st,
        );
      }
    }
  }

  String _generateToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  void _writeInstanceInfoAtomically(
    Directory dir, {
    required int pid,
    required int port,
    required String token,
  }) {
    final target = File(p.join(dir.path, _infoFileName));
    final temp = File(
      p.join(dir.path, '$_infoFileName.tmp.$pid.${DateTime.now().microsecondsSinceEpoch}'),
    );
    final payload = jsonEncode(<String, Object?>{
      'pid': pid,
      'port': port,
      'token': token,
    });

    try {
      temp.writeAsStringSync(payload, flush: true);
      for (var attempt = 0; attempt < 5; attempt++) {
        try {
          temp.renameSync(target.path);
          return;
        } on FileSystemException catch (e, st) {
          if (attempt == 4) {
            _logger.warn(
              'SingleInstance',
              'Atomic rename of instance.json failed (${e.runtimeType})',
              e,
              st,
            );
            rethrow;
          }
          sleep(const Duration(milliseconds: 20));
        }
      }
    } finally {
      if (temp.existsSync()) {
        try {
          temp.deleteSync();
        } catch (_) {
          // ignore-silent: cleanup of temporary instance.json staging file
        }
      }
    }
  }

  _InstanceInfo? _readInstanceInfo(Directory dir) {
    final file = File(p.join(dir.path, _infoFileName));
    try {
      if (!file.existsSync()) return null;
      final raw = file.readAsStringSync();
      if (raw.isEmpty || raw.length > 4096) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final port = decoded['port'];
      final token = decoded['token'];
      if (port is! int || port < 1 || port > 65535) return null;
      if (token is! String || token.isEmpty) return null;
      return _InstanceInfo(port: port, token: token);
    } catch (e, st) {
      _logger.debug(
        'SingleInstance',
        'Ignoring unreadable or stale instance.json (${e.runtimeType})',
        e,
        st,
      );
      return null;
    }
  }

  Future<bool> _forwardToPrimary(
    int port,
    String token,
    List<String> args,
  ) async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: clientTimeout,
      );
      final lineBytes = _encodeBoundedPayload(token, args);
      socket.add(lineBytes);
      await socket.flush().timeout(clientTimeout);

      final response = await _readResponseLine(socket, clientTimeout);
      return response == 'ok';
    } catch (e, st) {
      _logger.debug(
        'SingleInstance',
        'Forward attempt to port $port failed (${e.runtimeType})',
        e,
        st,
      );
      return false;
    } finally {
      socket?.destroy();
    }
  }

  List<int> _encodeBoundedPayload(String token, List<String> args) {
    var count = args.length;
    while (true) {
      final line = '${jsonEncode(<String, Object?>{
        'token': token,
        'args': args.sublist(0, count),
      })}\n';
      final bytes = utf8.encode(line);
      if (bytes.length <= maxMessageBytes || count == 0) {
        return bytes;
      }
      count = count > 1 ? count ~/ 2 : 0;
    }
  }

  Future<String?> _readResponseLine(Socket socket, Duration timeout) async {
    final buffer = <int>[];
    final completer = Completer<String?>();
    late final StreamSubscription<List<int>> sub;
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    });

    sub = socket.listen(
      (chunk) {
        for (final byte in chunk) {
          if (byte == 0x0A) {
            if (!completer.isCompleted) {
              completer.complete(
                utf8.decode(buffer, allowMalformed: true).trim(),
              );
            }
            return;
          }
          buffer.add(byte);
          if (buffer.length > 64) {
            if (!completer.isCompleted) {
              completer.complete(null);
            }
            return;
          }
        }
      },
      onError: (Object e, StackTrace st) {
        _logger.debug(
          'SingleInstance',
          'Response stream error (${e.runtimeType})',
          e,
          st,
        );
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(
            utf8.decode(buffer, allowMalformed: true).trim(),
          );
        }
      },
      cancelOnError: true,
    );

    try {
      return await completer.future;
    } finally {
      timer.cancel();
      await sub.cancel();
    }
  }

  Future<void> _handleClient(Socket socket) async {
    try {
      if (_disposed) return;
      if (socket.remoteAddress != InternetAddress.loopbackIPv4) {
        _logger.warn(
          'SingleInstance',
          'Rejected non-loopback connection',
        );
        return;
      }

      final lineBytes = await _readBoundedRequestLine(socket);
      if (lineBytes == null) {
        return;
      }

      final rawJson = utf8.decode(lineBytes, allowMalformed: false);
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        _logger.warn('SingleInstance', 'Ignored non-object IPC payload');
        return;
      }

      final incomingToken = decoded['token'];
      final expectedToken = _token;
      if (incomingToken is! String ||
          expectedToken == null ||
          !_constantTimeEquals(incomingToken, expectedToken)) {
        _logger.warn('SingleInstance', 'Rejected IPC message with invalid token');
        return;
      }

      final rawArgs = decoded['args'];
      if (rawArgs is! List) {
        _logger.warn('SingleInstance', 'Ignored IPC payload with invalid args field');
        return;
      }

      final parsedArgs = rawArgs.whereType<String>().toList(growable: false);
      if (!_disposed && !_incomingArgsController.isClosed) {
        _enqueueIncomingArgs(parsedArgs);
      }
      socket.add(utf8.encode('ok\n'));
      await socket.flush().timeout(serverClientTimeout);
    } catch (e, st) {
      _logger.warn(
        'SingleInstance',
        'Rejected malformed IPC connection (${e.runtimeType})',
        e,
        st,
      );
    } finally {
      socket.destroy();
    }
  }

  Future<List<int>?> _readBoundedRequestLine(Socket socket) async {
    final buffer = <int>[];
    final completer = Completer<List<int>?>();
    var timedOut = false;
    var oversized = false;

    late final StreamSubscription<List<int>> sub;
    final timer = Timer(serverClientTimeout, () {
      timedOut = true;
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    });

    sub = socket.listen(
      (chunk) {
        for (final byte in chunk) {
          if (byte == 0x0A) {
            if (!completer.isCompleted) {
              completer.complete(buffer);
            }
            return;
          }
          if (byte == 0x0D) {
            continue;
          }
          buffer.add(byte);
          if (buffer.length > maxMessageBytes) {
            oversized = true;
            if (!completer.isCompleted) {
              completer.complete(null);
            }
            return;
          }
        }
      },
      onError: (Object e, StackTrace st) {
        _logger.warn(
          'SingleInstance',
          'Client socket read error (${e.runtimeType})',
          e,
          st,
        );
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(buffer.isEmpty ? null : buffer);
        }
      },
      cancelOnError: true,
    );

    try {
      final result = await completer.future;
      if (timedOut) {
        _logger.warn('SingleInstance', 'Timed out waiting for IPC message');
      } else if (oversized) {
        _logger.warn(
          'SingleInstance',
          'Rejected oversized IPC message (> $maxMessageBytes bytes)',
        );
      }
      return result;
    } finally {
      timer.cancel();
      await sub.cancel();
    }
  }

  static bool _constantTimeEquals(String a, String b) {
    final aUnits = utf8.encode(a);
    final bUnits = utf8.encode(b);
    var diff = aUnits.length ^ bUnits.length;
    final minLen = aUnits.length < bUnits.length ? aUnits.length : bUnits.length;
    for (var i = 0; i < minLen; i++) {
      diff |= aUnits[i] ^ bUnits[i];
    }
    return diff == 0;
  }

  void _onIncomingArgsListen() {
    if (_disposed || _incomingArgsController.isClosed) return;
    if (_firstListenerAttached || _flushScheduled) return;
    _flushScheduled = true;
    scheduleMicrotask(_flushPendingArgBatches);
  }

  void _flushPendingArgBatches() {
    _flushScheduled = false;
    if (_disposed || _incomingArgsController.isClosed) return;
    if (!_incomingArgsController.hasListener) return;

    _firstListenerAttached = true;
    if (_pendingArgBatches.isEmpty) return;

    final batches = List<List<String>>.of(_pendingArgBatches);
    _pendingArgBatches.clear();
    _pendingArgPaths = 0;

    for (final batch in batches) {
      if (_disposed ||
          _incomingArgsController.isClosed ||
          !_incomingArgsController.hasListener) {
        break;
      }
      _incomingArgsController.add(batch);
    }
  }

  void _enqueueIncomingArgs(List<String> parsedArgs) {
    if (_disposed || _incomingArgsController.isClosed) return;
    if (_firstListenerAttached &&
        _incomingArgsController.hasListener &&
        _pendingArgBatches.isEmpty) {
      _incomingArgsController.add(parsedArgs);
      return;
    }

    _pendingArgBatches.add(parsedArgs);
    _pendingArgPaths += parsedArgs.length;

    var droppedBatches = 0;
    var droppedPaths = 0;
    while (_pendingArgBatches.length > maxBufferedBatches ||
        (_pendingArgBatches.length > 1 &&
            _pendingArgPaths > maxBufferedPaths)) {
      final oldest = _pendingArgBatches.removeAt(0);
      _pendingArgPaths -= oldest.length;
      droppedBatches++;
      droppedPaths += oldest.length;
    }

    if (_pendingArgBatches.length == 1 &&
        _pendingArgPaths > maxBufferedPaths) {
      final oldest = _pendingArgBatches.removeAt(0);
      _pendingArgPaths = 0;
      droppedBatches++;
      droppedPaths += oldest.length;
    }

    if (droppedBatches > 0) {
      _logger.warn(
        'SingleInstance',
        'Dropped $droppedBatches oldest buffered arg batch(es) ($droppedPaths paths) exceeding cap ($maxBufferedBatches batches / $maxBufferedPaths paths)',
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _pendingArgBatches.clear();
    _pendingArgPaths = 0;

    final server = _server;
    _server = null;
    if (server != null) {
      try {
        await server.close();
      } catch (e, st) {
        _logger.debug(
          'SingleInstance',
          'Error closing IPC server socket (${e.runtimeType})',
          e,
          st,
        );
      }
    }

    if (_lockFile != null) {
      final dir = _directory;
      final token = _token;
      if (dir != null && token != null) {
        final info = _readInstanceInfo(dir);
        if (info != null && info.token == token) {
          final infoFile = File(p.join(dir.path, _infoFileName));
          try {
            if (infoFile.existsSync()) {
              infoFile.deleteSync();
            }
          } catch (e, st) {
            _logger.debug(
              'SingleInstance',
              'Could not delete instance.json on shutdown (${e.runtimeType})',
              e,
              st,
            );
          }
        }
      }

      try {
        _lockFile!.unlockSync();
      } catch (e, st) {
        _logger.debug(
          'SingleInstance',
          'Failed unlocking instance.lock (${e.runtimeType})',
          e,
          st,
        );
      }
      try {
        _lockFile!.closeSync();
      } catch (e, st) {
        _logger.debug(
          'SingleInstance',
          'Failed closing instance.lock (${e.runtimeType})',
          e,
          st,
        );
      }
      _lockFile = null;
    }

    if (!_incomingArgsController.isClosed) {
      await _incomingArgsController.close();
    }
  }
}

class _InstanceInfo {
  final int port;
  final String token;

  const _InstanceInfo({required this.port, required this.token});
}
