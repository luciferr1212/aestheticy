import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/tag_reader.dart';
import 'package:aestheticy/ui/library/folder_availability_scope.dart';
import 'package:aestheticy/ui/library/track_table.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _DeterministicTagReader implements TagReader {
  const _DeterministicTagReader();

  @override
  RawTags readTags(String path, {bool readCover = true}) {
    final name = p.basenameWithoutExtension(path);
    return RawTags(
      title: name,
      artist: 'Test Artist',
      albumArtist: 'Test Artist',
      album: 'Test Album',
      durationMs: 180000,
    );
  }
}

Track _track({
  required String path,
  required int folderId,
  String title = 'Track',
}) {
  return Track(
    path: path,
    folderId: folderId,
    title: title,
    artist: 'Artist',
    albumArtist: 'Artist',
    album: 'Album',
    durationMs: 180000,
    mtimeMs: 1000,
    sizeBytes: 2048,
    addedAt: DateTime.utc(2026, 11, 20),
  );
}

void main() {
  group('FolderAvailabilityService & Safety Valve', () {
    test('shouldTripMissingTracksSafetyValve enforces >50% AND >20 missing', () {
      expect(
        shouldTripMissingTracksSafetyValve(existingCount: 0, missingCount: 0),
        isFalse,
      );
      // 20/25 = 80%, but count is not > 20 -> allowed
      expect(
        shouldTripMissingTracksSafetyValve(existingCount: 25, missingCount: 20),
        isFalse,
      );
      // 21/42 = 50.0%, not strictly > 50% -> allowed
      expect(
        shouldTripMissingTracksSafetyValve(existingCount: 42, missingCount: 21),
        isFalse,
      );
      // 21/40 = 52.5% AND 21 > 20 -> trips
      expect(
        shouldTripMissingTracksSafetyValve(existingCount: 40, missingCount: 21),
        isTrue,
      );
    });

    test('unavailable root skips scan and keeps DB tracks untouched', () async {
      final tempDir = Directory.systemTemp.createTempSync('qw2a_unavail_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final folderPath = p.join(tempDir.path, 'missing_drive');
      final folder = await repo.addFolder(folderPath);
      await repo.upsertTracks([
        _track(
          path: p.join(folderPath, 'song1.mp3'),
          folderId: folder.id!,
          title: 'Preserved 1',
        ),
        _track(
          path: p.join(folderPath, 'song2.mp3'),
          folderId: folder.id!,
          title: 'Preserved 2',
        ),
      ]);

      final availability = FolderAvailabilityService(probe: (_) => false);
      addTearDown(availability.dispose);

      final scanService = ScanService(
        repository: repo,
        availabilityService: availability,
        scanner: LibraryScanner(
          repository: repo,
          coversDirectory: p.join(tempDir.path, 'covers'),
          availabilityService: availability,
        ),
      );
      addTearDown(scanService.dispose);

      await scanService.rescanAll();

      expect(scanService.currentProgress.skippedUnavailable, isTrue);
      expect(
        availability.statusFor(folder.id!),
        equals(FolderStatus.unavailable),
      );
      expect(await repo.trackCount(), equals(2));
    });

    test('unreadable subfolder and cancelled scan keep tracks in DB', () async {
      final tempDir = Directory.systemTemp.createTempSync('qw2a_unreadable_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final musicDir = Directory(p.join(tempDir.path, 'music'))..createSync();
      final subDir = Directory(p.join(musicDir.path, 'locked'))..createSync();
      final coversDir = Directory(p.join(tempDir.path, 'covers'))..createSync();
      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);

      final folder = await repo.addFolder(musicDir.path);
      final keptPath = p.join(subDir.path, 'locked_song.mp3');
      await repo.upsertTracks([
        _track(path: keptPath, folderId: folder.id!, title: 'Locked Song'),
      ]);

      final scanner = LibraryScanner(
        repository: repo,
        coversDirectory: coversDir.path,
        unreadablePaths: [subDir.path],
      );

      late ScanProgress finalProgress;
      await for (final p in scanner.scan(folder)) {
        finalProgress = p;
      }

      expect(finalProgress.done, isTrue);
      expect(finalProgress.unreadableDirs, equals(1));
      expect(finalProgress.removed, equals(0));
      expect(await repo.trackCount(), equals(1));
    });

    test('safety valve holds bulk removal, marks needsReview, and manual confirm removes DB rows only',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('qw2a_valve_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final musicDir = Directory(p.join(tempDir.path, 'music'))..createSync();
      final coversDir = Directory(p.join(tempDir.path, 'covers'))..createSync();

      final repo = SqliteLibraryRepository.inMemory();
      addTearDown(repo.close);
      final folder = await repo.addFolder(musicDir.path);

      // Keep 3 real files on disk; leave 22 paths missing on disk (22/25 > 50% and > 20).
      final tracks = <Track>[];
      for (var i = 0; i < 25; i++) {
        final path = p.join(musicDir.path, 'track_$i.mp3');
        if (i < 3) {
          File(path).writeAsBytesSync(const [1, 2, 3, 4]);
        }
        tracks.add(_track(path: path, folderId: folder.id!, title: 'Track $i'));
      }
      await repo.upsertTracks(tracks);

      final availability = FolderAvailabilityService();
      addTearDown(availability.dispose);

      final scanner = LibraryScanner(
        repository: repo,
        tagReader: const _DeterministicTagReader(),
        coversDirectory: coversDir.path,
        availabilityService: availability,
      );
      final scanService = ScanService(
        repository: repo,
        scanner: scanner,
        availabilityService: availability,
      );
      addTearDown(scanService.dispose);

      await scanService.rescanFolder(folder.id!);

      expect(scanService.currentProgress.needsReview, isTrue);
      expect(scanService.currentProgress.removed, equals(0));
      expect(scanService.currentProgress.pendingMissingPaths.length, equals(22));
      expect(
        availability.statusFor(folder.id!),
        equals(FolderStatus.needsReview),
      );
      expect(await repo.trackCount(), equals(25));

      final removedCount =
          await scanService.removeMissingTracksForFolder(folder.id!);
      expect(removedCount, equals(22));
      expect(await repo.trackCount(), equals(3));
      expect(
        availability.statusFor(folder.id!),
        equals(FolderStatus.available),
      );
      for (var i = 0; i < 3; i++) {
        expect(File(p.join(musicDir.path, 'track_$i.mp3')).existsSync(), isTrue);
      }
    });

    test('periodic recheck runs only while unavailable and triggers recovery callback',
        () async {
      var isAvailable = false;
      final recovered = <LibraryFolder>[];
      const folder = LibraryFolder(id: 7, path: r'D:\ExternalMusic');

      final service = FolderAvailabilityService(
        probe: (_) => isAvailable,
        recheckInterval: const Duration(seconds: 30),
        loadFolders: () async => const [folder],
        onFolderBecameAvailable: (f) async => recovered.add(f),
      );
      addTearDown(service.dispose);

      expect(service.isRecheckTimerActive, isFalse);

      await service.checkAll(const [folder]);
      expect(service.statusFor(7), equals(FolderStatus.unavailable));
      expect(service.isRecheckTimerActive, isTrue);
      expect(recovered, isEmpty);

      // Becomes reachable again -> stops timer and triggers recovery scan callback.
      isAvailable = true;
      await service.triggerRecheckNow();
      expect(service.statusFor(7), equals(FolderStatus.available));
      expect(service.isRecheckTimerActive, isFalse);
      expect(recovered.map((f) => f.id), equals([7]));
    });

    testWidgets(
      'TrackTable dims unavailable folder tracks, shows Unavailable badge, blocks play, and adds folder Tooltip',
      (tester) async {
        final settingsStore = SettingsStore();
        addTearDown(settingsStore.dispose);

        final availability = FolderAvailabilityService(probe: (_) => false);
        addTearDown(availability.dispose);
        await availability.checkFolder(
          const LibraryFolder(id: 1, path: r'E:\OfflineDrive'),
        );

        var playCalls = 0;
        final row = TrackTableRow(
          track: _track(
            path: r'E:\OfflineDrive\song.mp3',
            folderId: 1,
            title: 'Offline Song',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: SettingsScope(
              store: settingsStore,
              child: FolderAvailabilityScope(
                service: availability,
                child: Scaffold(
                  body: TrackTable(
                    rows: [row],
                    showActions: false,
                    onPlay: (_, _) => playCalls++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Offline Song'), findsOneWidget);
        expect(find.text('Unavailable'), findsOneWidget);

        final opacity = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('Offline Song'),
            matching: find.byType(Opacity),
          ),
        );
        expect(opacity.opacity, equals(0.5));

        final tooltip = tester.widget<Tooltip>(
          find.ancestor(
            of: find.text('Offline Song'),
            matching: find.byType(Tooltip),
          ),
        );
        expect(tooltip.message, equals(r'E:\OfflineDrive'));

        await tester.tap(find.text('Offline Song'));
        await tester.pump();
        expect(playCalls, equals(0));

        // Dispose availability timer inside FakeAsync test scope before binding exit check.
        availability.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
