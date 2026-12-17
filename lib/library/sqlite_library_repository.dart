/// SQLite-backed implementation of [LibraryRepository].
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/history_models.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/sqlite/database_protection.dart';
import 'package:aestheticy/library/sqlite/legacy_userdata_migrator.dart';
import 'package:aestheticy/library/sqlite/sqlite_albums_store.dart';
import 'package:aestheticy/library/sqlite/sqlite_artists_store.dart';
import 'package:aestheticy/library/sqlite/sqlite_collections_store.dart';
import 'package:aestheticy/library/sqlite/sqlite_db_initializer.dart';
import 'package:aestheticy/library/sqlite/sqlite_history_analytics.dart';
import 'package:aestheticy/library/sqlite/sqlite_history_store.dart';
import 'package:aestheticy/library/sqlite/sqlite_identity_store.dart';
import 'package:aestheticy/library/sqlite/sqlite_smart_playlists_store.dart';
import 'package:aestheticy/library/sqlite/sqlite_tracks_store.dart';
import 'package:aestheticy/library/sqlite/userdata_backup_service.dart';
import 'package:aestheticy/library/sqlite/userdata_migrator.dart';
import 'package:aestheticy/library/track_identity_models.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';

/// SQLite storage implementation for the music library and user data.
class SqliteLibraryRepository implements LibraryRepository {
  final Database _db;

  /// Resolved path to `library.db`, or null for in-memory instances.
  final String? libraryFilePath;

  /// Resolved path to `userdata.db`, or null for in-memory instances.
  final String? userDataFilePath;

  final Directory? _backupsDirectory;
  final UserDataAccessMode _userDataAccessMode;

  /// Active SQLite schema name holding user data (`'userdata'` normally, or
  /// `'main'` in safe read-only fallback before legacy table rename).
  final String userDataSchema;
  final DatabaseStartupReport _startupReport;
  bool _migrationAttemptedInRun = false;
  bool _closed = false;

  late final SqliteTracksStore _tracks;
  late final SqliteAlbumsStore _albums;
  late final SqliteArtistsStore _artists;
  late final SqliteCollectionsStore _collections;
  late final SqliteHistoryStore _history;
  late final SqliteHistoryAnalytics _historyAnalytics;
  late final SqliteIdentityStore _identity;
  late final SqliteSmartPlaylistsStore _smartPlaylists;

  SqliteLibraryRepository._(
    this._db, {
    this.libraryFilePath,
    this.userDataFilePath,
    Directory? backupsDirectory,
    UserDataAccessMode userDataAccessMode = UserDataAccessMode.normal,
    this.userDataSchema = 'userdata',
    DatabaseStartupReport? startupReport,
    bool migrationAttempted = true,
    DateTime Function()? clock,
  })  : _backupsDirectory = backupsDirectory,
        _userDataAccessMode = userDataAccessMode,
        _migrationAttemptedInRun = migrationAttempted,
        _startupReport = startupReport ??
            DatabaseStartupReport(
              accessMode: userDataAccessMode,
              backupsDirectory: backupsDirectory,
            ) {
    String schemaProvider() => userDataSchema;
    UserDataAccessMode modeProvider() => _userDataAccessMode;
    _tracks = SqliteTracksStore(_db, userSchema: schemaProvider);
    _albums = SqliteAlbumsStore(_db, userSchema: schemaProvider);
    _artists = SqliteArtistsStore(
      _db,
      userSchema: schemaProvider,
      accessMode: modeProvider,
    );
    _collections = SqliteCollectionsStore(
      _db,
      userSchema: schemaProvider,
      accessMode: modeProvider,
    );
    _history = SqliteHistoryStore(
      _db,
      userSchema: schemaProvider,
      accessMode: modeProvider,
    );
    _historyAnalytics = SqliteHistoryAnalytics(
      _db,
      userSchema: schemaProvider,
    );
    _identity = SqliteIdentityStore(
      _db,
      userSchema: schemaProvider,
      accessMode: modeProvider,
    );
    _smartPlaylists = SqliteSmartPlaylistsStore(
      _db,
      userSchema: schemaProvider,
      accessMode: modeProvider,
      clock: clock,
    );
  }

