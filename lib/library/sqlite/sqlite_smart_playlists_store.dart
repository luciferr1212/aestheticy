/// SQLite store & whitelisted parameterized SQL evaluator for smart playlists.
///
/// Every SQL field expression and operator is resolved strictly from
/// whitelisted enum switches — user input is never interpolated into SQL and is
/// always passed via bound parameters (`?`). All table references are
/// explicitly schema-qualified (`main.*` and `<userSchema>.*`).
library;

import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sqlite/sqlite_row_mappers.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';

/// Reads, writes, seeds, and evaluates smart playlists against `userdata` and
/// `main` library tables.
class SqliteSmartPlaylistsStore {
  final Database _db;
  final String Function() _userSchema;
  final UserDataAccessMode Function() _accessMode;
  final DateTime Function() _clock;
  int _nextIdCounter = 0;

  /// Creates a [SqliteSmartPlaylistsStore] backed by [_db].
  SqliteSmartPlaylistsStore(
    this._db, {
    String Function()? userSchema,
    UserDataAccessMode Function()? accessMode,
    DateTime Function()? clock,
  })  : _userSchema = userSchema ?? (() => 'userdata'),
        _accessMode = accessMode ?? (() => UserDataAccessMode.normal),
        _clock = clock ?? DateTime.now;

  void _requireWritable(String operation) {
    if (_accessMode() == UserDataAccessMode.safeReadOnly) {
      throw UserDataReadOnlyException(operation);
    }
  }

  String _validatedUserSchema() {
    final s = _userSchema();
    if (s == 'userdata' || s == 'main') return s;
    throw StateError('Unsupported user schema: $s');
  }

  bool _hasTable(String schema, String table) {
    return _db
        .select(
          "SELECT 1 FROM $schema.sqlite_master WHERE type = 'table' AND name = ? LIMIT 1;",
          [table],
        )
        .isNotEmpty;
  }

  Set<String> _tableColumns(String schema, String table) {
    if (!_hasTable(schema, table)) return const {};
    return _db
        .select('PRAGMA $schema.table_info($table);')
        .map((r) => r['name'] as String)
        .toSet();
  }

  String _generateUserId() {
    _nextIdCounter++;
    final nowUs = _clock().microsecondsSinceEpoch;
    return 'sp_${nowUs}_$_nextIdCounter';
  }

