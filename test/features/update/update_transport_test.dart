import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/features/update/update_transport.dart';

class _FakeHttpHeaders extends Fake implements HttpHeaders {
  final Map<String, List<String>> _values = {};

  _FakeHttpHeaders([Map<String, String> initial = const {}]) {
    for (final entry in initial.entries) {
      _values[entry.key.toLowerCase()] = [entry.value];
    }
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = [value.toString()];
  }

  @override
  void removeAll(String name) {
    _values.remove(name.toLowerCase());
  }

  @override
  String? value(String name) {
    final list = _values[name.toLowerCase()];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  Map<String, List<String>> get snapshot => Map.unmodifiable(_values);
}

class _FakeHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;

  @override
  final int contentLength;

  @override
  final HttpHeaders headers;

  final Stream<List<int>> stream;

  _FakeHttpResponse({
    required this.statusCode,
    required this.stream,
    this.contentLength = -1,
    Map<String, String> headers = const {},
  }) : headers = _FakeHttpHeaders(headers);

  factory _FakeHttpResponse.bytes(
    List<int> body, {
    int statusCode = HttpStatus.ok,
    bool sendContentLength = true,
    int chunkSize = 1024,
    Map<String, String> headers = const {},
  }) {
    final chunks = <List<int>>[];
    for (var i = 0; i < body.length; i += chunkSize) {
      final end = (i + chunkSize < body.length) ? i + chunkSize : body.length;
      chunks.add(body.sublist(i, end));
    }
    return _FakeHttpResponse(
      statusCode: statusCode,
      contentLength: sendContentLength ? body.length : -1,
      headers: headers,
      stream: Stream<List<int>>.fromIterable(chunks),
    );
  }