  /// Effective user-data access mode for this repository.
  @override
  UserDataAccessMode get userDataAccessMode => _userDataAccessMode;

  /// Startup corruption/recovery/access report for this repository.
  DatabaseStartupReport get startupReport => _startupReport;

  /// Underlying SQLite connection (visible for testing and backup service).
  @visibleForTesting
  Database get rawDatabase => _db;

  /// Resolved `backups/` directory under `Aestheticy`, or null for in-memory.
  Directory? get backupsDirectory => _backupsDirectory;

  /// Creates a [SqliteUserDataBackupService] bound to this file-backed
  /// repository, or `null` for in-memory databases.
  SqliteUserDataBackupService? createBackupService({DateTime Function()? clock}) {
    final userPath = userDataFilePath;
    final backupsDir = _backupsDirectory;
    if (userPath == null || backupsDir == null) return null;
    return SqliteUserDataBackupService(
      backupsUserDataDir: Directory(p.join(backupsDir.path, 'userdata')),
      userDataDbPath: userPath,
      databaseProvider: () => _db,
      clock: clock,
    );
  }

  /// Whether legacy migration has already been attempted in this run.
  bool get migrationAttemptedInRun => _migrationAttemptedInRun;

  /// Attempts to retry legacy migration at most once per app start.
  ///
  /// Always returns `false` once migration has already been attempted in the
  /// current run (e.g. when already in [UserDataAccessMode.safeReadOnly]).
  Future<bool> retryLegacyMigrationOnce() async {
    if (_migrationAttemptedInRun) {
      return false;
    }
    _migrationAttemptedInRun = true;
    final result = LegacyUserDataMigrator.run(
      _db,
      libraryFilePath: libraryFilePath,
      backupsDir: _backupsDirectory,
    );
    return result.accessMode == UserDataAccessMode.normal;
  }

  /// Opens an in-memory SQLite database with an attached in-memory `userdata`
  /// database, applying schema migrations to both.
  ///
  /// Primarily intended for isolated unit testing.
  factory SqliteLibraryRepository.inMemory({DateTime Function()? clock}) {
    final db = sqlite3.openInMemory();
    SqliteDbInitializer.init(db, attachMemoryUserData: true);
    LegacyUserDataMigrator.run(db);
    return SqliteLibraryRepository._(db, clock: clock);
  }

