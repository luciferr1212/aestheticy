import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/result.dart';
import '../../diagnostics/app_logger.dart';
import '../../features/persistence/atomic_file_writer.dart';
import '../../features/persistence/versioned_json_store.dart';
import '../../library/text_normalizer.dart';
import '../settings/app_settings.dart';

/// Entry mapping an artist name to localized display representations.
class ArtistDisplayNameEntry {
  /// The original artist name as tagged in files or shown in library.
  final String original;

  /// Localized Arabic display name (may be empty).
  final String ar;

  /// Localized English display name (may be empty).
  final String en;

  /// Creates an immutable [ArtistDisplayNameEntry].
  const ArtistDisplayNameEntry({
    required this.original,
    this.ar = '',
    this.en = '',
  });

  /// Serializes to a JSON map.
  Map<String, Object?> toJson() => {
        'original': original,
        'ar': ar,
        'en': en,
      };

  /// Deserializes from a JSON map with tolerant defaults.
  factory ArtistDisplayNameEntry.fromJson(Map<String, Object?>? json) {
    if (json == null) return const ArtistDisplayNameEntry(original: '');
    final original = json['original'] is String ? json['original'] as String : '';
    final ar = json['ar'] is String ? json['ar'] as String : '';
    final en = json['en'] is String ? json['en'] as String : '';
    return ArtistDisplayNameEntry(original: original, ar: ar, en: en);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArtistDisplayNameEntry &&
          runtimeType == other.runtimeType &&
          original == other.original &&
          ar == other.ar &&
          en == other.en;

  @override
  int get hashCode => Object.hash(original, ar, en);

  @override
  String toString() =>
      'ArtistDisplayNameEntry(original: $original, ar: $ar, en: $en)';
}

/// Store managing artist display names, disk persistence, and name resolution.
class ArtistNameStore extends ChangeNotifier {
  static const int currentSchemaVersion = 1;
  static const Set<String> _knownKeys = {'entries'};

  Future<Directory> Function()? _directoryProvider;
  Directory? _directory;
  final void Function(AppError error)? onError;
  final Map<String, ArtistDisplayNameEntry> _entries = {};
  Timer? _debounceTimer;
  AtomicFileWriter? _writer;
  Map<String, Object?> _unknownFields = const {};
  final VersionedJsonStoreHelper _versionHelper = VersionedJsonStoreHelper(
    storeName: 'ArtistNameStore',
    fileName: 'artist_display_names.json',
    currentSchemaVersion: currentSchemaVersion,
    knownKeys: _knownKeys,
    legacyRootAdapter: (decoded) {
      if (decoded is List) {
        return <String, Object?>{'schemaVersion': 0, 'entries': decoded};
      }
      throw const FormatException(
        'Expected List or Map root for artist_display_names.json',
      );
    },
  );

  /// Creates an [ArtistNameStore].
  ArtistNameStore({
    Future<Directory> Function()? directoryProvider,
    Directory? directory,
    this.onError,
    Map<String, ArtistDisplayNameEntry>? initialEntries,
  }) {
    _directoryProvider = directoryProvider;
    _directory = directory;
    if (directory != null) {
      _writer = AtomicFileWriter(
        File(p.join(directory.path, 'artist_display_names.json')),
        onError: onError,
      );
    }
    if (initialEntries != null) {
      for (final entry in initialEntries.values) {
        _entries[TextNormalizer.normalize(entry.original)] = entry;
      }
    }
  }

  AtomicFileWriter? _getWriter() {
    if (_writer != null) return _writer;
    if (_directory != null) {
      return _writer = AtomicFileWriter(
        File(p.join(_directory!.path, 'artist_display_names.json')),
        onError: onError,
      );
    }
    return null;
  }

  /// All entries currently held in memory.
  List<ArtistDisplayNameEntry> get entries =>
      List.unmodifiable(_entries.values);

