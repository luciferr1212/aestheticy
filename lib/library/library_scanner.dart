/// Background filesystem crawler and metadata extractor for music folders.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/library/cover_cache.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/tag_reader.dart';
import 'package:aestheticy/library/text/tag_encoding_repair.dart';

/// Returns `true` when [missingCount] exceeds both 50% of [existingCount] and
/// 20 tracks, triggering the bulk-removal safety valve.
bool shouldTripMissingTracksSafetyValve({
  required int existingCount,
  required int missingCount,
}) {
  return existingCount > 0 &&
      missingCount > 20 &&
      missingCount * 2 > existingCount;
}

/// Progress information emitted during directory scanning.
class ScanProgress {
  /// Total audio files discovered on disk so far.
  final int found;

  /// Total files evaluated (unchanged, added, updated, or skipped).
  final int processed;

  /// New tracks inserted into the library database.
  final int added;

  /// Existing tracks updated due to file modification.
  final int updated;

  /// Tracks removed because their source files were deleted.
  final int removed;

  /// Number of corrupt or unreadable files encountered.
  final int errors;

  /// Number of directories that could not be read due to permission or I/O errors.
  final int unreadableDirs;

  /// Whether the scan operation has completed.
  final bool done;

  /// Paths of any corrupt files encountered during the scan.
  final List<String> corruptPaths;

  /// Whether scanning was skipped because the root folder was unavailable.
  final bool skippedUnavailable;

  /// Whether bulk track removal was held by the safety valve for user review.
  final bool needsReview;

  /// Missing file paths held pending user confirmation when [needsReview] is true.
  final List<String> pendingMissingPaths;

  /// Creates a [ScanProgress] state snapshot.
  const ScanProgress({
    this.found = 0,
    this.processed = 0,
    this.added = 0,
    this.updated = 0,
    this.removed = 0,
    this.errors = 0,
    this.unreadableDirs = 0,
    this.done = false,
    this.corruptPaths = const [],
    this.skippedUnavailable = false,
    this.needsReview = false,
    this.pendingMissingPaths = const [],
  });