  factory _FakeHttpResponse.redirect(String location, {int statusCode = 302}) {
    return _FakeHttpResponse(
      statusCode: statusCode,
      contentLength: 0,
      headers: {HttpHeaders.locationHeader: location},
      stream: const Stream<List<int>>.empty(),
    );
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpRequest extends Fake implements HttpClientRequest {
  @override
  final Uri uri;
  final Future<HttpClientResponse> Function(_FakeHttpRequest req) _onClose;

  @override
  final _FakeHttpHeaders headers = _FakeHttpHeaders();

  @override
  final List<Cookie> cookies = [];

  @override
  bool followRedirects = true;

  @override
  bool persistentConnection = true;

  _FakeHttpRequest(this.uri, this._onClose);

  @override
  Future<HttpClientResponse> close() => _onClose(this);
}

class _FakeHttpClient extends Fake implements HttpClient {
  final List<Uri> requestedUris = [];
  final List<_FakeHttpRequest> requests = [];
  final Future<HttpClientResponse> Function(Uri uri, _FakeHttpRequest req)
      handler;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  bool autoUncompress = true;

  @override
  String? userAgent;

  bool closed = false;

  _FakeHttpClient(this.handler);

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requestedUris.add(url);
    late final _FakeHttpRequest req;
    req = _FakeHttpRequest(url, (r) => handler(url, r));
    requests.add(req);
    return req;
  }

  @override
  void close({bool force = false}) {
    closed = true;
  }
}

void main() {
  group('isAllowedUpdateHost & validateUpdateHopUri', () {
    test('allows exact GitHub release hosts and *.githubusercontent.com', () {
      expect(isAllowedUpdateHost('github.com'), isTrue);
      expect(isAllowedUpdateHost('GITHUB.COM'), isTrue);
      expect(isAllowedUpdateHost('objects.githubusercontent.com'), isTrue);
      expect(isAllowedUpdateHost('release-assets.githubusercontent.com'), isTrue);
      expect(isAllowedUpdateHost('media.githubusercontent.com'), isTrue);
      expect(isAllowedUpdateHost('a.b.githubusercontent.com'), isTrue);
    });

    test('rejects non-allowlisted, malformed, spoofed, and IP hosts', () {
      for (final bad in [
        '',
        'evil.com',
        'evilgithub.com',
        'github.com.evil.com',
        'githubusercontent.com',
        '.githubusercontent.com',
        'objects.githubusercontent.com.evil.com',
        '-bad.githubusercontent.com',
        '127.0.0.1',
        'localhost',
        'raw.github.com',
      ]) {
        expect(isAllowedUpdateHost(bad), isFalse, reason: 'Should reject "$bad"');
      }
    });

    test('validateUpdateHopUri rejects http, userinfo, non-443 port, and evil host', () {
      expect(
        () => validateUpdateHopUri(Uri.parse('http://github.com/a/b')),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.insecureScheme,
          ),
        ),
      );
      expect(
        () => validateUpdateHopUri(Uri.parse('https://user:pass@github.com/a/b')),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.disallowedHost,
          ),
        ),
      );
      expect(
        () => validateUpdateHopUri(Uri.parse('https://github.com:8443/a/b')),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.disallowedHost,
          ),
        ),
      );
      expect(
        () => validateUpdateHopUri(Uri.parse('https://evil.example.com/a/b')),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.disallowedHost,
          ),
        ),
      );
    });
  });

  group('HttpUpdateTransport', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_transport_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('follows allowlisted HTTPS redirects manually and sends only User-Agent', () async {
      late _FakeHttpClient client;
      final transport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () {
          client = _FakeHttpClient((uri, req) async {
            if (uri.host == 'github.com') {
              return _FakeHttpResponse.redirect(
                'https://objects.githubusercontent.com/github-production-release-asset/latest.json',
              );
            }
            return _FakeHttpResponse.bytes([1, 2, 3, 4]);
          });
          return client;
        },
      );

      final bytes = await transport.getBytes(
        Uri.parse('https://github.com/mido/aestheticy-releases/releases/latest/download/latest.json'),
        maxBytes: 1024,
      );

      expect(bytes, equals(Uint8List.fromList([1, 2, 3, 4])));
      expect(client.autoUncompress, isFalse);
      expect(client.closed, isTrue);
      expect(client.requestedUris, hasLength(2));
      for (final req in client.requests) {
        expect(req.followRedirects, isFalse);
        expect(req.cookies, isEmpty);
        expect(req.headers.value(HttpHeaders.userAgentHeader), 'Aestheticy/0.9.0');
        expect(req.headers.value(HttpHeaders.cookieHeader), isNull);
        expect(req.headers.value(HttpHeaders.authorizationHeader), isNull);
      }
    });

    test('rejects redirect to evil host without connecting to it', () async {
      late _FakeHttpClient client;
      final transport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () {
          client = _FakeHttpClient((uri, req) async {
            return _FakeHttpResponse.redirect('https://evil.example.com/malware.exe');
          });
          return client;
        },
      );

      await expectLater(
        transport.getBytes(
          Uri.parse('https://github.com/mido/aestheticy-releases/releases/latest/download/latest.json'),
          maxBytes: 1024,
        ),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.disallowedHost,
          ),
        ),
      );
      expect(client.requestedUris, hasLength(1));
      expect(client.requestedUris.first.host, 'github.com');
    });

    test('rejects HTTP downgrade on redirect without connecting', () async {
      late _FakeHttpClient client;
      final transport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () {
          client = _FakeHttpClient((uri, req) async {
            return _FakeHttpResponse.redirect(
              'http://objects.githubusercontent.com/asset/latest.json',
            );
          });
          return client;
        },
      );

      await expectLater(
        transport.getBytes(
          Uri.parse('https://github.com/mido/aestheticy-releases/releases/latest/download/latest.json'),
          maxBytes: 1024,
        ),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.insecureScheme,
          ),
        ),
      );
      expect(client.requestedUris, hasLength(1));
    });

    test('rejects redirect loops and > 5 redirects', () async {
      final loopTransport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          if (uri.path.endsWith('/a')) {
            return _FakeHttpResponse.redirect('https://github.com/mido/b');
          }
          return _FakeHttpResponse.redirect('https://github.com/mido/a');
        }),
      );

      await expectLater(
        loopTransport.getBytes(Uri.parse('https://github.com/mido/a'), maxBytes: 1024),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.redirectLoop,
          ),
        ),
      );

      var hop = 0;
      final tooManyTransport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          hop++;
          return _FakeHttpResponse.redirect('https://github.com/mido/hop-$hop');
        }),
      );

      await expectLater(
        tooManyTransport.getBytes(Uri.parse('https://github.com/mido/hop-0'), maxBytes: 1024),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.tooManyRedirects,
          ),
        ),
      );
    });

    test('getBytes enforces maxBytes while streaming even without Content-Length', () async {
      final transport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          return _FakeHttpResponse.bytes(
            List<int>.filled(200, 42),
            sendContentLength: false,
            chunkSize: 50,
          );
        }),
      );

      await expectLater(
        transport.getBytes(
          Uri.parse('https://github.com/mido/aestheticy-releases/releases/latest/download/latest.json'),
          maxBytes: 120,
        ),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.sizeExceeded,
          ),
        ),
      );
    });

    test('download stages to .part, renames on exact length match, and reports progress', () async {
      final payload = Uint8List.fromList(List<int>.generate(100, (i) => i));
      final transport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          return _FakeHttpResponse.bytes(payload, chunkSize: 25);
        }),
      );

      final dest = File(p.join(tempDir.path, 'installer.exe'));
      final progressEvents = <(int, int?)>[];

      await transport.download(
        Uri.parse('https://github.com/mido/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe'),
        dest,
        maxBytes: 100,
        expectedBytes: 100,
        onProgress: (received, total) => progressEvents.add((received, total)),
      );

      expect(dest.existsSync(), isTrue);
      expect(File('${dest.path}.part').existsSync(), isFalse);
      expect(await dest.readAsBytes(), equals(payload));
      expect(progressEvents.last, equals((100, 100)));
    });

    test('download deletes .part file when stream exceeds maxBytes', () async {
      final transport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          return _FakeHttpResponse.bytes(
            List<int>.filled(500, 7),
            sendContentLength: false,
            chunkSize: 100,
          );
        }),
      );

      final dest = File(p.join(tempDir.path, 'oversized.exe'));
      await expectLater(
        transport.download(
          Uri.parse('https://github.com/mido/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe'),
          dest,
          maxBytes: 250,
          expectedBytes: 250,
        ),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.sizeExceeded,
          ),
        ),
      );

      expect(dest.existsSync(), isFalse);
      expect(File('${dest.path}.part').existsSync(), isFalse);
    });

    test('download deletes .part file on length mismatch or mid-stream cancellation', () async {
      // Case 1: truncated body (length mismatch)
      final shortTransport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          return _FakeHttpResponse.bytes(
            List<int>.filled(60, 1),
            sendContentLength: false,
            chunkSize: 20,
          );
        }),
      );
      final dest1 = File(p.join(tempDir.path, 'short.exe'));
      await expectLater(
        shortTransport.download(
          Uri.parse('https://github.com/mido/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe'),
          dest1,
          maxBytes: 100,
          expectedBytes: 100,
        ),
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.sizeMismatch,
          ),
        ),
      );
      expect(dest1.existsSync(), isFalse);
      expect(File('${dest1.path}.part').existsSync(), isFalse);

      // Case 2: cancel mid-stream
      final controller = StreamController<List<int>>();
      final cancelToken = UpdateCancelToken();
      final cancelTransport = HttpUpdateTransport(
        userAgentProvider: () => 'Aestheticy/0.9.0',
        httpClientFactory: () => _FakeHttpClient((uri, req) async {
          return _FakeHttpResponse(
            statusCode: HttpStatus.ok,
            contentLength: 100,
            stream: controller.stream,
          );
        }),
      );
      final dest2 = File(p.join(tempDir.path, 'cancelled.exe'));
      final future = cancelTransport.download(
        Uri.parse('https://github.com/mido/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe'),
        dest2,
        maxBytes: 100,
        expectedBytes: 100,
        cancel: cancelToken,
        onProgress: (received, _) {
          if (received >= 20) {
            cancelToken.cancel();
          }
        },
      );
      controller.add(List<int>.filled(20, 9));

      await expectLater(
        future,
        throwsA(
          isA<UpdateTransportException>().having(
            (e) => e.code,
            'code',
            UpdateTransportErrorCode.cancelled,
          ),
        ),
      );
      await controller.close();
      expect(dest2.existsSync(), isFalse);
      expect(File('${dest2.path}.part').existsSync(), isFalse);
    });
  });
}
