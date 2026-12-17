/// Pure Dart helpers for normalizing local filesystem paths and `file://` URIs
/// into canonical keys for cross-format comparison.
library;

import 'package:path/path.dart' as p;

import '../diagnostics/app_logger.dart';

/// Relationship between a candidate library folder root and an existing root.
enum FolderPathRelation {
  /// Neither folder contains or duplicates the other.
  unrelated,

  /// Candidate refers to the exact same canonical folder root as existing.
  duplicate,

  /// Candidate is a subfolder inside the existing folder root.
  insideExisting,

  /// Candidate is a parent folder containing the existing folder root.
  containsExisting,
}

/// Pure utilities for converting between `file://` URIs and filesystem paths.
abstract final class FilePathUtils {
  /// Returns `true` when [value] uses Windows drive/UNC syntax or backslashes.
  static bool isWindowsPath(String value) {
    final trimmed = value.trim();
    return RegExp(r'^[a-zA-Z]:[/\\]').hasMatch(trimmed) ||
        trimmed.startsWith(r'\\') ||
        trimmed.contains(r'\');
  }

  /// Converts a `file://` URI into a plain filesystem path, or returns [raw]
  /// trimmed if it is already a plain path.
  static String fromUriOrPath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length >= 7 &&
        trimmed.substring(0, 7).toLowerCase() == 'file://') {
      final afterScheme = trimmed.substring(7);

      // Handle malformed 2-slash Windows drive URIs like "file://C:/song.mp3".
      if (RegExp(r'^[a-zA-Z]:($|[/\\])').hasMatch(afterScheme)) {
        var decoded = afterScheme;
        try {
          decoded = Uri.decodeFull(decoded);
        } catch (e, st) {
          AppLogger.instance.debug(
            'FilePathUtils',
            'Percent decode fallback used on Windows file URI',
            e,
            st,
          );
        }
        return decoded.replaceAll('/', r'\');
      }

      final uri = Uri.tryParse(trimmed);
      if (uri != null && uri.scheme.toLowerCase() == 'file') {
        try {
          if (uri.host.isNotEmpty) {
            return uri.toFilePath(windows: true);
          }
          if (RegExp(r'^/[a-zA-Z]:($|[/\\])').hasMatch(uri.path)) {
            return uri.toFilePath(windows: true);
          }
          return uri.toFilePath(windows: false);
        } catch (e, st) {
          // Fall through to manual decode below.
          AppLogger.instance.debug(
            'FilePathUtils',
            'Uri.toFilePath failed, using manual path fallback',
            e,
            st,
          );
        }
      }

      var rest = afterScheme;
      try {
        rest = Uri.decodeFull(rest);
      } catch (e, st) {
        AppLogger.instance.debug(
          'FilePathUtils',
          'Percent decode fallback used on URI remainder',
          e,
          st,
        );
      }
      if (RegExp(r'^/[a-zA-Z]:($|[/\\])').hasMatch(rest)) {
        return rest.substring(1).replaceAll('/', r'\');
      }
      if (!rest.startsWith('/')) {
        return '\\\\${rest.replaceAll('/', r'\')}';
      }
      return rest;
    }
    return trimmed;
  }

  /// Produces a canonical comparison key for [raw] (accepting plain Windows,
  /// POSIX, extended-length `\\?\` paths, or `file://` URI inputs) so
  /// equivalent paths compare equal.
  static String canonicalKey(String raw) {
    var plain = fromUriOrPath(raw);
    if (plain.isEmpty) return '';

    // Normalize Windows extended-length prefixes:
    //   \\?\UNC\server\share\... -> //server/share/...
    //   \\?\D:\Music\...         -> D:\Music\...
    final lowerPlain = plain.toLowerCase();
    if (lowerPlain.startsWith(r'\\?\unc\') || lowerPlain.startsWith('//?/unc/')) {
      plain = '//${plain.substring(8)}';
    } else if (plain.startsWith(r'\\?\') || plain.startsWith('//?/')) {
      plain = plain.substring(4);
    }

    final isUnc = plain.startsWith(r'\\') || plain.startsWith('//');
    var unified = plain.replaceAll(r'\', '/');

    if (RegExp(r'^/[a-zA-Z]:/').hasMatch(unified)) {
      unified = unified.substring(1);
    }

    if (isUnc) {
      final withoutPrefix = unified.replaceFirst(RegExp(r'^/+'), '');
      var normalized = p.posix.normalize(withoutPrefix);
      if (normalized.length > 1 && normalized.endsWith('/')) {
        normalized = normalized.substring(0, normalized.length - 1);
      }
      return '//$normalized'.toLowerCase();
    }

    var normalized = p.posix.normalize(unified);
    if (normalized.length > 1 && normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (RegExp(r'^[a-zA-Z]:(/|$)').hasMatch(normalized)) {
      return normalized.toLowerCase();
    }
    return normalized;
  }

  /// Compares [candidatePath] against an [existingPath] using [canonicalKey]
  /// to detect exact duplicates or parent/child folder overlap without
  /// confusing sibling prefixes (e.g. `D:\Music` vs `D:\Music2`).
  static FolderPathRelation folderRelation(
    String candidatePath,
    String existingPath,
  ) {
    final candidateKey = canonicalKey(candidatePath);
    final existingKey = canonicalKey(existingPath);
    if (candidateKey.isEmpty || existingKey.isEmpty) {
      return FolderPathRelation.unrelated;
    }
    if (candidateKey == existingKey) {
      return FolderPathRelation.duplicate;
    }
    if (_isSubpath(candidateKey, existingKey)) {
      return FolderPathRelation.insideExisting;
    }
    if (_isSubpath(existingKey, candidateKey)) {
      return FolderPathRelation.containsExisting;
    }
    return FolderPathRelation.unrelated;
  }

  static bool _isSubpath(String childKey, String parentKey) {
    if (parentKey == '/') {
      return childKey.startsWith('/') && childKey.length > 1;
    }
    return childKey.startsWith('$parentKey/');
  }
}