  /// Creates a copy of this progress with modified values.
  ScanProgress copyWith({
    int? found,
    int? processed,
    int? added,
    int? updated,
    int? removed,
    int? errors,
    int? unreadableDirs,
    bool? done,
    List<String>? corruptPaths,
    bool? skippedUnavailable,
    bool? needsReview,
    List<String>? pendingMissingPaths,
  }) {
    return ScanProgress(
      found: found ?? this.found,
      processed: processed ?? this.processed,
      added: added ?? this.added,
      updated: updated ?? this.updated,
      removed: removed ?? this.removed,
      errors: errors ?? this.errors,
      unreadableDirs: unreadableDirs ?? this.unreadableDirs,
      done: done ?? this.done,
      corruptPaths: corruptPaths ?? this.corruptPaths,
      skippedUnavailable: skippedUnavailable ?? this.skippedUnavailable,
      needsReview: needsReview ?? this.needsReview,
      pendingMissingPaths: pendingMissingPaths ?? this.pendingMissingPaths,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScanProgress &&
          runtimeType == other.runtimeType &&
          found == other.found &&
          processed == other.processed &&
          added == other.added &&
          updated == other.updated &&
          removed == other.removed &&
          errors == other.errors &&
          unreadableDirs == other.unreadableDirs &&
          done == other.done &&
          skippedUnavailable == other.skippedUnavailable &&
          needsReview == other.needsReview;

  @override
  int get hashCode =>
      found.hashCode ^
      processed.hashCode ^
      added.hashCode ^
      updated.hashCode ^
      removed.hashCode ^
      errors.hashCode ^
      unreadableDirs.hashCode ^
      done.hashCode;

  @override
  String toString() =>
      'ScanProgress(found: $found, processed: $processed, added: $added, updated: $updated, removed: $removed, errors: $errors, unreadableDirs: $unreadableDirs, done: $done)';
}

/// Discovers audio files, extracts tags in a background isolate, and synchronizes
/// the library database in transactional batches.
class LibraryScanner {
  /// Supported audio file extensions (lowercase with leading dot).
  static const Set<String> supportedExtensions = {
    '.mp3',
    '.flac',
    '.m4a',
    '.aac',
    '.ogg',
    '.opus',
    '.wav',
    '.wma',
    '.aiff',
    '.aif',
    '.ape',
    '.wv',
  };

  /// The target storage repository.
  final LibraryRepository repository;

  /// Tag reader used for audio metadata extraction.
  final TagReader tagReader;

  /// Directory path where album cover art is cached.
  final String? coversDirectory;

  /// Batch size for isolate-to-database transactions.
  final int batchSize;

  Isolate? _activeIsolate;
  ReceivePort? _activeReceivePort;
  SendPort? _workerControlPort;
  bool _isCancelled = false;

  /// Directory paths that simulate permission/IO errors during testing.
  final List<String> unreadablePaths;

  /// Probe used before scanning a root folder to confirm it exists and is listable.
  final FolderProbe folderProbe;

  /// Optional in-memory availability tracker updated on unavailable/needs-review scans.
  final FolderAvailabilityService? availabilityService;

  /// Creates a [LibraryScanner].
  LibraryScanner({
    required this.repository,
    this.tagReader = const AudioMetadataTagReader(),
    this.coversDirectory,
    this.batchSize = 200,
    this.unreadablePaths = const [],
    this.folderProbe = defaultFolderProbe,
    this.availabilityService,
  });

  /// Cancels any currently executing scan.
  void cancel() {
    _isCancelled = true;
    _workerControlPort?.send(const _CancelSignal());
    _activeIsolate?.kill(priority: Isolate.immediate);
    _cleanupIsolate();
  }

  /// Scans a library folder, yielding [ScanProgress] updates.
  ///
  /// [folder] may be a [LibraryFolder] instance or a [String] filesystem path.
  /// When [repairLegacyTagEncoding] is `true`, garbled legacy single-byte /
  /// UTF-8 mojibake tags are repaired cleanly on ingestion while preserving raw
  /// identity keys. When [forceReindex] is `true`, unchanged files also re-read
  /// tags without deleting any tracks.
  Stream<ScanProgress> scan(
    dynamic folder, {
    bool repairLegacyTagEncoding = true,
    bool forceReindex = false,
  }) async* {
    _isCancelled = false;

    LibraryFolder targetFolder;
    if (folder is LibraryFolder) {
      if (folder.id == null) {
        targetFolder = await repository.addFolder(folder.path);
      } else {
        targetFolder = folder;
      }
    } else if (folder is String) {
      targetFolder = await repository.addFolder(folder);
    } else {
      throw ArgumentError.value(folder, 'folder', 'Must be a LibraryFolder or String path');
    }

    final folderId = targetFolder.id!;
    final isAvailable = availabilityService != null
        ? await availabilityService!.checkFolder(targetFolder)
        : folderProbe(targetFolder.path);
    if (!isAvailable) {
      AppLogger.instance.warn(
        'LibraryScanner',
        'Skipping scan for unavailable root folder: ${targetFolder.path}',
      );
      yield const ScanProgress(done: true, skippedUnavailable: true);
      return;
    }

    final existing = await repository.existingFiles(folderId);

    // Resolve covers directory if not provided.
    final effectiveCoversDir =
        coversDirectory ?? await CoverCache.resolveDefaultDirectory();

    var progress = const ScanProgress();
    yield progress;

    if (_isCancelled) {
      yield progress.copyWith(done: true);
      return;
    }

    final receivePort = ReceivePort();
    _activeReceivePort = receivePort;

    // Convert map to plain records/maps sendable across isolates with normalized paths.
    final existingStats = <String, ({int mtimeMs, int sizeBytes})>{};
    for (final entry in existing.entries) {
      existingStats[p.normalize(entry.key)] = entry.value;
    }

    final config = _WorkerConfig(
      sendPort: receivePort.sendPort,
      folderPath: p.normalize(targetFolder.path),
      folderId: folderId,
      existingFiles: existingStats,
      tagReader: tagReader,
      coversDirectory: effectiveCoversDir,
      batchSize: batchSize,
      unreadablePaths: unreadablePaths.map(p.normalize).toList(),
      repairLegacyTagEncoding: repairLegacyTagEncoding,
      forceReindex: forceReindex,
    );

    _activeIsolate = await Isolate.spawn(_scanWorkerEntry, config);

    final corruptPaths = <String>[];
    int totalAdded = 0;
    int totalUpdated = 0;
    int totalRemoved = 0;
    bool linksRebuilt = false;

    Future<void> ensureLinksRebuilt() async {
      if (linksRebuilt) return;
      linksRebuilt = true;
      try {
        await repository.rebuildArtistLinks();
      } catch (e, st) {
        AppLogger.instance.warn(
          'LibraryScanner',
          'Failed rebuilding artist links after scan',
          e,
          st,
        );
      }
    }

    try {
      await for (final message in receivePort) {
        if (_isCancelled) break;

        if (message is _WorkerControlPortMessage) {
          _workerControlPort = message.controlPort;
        } else if (message is _BatchMessage) {
          // Guard against inserting tracks for a folder that was removed mid-scan.
          final folderStillExists = (await repository.listFolders())
              .any((f) => f.id == folderId);
          if (!folderStillExists) {
            AppLogger.instance.warn(
              'LibraryScanner',
              'Stopping scan batch insert for removed folder id=$folderId',
            );
            _isCancelled = true;
            break;
          }

          // Build Track models and batch upsert in one transaction.
          final tracks = message.items.map((item) {
            return Track(
              path: item.path,
              folderId: folderId,
              title: item.title,
              artist: item.artist,
              albumArtist: item.albumArtist,
              album: item.album,
              trackNo: item.trackNo,
              discNo: item.discNo,
              year: item.year,
              durationMs: item.durationMs,
              mtimeMs: item.mtimeMs,
              sizeBytes: item.sizeBytes,
              coverKey: item.coverKey,
              genre: item.genre,
              rawTitle: item.rawTitle,
              rawArtist: item.rawArtist,
              rawAlbum: item.rawAlbum,
              addedAt: DateTime.now().toUtc(),
            );
          }).toList();

          await repository.upsertTracksFromScan(tracks);

          totalAdded += message.addedInBatch;
          totalUpdated += message.updatedInBatch;

          progress = progress.copyWith(
            added: totalAdded,
            updated: totalUpdated,
            processed: message.totalProcessed,
            found: message.totalFound,
            errors: message.totalErrors,
          );
          yield progress;
        } else if (message is _ProgressUpdateMessage) {
          if (message.newCorruptPath != null) {
            corruptPaths.add(message.newCorruptPath!);
          }
          progress = progress.copyWith(
            found: message.found,
            processed: message.processed,
            errors: message.errors,
            corruptPaths: List.unmodifiable(corruptPaths),
          );
          yield progress;
        } else if (message is _ScanCompleteMessage) {
          final folderStillExists = (await repository.listFolders())
              .any((f) => f.id == folderId);
          if (!folderStillExists) {
            AppLogger.instance.warn(
              'LibraryScanner',
              'Skipping scan completion writes for removed folder id=$folderId',
            );
            _isCancelled = true;
            break;
          }

          var trippedSafetyValve = false;
          var pendingMissing = const <String>[];
          if (!_isCancelled &&
              message.unreadableDirs == 0 &&
              message.missingPaths.isNotEmpty) {
            if (shouldTripMissingTracksSafetyValve(
              existingCount: existing.length,
              missingCount: message.missingPaths.length,
            )) {
              trippedSafetyValve = true;
              pendingMissing = List.unmodifiable(message.missingPaths);
              availabilityService?.markNeedsReview(targetFolder, pendingMissing);
              AppLogger.instance.warn(
                'LibraryScanner',
                'Safety valve held removal of ${pendingMissing.length}/${existing.length} missing tracks in ${targetFolder.path}',
              );
            } else {
              await repository.removeTracksByPath(message.missingPaths);
              totalRemoved = message.missingPaths.length;
              availabilityService?.clearNeedsReview(folderId);
            }
          } else if (!_isCancelled && message.unreadableDirs == 0) {
            availabilityService?.clearNeedsReview(folderId);
          }

          if (!_isCancelled) {
            await repository.markFolderScanned(folderId, DateTime.now().toUtc());
            await repository.reconcileTrackIdentities(
              markUnmatchedMissing:
                  message.unreadableDirs == 0 && !trippedSafetyValve,
            );
          }

          await ensureLinksRebuilt();

          progress = progress.copyWith(
            found: message.totalFound,
            processed: message.totalProcessed,
            added: totalAdded,
            updated: totalUpdated,
            removed: totalRemoved,
            errors: message.totalErrors,
            unreadableDirs: message.unreadableDirs,
            corruptPaths: List.unmodifiable(message.corruptPaths),
            needsReview: trippedSafetyValve,
            pendingMissingPaths: pendingMissing,
            done: true,
          );
          yield progress;
          break;
        }
      }
    } finally {
      _cleanupIsolate();
      await ensureLinksRebuilt();
    }

    if (_isCancelled && !progress.done) {
      yield progress.copyWith(done: true);
    }
  }

  void _cleanupIsolate() {
    _workerControlPort = null;
    _activeReceivePort?.close();
    _activeReceivePort = null;
    _activeIsolate = null;
  }
}

// ── Background Isolate Implementation ──────────────────────────────────────

class _WorkerConfig {
  final SendPort sendPort;
  final String folderPath;
  final int folderId;
  final Map<String, ({int mtimeMs, int sizeBytes})> existingFiles;
  final TagReader tagReader;
  final String coversDirectory;
  final int batchSize;
  final List<String> unreadablePaths;
  final bool repairLegacyTagEncoding;
  final bool forceReindex;

  const _WorkerConfig({
    required this.sendPort,
    required this.folderPath,
    required this.folderId,
    required this.existingFiles,
    required this.tagReader,
    required this.coversDirectory,
    required this.batchSize,
    this.unreadablePaths = const [],
    this.repairLegacyTagEncoding = true,
    this.forceReindex = false,
  });
}

class _WorkerControlPortMessage {
  final SendPort controlPort;
  const _WorkerControlPortMessage(this.controlPort);
}

class _ScannedTrackItem {
  final String path;
  final String title;
  final String artist;
  final String? albumArtist;
  final String? album;
  final int? trackNo;
  final int? discNo;
  final int? year;
  final int durationMs;
  final int mtimeMs;
  final int sizeBytes;
  final String? coverKey;
  final String? genre;
  final String? rawTitle;
  final String? rawArtist;
  final String? rawAlbum;

  const _ScannedTrackItem({
    required this.path,
    required this.title,
    required this.artist,
    this.albumArtist,
    this.album,
    this.trackNo,
    this.discNo,
    this.year,
    required this.durationMs,
    required this.mtimeMs,
    required this.sizeBytes,
    this.coverKey,
    this.genre,
    this.rawTitle,
    this.rawArtist,
    this.rawAlbum,
  });
}

class _BatchMessage {
  final List<_ScannedTrackItem> items;
  final int addedInBatch;
  final int updatedInBatch;
  final int totalProcessed;
  final int totalFound;
  final int totalErrors;

  const _BatchMessage({
    required this.items,
    required this.addedInBatch,
    required this.updatedInBatch,
    required this.totalProcessed,
    required this.totalFound,
    required this.totalErrors,
  });
}

class _ProgressUpdateMessage {
  final int found;
  final int processed;
  final int errors;
  final String? newCorruptPath;

  const _ProgressUpdateMessage({
    required this.found,
    required this.processed,
    required this.errors,
    this.newCorruptPath,
  });
}

class _ScanCompleteMessage {
  final List<String> missingPaths;
  final int totalFound;
  final int totalProcessed;
  final int totalErrors;
  final int unreadableDirs;
  final List<String> corruptPaths;

  const _ScanCompleteMessage({
    required this.missingPaths,
    required this.totalFound,
    required this.totalProcessed,
    required this.totalErrors,
    this.unreadableDirs = 0,
    required this.corruptPaths,
  });
}

class _CancelSignal {
  const _CancelSignal();
}

void _scanWorkerEntry(_WorkerConfig config) async {
  final controlPort = ReceivePort();
  config.sendPort.send(_WorkerControlPortMessage(controlPort.sendPort));

  var isCancelled = false;
  controlPort.listen((message) {
    if (message is _CancelSignal) {
      isCancelled = true;
    }
  });

  final rootDir = Directory(config.folderPath);
  if (!rootDir.existsSync()) {
    config.sendPort.send(const _ScanCompleteMessage(
      missingPaths: [],
      totalFound: 0,
      totalProcessed: 0,
      totalErrors: 0,
      corruptPaths: [],
    ));
    controlPort.close();
    return;
  }

  final dirQueue = <Directory>[rootDir];
  final scannedPaths = <String>{};
  final corruptPaths = <String>[];
  final currentBatch = <_ScannedTrackItem>[];

  int foundCount = 0;
  int processedCount = 0;
  int addedInBatch = 0;
  int updatedInBatch = 0;
  int errorCount = 0;
  int unreadableDirsCount = 0;

  // Track albums that already have a cover key saved.
  final knownCoverKeys = <String, String>{};

  while (dirQueue.isNotEmpty && !isCancelled) {
    final currentDir = dirQueue.removeLast();
    List<FileSystemEntity> entities;

    try {
      if (config.unreadablePaths.contains(p.normalize(currentDir.path))) {
        throw const FileSystemException('Directory unreadable (simulated permission/IO error)');
      }
      entities = currentDir.listSync(followLinks: false);
    } catch (e, st) {
      AppLogger.instance.warn(
        'LibraryScanner',
        'Directory unreadable during scan',
        e,
        st,
      );
      unreadableDirsCount++;
      continue;
    }

    for (final entity in entities) {
      if (isCancelled) break;

      if (entity is Directory) {
        final dirName = p.basename(entity.path);
        if (_isIgnoredDirectory(dirName)) continue;
        dirQueue.add(entity);
      } else if (entity is File) {
        final ext = p.extension(entity.path).toLowerCase();
        if (!LibraryScanner.supportedExtensions.contains(ext)) continue;

        foundCount++;
        final filePath = p.normalize(entity.path);
        scannedPaths.add(filePath);

        FileStat stat;
        try {
          stat = entity.statSync();
        } catch (e, st) {
          AppLogger.instance.warn(
            'LibraryScanner',
            'Failed stat on scanned file',
            e,
            st,
          );
          errorCount++;
          corruptPaths.add(filePath);
          processedCount++;
          config.sendPort.send(_ProgressUpdateMessage(
            found: foundCount,
            processed: processedCount,
            errors: errorCount,
            newCorruptPath: filePath,
          ));
          continue;
        }

        final mtimeMs = stat.modified.millisecondsSinceEpoch;
        final sizeBytes = stat.size;
        final existing = config.existingFiles[filePath];

        if (!config.forceReindex &&
            existing != null &&
            existing.mtimeMs == mtimeMs &&
            existing.sizeBytes == sizeBytes) {
          // File unchanged: skip reading tags.
          processedCount++;
          if (processedCount % 50 == 0) {
            config.sendPort.send(_ProgressUpdateMessage(
              found: foundCount,
              processed: processedCount,
              errors: errorCount,
            ));
          }
          continue;
        }

        final isUpdate = existing != null;

        // Read tags with per-file try/catch.
        try {
          final tags = await config.tagReader.readTags(filePath, readCover: true);

          // Fallbacks when tags are missing:
          // title = file name without extension
          // album = null (singles without an album tag stay individual)
          // artist = 'Unknown artist'
          final rawTagTitle = tags.title?.trim();
          final String title;
          final String? storedRawTitle;
          if (rawTagTitle != null && rawTagTitle.isNotEmpty) {
            if (config.repairLegacyTagEncoding) {
              final repaired = TagEncodingRepair.tryRepair(rawTagTitle);
              title = repaired.text;
              storedRawTitle = repaired.isRepaired ? rawTagTitle : null;
            } else {
              title = rawTagTitle;
              storedRawTitle = null;
            }
          } else {
            title = p.basenameWithoutExtension(filePath);
            storedRawTitle = null;
          }

          final rawTagAlbum = tags.album?.trim();
          final String? album;
          final String? storedRawAlbum;
          if (rawTagAlbum != null && rawTagAlbum.isNotEmpty) {
            if (config.repairLegacyTagEncoding) {
              final repaired = TagEncodingRepair.tryRepair(rawTagAlbum);
              album = repaired.text;
              storedRawAlbum = repaired.isRepaired ? rawTagAlbum : null;
            } else {
              album = rawTagAlbum;
              storedRawAlbum = null;
            }
          } else {
            album = null;
            storedRawAlbum = null;
          }

          final rawTagArtist = tags.artist?.trim();
          final String artist;
          final String? storedRawArtist;
          if (rawTagArtist != null && rawTagArtist.isNotEmpty) {
            if (config.repairLegacyTagEncoding) {
              final repaired = TagEncodingRepair.tryRepair(rawTagArtist);
              artist = repaired.text;
              storedRawArtist = repaired.isRepaired ? rawTagArtist : null;
            } else {
              artist = rawTagArtist;
              storedRawArtist = null;
            }
          } else {
            artist = 'Unknown artist';
            storedRawArtist = null;
          }

          final rawTagAlbumArtist = tags.albumArtist?.trim();
          final String? albumArtist;
          if (rawTagAlbumArtist != null && rawTagAlbumArtist.isNotEmpty) {
            albumArtist = config.repairLegacyTagEncoding
                ? TagEncodingRepair.tryRepair(rawTagAlbumArtist).text
                : rawTagAlbumArtist;
          } else {
            albumArtist = null;
          }

          final rawTagGenre = tags.genre?.trim();
          final String? genre;
          if (rawTagGenre != null && rawTagGenre.isNotEmpty) {
            genre = config.repairLegacyTagEncoding
                ? TagEncodingRepair.tryRepair(rawTagGenre).text
                : rawTagGenre;
          } else {
            genre = tags.genre;
          }

          final durationMs = tags.durationMs ?? 0;

          // Cover art handling: save ONE embedded cover per album (or per untagged
          // single path) to covers folder using unified AlbumIdentity.
          final albumKey = CoverCache.computeCoverKey(
            albumArtist: albumArtist,
            artist: artist,
            album: album,
            trackPath: filePath,
          );

          String? coverKey;
          if (tags.embeddedCover != null && tags.embeddedCover!.isNotEmpty) {
            coverKey = CoverCache.saveCoverSync(
              albumArtist: albumArtist,
              artist: artist,
              album: album,
              trackPath: filePath,
              bytes: tags.embeddedCover!,
              coversDirectory: config.coversDirectory,
            );
            knownCoverKeys[albumKey] = coverKey;
          } else {
            if (knownCoverKeys.containsKey(albumKey)) {
              coverKey = knownCoverKeys[albumKey];
            } else if (CoverCache.hasCover(
              albumKey,
              coversDirectory: config.coversDirectory,
            )) {
              coverKey = albumKey;
              knownCoverKeys[albumKey] = albumKey;
            }
          }

          currentBatch.add(_ScannedTrackItem(
            path: filePath,
            title: title,
            artist: artist,
            albumArtist: albumArtist,
            album: album,
            trackNo: tags.trackNo,
            discNo: tags.discNo,
            year: tags.year,
            durationMs: durationMs,
            mtimeMs: mtimeMs,
            sizeBytes: sizeBytes,
            coverKey: coverKey,
            genre: genre,
            rawTitle: storedRawTitle,
            rawArtist: storedRawArtist,
            rawAlbum: storedRawAlbum,
          ));

          processedCount++;
          if (isUpdate) {
            updatedInBatch++;
          } else {
            addedInBatch++;
          }

          if (currentBatch.length >= config.batchSize) {
            config.sendPort.send(_BatchMessage(
              items: List.of(currentBatch),
              addedInBatch: addedInBatch,
              updatedInBatch: updatedInBatch,
              totalProcessed: processedCount,
              totalFound: foundCount,
              totalErrors: errorCount,
            ));
            currentBatch.clear();
            addedInBatch = 0;
            updatedInBatch = 0;
          }
        } catch (e, st) {
          // Per-file try/catch: a corrupt file never stops the scan; count it and record the path.
          AppLogger.instance.warn(
            'LibraryScanner',
            'Failed reading tags for scanned file',
            e,
            st,
          );
          errorCount++;
          corruptPaths.add(filePath);
          processedCount++;
          config.sendPort.send(_ProgressUpdateMessage(
            found: foundCount,
            processed: processedCount,
            errors: errorCount,
            newCorruptPath: filePath,
          ));
        }
      }
    }
  }

  // Flush remaining batch.
  if (currentBatch.isNotEmpty && !isCancelled) {
    config.sendPort.send(_BatchMessage(
      items: List.of(currentBatch),
      addedInBatch: addedInBatch,
      updatedInBatch: updatedInBatch,
      totalProcessed: processedCount,
      totalFound: foundCount,
      totalErrors: errorCount,
    ));
    currentBatch.clear();
  }

  // Detect removed files: tracks in database whose files are no longer on disk.
  // If cancelled or any directory listing failed, skip removal of missing
  // tracks so unscanned folders/files stay intact.
  final missingPaths = computeMissingPaths(
    existingPaths: config.existingFiles.keys,
    scannedPaths: scannedPaths,
    isCancelled: isCancelled,
    unreadableDirsCount: unreadableDirsCount,
  );

  config.sendPort.send(_ScanCompleteMessage(
    missingPaths: missingPaths,
    totalFound: foundCount,
    totalProcessed: processedCount,
    totalErrors: errorCount,
    unreadableDirs: unreadableDirsCount,
    corruptPaths: corruptPaths,
  ));

  controlPort.close();
}

/// Computes tracks missing from disk after scanning a folder.
///
/// Returns an empty list when the scan was cancelled ([isCancelled]) or
/// encountered unreadable directories ([unreadableDirsCount] > 0) so unscanned
/// files are never removed from the library.
List<String> computeMissingPaths({
  required Iterable<String> existingPaths,
  required Set<String> scannedPaths,
  required bool isCancelled,
  required int unreadableDirsCount,
}) {
  if (isCancelled || unreadableDirsCount > 0) {
    return const <String>[];
  }
  return existingPaths.where((path) => !scannedPaths.contains(path)).toList();
}

bool _isIgnoredDirectory(String name) {
  final lower = name.toLowerCase();
  return lower.startsWith('.') ||
      lower.startsWith(r'$') ||
      lower == 'system volume information';
}
