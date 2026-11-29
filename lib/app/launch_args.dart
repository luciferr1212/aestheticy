import 'dart:io';

import 'package:path/path.dart' as p;

import '../diagnostics/app_logger.dart';
import '../library/file_path_utils.dart';
import '../library/library_scanner.dart';

/// Parsed command-line launch arguments for Aestheticy.
class LaunchArgs {
  /// Maximum number of audio file paths accepted from a single invocation.
  static const int maxPaths = 500;

  /// Maximum accepted character length for any raw or resolved argument string.
  static const int maxArgLength = 4096;

  /// CLI flag requesting Aestheticy to launch minimized / hidden to tray.
  static const String minimizedFlag = '--minimized';

  /// Validated, deduplicated regular audio file paths from launch arguments.
  final List<String> filePaths;

  /// Whether `--minimized` was passed on the command line.
  final bool startMinimized;

  /// Creates a [LaunchArgs] snapshot.
  const LaunchArgs({
    this.filePaths = const [],
    this.startMinimized = false,
  });

  /// Parses raw CLI [args], collecting up to [maxPaths] existing regular audio
  /// files whose extensions belong to [allowedExtensions] and checking for
  /// `--minimized`. Unknown flags, directories, missing files, and oversized
  /// strings (> [maxArgLength] characters) are ignored.
  static LaunchArgs parse(
    List<String> args, {
    Directory? workingDirectory,
    Set<String> allowedExtensions = LibraryScanner.supportedExtensions,
  }) {
    final baseDir = workingDirectory ?? Directory.current;
    final paths = <String>[];
    final seenKeys = <String>{};
    var startMinimized = false;

    for (final rawArg in args) {
      if (rawArg.isEmpty || rawArg.length > maxArgLength) {
        continue;
      }

      if (rawArg == minimizedFlag) {
        startMinimized = true;
        continue;
      }

      if (rawArg.startsWith('-')) {
        continue;
      }

      if (paths.length >= maxPaths) {
        continue;
      }

      final plain = rawArg.toLowerCase().startsWith('file://')
          ? FilePathUtils.fromUriOrPath(rawArg)
          : rawArg;
      if (plain.isEmpty || plain.length > maxArgLength) {
        continue;
      }

      final resolved = p.normalize(
        p.isAbsolute(plain) ? plain : p.join(baseDir.path, plain),
      );
      if (resolved.isEmpty || resolved.length > maxArgLength) {
        continue;
      }

      final ext = p.extension(resolved).toLowerCase();
      if (!allowedExtensions.contains(ext)) {
        continue;
      }

      FileSystemEntityType entityType;
      try {
        entityType = FileSystemEntity.typeSync(resolved, followLinks: true);
      } catch (e, st) {
        AppLogger.instance.debug(
          'LaunchArgs',
          'Skipping unreadable launch path (${e.runtimeType})',
          e,
          st,
        );
        continue;
      }

      if (entityType != FileSystemEntityType.file) {
        continue;
      }

      final key = FilePathUtils.canonicalKey(resolved);
      if (key.isEmpty || !seenKeys.add(key)) {
        continue;
      }

      paths.add(resolved);
    }

    return LaunchArgs(
      filePaths: List.unmodifiable(paths),
      startMinimized: startMinimized,
    );
  }
}
