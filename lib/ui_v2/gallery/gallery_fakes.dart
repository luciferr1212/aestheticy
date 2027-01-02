import '../../features/lyrics/lyrics_models.dart';
import '../../features/lyrics/lyrics_offset_store.dart';
import '../../features/lyrics/lyrics_repository.dart';
import '../../features/session/saved_session.dart';
import '../../features/session/session_store.dart';
import '../../ui/audio_panels/eq_store.dart';
import '../../ui/settings/app_settings.dart';
import '../../ui/settings/settings_store.dart';

/// Pure in-memory [SettingsStore] for UI v2 galleries.
///
/// Never calls `path_provider` or touches the real application support
/// directory, even if [init] or [flush] is invoked.
class GallerySettingsStore extends SettingsStore {
  /// Creates a [GallerySettingsStore].
  GallerySettingsStore({
    super.initialSettings = const AppSettings(),
  });

  @override
  Future<void> init() async {}

  @override
  Future<void> flush() async {}
}

/// Pure in-memory [EqStore] for UI v2 galleries.
///
/// Never calls `path_provider` or touches `eq_settings.json` on disk.
class GalleryEqStore extends EqStore {
  /// Creates a [GalleryEqStore].
  GalleryEqStore({
    super.initialSettings = const EqSettings(),
  });

  @override
  Future<void> init() async {}

  @override
  Future<void> flush() async {}
}

/// Pure in-memory [SessionStore] for UI v2 galleries.
///
/// Never calls `path_provider` or touches `session.json` on disk.
class GallerySessionStore extends SessionStore {
  /// Creates a [GallerySessionStore].
  GallerySessionStore({
    super.initialSession = SavedSession.empty,
  });

  @override
  Future<void> init() async {}

  @override
  void writeToDiskSync() {}

  @override
  Future<void> clear() async {
    save(SavedSession.empty, debounce: false);
  }

  @override
  Future<void> flush() async {}
}

/// Pure in-memory [LyricsOffsetStore] for UI v2 galleries.
///
/// Stores timing offsets in memory only and never reads or writes disk files.
class GalleryLyricsOffsetStore extends LyricsOffsetStore {
  final Map<String, int> _memoryOffsets = <String, int>{};

  @override
  Future<void> init() async {}

  @override
  Future<int> loadOffset(String trackPath) async {
    return _memoryOffsets[LyricsOffsetStore.keyForPath(trackPath)] ?? 0;
  }

  @override
  Future<void> setOffset(String trackPath, int offsetMs) async {
    final key = LyricsOffsetStore.keyForPath(trackPath);
    final clamped = LyricsOffsetStore.clampOffsetMs(offsetMs);
    if (clamped == 0) {
      _memoryOffsets.remove(key);
    } else {
      _memoryOffsets[key] = clamped;
    }
  }

  @override
  Future<void> flush() async {}
}

/// Static sample [LyricsRepository] for UI v2 galleries.
///
/// Never reads local filesystem files, embedded tags, disk cache, or network.
class GalleryLyricsRepository extends LyricsRepository {
  static const LyricsDocument _sampleSyncedDoc = LyricsDocument(
    kind: LyricsKind.synced,
    source: LyricsSourceOrigin.local,
    hasWordTiming: false,
    lines: [
      LyricsLine(startMs: 0, text: 'Midnight rain on the cedar roof'),
      LyricsLine(startMs: 3000, text: 'Counting hours until the tide turns slow'),
      LyricsLine(startMs: 6000, text: 'Salt on the window glass'),
      LyricsLine(startMs: 10000, text: 'The harbour lights go slow'),
      LyricsLine(startMs: 14000, text: 'Somewhere the tide keeps time'),
      LyricsLine(startMs: 18000, text: 'Morning waits beyond the ridge'),
    ],
  );

  @override
  Future<LyricsResult> resolve({
    required String filePath,
    required String title,
    required String artist,
    String? album,
    required int durationMs,
    required String mode,
  }) async {
    if (mode == 'off') {
      return const LyricsResultOff();
    }
    return const LyricsResultFound(_sampleSyncedDoc);
  }

  @override
  Future<LyricsDocument?> resolveLocal(String filePath) async =>
      _sampleSyncedDoc;

  @override
  Future<LyricsResult> resolveOnline({
    required String filePath,
    required String title,
    required String artist,
    String? album,
    required int durationMs,
  }) async {
    return const LyricsResultFound(_sampleSyncedDoc);
  }
}
