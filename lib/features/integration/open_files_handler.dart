import 'dart:io';

import 'package:path/path.dart' as p;

import '../../app/launch_args.dart';
import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/library_repository.dart';
import '../../library/tag_reader.dart';
import '../../library/track_audio_source_mapper.dart';
import '../../ui/settings/settings_store.dart';

/// Handles audio files opened from Explorer / CLI arguments (both cold start
/// and forwarded secondary launches).
class OpenFilesHandler {
  final LibraryRepository repository;
  final PlaybackController controller;
  final SettingsStore settingsStore;
  final TagReader tagReader;
  final AppLogger _logger;

  /// Creates an [OpenFilesHandler].
  OpenFilesHandler({
    required this.repository,
    required this.controller,
    required this.settingsStore,
    this.tagReader = const AudioMetadataTagReader(),
    AppLogger? logger,
  }) : _logger = logger ?? AppLogger.instance;

  /// Resolves [rawPaths] against the library (or creates transient sources
  /// without touching `library.db`) and applies `openFilesBehavior`.
  ///
  /// Returns the number of valid audio files opened.
  Future<int> openPaths(
    List<String> rawPaths, {
    Directory? workingDirectory,
  }) async {
    final parsed = LaunchArgs.parse(
      rawPaths,
      workingDirectory: workingDirectory,
    );
    if (parsed.filePaths.isEmpty) return 0;

    final sources = <AudioSource>[];
    for (final filePath in parsed.filePaths) {
      final existing = await repository.findTrackByPath(filePath);
      if (existing != null) {
        sources.add(existing.toAudioSource());
      } else {
        sources.add(await _buildTransientSource(filePath));
      }
    }

    if (sources.isEmpty) return 0;

    final behavior = settingsStore.settings.openFilesBehavior;
    if (behavior == 'addToQueue') {
      await controller.addToQueue(sources);
    } else {
      await controller.playQueue(sources, startIndex: 0);
    }
    return sources.length;
  }

  Future<AudioSource> _buildTransientSource(String filePath) async {
    RawTags tags = const RawTags();
    try {
      tags = await tagReader.readTags(filePath, readCover: false);
    } catch (e, st) {
      _logger.warn(
        'OpenFiles',
        'Failed reading tags for transient file (${e.runtimeType})',
        e,
        st,
      );
    }

    final fallbackTitle = p.basenameWithoutExtension(filePath);
    final title = (tags.title != null && tags.title!.isNotEmpty)
        ? tags.title!
        : (fallbackTitle.isNotEmpty ? fallbackTitle : filePath);

    return AudioSource(
      filePath,
      extras: <String, String>{
        'title': title,
        'artist': ?tags.artist,
        'album': ?tags.album,
        'albumArtist': ?tags.albumArtist,
        if (tags.trackNo != null) 'trackNo': tags.trackNo.toString(),
        if (tags.discNo != null) 'discNo': tags.discNo.toString(),
        if (tags.year != null) 'year': tags.year.toString(),
        if (tags.durationMs != null && tags.durationMs! > 0)
          'durationMs': tags.durationMs.toString(),
        AudioSource.kTransientExtraKey: 'true',
      },
    );
  }
}
