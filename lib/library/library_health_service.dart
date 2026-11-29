import 'dart:io';

import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';

/// Health summary for one monitored library root folder.
class FolderHealthItem {
  final int folderId;
  final String path;
  final FolderStatus status;
  final int trackCount;
  final DateTime? lastScanAt;
  final int missingCount;
  final List<String> missingPaths;

  FolderHealthItem({
    required this.folderId,
    required this.path,
    required this.status,
    required this.trackCount,
    required this.lastScanAt,
    required this.missingCount,
    List<String> missingPaths = const [],
  }) : missingPaths = List.unmodifiable(missingPaths);
}

/// Read-only entry describing an indexed track whose source file is missing.
class MissingTrackItem {
  final Track track;
  final String folderPath;

  const MissingTrackItem({
    required this.track,
    required this.folderPath,
  });
}

/// Snapshot of per-folder health and missing-file tracks across the library.
class LibraryHealthReport {
  final List<FolderHealthItem> folders;
  final List<MissingTrackItem> missingTracks;

  LibraryHealthReport({
    List<FolderHealthItem> folders = const [],
    List<MissingTrackItem> missingTracks = const [],
  })  : folders = List.unmodifiable(folders),
        missingTracks = List.unmodifiable(missingTracks);
}

bool _defaultFileExists(String path) => File(path).existsSync();

/// Builds a read-only [LibraryHealthReport] from repository state and
/// in-memory [availabilityService] without modifying any files or DB records.
Future<LibraryHealthReport> buildLibraryHealthReport({
  required LibraryRepository repository,
  FolderAvailabilityService? availabilityService,
  bool Function(String path)? fileExists,
}) async {
  final checkExists = fileExists ?? _defaultFileExists;
  final folders = await repository.listFolders();
  final tracks = await repository.listTracks();

  final tracksByFolder = <int, List<Track>>{};
  for (final track in tracks) {
    (tracksByFolder[track.folderId] ??= <Track>[]).add(track);
  }

  final folderItems = <FolderHealthItem>[];
  final missingItems = <MissingTrackItem>[];

  for (final folder in folders) {
    final folderId = folder.id;
    if (folderId == null) continue;

    final folderTracks = tracksByFolder[folderId] ?? const <Track>[];
    final availabilityEntry = availabilityService?.entryFor(folderId);
    final status = availabilityEntry?.status ?? FolderStatus.available;

    final missingPaths = <String>[];
    if (status != FolderStatus.unavailable) {
      for (final track in folderTracks) {
        if (!checkExists(track.path)) {
          missingPaths.add(track.path);
          missingItems.add(
            MissingTrackItem(track: track, folderPath: folder.path),
          );
        }
      }
    }

    final effectiveMissingCount = status == FolderStatus.unavailable
        ? 0
        : (missingPaths.isNotEmpty
            ? missingPaths.length
            : (availabilityEntry?.missingTrackCount ?? 0));

    folderItems.add(
      FolderHealthItem(
        folderId: folderId,
        path: folder.path,
        status: status,
        trackCount: folderTracks.length,
        lastScanAt: folder.lastScanAt,
        missingCount: effectiveMissingCount,
        missingPaths: missingPaths,
      ),
    );
  }

  return LibraryHealthReport(
    folders: folderItems,
    missingTracks: missingItems,
  );
}
