import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/platform/local_single_instance_service.dart';
import 'package:aestheticy/platform/single_instance_service.dart';

void main() {
  group('LocalSingleInstanceService', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_single_inst_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('acquires lock for primary, forwards valid secondary args over loopback, and cleans up', () async {
      final primary = LocalSingleInstanceService(directory: tempDir);
      final received = <List<String>>[];
      final sub = primary.incomingArgs.listen(received.add);

      try {
        final first = await primary.acquireOrForward(const ['--minimized']);
        expect(first, isA<SingleInstancePrimary>());
        final port = (first as SingleInstancePrimary).port;
        expect(port, greaterThan(0));

        final infoFile = File(p.join(tempDir.path, 'instance.json'));
        expect(infoFile.existsSync(), isTrue);
        final info = jsonDecode(infoFile.readAsStringSync()) as Map<String, dynamic>;
        expect(info['port'], equals(port));
        expect(info['token'], isA<String>());
        expect((info['token'] as String).length, equals(32));

        final secondary = LocalSingleInstanceService(
          directory: tempDir,
          secondaryRetryTimeout: const Duration(milliseconds: 500),
          secondaryRetryInterval: const Duration(milliseconds: 25),
        );
        final second = await secondary.acquireOrForward(const [r'C:\music\a.mp3']);
        expect(second, isA<SingleInstanceSecondaryForwarded>());
        await secondary.dispose();

        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(received, equals([const [r'C:\music\a.mp3']]));
      } finally {
        await sub.cancel();
        await primary.dispose();
      }

      expect(File(p.join(tempDir.path, 'instance.json')).existsSync(), isFalse);
    });

    test('rejects wrong token, oversized payload, malformed JSON, and slow client without breaking primary', () async {
      final primary = LocalSingleInstanceService(
        directory: tempDir,
        serverClientTimeout: const Duration(milliseconds: 150),
        maxMessageBytes: 1024,
      );
      final received = <List<String>>[];
      final sub = primary.incomingArgs.listen(received.add);

      try {
        final res = await primary.acquireOrForward(const []);
        final port = (res as SingleInstancePrimary).port;
        final info = jsonDecode(
          File(p.join(tempDir.path, 'instance.json')).readAsStringSync(),
        ) as Map<String, dynamic>;
        final validToken = info['token'] as String;

        // 1. Wrong token
        final wrongSock = await Socket.connect(InternetAddress.loopbackIPv4, port);
        wrongSock.write('${jsonEncode({'token': 'bad_token', 'args': ['x.mp3']})}\n');
        await wrongSock.flush();
        final wrongReply = await utf8.decodeStream(wrongSock);
        expect(wrongReply.trim(), isEmpty);

        // 2. Oversized payload (> 1024 bytes)
        final bigSock = await Socket.connect(InternetAddress.loopbackIPv4, port);
        bigSock.write('${jsonEncode({'token': validToken, 'args': ['a' * 2000]})}\n');
        await bigSock.flush();
        final bigReply = await utf8.decodeStream(bigSock);
        expect(bigReply.trim(), isEmpty);

        // 3. Malformed JSON
        final badJsonSock = await Socket.connect(InternetAddress.loopbackIPv4, port);
        badJsonSock.write('{not valid json\n');
        await badJsonSock.flush();
        final badJsonReply = await utf8.decodeStream(badJsonSock);
        expect(badJsonReply.trim(), isEmpty);

        // 4. Slow client (never sends newline, hits 150 ms server timeout)
        final slowSock = await Socket.connect(InternetAddress.loopbackIPv4, port);
        slowSock.write('{"token":"$validToken"');
        await slowSock.flush();
        final slowReply = await utf8.decodeStream(slowSock);
        expect(slowReply.trim(), isEmpty);

        // 5. Valid request still succeeds afterward
        final okSock = await Socket.connect(InternetAddress.loopbackIPv4, port);
        okSock.write('${jsonEncode({'token': validToken, 'args': ['good.flac']})}\n');
        await okSock.flush();
        final okReply = await utf8.decodeStream(okSock);
        expect(okReply.trim(), equals('ok'));

        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(received, equals([const ['good.flac']]));
      } finally {
        await sub.cancel();
        await primary.dispose();
      }
    });

    test('takes over stale instance.json when lock is free and forwards if primary finishes starting', () async {
      // Case A: stale instance.json pointing to closed port with no lock held
      final staleServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = staleServer.port;
      await staleServer.close();

      final infoFile = File(p.join(tempDir.path, 'instance.json'));
      infoFile.writeAsStringSync(
        jsonEncode({'pid': 999999, 'port': deadPort, 'token': 'stale'}),
      );

      final replacement = LocalSingleInstanceService(directory: tempDir);
      try {
        final result = await replacement.acquireOrForward(const []);
        expect(result, isA<SingleInstancePrimary>());
        final updated = jsonDecode(infoFile.readAsStringSync()) as Map<String, dynamic>;
        expect(updated['token'], isNot('stale'));
        expect(updated['port'], equals((result as SingleInstancePrimary).port));
      } finally {
        await replacement.dispose();
      }

      // Case B: primary holds lock, writes instance.json shortly after secondary starts polling
      final lockFile = File(p.join(tempDir.path, 'instance.lock'));
      final raf = lockFile.openSync(mode: FileMode.append);
      raf.lockSync(FileLock.exclusive);
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final received = <List<String>>[];
      server.listen((sock) async {
        final line = await utf8.decoder.bind(sock).first;
        final map = jsonDecode(line.trim()) as Map<String, dynamic>;
        if (map['token'] == 'delayed-token') {
          received.add((map['args'] as List).cast<String>());
          sock.write('ok\n');
          await sock.flush();
        }
        sock.destroy();
      });

      final secondary = LocalSingleInstanceService(
        directory: tempDir,
        secondaryRetryTimeout: const Duration(seconds: 2),
        secondaryRetryInterval: const Duration(milliseconds: 40),
      );
      final future = secondary.acquireOrForward(const ['late.mp3']);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      infoFile.writeAsStringSync(
        jsonEncode({'pid': pid, 'port': server.port, 'token': 'delayed-token'}),
      );

      final res = await future;
      expect(res, isA<SingleInstanceSecondaryForwarded>());
      expect(received, equals([const ['late.mp3']]));

      await secondary.dispose();
      await server.close();
      raf.unlockSync();
      raf.closeSync();
    });

    test('buffers forwarded arg batches received before first listener attaches and delivers them in order', () async {
      final primary = LocalSingleInstanceService(directory: tempDir);
      final received = <List<String>>[];

      try {
        final first = await primary.acquireOrForward(const []);
        expect(first, isA<SingleInstancePrimary>());

        for (final path in const [
          r'C:\music\01.mp3',
          r'C:\music\02.flac',
          r'C:\music\03.wav',
        ]) {
          final secondary = LocalSingleInstanceService(
            directory: tempDir,
            secondaryRetryTimeout: const Duration(milliseconds: 500),
            secondaryRetryInterval: const Duration(milliseconds: 25),
          );
          final res = await secondary.acquireOrForward([path]);
          expect(res, isA<SingleInstanceSecondaryForwarded>());
          await secondary.dispose();
        }

        // Attach the first listener only after all forwards already completed.
        final sub = primary.incomingArgs.listen(received.add);
        try {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(
            received,
            equals(const [
              [r'C:\music\01.mp3'],
              [r'C:\music\02.flac'],
              [r'C:\music\03.wav'],
            ]),
          );

          // Live forwards after attaching continue flowing normally.
          final liveSecondary = LocalSingleInstanceService(
            directory: tempDir,
            secondaryRetryTimeout: const Duration(milliseconds: 500),
            secondaryRetryInterval: const Duration(milliseconds: 25),
          );
          final liveRes =
              await liveSecondary.acquireOrForward(const [r'C:\music\04.opus']);
          expect(liveRes, isA<SingleInstanceSecondaryForwarded>());
          await liveSecondary.dispose();

          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(
            received,
            equals(const [
              [r'C:\music\01.mp3'],
              [r'C:\music\02.flac'],
              [r'C:\music\03.wav'],
              [r'C:\music\04.opus'],
            ]),
          );
        } finally {
          await sub.cancel();
        }
      } finally {
        await primary.dispose();
      }
    });

    test('drops oldest buffered arg batches beyond batch/path cap and logs warning', () async {
      final logSink1 = StringBuffer();
      final logger1 = AppLogger(customSink: logSink1, minLevel: LogLevel.debug);
      final batchCapped = LocalSingleInstanceService(
        directory: tempDir,
        maxBufferedBatches: 3,
        maxBufferedPaths: 100,
        logger: logger1,
      );

      try {
        expect(
          await batchCapped.acquireOrForward(const []),
          isA<SingleInstancePrimary>(),
        );

        for (var i = 1; i <= 5; i++) {
          final secondary = LocalSingleInstanceService(
            directory: tempDir,
            secondaryRetryTimeout: const Duration(milliseconds: 500),
            secondaryRetryInterval: const Duration(milliseconds: 25),
          );
          expect(
            await secondary.acquireOrForward(['track_$i.mp3']),
            isA<SingleInstanceSecondaryForwarded>(),
          );
          await secondary.dispose();
        }

        final received = <List<String>>[];
        final sub = batchCapped.incomingArgs.listen(received.add);
        try {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(
            received,
            equals(const [
              ['track_3.mp3'],
              ['track_4.mp3'],
              ['track_5.mp3'],
            ]),
          );
        } finally {
          await sub.cancel();
        }
        expect(logSink1.toString(), contains('Dropped'));
      } finally {
        await batchCapped.dispose();
        await logger1.dispose();
      }

      // Verify total buffered path count cap as well.
      final tempDir2 =
          await Directory.systemTemp.createTemp('aestheticy_single_inst_cap_');
      final logSink2 = StringBuffer();
      final logger2 = AppLogger(customSink: logSink2, minLevel: LogLevel.debug);
      final pathCapped = LocalSingleInstanceService(
        directory: tempDir2,
        maxBufferedBatches: 100,
        maxBufferedPaths: 4,
        logger: logger2,
      );
      try {
        expect(
          await pathCapped.acquireOrForward(const []),
          isA<SingleInstancePrimary>(),
        );

        for (final batch in const [
          ['a1.mp3', 'a2.mp3'],
          ['b1.mp3', 'b2.mp3'],
          ['c1.mp3', 'c2.mp3'],
        ]) {
          final secondary = LocalSingleInstanceService(
            directory: tempDir2,
            secondaryRetryTimeout: const Duration(milliseconds: 500),
            secondaryRetryInterval: const Duration(milliseconds: 25),
          );
          expect(
            await secondary.acquireOrForward(batch),
            isA<SingleInstanceSecondaryForwarded>(),
          );
          await secondary.dispose();
        }

        final received = <List<String>>[];
        final sub = pathCapped.incomingArgs.listen(received.add);
        try {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(
            received,
            equals(const [
              ['b1.mp3', 'b2.mp3'],
              ['c1.mp3', 'c2.mp3'],
            ]),
          );
        } finally {
          await sub.cancel();
        }
        expect(logSink2.toString(), contains('Dropped'));
      } finally {
        await pathCapped.dispose();
        await logger2.dispose();
        if (tempDir2.existsSync()) {
          tempDir2.deleteSync(recursive: true);
        }
      }
    });

    test('returns SingleInstanceStandalone and releases lock when ServerSocket.bind throws', () async {
      final logSink = StringBuffer();
      final logger = AppLogger(customSink: logSink, minLevel: LogLevel.debug);
      final infoFile = File(p.join(tempDir.path, 'instance.json'));
      infoFile.writeAsStringSync('{"partial":true');

      final failingPrimary = LocalSingleInstanceService(
        directory: tempDir,
        logger: logger,
        serverFactory: (_, _) async {
          throw const SocketException('Simulated bind failure');
        },
      );

      final result1 = await failingPrimary.acquireOrForward(const []);
      expect(result1, isA<SingleInstanceStandalone>());
      expect(failingPrimary.boundPort, isNull);
      expect(infoFile.existsSync(), isFalse);
      expect(logSink.toString(), contains('SocketException'));

      // Lock must have been released so another instance can become primary.
      final healthyPrimary = LocalSingleInstanceService(directory: tempDir);
      try {
        final result2 = await healthyPrimary.acquireOrForward(const []);
        expect(result2, isA<SingleInstancePrimary>());
        expect((result2 as SingleInstancePrimary).port, greaterThan(0));
      } finally {
        await healthyPrimary.dispose();
        await failingPrimary.dispose();
        await logger.dispose();
      }
    });
  });
}
