import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/folder_watcher_service.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/tag_reader.dart';

class _ScheduledTimer implements Timer {
  final Duration duration;
  final void Function() callback;
  bool _active = true;
  int _ticks = 0;

  _ScheduledTimer(this.duration, this.callback);

  @override
  bool get isActive => _active;

  @override
  int get tick => _ticks;

  @override
  void cancel() {
    _active = false;
  }

  void fire() {
    if (!_active) return;
    _active = false;
    _ticks++;
    callback();
  }
}

class _FakeTimerQueue {
  final List<_ScheduledTimer> timers = [];

  Timer create(Duration duration, void Function() callback) {
    final timer = _ScheduledTimer(duration, callback);
    timers.add(timer);
    return timer;
  }

  List<_ScheduledTimer> activeWithDuration(Duration duration) => timers
      .where((t) => t.isActive && t.duration == duration)
      .toList(growable: false);

  void fireAll(Duration duration) {
    for (final timer in activeWithDuration(duration)) {
      timer.fire();
    }
  }
}

class _MetadataTagReader implements TagReader {
  const _MetadataTagReader();

  @override
  RawTags readTags(String path, {bool readCover = true}) {
    return const RawTags(
      title: 'Moved Favorite Song',
      artist: 'Relink Artist',
      albumArtist: 'Relink Artist',
      album: 'Relink Album',
      durationMs: 215000,
    );
  }
}