  /// Opens or creates `library.db` at [filePath] and attaches `userdata.db`
  /// in the same directory (or [userDataPath] if provided), running integrity
  /// checks (`PRAGMA quick_check`), WAL setup, corruption recovery, and
  /// crash-recoverable legacy migration.
  factory SqliteLibraryRepository.openFile(
    String filePath, {
    String? userDataPath,
    Directory? backupsDir,
    DateTime Function()? clock,
    void Function(int fromVersion, int toVersion)? onBeforeUserDataUpgrade,
    @visibleForTesting LegacyMigrationTestHooks? migrationHooks,
    @visibleForTesting UserDataRestoreTestHooks? restoreHooks,
  }) {
    final file = File(filePath);
    if (!file.parent.existsSync()) {
      file.parent.createSync(recursive: true);
    }
    final resolvedUserDataPath =
        userDataPath ?? p.join(file.parent.path, 'userdata.db');
    final resolvedBackupsDir =
        backupsDir ?? Directory(p.join(file.parent.path, 'backups'));
    final resolvedUserDataBackupsDir =
        Directory(p.join(resolvedBackupsDir.path, 'userdata'));

    // Ensure parent dir for userdata.db if creatable; failure enters safeReadOnly.
    var userDataParentError = false;
    String? parentErrorReason;
    final userFile = File(resolvedUserDataPath);
    try {
      if (!userFile.parent.existsSync()) {
        userFile.parent.createSync(recursive: true);
      }
    } catch (e, st) {
      userDataParentError = true;
      parentErrorReason = 'Cannot prepare userdata directory: $e';
      AppLogger.instance.error('Database', parentErrorReason, e, st);
    }

    final libPrep = DatabaseProtection.prepareLibraryDb(
      filePath,
      clock: clock,
    );
    final userPrep = userDataParentError
        ? (
            restoredFromBackup: false,
            resetEmpty: false,
            safeReadOnly: true,
            error: parentErrorReason,
          )
        : DatabaseProtection.prepareUserDataDb(
            userDataPath: resolvedUserDataPath,
            backupsUserDataDir: resolvedUserDataBackupsDir,
            clock: clock,
            restoreHooks: restoreHooks,
          );

    if (userPrep.safeReadOnly) {
      return _openFileSafeReadOnlyFallback(
        filePath: filePath,
        userDataPath: resolvedUserDataPath,
        backupsDir: resolvedBackupsDir,
        libraryRecreated: libPrep.recreated,
        reason: userPrep.error ?? 'userdata.db could not be opened or restored',
      );
    }

    final db = sqlite3.open(filePath);
    try {
      final escapedUserDataPath = resolvedUserDataPath.replaceAll("'", "''");
      db.execute("ATTACH DATABASE '$escapedUserDataPath' AS userdata;");
      DatabaseProtection.enableWalForFileDbs(db, hasFileUserData: true);
      final effectiveUpgradeHook = onBeforeUserDataUpgrade ??
          (fromVersion, toVersion) {
            if (migrationHooks?.failBackup?.call() == true) {
              throw const UserDataUpgradeBackupException(
                'Simulated pre-migration userdata backup failure',
              );
            }
            final created = SqliteUserDataBackupService(
              backupsUserDataDir: resolvedUserDataBackupsDir,
              userDataDbPath: resolvedUserDataPath,
              databaseProvider: () => db,
              clock: clock,
            ).backupBeforeSchemaMigrationSync(
              fromVersion: fromVersion,
              toVersion: toVersion,
            );
            if (File(resolvedUserDataPath).existsSync() && created == null) {
              throw const UserDataUpgradeBackupException(
                'Pre-migration userdata backup failed',
              );
            }
          };
      SqliteDbInitializer.init(
        db,
        applyUserDataSchema: false,
        onBeforeUserDataUpgrade: effectiveUpgradeHook,
      );

      final migrationResult = LegacyUserDataMigrator.run(
        db,
        libraryFilePath: filePath,
        backupsDir: resolvedBackupsDir,
        clock: clock,
        hooks: migrationHooks,
        onBeforeUserDataUpgrade: effectiveUpgradeHook,
      );

      final mode = migrationResult.accessMode;
      final schema = migrationResult.readLegacyFromMain ? 'main' : 'userdata';
      final report = DatabaseStartupReport(
        accessMode: mode,
        libraryRecreatedAfterCorruption: libPrep.recreated,
        userDataRestoredFromBackup: userPrep.restoredFromBackup,
        userDataResetEmptyAfterCorruption: userPrep.resetEmpty,
        safeReadOnlyReason: migrationResult.failureReason,
        backupsDirectory: resolvedBackupsDir,
        logsDirectory: AppLogger.instance.logDirectory,
      );

      final repo = SqliteLibraryRepository._(
        db,
        libraryFilePath: filePath,
        userDataFilePath: resolvedUserDataPath,
        backupsDirectory: resolvedBackupsDir,
        userDataAccessMode: mode,
        userDataSchema: schema,
        startupReport: report,
        clock: clock,
      );
      return repo;
    } on SimulatedCrashException {
      db.close();
      rethrow;
    } on SqliteException catch (e, st) {
      AppLogger.instance.error(
        'Database',
        'Failed opening/migrating userdata.db; entering safe read-only mode: $e',
        e,
        st,
      );
      db.close();
      return _openFileSafeReadOnlyFallback(
        filePath: filePath,
        userDataPath: resolvedUserDataPath,
        backupsDir: resolvedBackupsDir,
        libraryRecreated: libPrep.recreated,
        reason: e.toString(),
      );
    } on FileSystemException catch (e, st) {
      AppLogger.instance.error(
        'Database',
        'Filesystem error opening userdata.db; entering safe read-only mode: $e',
        e,
        st,
      );
      db.close();
      return _openFileSafeReadOnlyFallback(
        filePath: filePath,
        userDataPath: resolvedUserDataPath,
        backupsDir: resolvedBackupsDir,
        libraryRecreated: libPrep.recreated,
        reason: e.toString(),
      );
    } catch (e, st) {
      AppLogger.instance.error(
        'Database',
        'Unexpected failure opening file library repository',
        e,
        st,
      );
      db.close();
      rethrow;
    }
  }

