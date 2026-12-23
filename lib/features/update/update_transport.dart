/// Hardened HTTPS-only update transport with manual redirect validation,
/// strict GitHub host allowlist, streaming byte limits, and atomic `.part`
/// staging.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../diagnostics/app_logger.dart';
import 'update_config.dart';

/// Machine-readable transport error categories for logging and localized UI.
enum UpdateTransportErrorCode {
  insecureScheme,
  disallowedHost,
  tooManyRedirects,
  redirectLoop,
  invalidRedirect,
  httpStatus,
  sizeExceeded,
  sizeMismatch,
  timeout,
  cancelled,
  network,
  io,
}

/// Typed exception thrown by [UpdateTransport] implementations.
final class UpdateTransportException implements Exception {
  /// Error category.
  final UpdateTransportErrorCode code;

  /// Diagnostic message (never shown verbatim to users).
  final String message;

  /// Optional HTTP status code when [code] is [UpdateTransportErrorCode.httpStatus].
  final int? statusCode;

  /// Creates an [UpdateTransportException].
  const UpdateTransportException(
    this.code,
    this.message, {
    this.statusCode,
  });

  @override
  String toString() => statusCode != null
      ? 'UpdateTransportException(${code.name}, HTTP $statusCode): $message'
      : 'UpdateTransportException(${code.name}): $message';
}

/// Cooperative cancellation token for in-flight update downloads.
class UpdateCancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  /// Whether cancellation has been requested.
  bool get isCancelled => _cancelled;

  /// Requests cancellation and notifies any registered listeners once.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final copy = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final listener in copy) {
      listener();
    }
  }

  /// Registers a callback invoked immediately if already cancelled or upon [cancel].
  void addListener(void Function() listener) {
    if (_cancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  /// Unregisters a previously added listener.
  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }
}

final RegExp _dnsLabelPattern = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');

/// Validates whether [host] belongs to the strict update host allowlist:
/// `{github.com, objects.githubusercontent.com, release-assets.githubusercontent.com, *.githubusercontent.com}`.
bool isAllowedUpdateHost(String host) {
  final normalized = host.trim().toLowerCase();
  if (normalized.isEmpty ||
      normalized.startsWith('.') ||
      normalized.endsWith('.') ||
      normalized.contains('..')) {
    return false;
  }
  if (normalized == 'github.com' ||
      normalized == 'objects.githubusercontent.com' ||
      normalized == 'release-assets.githubusercontent.com') {
    return true;
  }
  const suffix = '.githubusercontent.com';
  if (!normalized.endsWith(suffix)) return false;
  final prefix = normalized.substring(0, normalized.length - suffix.length);
  if (prefix.isEmpty) return false;
  final labels = prefix.split('.');
  return labels.every(_dnsLabelPattern.hasMatch);
}

/// Strictly validates an update request or redirect hop [uri].
///
/// Enforces HTTPS only, default port (443), no embedded credentials, and an
/// allowlisted GitHub host via [isAllowedUpdateHost].
void validateUpdateHopUri(Uri uri) {
  if (uri.scheme.toLowerCase() != 'https') {
    throw UpdateTransportException(
      UpdateTransportErrorCode.insecureScheme,
      'Rejected non-HTTPS update URI scheme: ${uri.scheme}',
    );
  }
  if (uri.userInfo.isNotEmpty) {
    throw const UpdateTransportException(
      UpdateTransportErrorCode.disallowedHost,
      'Rejected update URI containing embedded user credentials',
    );
  }
  if (uri.hasPort && uri.port != 443) {
    throw UpdateTransportException(
      UpdateTransportErrorCode.disallowedHost,
      'Rejected non-443 update URI port: ${uri.port}',
    );
  }
  if (!isAllowedUpdateHost(uri.host)) {
    throw UpdateTransportException(
      UpdateTransportErrorCode.disallowedHost,
      'Rejected non-allowlisted update host: ${uri.host}',
    );
  }
}

/// Abstract network transport for fetching signed manifests and installers.
abstract class UpdateTransport {
  /// Fetches a bounded response body (e.g., `latest.json` or `latest.json.sig`).
  Future<Uint8List> getBytes(
    Uri uri, {
    required int maxBytes,
    Duration? timeout,
  });

  /// Streams an installer download to `<dest>.part`, enforcing [maxBytes] (and
  /// optional exact [expectedBytes]) before atomically renaming to [dest].
  Future<void> download(
    Uri uri,
    File dest, {
    required int maxBytes,
    int? expectedBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    UpdateCancelToken? cancel,
  });
}