  /// Total count of mapped artist names.
  int get count => _entries.length;

  /// Retrieves entry for [original] if one exists.
  ArtistDisplayNameEntry? getEntry(String original) {
    final key = TextNormalizer.normalize(original);
    return _entries[key];
  }

  /// Adds or updates display name entry for [original].
  void setEntry(String original, {String? ar, String? en}) {
    final trimmed = original.trim();
    if (trimmed.isEmpty) return;

    final key = TextNormalizer.normalize(trimmed);
    final existing = _entries[key];
    final entry = ArtistDisplayNameEntry(
      original: existing?.original ?? trimmed,
      ar: ar ?? existing?.ar ?? '',
      en: en ?? existing?.en ?? '',
    );
    _entries[key] = entry;
    notifyListeners();
    _scheduleWrite();
  }

  /// Removes entry for [original].
  void removeEntry(String original) {
    final key = TextNormalizer.normalize(original);
    if (_entries.remove(key) != null) {
      notifyListeners();
      _scheduleWrite();
    }
  }

  /// Returns original names of up to [limit] entries where [query] matches
  /// [original], [en], or [ar] (normalized with [TextNormalizer.normalizeForSearch], contains).
  List<String> findOriginalNamesMatching(String query, {int limit = 5}) {
    final normQuery = TextNormalizer.normalizeForSearch(query);
    if (normQuery.isEmpty) return const [];

    final results = <String>[];
    for (final entry in _entries.values) {
      final normOrig = TextNormalizer.normalizeForSearch(entry.original);
      final normEn = TextNormalizer.normalizeForSearch(entry.en);
      final normAr = TextNormalizer.normalizeForSearch(entry.ar);

      if (normOrig.contains(normQuery) ||
          (normEn.isNotEmpty && normEn.contains(normQuery)) ||
          (normAr.isNotEmpty && normAr.contains(normQuery))) {
        results.add(entry.original);
        if (results.length >= limit) break;
      }
    }
    return results;
  }

  /// Returns original artist names and substituted queries derived from
  /// display-only translation entries matching [query].
  List<String> expandedSearchQueries(String query) {
    final normQuery = TextNormalizer.normalizeForSearch(query);
    if (normQuery.isEmpty) return const [];

    final queryTokens =
        normQuery.split(' ').where((t) => t.isNotEmpty).toList();
    final expanded = <String>{};

    void checkField(String normField, String original) {
      if (normField.isEmpty) return;
      if (normField.contains(normQuery)) {
        expanded.add(original);
        return;
      }
      if (normQuery.contains(normField)) {
        final replaced = normQuery.replaceAll(normField, original).trim();
        if (replaced.isNotEmpty) expanded.add(replaced);
        expanded.add(original);
        return;
      }
      if (queryTokens.length > 1) {
        final matchingTokens =
            queryTokens.where((t) => normField.contains(t)).toList();
        if (matchingTokens.isNotEmpty) {
          var replaced = normQuery;
          for (final token in matchingTokens) {
            replaced = replaced.replaceAll(token, original);
          }
          final collapsed = replaced.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (collapsed.isNotEmpty) expanded.add(collapsed);
        }
      }
    }

    for (final entry in _entries.values) {
      checkField(TextNormalizer.normalizeForSearch(entry.ar), entry.original);
      checkField(TextNormalizer.normalizeForSearch(entry.en), entry.original);
    }

    expanded.removeWhere((q) => TextNormalizer.normalizeForSearch(q) == normQuery);
    return expanded.toList();
  }

  /// Resolves the display artist name using current [AppSettings] mode and language.
  String displayArtist(
    String original, {
    required AppSettings settings,
  }) {
    return resolve(
      original: original,
      mode: settings.artistNameMode,
      language: settings.language,
    );
  }

