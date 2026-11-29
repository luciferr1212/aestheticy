import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/app/launch_args.dart';

void main() {
  group('LaunchArgs.parse', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_launch_args_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('resolves relative paths, ignores missing/dirs/unknown flags, and deduplicates', () {
      final subDir = Directory(p.join(tempDir.path, 'music'))..createSync();
      final mp3 = File(p.join(tempDir.path, 'song.mp3'))..writeAsBytesSync(const []);
      final flac = File(p.join(subDir.path, 'track.FLAC'))..writeAsBytesSync(const []);
      final txt = File(p.join(tempDir.path, 'notes.txt'))..writeAsStringSync('hi');
      final missingPath = p.join(tempDir.path, 'missing.mp3');

      final parsed = LaunchArgs.parse(
        [
          '--unknown-flag',
          '-v',
          'song.mp3',
          p.join(tempDir.path, 'music', 'track.FLAC'),
          mp3.path, // duplicate of relative song.mp3
          Uri.file(flac.path).toString(), // duplicate as file:// URI
          subDir.path, // directory must be ignored
          txt.path, // unsupported extension
          missingPath, // missing file
          '--minimized',
        ],
        workingDirectory: tempDir,
      );

      expect(parsed.startMinimized, isTrue);
      expect(parsed.filePaths, equals([p.normalize(mp3.path), p.normalize(flac.path)]));
    });

    test('ignores strings longer than 4096 characters', () {
      final mp3 = File(p.join(tempDir.path, 'ok.mp3'))..writeAsBytesSync(const []);
      final huge = '${'a' * 4097}.mp3';

      final parsed = LaunchArgs.parse(
        [huge, mp3.path],
        workingDirectory: tempDir,
      );

      expect(parsed.filePaths, equals([p.normalize(mp3.path)]));
      expect(parsed.startMinimized, isFalse);
    });

    test('caps file paths at 500 while still honoring --minimized afterward', () {
      final args = <String>[];
      for (var i = 0; i < 510; i++) {
        final file = File(p.join(tempDir.path, 't_$i.mp3'))
          ..writeAsBytesSync(const []);
        args.add(file.path);
      }
      args.add('--minimized');

      final parsed = LaunchArgs.parse(args, workingDirectory: tempDir);

      expect(parsed.filePaths.length, equals(LaunchArgs.maxPaths));
      expect(parsed.startMinimized, isTrue);
    });
  });
}