/// Hardened `dart:io` [HttpClient] implementation of [UpdateTransport].
///
/// Security properties:
/// - HTTPS only; rejects HTTP downgrades on initial request and every redirect hop.
/// - Follows redirects manually (max 5) and validates every hop's host against
///   [isAllowedUpdateHost], rejecting loops and disallowed hosts.
/// - Disables transparent auto-decompression (`autoUncompress = false`) so
///   signed bytes remain exact and byte caps cannot be bypassed.
/// - Enforces connection (10 s) and idle (20 s) timeouts and streaming byte caps.
/// - Sends only `User-Agent: Aestheticy/<version>` with zero cookies/credentials.
/// - Writes installer downloads to `<dest>.part`, deleting partial files on any
///   error/cap/cancellation and renaming to [dest] only after full-length match.
class HttpUpdateTransport implements UpdateTransport {
  static const Duration defaultConnectionTimeout = Duration(seconds: 10);
  static const Duration defaultIdleTimeout = Duration(seconds: 20);
  static const int defaultMaxRedirects = 5;

  final String Function() userAgentProvider;
  final HttpClient Function() _httpClientFactory;
  final Duration connectionTimeout;
  final Duration idleTimeout;
  final int maxRedirects;

  /// Creates an [HttpUpdateTransport].
  HttpUpdateTransport({
    required this.userAgentProvider,
    HttpClient Function()? httpClientFactory,
    this.connectionTimeout = defaultConnectionTimeout,
    this.idleTimeout = defaultIdleTimeout,
    this.maxRedirects = defaultMaxRedirects,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new;

  @override
  Future<Uint8List> getBytes(
    Uri uri, {
    required int maxBytes,
    Duration? timeout,
  }) async {
    if (maxBytes <= 0) {
      throw const UpdateTransportException(
        UpdateTransportErrorCode.sizeExceeded,
        'maxBytes must be positive',
      );
    }

    final effectiveTimeout = timeout ?? idleTimeout;
    final client = _createClient();
    try {
      final response = await _openFollowingRedirects(
        client,
        uri,
        effectiveTimeout: effectiveTimeout,
      );

      if (response.contentLength > maxBytes) {
        await _drainSafely(response);
        throw UpdateTransportException(
          UpdateTransportErrorCode.sizeExceeded,
          'Response Content-Length ${response.contentLength} exceeds $maxBytes bytes',
        );
      }

      final builder = BytesBuilder(copy: false);
      var received = 0;

      final completer = Completer<Uint8List>();
      Timer? idleTimer;
      late final StreamSubscription<List<int>> sub;

      void fail(Object error, StackTrace st) {
        idleTimer?.cancel();
        if (!completer.isCompleted) {
          completer.completeError(error, st);
        }
        unawaited(sub.cancel());
      }

      void resetIdleTimer() {
        idleTimer?.cancel();
        idleTimer = Timer(effectiveTimeout, () {
          fail(
            const UpdateTransportException(
              UpdateTransportErrorCode.timeout,
              'Timed out while reading update response',
            ),
            StackTrace.current,
          );
        });
      }

      resetIdleTimer();
      sub = response.listen(
        (chunk) {
          resetIdleTimer();
          received += chunk.length;
          if (received > maxBytes) {
            fail(
              UpdateTransportException(
                UpdateTransportErrorCode.sizeExceeded,
                'Response exceeded $maxBytes byte limit',
              ),
              StackTrace.current,
            );
            return;
          }
          builder.add(chunk);
        },
        onError: (Object err, StackTrace st) {
          fail(
            UpdateTransportException(
              UpdateTransportErrorCode.network,
              'Network error while reading update response: ${err.runtimeType}',
            ),
            st,
          );
        },
        onDone: () {
          idleTimer?.cancel();
          if (!completer.isCompleted) {
            completer.complete(builder.takeBytes());
          }
        },
        cancelOnError: true,
      );

      return await completer.future;
    } on UpdateTransportException {
      rethrow;
    } on TimeoutException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'Update fetch timed out',
        e,
        st,
      );
      throw const UpdateTransportException(
        UpdateTransportErrorCode.timeout,
        'Update request timed out',
      );
    } on SocketException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'Network error during update fetch: ${e.runtimeType}',
        e,
        st,
      );
      throw UpdateTransportException(
        UpdateTransportErrorCode.network,
        'Network error: ${e.osError?.message ?? e.message}',
      );
    } on HttpException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'HTTP error during update fetch',
        e,
        st,
      );
      throw UpdateTransportException(
        UpdateTransportErrorCode.network,
        'HTTP error: ${e.message}',
      );
    } on HandshakeException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'TLS handshake failed during update fetch',
        e,
        st,
      );
      throw const UpdateTransportException(
        UpdateTransportErrorCode.network,
        'TLS handshake failed',
      );
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> download(
    Uri uri,
    File dest, {
    required int maxBytes,
    int? expectedBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    UpdateCancelToken? cancel,
  }) async {
    final hardCap = maxBytes < kUpdateMaxInstallerBytes
        ? maxBytes
        : kUpdateMaxInstallerBytes;
    if (hardCap <= 0) {
      throw const UpdateTransportException(
        UpdateTransportErrorCode.sizeExceeded,
        'Invalid download size cap',
      );
    }
    if (expectedBytes != null &&
        (expectedBytes <= 0 || expectedBytes > hardCap)) {
      throw UpdateTransportException(
        UpdateTransportErrorCode.sizeExceeded,
        'Expected size $expectedBytes is outside 1..$hardCap',
      );
    }
    if (cancel?.isCancelled ?? false) {
      throw const UpdateTransportException(
        UpdateTransportErrorCode.cancelled,
        'Download cancelled before starting',
      );
    }

    final effectiveMax = expectedBytes ?? hardCap;
    final partFile = File('${dest.path}.part');
    final client = _createClient();
    IOSink? sink;
    var renamed = false;

    try {
      final response = await _openFollowingRedirects(
        client,
        uri,
        effectiveTimeout: idleTimeout,
        cancel: cancel,
      );

      final contentLength = response.contentLength;
      if (contentLength > effectiveMax) {
        await _drainSafely(response);
        throw UpdateTransportException(
          UpdateTransportErrorCode.sizeExceeded,
          'Installer Content-Length $contentLength exceeds limit $effectiveMax',
        );
      }
      if (expectedBytes != null &&
          contentLength >= 0 &&
          contentLength != expectedBytes) {
        await _drainSafely(response);
        throw UpdateTransportException(
          UpdateTransportErrorCode.sizeMismatch,
          'Installer Content-Length $contentLength does not match expected $expectedBytes',
        );
      }

      if (!dest.parent.existsSync()) {
        await dest.parent.create(recursive: true);
      }
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      sink = partFile.openWrite(mode: FileMode.writeOnly);

      final totalForProgress = expectedBytes ??
          (contentLength >= 0 ? contentLength : null);
      var received = 0;

      final completer = Completer<void>();
      Timer? idleTimer;
      late final StreamSubscription<List<int>> sub;

      void fail(Object error, StackTrace st) {
        idleTimer?.cancel();
        if (!completer.isCompleted) {
          completer.completeError(error, st);
        }
        unawaited(sub.cancel());
      }

      void onCancelRequested() {
        fail(
          const UpdateTransportException(
            UpdateTransportErrorCode.cancelled,
            'Download cancelled by user',
          ),
          StackTrace.current,
        );
      }

      void resetIdleTimer() {
        idleTimer?.cancel();
        idleTimer = Timer(idleTimeout, () {
          fail(
            const UpdateTransportException(
              UpdateTransportErrorCode.timeout,
              'Timed out while downloading installer',
            ),
            StackTrace.current,
          );
        });
      }

      cancel?.addListener(onCancelRequested);
      resetIdleTimer();
      try {
        sub = response.listen(
          (chunk) {
            if (cancel?.isCancelled ?? false) {
              onCancelRequested();
              return;
            }
            resetIdleTimer();
            received += chunk.length;
            if (received > effectiveMax) {
              fail(
                UpdateTransportException(
                  UpdateTransportErrorCode.sizeExceeded,
                  'Download exceeded $effectiveMax byte limit',
                ),
                StackTrace.current,
              );
              return;
            }
            sink?.add(chunk);
            onProgress?.call(received, totalForProgress);
          },
          onError: (Object err, StackTrace st) {
            fail(
              UpdateTransportException(
                UpdateTransportErrorCode.network,
                'Network error while downloading installer: ${err.runtimeType}',
              ),
              st,
            );
          },
          onDone: () {
            idleTimer?.cancel();
            if (!completer.isCompleted) {
              completer.complete();
            }
          },
          cancelOnError: true,
        );

        await completer.future;
      } finally {
        idleTimer?.cancel();
        cancel?.removeListener(onCancelRequested);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (expectedBytes != null && received != expectedBytes) {
        throw UpdateTransportException(
          UpdateTransportErrorCode.sizeMismatch,
          'Downloaded $received bytes but manifest expects $expectedBytes bytes',
        );
      }
      if (received <= 0) {
        throw const UpdateTransportException(
          UpdateTransportErrorCode.sizeMismatch,
          'Downloaded installer file is empty',
        );
      }

      if (dest.existsSync()) {
        await dest.delete();
      }
      await partFile.rename(dest.path);
      renamed = true;
    } on UpdateTransportException {
      rethrow;
    } on TimeoutException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'Installer download timed out',
        e,
        st,
      );
      throw const UpdateTransportException(
        UpdateTransportErrorCode.timeout,
        'Installer download timed out',
      );
    } on SocketException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'Network error during installer download',
        e,
        st,
      );
      throw UpdateTransportException(
        UpdateTransportErrorCode.network,
        'Network error: ${e.osError?.message ?? e.message}',
      );
    } on HttpException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'HTTP error during installer download',
        e,
        st,
      );
      throw UpdateTransportException(
        UpdateTransportErrorCode.network,
        'HTTP error: ${e.message}',
      );
    } on FileSystemException catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'File system error during installer download',
        e,
        st,
      );
      throw UpdateTransportException(
        UpdateTransportErrorCode.io,
        'File system error: ${e.message}',
      );
    } finally {
      if (sink != null) {
        try {
          await sink.close();
        } catch (e, st) {
          AppLogger.instance.warn(
            'UpdateTransport',
            'Failed closing partial installer sink during cleanup',
            e,
            st,
          );
        }
      }
      if (!renamed) {
        await _deleteFileSafely(partFile);
      }
      client.close(force: true);
    }
  }

  HttpClient _createClient() {
    final client = _httpClientFactory();
    client.connectionTimeout = connectionTimeout;
    client.idleTimeout = idleTimeout;
    client.autoUncompress = false;
    client.userAgent = userAgentProvider();
    return client;
  }

  Future<HttpClientResponse> _openFollowingRedirects(
    HttpClient client,
    Uri initialUri, {
    required Duration effectiveTimeout,
    UpdateCancelToken? cancel,
  }) async {
    var currentUri = initialUri;
    final visited = <String>{};

    for (var hop = 0; hop <= maxRedirects; hop++) {
      if (cancel?.isCancelled ?? false) {
        throw const UpdateTransportException(
          UpdateTransportErrorCode.cancelled,
          'Update request cancelled',
        );
      }
      validateUpdateHopUri(currentUri);
      final normalized = currentUri.toString();
      if (!visited.add(normalized)) {
        throw UpdateTransportException(
          UpdateTransportErrorCode.redirectLoop,
          'Redirect loop detected at host ${currentUri.host}',
        );
      }

      final request = await client.getUrl(currentUri).timeout(connectionTimeout);
      request.followRedirects = false;
      request.persistentConnection = false;
      request.cookies.clear();
      request.headers.set(HttpHeaders.userAgentHeader, userAgentProvider());
      request.headers.removeAll(HttpHeaders.cookieHeader);
      request.headers.removeAll(HttpHeaders.authorizationHeader);

      final response = await request.close().timeout(effectiveTimeout);
      final status = response.statusCode;

      if (_isRedirectStatus(status)) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await _drainSafely(response);
        if (hop >= maxRedirects) {
          throw UpdateTransportException(
            UpdateTransportErrorCode.tooManyRedirects,
            'Exceeded maximum $maxRedirects redirects',
          );
        }
        if (location == null || location.trim().isEmpty) {
          throw const UpdateTransportException(
            UpdateTransportErrorCode.invalidRedirect,
            'Redirect response missing Location header',
          );
        }
        final Uri nextUri;
        try {
          nextUri = currentUri.resolve(location.trim());
        } on FormatException catch (e, st) {
          AppLogger.instance.warn(
            'UpdateTransport',
            'Malformed redirect Location header',
            e,
            st,
          );
          throw const UpdateTransportException(
            UpdateTransportErrorCode.invalidRedirect,
            'Malformed redirect Location header',
          );
        }
        // Validate the resolved hop BEFORE the next iteration connects.
        validateUpdateHopUri(nextUri);
        currentUri = nextUri;
        continue;
      }

      if (status != HttpStatus.ok) {
        await _drainSafely(response);
        throw UpdateTransportException(
          UpdateTransportErrorCode.httpStatus,
          'Unexpected HTTP status $status from ${currentUri.host}',
          statusCode: status,
        );
      }
      return response;
    }

    throw UpdateTransportException(
      UpdateTransportErrorCode.tooManyRedirects,
      'Exceeded maximum $maxRedirects redirects',
    );
  }

  static bool _isRedirectStatus(int statusCode) =>
      statusCode == HttpStatus.movedPermanently ||
      statusCode == HttpStatus.found ||
      statusCode == HttpStatus.seeOther ||
      statusCode == HttpStatus.temporaryRedirect ||
      statusCode == HttpStatus.permanentRedirect;

  static Future<void> _drainSafely(HttpClientResponse response) async {
    try {
      await response.drain<void>();
    } catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'Failed draining discarded HTTP response stream',
        e,
        st,
      );
    }
  }

  static Future<void> _deleteFileSafely(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'UpdateTransport',
        'Failed deleting partial update file',
        e,
        st,
      );
    }
  }
}
