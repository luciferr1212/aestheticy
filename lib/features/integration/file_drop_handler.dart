import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../app/launch_args.dart';
import '../../core/result.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/file_path_utils.dart';
import '../../library/library_scanner.dart';
import '../../library/scan_service.dart';

/// Read-only classification of raw OS drag-and-drop paths into playable audio
/// files and folder candidates.
class DropClassification {
  /// Validated, deduplicated regular audio file paths (capped at [LaunchArgs.maxPaths]).
  final List<String> audioFiles;

  /// Validated, deduplicated existing directory paths in drop order.
  final List<String> folderPaths;

  /// Creates a [DropClassification].
  const DropClassification({
    required this.audioFiles,
    required this.folderPaths,
  });

  /// Whether at least one usable audio file or folder was found.
  bool get hasUsableItems => audioFiles.isNotEmpty || folderPaths.isNotEmpty;

  /// Inspects [rawPaths] read-only without writing, copying, moving, or deleting.
  static DropClassification classify(
    List<String> rawPaths, {
    Set<String> allowedExtensions = LibraryScanner.supportedExtensions,
    int maxAudioFiles = LaunchArgs.maxPaths,
    AppLogger? logger,
  }) {
    final log = logger ?? AppLogger.instance;
    final audioFiles = <String>[];
    final folderPaths = <String>[];
    final seenAudioKeys = <String>{};
    final seenFolderKeys = <String>{};

    for (final raw in rawPaths) {
      if (raw.isEmpty || raw.length > LaunchArgs.maxArgLength) {
        continue;
      }

      final plain = raw.toLowerCase().startsWith('file://')
          ? FilePathUtils.fromUriOrPath(raw)
          : raw;
      if (plain.isEmpty || plain.length > LaunchArgs.maxArgLength) {
        continue;
      }

      final resolved = p.normalize(plain);
      if (resolved.isEmpty || resolved.length > LaunchArgs.maxArgLength) {
        continue;
      }

      FileSystemEntityType entityType;
      try {
        entityType = FileSystemEntity.typeSync(resolved, followLinks: true);
      } catch (e, st) {
        log.debug(
          'FileDrop',
          'Skipping unreadable dropped path (${e.runtimeType})',
          e,
          st,
        );
        continue;
      }

      if (entityType == FileSystemEntityType.directory) {
        final key = FilePathUtils.canonicalKey(resolved);
        if (key.isEmpty || !seenFolderKeys.add(key)) {
          continue;
        }
        folderPaths.add(resolved);
        continue;
      }

      if (entityType == FileSystemEntityType.file) {
        if (audioFiles.length >= maxAudioFiles) {
          continue;
        }
        final ext = p.extension(resolved).toLowerCase();
        if (!allowedExtensions.contains(ext)) {
          continue;
        }
        final key = FilePathUtils.canonicalKey(resolved);
        if (key.isEmpty || !seenAudioKeys.add(key)) {
          continue;
        }
        audioFiles.add(resolved);
      }
    }

    return DropClassification(
      audioFiles: List.unmodifiable(audioFiles),
      folderPaths: List.unmodifiable(folderPaths),
    );
  }
}

/// Coordinates dropped audio files (via the QW3a coalescer/open-files flow),
/// sequential folder add confirmations (via [ScanService.addFolderResult]), and
/// non-blocking feedback when nothing usable was dropped.
class FileDropHandler {
  final void Function(List<String> audioPaths) onOpenAudioFiles;
  final ScanService scanService;
  final Future<bool> Function(String folderName, String folderPath)
      confirmAddFolder;
  final void Function(AppError error)? onAddFolderError;
  final VoidCallback? onNothingUsable;
  final AppLogger _logger;

  final List<String> _pendingFolders = [];
  bool _isDrainingFolders = false;
  bool _disposed = false;

  /// Creates a [FileDropHandler].
  FileDropHandler({
    required this.onOpenAudioFiles,
    required this.scanService,
    required this.confirmAddFolder,
    this.onAddFolderError,
    this.onNothingUsable,
    AppLogger? logger,
  }) : _logger = logger ?? AppLogger.instance;

  /// Classifies [rawPaths] and dispatches files and/or folder confirmations.
  Future<void> handleDroppedPaths(List<String> rawPaths) async {
    if (_disposed) return;

    final classified = DropClassification.classify(
      rawPaths,
      logger: _logger,
    );
    if (!classified.hasUsableItems) {
      onNothingUsable?.call();
      return;
    }

    if (classified.audioFiles.isNotEmpty) {
      onOpenAudioFiles(classified.audioFiles);
    }

    if (classified.folderPaths.isNotEmpty) {
      _pendingFolders.addAll(classified.folderPaths);
      await _drainFolderPrompts();
    }
  }

  Future<void> _drainFolderPrompts() async {
    if (_isDrainingFolders || _disposed) return;
    _isDrainingFolders = true;
    try {
      while (!_disposed && _pendingFolders.isNotEmpty) {
        final folderPath = _pendingFolders.removeAt(0);
        final folderName = _displayFolderName(folderPath);

        bool accepted = false;
        try {
          accepted = await confirmAddFolder(folderName, folderPath);
        } catch (e, st) {
          _logger.warn(
            'FileDrop',
            'Folder confirmation dialog failed (${e.runtimeType})',
            e,
            st,
          );
          accepted = false;
        }
        if (!accepted || _disposed) {
          continue;
        }

        final result = await scanService.addFolderResult(folderPath);
        if (_disposed) break;
        if (result case Err(:final error)) {
          onAddFolderError?.call(error);
        }
      }
    } finally {
      _isDrainingFolders = false;
    }
  }

  static String _displayFolderName(String folderPath) {
    final trimmed = folderPath.replaceAll(RegExp(r'[\\/]+$'), '');
    final base = p.basename(trimmed.isEmpty ? folderPath : trimmed);
    return base.isNotEmpty ? base : folderPath;
  }

  /// Clears any pending folder prompts and prevents future drop processing.
  void dispose() {
    _disposed = true;
    _pendingFolders.clear();
  }
}