  static SqliteLibraryRepository _openFileSafeReadOnlyFallback({
    required String filePath,
    required String userDataPath,
    required Directory backupsDir,
    required bool libraryRecreated,
    required String reason,
  }) {
    final db = sqlite3.open(filePath);
    try {
      DatabaseProtection.enableWalForFileDbs(db, hasFileUserData: false);
      SqliteDbInitializer.init(
        db,
        attachMemoryUserData: true,
        applyUserDataSchema: true,
      );
      final mainTables = db
          .select("SELECT name FROM main.sqlite_master WHERE type = 'table';")
          .map((r) => r['name'] as String)
          .toSet();
      final hasLegacyInMain = kUserDataTables.any(mainTables.contains);
      final schema = hasLegacyInMain ? 'main' : 'userdata';
      final report = DatabaseStartupReport(
        accessMode: UserDataAccessMode.safeReadOnly,
        libraryRecreatedAfterCorruption: libraryRecreated,
        safeReadOnlyReason: reason,
        backupsDirectory: backupsDir,
        logsDirectory: AppLogger.instance.logDirectory,
      );
      return SqliteLibraryRepository._(
        db,
        libraryFilePath: filePath,
        userDataFilePath: userDataPath,
        backupsDirectory: backupsDir,
        userDataAccessMode: UserDataAccessMode.safeReadOnly,
        userDataSchema: schema,
        startupReport: report,
      );
    } catch (e, st) {
      AppLogger.instance.error(
        'Database',
        'Failed opening safe read-only fallback repository',
        e,
        st,
      );
      db.close();
      rethrow;
    }
  }

  /// Wraps an existing [Database] instance, attaching `:memory:` as `userdata`
  /// if not already attached, and applying schema + legacy migrations.
  factory SqliteLibraryRepository.fromDatabase(
    Database db, {
    DateTime Function()? clock,
  }) {
    SqliteDbInitializer.init(
      db,
      attachMemoryUserData: true,
      applyUserDataSchema: false,
    );
    final migrationResult = LegacyUserDataMigrator.run(db);
    final mode = migrationResult.accessMode;
    final schema = migrationResult.readLegacyFromMain ? 'main' : 'userdata';
    return SqliteLibraryRepository._(
      db,
      userDataAccessMode: mode,
      userDataSchema: schema,
      clock: clock,
    );
  }

  /// Opens the default database files in the injected [supportDir] (or the
  /// application support directory via [supportDirProvider] / `path_provider`).
  static Future<SqliteLibraryRepository> openDefault({
    Directory? supportDir,
    Future<Directory> Function()? supportDirProvider,
    DateTime Function()? clock,
    @visibleForTesting LegacyMigrationTestHooks? migrationHooks,
  }) async {
    final baseSupportDir = supportDir ??
        await (supportDirProvider ?? getApplicationSupportDirectory)();
    final dbDir = Directory(p.join(baseSupportDir.path, 'Aestheticy'));
    if (!dbDir.existsSync()) {
      dbDir.createSync(recursive: true);
    }
    final dbPath = p.join(dbDir.path, 'library.db');
    return SqliteLibraryRepository.openFile(
      dbPath,
      clock: clock,
      migrationHooks: migrationHooks,
    );
  }

  /// Resets the rebuildable library (`folders`, `tracks`, `track_artists`) in
  /// `library.db` without deleting any user data in `userdata.db`.
  Future<void> resetLibrary() => _tracks.resetLibrary();

  @override
  Future<LibraryFolder> addFolder(String path) => _tracks.addFolder(path);

  @override
  Future<void> removeFolder(int folderId) => _tracks.removeFolder(folderId);

  @override
  Future<List<LibraryFolder>> listFolders() => _tracks.listFolders();