  /// Resolves [original] name according to [mode] and [language].
  ///
  /// - `asTagged`: returns [original].
  /// - `alwaysArabic`: returns `ar` translation if non-empty, else [original].
  /// - `followLanguage`: returns language-specific value ('ar' or 'en') if non-empty,
  ///   otherwise falls back to [original].
  ///
  /// Matching is strictly on the normalized original name (`TextNormalizer.normalize`),
  /// exact match of the whole string only.
  String resolve({
    required String original,
    required String mode,
    required String language,
  }) {
    if (mode == 'asTagged' || original.isEmpty) {
      return original;
    }

    final key = TextNormalizer.normalize(original);
    final entry = _entries[key];
    if (entry == null) {
      return original;
    }

    if (mode == 'alwaysArabic') {
      return entry.ar.isNotEmpty ? entry.ar : original;
    }

    // mode == 'followLanguage'
    if (language == 'ar') {
      return entry.ar.isNotEmpty ? entry.ar : original;
    } else {
      return entry.en.isNotEmpty ? entry.en : original;
    }
  }

  /// Initializes the store and loads display names from disk.
  Future<void> init() async {
    try {
      if (_directory == null) {
        final provider = _directoryProvider;
        if (provider != null) {
          _directory = await provider();
        } else {
          final supportDir = await getApplicationSupportDirectory();
          _directory = Directory(p.join(supportDir.path, 'Aestheticy'));
        }
      }
      if (!_directory!.existsSync()) {
        _directory!.createSync(recursive: true);
      }
      _writer ??= AtomicFileWriter(
        File(p.join(_directory!.path, 'artist_display_names.json')),
        onError: onError,
      );
      await _loadFromFile();
    } catch (e, st) {
      // Keep empty defaults, never throw to the UI
      AppLogger.instance.warn(
        'ArtistNameStore',
        'Failed initializing artist display names store',
        e,
        st,
      );
    }
  }

  Future<void> _loadFromFile() async {
    final dir = _directory;
    if (dir == null) return;
    final loaded = await _versionHelper.load(dir);
    if (loaded.wasQuarantined) {
      _entries.clear();
      _unknownFields = const {};
      return;
    }
    final data = loaded.data;
    if (data == null) return;

    _unknownFields = loaded.unknownFields;
    final rawEntries = data['entries'];
    if (rawEntries is List) {
      _entries.clear();
      for (final item in rawEntries) {
        if (item is Map<String, Object?>) {
          final entry = ArtistDisplayNameEntry.fromJson(item);
          if (entry.original.isNotEmpty) {
            _entries[TextNormalizer.normalize(entry.original)] = entry;
          }
        } else if (item is Map) {
          final entry = ArtistDisplayNameEntry.fromJson(
            Map<String, Object?>.from(item),
          );
          if (entry.original.isNotEmpty) {
            _entries[TextNormalizer.normalize(entry.original)] = entry;
          }
        }
      }
    }
  }

  void _scheduleWrite() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _writeNow();
    });
  }

  /// Flushes any pending write immediately. Used for unit testing.
  Future<void> flush() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    await _writeNow();
    await _writer?.flush();
  }

  Future<void> _writeNow() async {
    final writer = _getWriter();
    if (writer == null) return;
    try {
      final list = _entries.values.map((e) => e.toJson()).toList();
      final payload = _versionHelper.preparePayload(
        {'entries': list},
        _unknownFields,
      );
      final jsonStr = const JsonEncoder.withIndent('  ').convert(payload);
      await writer.write(jsonStr);
      final dir = _directory;
      if (dir != null) {
        _versionHelper.writeRollingBackupSync(dir, jsonStr);
      }
    } catch (e, st) {
      // Preserve in-memory entries on failure and notify owner/logger
      AppLogger.instance.error(
        'ArtistNameStore',
        'Failed writing artist_display_names.json',
        e,
        st,
      );
      onError?.call(AppError.fromException(e, st, 'error.settingsSaveFailed'));
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _writer?.dispose();
    super.dispose();
  }
}