  /// Idempotently creates missing built-in smart playlists by `builtin_key`.
  ///
  /// When running in [UserDataAccessMode.safeReadOnly] or when `smart_playlists`
  /// does not exist (e.g. an un-upgraded v3 DB), this returns without writing.
  Future<void> ensureBuiltIns() async {
    if (_accessMode() == UserDataAccessMode.safeReadOnly) return;
    final u = _validatedUserSchema();
    if (!_hasTable(u, 'smart_playlists')) return;

    final now = _clock();
    final nowMs = now.millisecondsSinceEpoch;
    final defs = SmartPlaylistBuiltIns.definitions(now);

    final existingRows = _db.select(
      'SELECT builtin_key FROM $u.smart_playlists WHERE builtin_key IS NOT NULL;',
    );
    final existingKeys = existingRows
        .map((r) => r['builtin_key'] as String?)
        .whereType<String>()
        .toSet();

    final existingAddedYearRows = _db.select(
      'SELECT id, rules_json FROM $u.smart_playlists WHERE builtin_key = ? LIMIT 1;',
      [SmartPlaylistBuiltIns.addedThisYear],
    );
    final addedYearDef = defs.firstWhere(
      (d) => d.builtinKey == SmartPlaylistBuiltIns.addedThisYear,
    );
    String? legacyAddedYearRowIdToRefresh;
    if (existingAddedYearRows.isNotEmpty) {
      final row = existingAddedYearRows.first;
      final parsed = SmartPlaylistRules.tryParseJsonString(
        (row['rules_json'] as String?) ?? '',
      );
      if (parsed != null && _isLegacyStaticAddedThisYear(parsed)) {
        legacyAddedYearRowIdToRefresh = row['id'] as String;
      }
    }

    final missing =
        defs.where((d) => !existingKeys.contains(d.builtinKey)).toList();
    if (missing.isEmpty && legacyAddedYearRowIdToRefresh == null) return;

    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      if (missing.isNotEmpty) {
        final stmt = _db.prepare('''
          INSERT INTO $u.smart_playlists (
            id, name, rules_json, builtin_key, sort_field, sort_dir,
            limit_count, created_ms, updated_ms, position, is_hidden
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)
          ON CONFLICT(builtin_key) DO NOTHING;
        ''');
        try {
          for (final item in missing) {
            stmt.execute([
              'builtin_${item.builtinKey}',
              item.defaultName,
              item.rules.toJsonString(),
              item.builtinKey,
              item.rules.sort.field.wireName,
              item.rules.sort.dir.wireName,
              item.rules.limit,
              nowMs,
              nowMs,
              item.position,
            ]);
          }
        } finally {
          stmt.close();
        }
      }
      if (legacyAddedYearRowIdToRefresh != null) {
        _db.execute(
          '''
          UPDATE $u.smart_playlists
          SET rules_json = ?, sort_field = ?, sort_dir = ?, limit_count = ?, updated_ms = ?
          WHERE id = ? AND builtin_key = ?;
          ''',
          [
            addedYearDef.rules.toJsonString(),
            addedYearDef.rules.sort.field.wireName,
            addedYearDef.rules.sort.dir.wireName,
            addedYearDef.rules.limit,
            nowMs,
            legacyAddedYearRowIdToRefresh,
            SmartPlaylistBuiltIns.addedThisYear,
          ],
        );
      }
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'SmartPlaylistsStore',
        'Failed seeding built-in smart playlists',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Lists smart playlists (allowed in Safe Read-Only mode).
  ///
  /// If `smart_playlists` does not exist yet (e.g. un-migrated v3 fallback in
  /// Safe Read-Only), returns an empty list gracefully.
  Future<List<SmartPlaylist>> listSmartPlaylists({
    bool includeHidden = false,
  }) async {
    final u = _validatedUserSchema();
    if (!_hasTable(u, 'smart_playlists')) {
      return const [];
    }

    final whereHidden = includeHidden ? '' : 'WHERE COALESCE(is_hidden, 0) = 0';
    final rows = _db.select('''
      SELECT id, name, rules_json, builtin_key, sort_field, sort_dir,
             limit_count, created_ms, updated_ms, position,
             COALESCE(is_hidden, 0) AS is_hidden
      FROM $u.smart_playlists
      $whereHidden
      ORDER BY (builtin_key IS NULL) ASC, COALESCE(position, 0) ASC, COALESCE(created_ms, 0) ASC;
    ''');

    final result = <SmartPlaylist>[];
    for (final row in rows) {
      final parsed = _mapRow(row);
      final count = parsed.hasInvalidRules
          ? 0
          : await countRulesMatches(parsed.rules!);
      result.add(parsed.copyWith(trackCount: count));
    }
    return result;
  }

  /// Fetches a single smart playlist by [id], or `null` if absent.
  Future<SmartPlaylist?> getSmartPlaylist(String id) async {
    final u = _validatedUserSchema();
    if (!_hasTable(u, 'smart_playlists')) return null;

    final rows = _db.select(
      '''
      SELECT id, name, rules_json, builtin_key, sort_field, sort_dir,
             limit_count, created_ms, updated_ms, position,
             COALESCE(is_hidden, 0) AS is_hidden
      FROM $u.smart_playlists
      WHERE id = ?
      LIMIT 1;
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    final parsed = _mapRow(rows.first);
    final count =
        parsed.hasInvalidRules ? 0 : await countRulesMatches(parsed.rules!);
    return parsed.copyWith(trackCount: count);
  }

  SmartPlaylist _mapRow(Row row) {
    final rulesJson = (row['rules_json'] as String?) ?? '';
    final parsedRules = SmartPlaylistRules.tryParseJsonString(rulesJson);
    return SmartPlaylist(
      id: row['id'] as String,
      name: row['name'] as String,
      rulesJson: rulesJson,
      rules: parsedRules,
      builtinKey: row['builtin_key'] as String?,
      sortField: row['sort_field'] as String?,
      sortDir: row['sort_dir'] as String?,
      limitCount: row['limit_count'] as int?,
      createdMs: (row['created_ms'] as int?) ?? 0,
      updatedMs: (row['updated_ms'] as int?) ?? 0,
      position: (row['position'] as int?) ?? 0,
      isHidden: ((row['is_hidden'] as int?) ?? 0) != 0,
    );
  }

  /// Creates a new user-authored smart playlist.
  Future<SmartPlaylist> createSmartPlaylist({
    required String name,
    required SmartPlaylistRules rules,
  }) async {
    _requireWritable('createSmartPlaylist');
    final u = _validatedUserSchema();
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Smart playlist name must not be empty');
    }

    final id = _generateUserId();
    final nowMs = _clock().millisecondsSinceEpoch;
    final maxPosRow = _db.select(
      'SELECT COALESCE(MAX(position), -1) AS max_pos FROM $u.smart_playlists WHERE builtin_key IS NULL;',
    );
    final nextPos = ((maxPosRow.first['max_pos'] as int?) ?? -1) + 1;
    final jsonStr = rules.toJsonString();

    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      _db.execute(
        '''
        INSERT INTO $u.smart_playlists (
          id, name, rules_json, builtin_key, sort_field, sort_dir,
          limit_count, created_ms, updated_ms, position, is_hidden
        ) VALUES (?, ?, ?, NULL, ?, ?, ?, ?, ?, ?, 0);
        ''',
        [
          id,
          trimmed,
          jsonStr,
          rules.sort.field.wireName,
          rules.sort.dir.wireName,
          rules.limit,
          nowMs,
          nowMs,
          nextPos,
        ],
      );
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'SmartPlaylistsStore',
        'Failed creating smart playlist',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }

    final count = await countRulesMatches(rules);
    return SmartPlaylist(
      id: id,
      name: trimmed,
      rulesJson: jsonStr,
      rules: rules,
      sortField: rules.sort.field.wireName,
      sortDir: rules.sort.dir.wireName,
      limitCount: rules.limit,
      createdMs: nowMs,
      updatedMs: nowMs,
      position: nextPos,
      trackCount: count,
    );
  }

  /// Updates an existing smart playlist (cannot change built-in key).
  Future<void> updateSmartPlaylist({
    required String id,
    required String name,
    required SmartPlaylistRules rules,
  }) async {
    _requireWritable('updateSmartPlaylist');
    final u = _validatedUserSchema();
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Smart playlist name must not be empty');
    }
    final nowMs = _clock().millisecondsSinceEpoch;
    final jsonStr = rules.toJsonString();

    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      _db.execute(
        '''
        UPDATE $u.smart_playlists
        SET name = ?, rules_json = ?, sort_field = ?, sort_dir = ?,
            limit_count = ?, updated_ms = ?
        WHERE id = ?;
        ''',
        [
          trimmed,
          jsonStr,
          rules.sort.field.wireName,
          rules.sort.dir.wireName,
          rules.limit,
          nowMs,
          id,
        ],
      );
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'SmartPlaylistsStore',
        'Failed updating smart playlist',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Toggles visibility of a smart playlist (allows hiding built-ins).
  Future<void> setSmartPlaylistHidden(String id, bool hidden) async {
    _requireWritable('setSmartPlaylistHidden');
    final u = _validatedUserSchema();
    final nowMs = _clock().millisecondsSinceEpoch;
    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      _db.execute(
        'UPDATE $u.smart_playlists SET is_hidden = ?, updated_ms = ? WHERE id = ?;',
        [hidden ? 1 : 0, nowMs, id],
      );
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'SmartPlaylistsStore',
        'Failed updating smart playlist visibility',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Deletes a user-authored smart playlist. Built-ins cannot be deleted.
  Future<void> deleteSmartPlaylist(String id) async {
    _requireWritable('deleteSmartPlaylist');
    final u = _validatedUserSchema();
    final check = _db.select(
      'SELECT builtin_key FROM $u.smart_playlists WHERE id = ? LIMIT 1;',
      [id],
    );
    if (check.isEmpty) return;
    if (check.first['builtin_key'] != null) {
      throw StateError('Built-in smart playlists cannot be deleted');
    }

    _db.execute('BEGIN IMMEDIATE TRANSACTION;');
    try {
      _db.execute('DELETE FROM $u.smart_playlists WHERE id = ?;', [id]);
      _db.execute('COMMIT;');
    } catch (e, st) {
      AppLogger.instance.error(
        'SmartPlaylistsStore',
        'Failed deleting smart playlist',
        e,
        st,
      );
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Evaluates a stored smart playlist by [id], returning matched [Track] rows.
  ///
  /// Invalid/unreadable rules never execute and return `const []`.
  Future<List<Track>> evaluateSmartPlaylist(String id) async {
    final playlist = await getSmartPlaylist(id);
    if (playlist == null || playlist.hasInvalidRules) {
      return const [];
    }
    return evaluateRules(playlist.rules!);
  }

  /// Evaluates [rules] via ONE whitelisted parameterized SQL query.
  Future<List<Track>> evaluateRules(SmartPlaylistRules rules) async {
    final query = _compileQuery(rules, countOnly: false);
    if (query == null) return const [];
    final rows = _db.select(query.sql, query.params);
    return rows.map(SqliteRowMappers.mapTrack).toList();
  }

  /// Counts matching tracks for [rules] up to the playlist's limit / 5,000 cap.
  Future<int> countRulesMatches(SmartPlaylistRules rules) async {
    final query = _compileQuery(rules, countOnly: true);
    if (query == null) return 0;
    final rows = _db.select(query.sql, query.params);
    if (rows.isEmpty) return 0;
    return (rows.first.values.first as int?) ?? 0;
  }

  static String _escapeLike(String raw) {
    return raw
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  ({String sql, List<Object?> params})? _compileQuery(
    SmartPlaylistRules rules, {
    required bool countOnly,
  }) {
    if (rules.version != kSmartPlaylistRulesVersion) return null;

    final u = _validatedUserSchema();
    final hasFavorites = _hasTable(u, 'favorites');
    final hasRatings = _hasTable(u, 'ratings');
    final hasPlayEvents = _hasTable(u, 'play_events');
    final hasPlaylistItems = _hasTable(u, 'playlist_items');
    final hasTrackIdentity = _hasTable(u, 'track_identity');

    final playCols = _tableColumns(u, 'play_events');
    final hasEndedReason = playCols.contains('ended_reason');
    final hasUriKey = playCols.contains('uri_key');
    final hasTrackUid = playCols.contains('track_uid');
    final favCols = _tableColumns(u, 'favorites');
    final ratCols = _tableColumns(u, 'ratings');
    final piCols = _tableColumns(u, 'playlist_items');
    final tiCols = _tableColumns(u, 'track_identity');

    final favPathExpr = favCols.contains('path_key')
        ? "COALESCE(NULLIF(f.path_key, ''), normalize_file_path(f.path))"
        : 'normalize_file_path(f.path)';
    final ratPathExpr = ratCols.contains('path_key')
        ? "COALESCE(NULLIF(r.path_key, ''), normalize_file_path(r.path))"
        : 'normalize_file_path(r.path)';
    final tiPathExpr = tiCols.contains('path_key')
        ? "COALESCE(NULLIF(ti.path_key, ''), normalize_file_path(ti.path))"
        : 'normalize_file_path(ti.path)';

    final peUriFallback = hasUriKey
        ? "COALESCE(NULLIF(p.uri_key, ''), normalize_file_path(p.uri))"
        : 'normalize_file_path(p.uri)';
    final peJoin = (hasTrackUid && hasTrackIdentity)
        ? 'LEFT JOIN $u.track_identity ti_pe ON p.track_uid IS NOT NULL AND ti_pe.uid = p.track_uid'
        : '';
    final peIdPathExpr = tiCols.contains('path_key')
        ? "COALESCE(NULLIF(ti_pe.path_key, ''), normalize_file_path(ti_pe.path))"
        : 'normalize_file_path(ti_pe.path)';
    final peKeyExpr = (hasTrackUid && hasTrackIdentity)
        ? "COALESCE(NULLIF($peIdPathExpr, ''), $peUriFallback)"
        : peUriFallback;

    final referencedFields = <SmartField>{
      rules.sort.field,
      for (final r in rules.rules) r.field,
    };

    final joins = <String>[];
    if (hasRatings && referencedFields.contains(SmartField.rating)) {
      joins.add('''
        LEFT JOIN (
          SELECT $ratPathExpr AS path_key, MAX(r.stars) AS stars
          FROM $u.ratings r
          GROUP BY 1
        ) rat ON rat.path_key = normalize_file_path(t.path)
      ''');
    }
    if (hasFavorites && referencedFields.contains(SmartField.isFavorite)) {
      joins.add('''
        LEFT JOIN (
          SELECT DISTINCT $favPathExpr AS path_key
          FROM $u.favorites f
        ) fav ON fav.path_key = normalize_file_path(t.path)
      ''');
    }
    if (hasPlayEvents &&
        (referencedFields.contains(SmartField.playCount) ||
            referencedFields.contains(SmartField.lastPlayed) ||
            referencedFields.contains(SmartField.skipCount))) {
      final skipExpr = hasEndedReason
          ? "SUM(CASE WHEN p.ended_reason = 'skipped' THEN 1 ELSE 0 END)"
          : '0';
      joins.add('''
        LEFT JOIN (
          SELECT $peKeyExpr AS path_key,
                 SUM(CASE WHEN p.counted != 0 THEN 1 ELSE 0 END) AS play_count,
                 MAX(CASE WHEN p.counted != 0 THEN p.started_at_ms ELSE NULL END) AS last_played_ms,
                 $skipExpr AS skip_count
          FROM $u.play_events p
          $peJoin
          GROUP BY 1
        ) pe ON pe.path_key = normalize_file_path(t.path)
      ''');
    }

    final nowMs = _clock().millisecondsSinceEpoch;
    final params = <Object?>[];
    final predicates = <String>[];

    for (final rule in rules.rules) {
      final compiled = _compileRule(
        rule,
        nowMs: nowMs,
        u: u,
        hasFavorites: hasFavorites,
        hasRatings: hasRatings,
        hasPlayEvents: hasPlayEvents,
        hasPlaylistItems: hasPlaylistItems,
        piHasPathKey: piCols.contains('path_key'),
        params: params,
      );
      if (compiled == null) return null;
      predicates.add(compiled);
    }

    final whereParts = <String>[];
    if (!rules.includeMissingFiles && hasTrackIdentity) {
      whereParts.add(
        'NOT EXISTS (SELECT 1 FROM $u.track_identity ti '
        'WHERE $tiPathExpr = normalize_file_path(t.path) '
        'AND ti.missing_since_ms IS NOT NULL)',
      );
    }
    if (predicates.isNotEmpty) {
      final glue = rules.match == SmartMatchMode.any ? ' OR ' : ' AND ';
      whereParts.add('(${predicates.join(glue)})');
    }

    final whereSql =
        whereParts.isEmpty ? '' : 'WHERE ${whereParts.join(' AND ')}';

    final effectiveLimit =
        (rules.limit ?? kSmartPlaylistMaxResults).clamp(1, kSmartPlaylistMaxResults);

    if (countOnly) {
      params.add(effectiveLimit);
      final sql = '''
        SELECT COUNT(*) FROM (
          SELECT 1
          FROM main.tracks t
          ${joins.join('\n')}
          $whereSql
          LIMIT ?
        );
      ''';
      return (sql: sql, params: params);
    }

    final sortCfg = SchemaMigrator.readSortConfig(_db);
    final ignoreArticles = sortCfg.ignoreLeadingArticles ? 1 : 0;
    final scriptName = sortCfg.scriptOrder.name;
    final dirSql = rules.sort.dir == SmartSortDir.desc ? 'DESC' : 'ASC';

    final orderSql = _compileOrderBy(
      rules.sort.field,
      dirSql: dirSql,
      ignoreArticles: ignoreArticles,
      scriptName: scriptName,
      hasRatings: hasRatings,
      hasPlayEvents: hasPlayEvents,
      params: params,
    );

    params.add(effectiveLimit);
    final sql = '''
      SELECT t.*
      FROM main.tracks t
      ${joins.join('\n')}
      $whereSql
      ORDER BY $orderSql
      LIMIT ?;
    ''';
    return (sql: sql, params: params);
  }

  String? _compileRule(
    SmartRule rule, {
    required int nowMs,
    required String u,
    required bool hasFavorites,
    required bool hasRatings,
    required bool hasPlayEvents,
    required bool hasPlaylistItems,
    required bool piHasPathKey,
    required List<Object?> params,
  }) {
    if (!SmartOp.allowedFor(rule.field).contains(rule.op)) return null;

    switch (rule.field.type) {
      case SmartFieldType.text:
        final expr = _textFieldExpr(rule.field);
        final rawVal = rule.value;
        if (expr == null || rawVal is! String) return null;
        final normVal = TextNormalizer.normalize(rawVal);
        switch (rule.op) {
          case SmartOp.contains:
            params.add('%${_escapeLike(normVal)}%');
            return "normalize_text(COALESCE($expr, '')) LIKE ? ESCAPE '\\'";
          case SmartOp.notContains:
            params.add('%${_escapeLike(normVal)}%');
            return "normalize_text(COALESCE($expr, '')) NOT LIKE ? ESCAPE '\\'";
          case SmartOp.equals:
            params.add(normVal);
            return "normalize_text(COALESCE($expr, '')) = ?";
          case SmartOp.startsWith:
            params.add('${_escapeLike(normVal)}%');
            return "normalize_text(COALESCE($expr, '')) LIKE ? ESCAPE '\\'";
          default:
            return null;
        }

      case SmartFieldType.number:
        final expr = _numberFieldExpr(
          rule.field,
          hasRatings: hasRatings,
          hasPlayEvents: hasPlayEvents,
        );
        if (expr == null) return null;
        if (rule.op == SmartOp.between) {
          final v = rule.value;
          if (v is! List || v.length != 2) return null;
          final a = v[0];
          final b = v[1];
          if (a is! num || b is! num) return null;
          final lo = a <= b ? a : b;
          final hi = a <= b ? b : a;
          params.add(lo);
          params.add(hi);
          return '($expr BETWEEN ? AND ?)';
        }
        final v = rule.value;
        if (v is! num) return null;
        params.add(v);
        switch (rule.op) {
          case SmartOp.eq:
            return '($expr = ?)';
          case SmartOp.neq:
            return '($expr != ?)';
          case SmartOp.gt:
            return '($expr > ?)';
          case SmartOp.gte:
            return '($expr >= ?)';
          case SmartOp.lt:
            return '($expr < ?)';
          case SmartOp.lte:
            return '($expr <= ?)';
          default:
            return null;
        }

      case SmartFieldType.date:
        final expr = _dateFieldExpr(
          rule.field,
          hasPlayEvents: hasPlayEvents,
        );
        if (expr == null) return null;
        if (rule.field == SmartField.lastPlayed &&
            rule.op == SmartOp.neverPlayed) {
          return 'COALESCE($expr, 0) <= 0';
        }
        if (rule.op == SmartOp.thisYear) {
          final now = _clock();
          final yearStart = now.isUtc
              ? DateTime.utc(now.year, 1, 1)
              : DateTime(now.year, 1, 1);
          final nextYearStart = now.isUtc
              ? DateTime.utc(now.year + 1, 1, 1)
              : DateTime(now.year + 1, 1, 1);
          params.add(yearStart.millisecondsSinceEpoch);
          params.add(nextYearStart.millisecondsSinceEpoch);
          return '($expr IS NOT NULL AND $expr >= ? AND $expr < ?)';
        }
        final rawVal = rule.value;
        if (rawVal is! num) return null;
        switch (rule.op) {
          case SmartOp.withinLastDays:
            final cutoff =
                nowMs - (rawVal.round() * Duration.millisecondsPerDay);
            params.add(cutoff);
            return '($expr IS NOT NULL AND $expr >= ?)';
          case SmartOp.notPlayedInDays:
            final cutoff =
                nowMs - (rawVal.round() * Duration.millisecondsPerDay);
            params.add(cutoff);
            return '($expr IS NULL OR $expr <= ?)';
          case SmartOp.before:
            params.add(rawVal.round());
            return '($expr IS NOT NULL AND $expr < ?)';
          case SmartOp.after:
            params.add(rawVal.round());
            return '($expr IS NOT NULL AND $expr >= ?)';
          default:
            return null;
        }

      case SmartFieldType.boolean:
        if (rule.field != SmartField.isFavorite) return null;
        final isFavExpr =
            hasFavorites ? '(fav.path_key IS NOT NULL)' : '0 = 1';
        switch (rule.op) {
          case SmartOp.isTrue:
            return isFavExpr;
          case SmartOp.isFalse:
            return hasFavorites ? '(fav.path_key IS NULL)' : '1 = 1';
          default:
            return null;
        }

      case SmartFieldType.playlist:
        if (!hasPlaylistItems) {
          return rule.op == SmartOp.neq ? '1 = 1' : '0 = 1';
        }
        final pid = rule.value;
        if (pid is! int) return null;
        final piKeyExpr = piHasPathKey
            ? "COALESCE(NULLIF(pi.path_key, ''), normalize_file_path(pi.path))"
            : 'normalize_file_path(pi.path)';
        params.add(pid);
        final existsSql = 'EXISTS (SELECT 1 FROM $u.playlist_items pi '
            'WHERE pi.playlist_id = ? AND $piKeyExpr = normalize_file_path(t.path))';
        return rule.op == SmartOp.neq ? 'NOT $existsSql' : existsSql;
    }
  }

  static bool _isLegacyStaticAddedThisYear(SmartPlaylistRules rules) {
    if (rules.rules.length != 1) return false;
    final r = rules.rules.single;
    if (r.field != SmartField.dateAdded || r.op != SmartOp.after) {
      return false;
    }
    final val = r.value;
    if (val is! int) return false;
    final local = DateTime.fromMillisecondsSinceEpoch(val);
    final utc = local.toUtc();
    return (local.month == 1 &&
            local.day == 1 &&
            local.hour == 0 &&
            local.minute == 0) ||
        (utc.month == 1 && utc.day == 1 && utc.hour == 0 && utc.minute == 0);
  }

  static String? _textFieldExpr(SmartField field) {
    switch (field) {
      case SmartField.title:
        return 't.title';
      case SmartField.artist:
        return 't.artist';
      case SmartField.album:
        return 't.album';
      case SmartField.genre:
        return 't.genre';
      case SmartField.format:
        return 'file_format(t.path)';
      default:
        return null;
    }
  }

  static String? _numberFieldExpr(
    SmartField field, {
    required bool hasRatings,
    required bool hasPlayEvents,
  }) {
    switch (field) {
      case SmartField.year:
        return 't.year';
      case SmartField.durationSec:
        return '(t.duration_ms / 1000.0)';
      case SmartField.rating:
        return hasRatings ? 'COALESCE(rat.stars, 0)' : '0';
      case SmartField.playCount:
        return hasPlayEvents ? 'COALESCE(pe.play_count, 0)' : '0';
      case SmartField.skipCount:
        return hasPlayEvents ? 'COALESCE(pe.skip_count, 0)' : '0';
      default:
        return null;
    }
  }

  static String? _dateFieldExpr(
    SmartField field, {
    required bool hasPlayEvents,
  }) {
    switch (field) {
      case SmartField.dateAdded:
        return 't.added_at';
      case SmartField.lastPlayed:
        return hasPlayEvents ? 'pe.last_played_ms' : 'NULL';
      default:
        return null;
    }
  }

  static String _compileOrderBy(
    SmartField field, {
    required String dirSql,
    required int ignoreArticles,
    required String scriptName,
    required bool hasRatings,
    required bool hasPlayEvents,
    required List<Object?> params,
  }) {
    switch (field) {
      case SmartField.title:
        params.add(ignoreArticles);
        params.add(scriptName);
        return "COALESCE(NULLIF(t.title_sort_key, ''), sort_key(t.title, ?, ?)) $dirSql, t.id ASC";
      case SmartField.artist:
        params.add(ignoreArticles);
        params.add(scriptName);
        params.add(ignoreArticles);
        params.add(scriptName);
        return "COALESCE(NULLIF(t.artist_sort_key, ''), sort_key(t.artist, ?, ?)) $dirSql, "
            "COALESCE(NULLIF(t.title_sort_key, ''), sort_key(t.title, ?, ?)) ASC";
      case SmartField.album:
        params.add(ignoreArticles);
        params.add(scriptName);
        params.add(ignoreArticles);
        params.add(scriptName);
        return "COALESCE(NULLIF(t.album_sort_key, ''), sort_key(t.album, ?, ?)) $dirSql, "
            'COALESCE(t.disc_no, 0) ASC, COALESCE(t.track_no, 0) ASC';
      case SmartField.genre:
        return "normalize_text(COALESCE(t.genre, '')) $dirSql, t.id ASC";
      case SmartField.format:
        return 'file_format(t.path) $dirSql, t.id ASC';
      case SmartField.year:
        return 'COALESCE(t.year, 0) $dirSql, t.id ASC';
      case SmartField.durationSec:
        return 't.duration_ms $dirSql, t.id ASC';
      case SmartField.dateAdded:
        return 't.added_at $dirSql, t.id ASC';
      case SmartField.rating:
        final ratExpr = hasRatings ? 'COALESCE(rat.stars, 0)' : '0';
        return '$ratExpr $dirSql, t.added_at DESC';
      case SmartField.isFavorite:
      case SmartField.inPlaylist:
        return 't.added_at $dirSql, t.id ASC';
      case SmartField.playCount:
        final pcExpr = hasPlayEvents ? 'COALESCE(pe.play_count, 0)' : '0';
        return '$pcExpr $dirSql, t.id ASC';
      case SmartField.lastPlayed:
        final lpExpr = hasPlayEvents ? 'COALESCE(pe.last_played_ms, 0)' : '0';
        return '$lpExpr $dirSql, t.id ASC';
      case SmartField.skipCount:
        final scExpr = hasPlayEvents ? 'COALESCE(pe.skip_count, 0)' : '0';
        return '$scExpr $dirSql, t.id ASC';
    }
  }
}