  @override
  Future<void> markFolderScanned(int folderId, DateTime timestamp) =>
      _tracks.markFolderScanned(folderId, timestamp);

  @override
  Future<void> upsertTracks(List<Track> tracks) => _tracks.upsertTracks(tracks);

  @override
  Future<void> upsertTracksFromScan(List<Track> tracks) =>
      _tracks.upsertTracks(tracks);

  @override
  Future<Map<String, ({int mtimeMs, int sizeBytes})>> existingFiles(
    int folderId,
  ) =>
      _tracks.existingFiles(folderId);

  @override
  Future<void> removeTracksByPath(List<String> paths) =>
      _tracks.removeTracksByPath(paths);

  @override
  Future<List<AlbumSummary>> listAlbums({int? limit, int? offset}) =>
      _albums.listAlbums(limit: limit, offset: offset);

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKey(String artistKey) =>
      _albums.listAlbumsByArtistKey(artistKey);

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKeys(List<String> artistKeys) =>
      _albums.listAlbumsByArtistKeys(artistKeys);

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) =>
      _artists.listArtists(limit: limit, offset: offset);

  @override
  Future<List<Track>> tracksOfAlbum(
    String album, {
    String? albumArtist,
    String? albumKey,
  }) =>
      _albums.tracksOfAlbum(album, albumArtist: albumArtist, albumKey: albumKey);

  @override
  Future<List<Track>> tracksOfArtist(String artist, {String? artistKey}) =>
      _artists.tracksOfArtist(artist, artistKey: artistKey);

  @override
  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
  }) =>
      _tracks.listTracks(sort: sort, limit: limit, offset: offset);

  @override
  Future<List<Track>> search(String query) => _tracks.search(query);

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) =>
      _albums.searchAlbums(query, limit: limit);

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) =>
      _artists.searchArtists(query, limit: limit);

  @override
  Future<int> albumCount() => _albums.albumCount();

  @override
  Future<int> artistCount() => _artists.artistCount();

  @override
  Future<int> trackCount() => _tracks.trackCount();

  @override
  Future<Track?> findTrackByPath(String path) => _tracks.findTrackByPath(path);

  @override
  Future<void> mergeArtists(
    String sourceKey,
    String targetKey, {
    String? targetName,
  }) =>
      _artists.mergeArtists(sourceKey, targetKey, targetName: targetName);

  @override
  Future<void> unmergeArtist(String aliasKey) =>
      _artists.unmergeArtist(aliasKey);

  @override
  Future<List<ArtistAlias>> listAliases() => _artists.listAliases();

  @override
  Future<void> addNoSplit(String name) => _artists.addNoSplit(name);

  @override
  Future<void> removeNoSplit(String key) => _artists.removeNoSplit(key);

  @override
  Future<List<ArtistNoSplit>> listNoSplit() => _artists.listNoSplit();

  @override
  Future<void> rebuildArtistLinks() => _artists.rebuildArtistLinks();

  @override
  Future<int> insertPlayEvent(PlayEvent e) => _history.insertPlayEvent(e);

  @override
  Future<void> updatePlayEvent(
    int id, {
    required int listenedMs,
    required bool counted,
    required bool completed,
    String? endedReason,
  }) =>
      _history.updatePlayEvent(
        id,
        listenedMs: listenedMs,
        counted: counted,
        completed: completed,
        endedReason: endedReason,
      );

  @override
  Future<void> updatePlayEventHeartbeat(int id, int listenedMs) =>
      _history.updatePlayEventHeartbeat(id, listenedMs);

  @override
  Future<int> closeInterruptedPlayEvents() =>
      _history.closeInterruptedPlayEvents();

  @override
  Future<int> backfillPlayEventTrackUids() =>
      _history.backfillPlayEventTrackUids();

  @override
  Future<List<PlayEvent>> playEventsBetween(
    DateTime start,
    DateTime end, {
    bool countedOnly = false,
  }) =>
      _historyAnalytics.playEventsBetween(
        start,
        end,
        countedOnly: countedOnly,
      );

  @override
  Future<List<RankedTrackStat>> topTracksInRange(
    DateTime start,
    DateTime end, {
    HistoryRankingMetric metric = HistoryRankingMetric.listenedMs,
    int limit = 20,
    bool countedOnly = false,
  }) =>
      _historyAnalytics.topTracksInRange(
        start,
        end,
        metric: metric,
        limit: limit,
        countedOnly: countedOnly,
      );

  @override
  Future<List<RankedArtistStat>> topArtistsInRange(
    DateTime start,
    DateTime end, {
    HistoryRankingMetric metric = HistoryRankingMetric.listenedMs,
    int limit = 20,
    bool countedOnly = false,
  }) =>
      _historyAnalytics.topArtistsInRange(
        start,
        end,
        metric: metric,
        limit: limit,
        countedOnly: countedOnly,
      );

  @override
  Future<List<RankedAlbumStat>> topAlbumsInRange(
    DateTime start,
    DateTime end, {
    HistoryRankingMetric metric = HistoryRankingMetric.listenedMs,
    int limit = 20,
    bool countedOnly = false,
  }) =>
      _historyAnalytics.topAlbumsInRange(
        start,
        end,
        metric: metric,
        limit: limit,
        countedOnly: countedOnly,
      );

  @override
  Future<List<DailyListeningStat>> listeningMinutesPerDay(
    DateTime start,
    DateTime end, {
    bool countedOnly = false,
  }) =>
      _historyAnalytics.listeningMinutesPerDay(
        start,
        end,
        countedOnly: countedOnly,
      );

  @override
  Future<List<WeekdayHourListeningStat>> listeningByWeekdayAndHour(
    DateTime start,
    DateTime end, {
    bool countedOnly = true,
  }) =>
      _historyAnalytics.listeningByWeekdayAndHour(
        start,
        end,
        countedOnly: countedOnly,
      );

  @override
  Future<int> distinctTracksFirstPlayedInRange(
    DateTime start,
    DateTime end, {
    bool countedOnly = false,
  }) =>
      _historyAnalytics.distinctTracksFirstPlayedInRange(
        start,
        end,
        countedOnly: countedOnly,
      );

  @override
  Future<List<AlbumSummary>> recentAlbumsPlayed({int limit = 8}) =>
      _historyAnalytics.recentAlbumsPlayed(limit: limit);

  @override
  Future<List<Track>> forgottenFavorites({
    required Duration olderThan,
    int limit = 8,
    DateTime? now,
  }) =>
      _historyAnalytics.forgottenFavorites(
        olderThan: olderThan,
        limit: limit,
        now: now,
      );

  @override
  Future<List<Track>> onThisDay(DateTime today, {int limit = 8}) =>
      _historyAnalytics.onThisDay(today, limit: limit);

  @override
  Future<List<Track>> mostPlayedThisMonth({int limit = 8, DateTime? now}) =>
      _historyAnalytics.mostPlayedThisMonth(limit: limit, now: now);

  @override
  Future<List<AlbumSummary>> recentlyAddedAlbums({int limit = 8}) =>
      _historyAnalytics.recentlyAddedAlbums(limit: limit);

  @override
  Future<List<PlayEvent>> recentPlayEvents({int limit = 50}) =>
      _history.recentPlayEvents(limit: limit);

  @override
  Future<int> playEventCount({bool countedOnly = false}) =>
      _history.playEventCount(countedOnly: countedOnly);

  @override
  Future<void> clearPlayEvents() => _history.clearPlayEvents();

  @override
  Future<Set<String>> favoritePaths() => _collections.favoritePaths();

  @override
  Future<void> setFavorite(String path, bool value) =>
      _collections.setFavorite(path, value);

  @override
  Future<List<Track>> favoriteTracks() => _collections.favoriteTracks();

  @override
  Future<Map<String, int>> allRatings() => _collections.allRatings();

  @override
  Future<void> setRating(String path, int stars) =>
      _collections.setRating(path, stars);

  @override
  Future<PlaylistSummary> createPlaylist(String name) =>
      _collections.createPlaylist(name);

  @override
  Future<void> renamePlaylist(int id, String name) =>
      _collections.renamePlaylist(id, name);

  @override
  Future<void> deletePlaylist(int id) => _collections.deletePlaylist(id);

  @override
  Future<List<PlaylistSummary>> listPlaylists() =>
      _collections.listPlaylists();

  @override
  Future<List<PlaylistEntry>> playlistEntries(int id) =>
      _collections.playlistEntries(id);

  @override
  Future<int> addToPlaylist(int id, List<String> paths) =>
      _collections.addToPlaylist(id, paths);

  @override
  Future<void> removePlaylistEntries(int id, List<int> entryIds) =>
      _collections.removePlaylistEntries(id, entryIds);

  @override
  Future<void> movePlaylistEntry(int id, int entryId, int newPosition) =>
      _collections.movePlaylistEntry(id, entryId, newPosition);

  @override
  Future<List<Track>> recentlyPlayedTracks({int limit = 200}) =>
      _history.recentlyPlayedTracks(limit: limit);

  @override
  Future<RelinkReport> reconcileTrackIdentities({
    DateTime? now,
    bool markUnmatchedMissing = true,
  }) =>
      _identity.reconcileIdentities(
        now: now,
        markUnmatchedMissing: markUnmatchedMissing,
      );

  @override
  Future<String?> resolveTrackUid(String path) =>
      _identity.resolveTrackUid(path);

  @override
  Future<List<TrackIdentity>> listTrackIdentities() =>
      _identity.listIdentities();

  @override
  Future<void> syncSortPreferences({
    bool ignoreLeadingArticles = true,
    SortScriptOrder scriptOrder = SortScriptOrder.latinFirst,
  }) async {
    SchemaMigrator.rebuildSortKeysSync(
      _db,
      ignoreLeadingArticles: ignoreLeadingArticles,
      scriptOrder: scriptOrder,
    );
  }

  @override
  Future<void> ensureBuiltInSmartPlaylists() =>
      _smartPlaylists.ensureBuiltIns();

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({bool includeHidden = false}) =>
      _smartPlaylists.listSmartPlaylists(includeHidden: includeHidden);

  @override
  Future<SmartPlaylist?> getSmartPlaylist(String id) =>
      _smartPlaylists.getSmartPlaylist(id);

  @override
  Future<SmartPlaylist> createSmartPlaylist({
    required String name,
    required SmartPlaylistRules rules,
  }) =>
      _smartPlaylists.createSmartPlaylist(name: name, rules: rules);

  @override
  Future<void> updateSmartPlaylist({
    required String id,
    required String name,
    required SmartPlaylistRules rules,
  }) =>
      _smartPlaylists.updateSmartPlaylist(id: id, name: name, rules: rules);

  @override
  Future<void> setSmartPlaylistHidden(String id, bool hidden) =>
      _smartPlaylists.setSmartPlaylistHidden(id, hidden);

  @override
  Future<void> deleteSmartPlaylist(String id) =>
      _smartPlaylists.deleteSmartPlaylist(id);

  @override
  Future<List<Track>> evaluateSmartPlaylist(String id) =>
      _smartPlaylists.evaluateSmartPlaylist(id);

  @override
  Future<List<Track>> evaluateSmartPlaylistRules(SmartPlaylistRules rules) =>
      _smartPlaylists.evaluateRules(rules);

  @override
  Future<int> countSmartPlaylistRules(SmartPlaylistRules rules) =>
      _smartPlaylists.countRulesMatches(rules);

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (libraryFilePath != null) {
      try {
        _db.execute('PRAGMA main.wal_checkpoint(TRUNCATE);');
      } catch (e, st) {
        AppLogger.instance.warn(
          'Database',
          'WAL checkpoint for main failed on close',
          e,
          st,
        );
      }
    }
    if (userDataFilePath != null &&
        SqliteDbInitializer.hasAttachedUserData(_db)) {
      try {
        _db.execute('PRAGMA userdata.wal_checkpoint(TRUNCATE);');
      } catch (e, st) {
        AppLogger.instance.warn(
          'Database',
          'WAL checkpoint for userdata failed on close',
          e,
          st,
        );
      }
    }
    _db.close();
  }
}