void main() {
  group('LibraryFolderWatcher', () {
    test(
      'ignores non-audio and temp/partial files (.tmp, .part, .crdownload) and coalesces 3s debounce',
      () {
        final streamController = StreamController<FileSystemEvent>();
        addTearDown(streamController.close);

        final timers = _FakeTimerQueue();
        final rescanned = <int>[];
        const folder = LibraryFolder(id: 1, path: r'C:\Music');

        final watcher = LibraryFolderWatcher(
          rescanFolder: (id) async => rescanned.add(id),
          isScanRunning: () => false,
          watchFactory: (_) => streamController.stream,
          timerFactory: timers.create,
          fileSizeReader: (_) => 4096,
          folderProbe: (_) => true,
        );
        addTearDown(watcher.dispose);

        watcher.syncFolders(const [folder]);
        expect(watcher.watchedFolderIds, equals({1}));

        // Ignored files must not schedule stability or debounce timers.
        streamController.add(FileSystemCreateEvent(r'C:\Music\readme.txt', false));
        streamController.add(FileSystemCreateEvent(r'C:\Music\track.mp3.tmp', false));
        streamController.add(FileSystemCreateEvent(r'C:\Music\track.flac.part', false));
        streamController.add(
          FileSystemCreateEvent(r'C:\Music\track.wav.crdownload', false),
        );
        streamController.add(FileSystemCreateEvent(r'C:\Music\cover.jpg', false));

        // Pump microtasks so StreamController delivers events synchronously.
        return Future<void>.delayed(Duration.zero, () {
          expect(timers.timers, isEmpty);

          streamController.add(FileSystemCreateEvent(r'C:\Music\a.mp3', false));
          streamController.add(FileSystemModifyEvent(r'C:\Music\b.flac', false, true));
        }).then((_) => Future<void>.delayed(Duration.zero, () {
              expect(
                timers.activeWithDuration(const Duration(seconds: 1)).length,
                equals(2),
              );
              // Complete size stability (unchanged 4096 bytes after 1s).
              timers.fireAll(const Duration(seconds: 1));

              expect(
                watcher.pendingPathsForFolder(1),
                equals({r'C:\Music\a.mp3', r'C:\Music\b.flac'}),
              );
              final debounceTimers =
                  timers.activeWithDuration(const Duration(seconds: 3));
              expect(debounceTimers.length, equals(1));

              debounceTimers.single.fire();
              expect(rescanned, equals([1]));
            }));
      },
    );

    test(
      'waits until new file size is unchanged across two checks 1s apart',
      () async {
        final streamController = StreamController<FileSystemEvent>();
        addTearDown(streamController.close);

        final timers = _FakeTimerQueue();
        final rescanned = <int>[];
        final sizes = <int>[1024, 2048, 2048];
        var readIndex = 0;

        final watcher = LibraryFolderWatcher(
          rescanFolder: (id) async => rescanned.add(id),
          isScanRunning: () => false,
          watchFactory: (_) => streamController.stream,
          timerFactory: timers.create,
          fileSizeReader: (_) {
            final idx = readIndex < sizes.length ? readIndex : sizes.length - 1;
            readIndex++;
            return sizes[idx];
          },
          folderProbe: (_) => true,
        );
        addTearDown(watcher.dispose);

        watcher.syncFolders(const [LibraryFolder(id: 2, path: r'C:\Music2')]);
        streamController.add(FileSystemCreateEvent(r'C:\Music2\copying.flac', false));
        await Future<void>.delayed(Duration.zero);

        // Initial check saw 1024. First 1s check sees 2048 (changed) -> re-arms 1s check, no 3s debounce yet.
        timers.fireAll(const Duration(seconds: 1));
        expect(timers.activeWithDuration(const Duration(seconds: 3)), isEmpty);
        expect(timers.activeWithDuration(const Duration(seconds: 1)).length, equals(1));
        expect(rescanned, isEmpty);

        // Second 1s check sees 2048 (unchanged) -> queues path & starts 3s debounce.
        timers.fireAll(const Duration(seconds: 1));
        expect(timers.activeWithDuration(const Duration(seconds: 3)).length, equals(1));
        expect(rescanned, isEmpty);

        timers.fireAll(const Duration(seconds: 3));
        expect(rescanned, equals([2]));
      },
    );

    test(
      'pauses during scan and runs one coalesced follow-up after scan finishes',
      () async {
        final streamController = StreamController<FileSystemEvent>();
        addTearDown(streamController.close);

        final timers = _FakeTimerQueue();
        final rescanned = <int>[];
        var scanRunning = true;

        final watcher = LibraryFolderWatcher(
          rescanFolder: (id) async => rescanned.add(id),
          isScanRunning: () => scanRunning,
          watchFactory: (_) => streamController.stream,
          timerFactory: timers.create,
          fileSizeReader: (_) => 512,
          folderProbe: (_) => true,
        );
        addTearDown(watcher.dispose);

        watcher.syncFolders(const [LibraryFolder(id: 3, path: r'C:\Music3')]);
        streamController.add(FileSystemDeleteEvent(r'C:\Music3\old1.mp3', false));
        streamController.add(FileSystemDeleteEvent(r'C:\Music3\old2.mp3', false));
        await Future<void>.delayed(Duration.zero);

        timers.fireAll(const Duration(seconds: 3));
        expect(rescanned, isEmpty);

        scanRunning = false;
        watcher.notifyScanStateChanged();
        await Future<void>.delayed(Duration.zero);
        expect(rescanned, equals([3]));
      },
    );

    test(
      'watcher error triggers one fallback rescan, logs once, and does not spam or crash',
      () async {
        final sink = StringBuffer();
        final prevLogger = AppLogger.instance;
        final testLogger = AppLogger(customSink: sink, minLevel: LogLevel.debug);
        AppLogger.instance = testLogger;
        addTearDown(() => AppLogger.instance = prevLogger);

        final streamController = StreamController<FileSystemEvent>();
        addTearDown(streamController.close);

        final rescanned = <int>[];
        const folder = LibraryFolder(id: 4, path: r'C:\UnsupportedWatch');
        final watcher = LibraryFolderWatcher(
          rescanFolder: (id) async => rescanned.add(id),
          isScanRunning: () => false,
          watchFactory: (_) => streamController.stream,
          folderProbe: (_) => true,
        );
        addTearDown(watcher.dispose);

        watcher.syncFolders(const [folder]);
        streamController.addError(const FileSystemException('Watcher overflow'));
        await Future<void>.delayed(Duration.zero);

        // Calling syncFolders again for the same failing folder does not re-attach or spam logs.
        watcher.syncFolders(const [folder]);
        await Future<void>.delayed(Duration.zero);

        expect(rescanned, equals([4]));
        expect(watcher.watchedFolderIds, isEmpty);
        final warnLines = sink
            .toString()
            .split('\n')
            .where((l) => l.contains('[FolderWatcher]'))
            .toList();
        expect(warnLines.length, equals(1));
      },
    );

    test(
      'dispose and unwatchFolder cancel subscriptions and active timers cleanly',
      () async {
        var cancelledCount = 0;
        final streamController = StreamController<FileSystemEvent>(
          onCancel: () {
            cancelledCount++;
          },
        );

        final timers = _FakeTimerQueue();
        final watcher = LibraryFolderWatcher(
          rescanFolder: (_) async {},
          isScanRunning: () => false,
          watchFactory: (_) => streamController.stream,
          timerFactory: timers.create,
          fileSizeReader: (_) => 1024,
          folderProbe: (_) => true,
        );

        watcher.syncFolders(const [LibraryFolder(id: 5, path: r'C:\Music5')]);
        streamController.add(FileSystemCreateEvent(r'C:\Music5\x.mp3', false));
        await Future<void>.delayed(Duration.zero);
        expect(timers.activeWithDuration(const Duration(seconds: 1)).length, equals(1));

        watcher.unwatchFolder(5);
        expect(cancelledCount, equals(1));
        expect(timers.timers.every((t) => !t.isActive), isTrue);

        watcher.dispose();
        await streamController.close();
      },
    );

    test(
      'integration: move/rename audio file keeps favorites via adds-before-removals identity relink',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('qw2a_relink_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final musicDir = Directory(p.join(tempDir.path, 'music'))..createSync();
        final subDir = Directory(p.join(musicDir.path, 'Renamed'))..createSync();
        final coversDir = Directory(p.join(tempDir.path, 'covers'))..createSync();
        final dbPath = p.join(tempDir.path, 'library.db');
        final userDataDbPath = p.join(tempDir.path, 'userdata.db');
        final backupsDir = Directory(p.join(tempDir.path, 'backups'));

        final repo = SqliteLibraryRepository.openFile(
          dbPath,
          userDataPath: userDataDbPath,
          backupsDir: backupsDir,
        );
        addTearDown(repo.close);

        final originalPath = p.join(musicDir.path, 'original.mp3');
        File(originalPath).writeAsBytesSync(List<int>.filled(4096, 7));

        final folder = await repo.addFolder(musicDir.path);
        final scanner = LibraryScanner(
          repository: repo,
          tagReader: const _MetadataTagReader(),
          coversDirectory: coversDir.path,
        );

        await for (final _ in scanner.scan(folder)) {}
        expect(await repo.trackCount(), equals(1));

        await repo.setFavorite(originalPath, true);
        expect((await repo.favoritePaths()).contains(originalPath), isTrue);

        // Move and rename file inside watched folder.
        final movedPath = p.join(subDir.path, 'moved_name.mp3');
        File(originalPath).renameSync(movedPath);

        late ScanProgress moveProgress;
        await for (final p in scanner.scan(folder)) {
          moveProgress = p;
        }

        expect(moveProgress.done, isTrue);
        expect(moveProgress.added, equals(1));
        expect(moveProgress.removed, equals(1));
        expect(await repo.trackCount(), equals(1));
        expect((await repo.listTracks()).single.path, equals(movedPath));
        expect((await repo.favoritePaths()).contains(movedPath), isTrue);
      },
    );
  });
}
